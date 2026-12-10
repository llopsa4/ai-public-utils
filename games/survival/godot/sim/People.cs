using System;
using System.Collections.Generic;
using System.Linq;

namespace CampFire.Sim;

/// <summary>Port of src/sim/people.ts: spawning, housing, pathfinding and walking.</summary>
public static class People
{
    /// <summary>Tiles per tick: the age's walking speed, times the rider factor for a mounted lancer.</summary>
    public static double SpeedOf(Person p)
    {
        var d = Defs.Cur;
        return d.Ages[p.Age].Speed * (p.Mounted ? d.RiderSpeed : 1);
    }

    public static bool CanWork(Person p, string kind)
    {
        var w = Defs.Cur.Ages[p.Age].Works;
        return w == null || Array.IndexOf(w, kind) >= 0;
    }

    /// <summary>Drops the current job; a hauler's load goes with it (the material was paid for at placement).</summary>
    public static void ReleaseJob(Person p)
    {
        if (p.Job?.Kind == "haul") p.Carry = new Carry { Res = p.Carry.Res, Amount = 0, Hides = 0 };
        p.Job = null;
    }

    public static Task IdleTask(double timer = 0) => new() { Step = "idle", Target = null, Path = new(), Timer = timer, Goal = null };

    public static bool Walkable(GameState s, int x, int y)
    {
        int n = s.Map.Size;
        if (x < 0 || y < 0 || x >= n || y >= n) return false;
        int i = y * n + x;
        return s.Map.Tiles.Passable(i) && !s.Blocked[i];
    }

    // Reused search buffers: the sim is single-threaded.
    static byte[] _open = Array.Empty<byte>();

    /// <summary>
    /// A* on 8 neighbours (<see cref="PathFinder"/>): diagonals cost x1.4, no corner-cutting, at most 16000 expanded
    /// nodes. The tiles to walk through (without the start tile), or null when there is no path.
    /// </summary>
    public static List<(int X, int Y)>? FindPath(GameState s, (double X, double Y) from, (int X, int Y) to)
    {
        int n = s.Map.Size;
        var (passable, cost) = s.Map.Tiles.Derived();
        if (_open.Length != n * n) _open = new byte[n * n];
        var blocked = s.Blocked;
        for (int i = 0; i < _open.Length; i++) _open[i] = (byte)(passable[i] && !blocked[i] ? 1 : 0);
        var path = PathFinder.FindGridPathMasks(n, _open, cost, from, to, 16000);
        return path == null ? null : new List<(int X, int Y)>(path);
    }

    /// <summary>Starts walking to a tile; false when there is no path.</summary>
    public static bool BeginWalk(GameState s, Person p, (int X, int Y) target, string? goal)
    {
        var path = FindPath(s, (p.X, p.Y), target);
        if (path == null) return false;
        p.Task = new Task { Step = "walk", Target = target, Path = path, Timer = 0, Goal = goal };
        return true;
    }

    /// <summary>Moves along the path by one tick of speed: "moving", "arrived", or "blocked" when no new path exists.</summary>
    public static string MovePerson(GameState s, Person p)
    {
        var t = p.Task;
        double budget = SpeedOf(p);
        while (budget > 1e-9 && t.Path.Count > 0)
        {
            var (wx, wy) = t.Path[0];
            if (!Walkable(s, wx, wy))
            {
                var again = t.Target is (int, int) target ? FindPath(s, (p.X, p.Y), target) : null;
                if (again == null) return "blocked";
                t.Path = again;
                continue;
            }
            double dx = wx - p.X;
            double dy = wy - p.Y;
            double d = Js.Hypot(dx, dy);
            if (d <= budget)
            {
                p.X = wx;
                p.Y = wy;
                budget -= d;
                t.Path.RemoveAt(0);
            }
            else
            {
                p.X += dx / d * budget;
                p.Y += dy / d * budget;
                budget = 0;
            }
        }
        return t.Path.Count == 0 ? "arrived" : "moving";
    }

    /// <summary>Odd ids are women, even ids men; draws no random number.</summary>
    public static string SexForId(int id) => id % 2 == 1 ? "female" : "male";

    /// <summary>A person with no sex (saved before the field existed) gets the one their id gives.</summary>
    public static string SexOf(int id, string? sex) => sex ?? SexForId(id);

    /// <summary>A new person with full health, a little hunger and no job.</summary>
    public static Person MakePerson(GameState s, int family, string age, string name, double x, double y)
    {
        int id = s.NextPersonId++;
        return new Person
        {
            Id = id, Name = name, Family = family, Age = age, Sex = SexForId(id), X = x, Y = y, Health = 100, Hunger = 20,
            Job = null, Task = IdleTask(), Carry = new Carry { Res = Res.Food, Amount = 0 }, Society = null, Drafted = false,
            Mounted = false, Stance = "defend", AttackTarget = null, Post = null, Home = null, Cooldown = 0,
        };
    }

    /// <summary>Free tiles within spawnRadius of the fire, in scan order.</summary>
    public static List<(int X, int Y)> SpawnSpots(GameState s)
    {
        var (cx, cy) = s.Map.CampCentre();
        int r = Defs.Cur.SpawnRadius;
        var spots = new List<(int X, int Y)>();
        for (int y = cy - r; y <= cy + r; y++)
            for (int x = cx - r; x <= cx + r; x++)
                if (Js.Hypot(x - cx, y - cy) <= r && Walkable(s, x, y)) spots.Add((x, y));
        return spots;
    }

    /// <summary>Removes a person (died or left) and frees their bed; a death (health 0 or less) is noted in Fallen.</summary>
    public static void RemovePerson(GameState s, int id)
    {
        var gone = s.People.Find(p => p.Id == id);
        if (gone != null && gone.Mounted) s.Horses = Math.Max(0, s.Horses - 1); // the horse is lost too
        if (gone != null && gone.Health <= 0)
        {
            s.Fallen = (s.Fallen ?? new()).Where(f => s.Tick - f.Tick < State.FallenTicks).ToList();
            s.Fallen.Add(new Fallen { Id = id, Tick = s.Tick });
        }
        s.People = s.People.Where(p => p.Id != id).ToList();
        foreach (var b in s.Buildings) b.Residents = b.Residents.Where(r => r != id).ToList();
    }

    /// <summary>The first pool name no living person has; once the pool is used up, a number is added ("Wren 2").</summary>
    public static string PickName(GameState s)
    {
        var pool = Defs.Cur.Names;
        var used = new HashSet<string>(s.People.Select(p => p.Name));
        for (int round = 1; ; round++)
            foreach (var b in pool)
            {
                string name = round == 1 ? b : $"{b} {round}";
                if (!used.Contains(name)) return name;
            }
    }

    /// <summary>Creates the start people: per family the data's adults, elders and children, on free tiles near the fire.</summary>
    public static void SpawnPeople(GameState s)
    {
        var d = Defs.Cur;
        var spots = SpawnSpots(s);
        for (int i = spots.Count - 1; i > 0; i--)
        {
            int j = (int)Math.Floor(s.Rng.Next() * (i + 1));
            (spots[i], spots[j]) = (spots[j], spots[i]);
        }
        int k = 0;
        for (int f = 0; f < d.Families; f++)
            foreach (var (age, count) in new[] { ("adult", d.PerFamily.Adult), ("elder", d.PerFamily.Elder), ("child", d.PerFamily.Child) })
                for (int i = 0; i < count; i++)
                {
                    var (x, y) = spots[k++ % spots.Count];
                    s.People.Add(MakePerson(s, f, age, PickName(s), x, y));
                }
    }

    /// <summary>
    /// Gives every unhoused person a free bed: family members first in the tipi already holding their family, else an
    /// empty tipi, else any tipi with room. People who do not fit keep Home null.
    /// </summary>
    public static void AssignHousing(GameState s)
    {
        var byId = new Dictionary<int, Person>();
        foreach (var p in s.People) byId[p.Id] = p;
        var tipis = s.Buildings.Where(b => b.Type == "tipi" && b.Done).ToList();
        foreach (var t in tipis) t.Residents = t.Residents.Where(id => byId.TryGetValue(id, out var q) && q.Home == t.Id).ToList();
        var housed = new HashSet<int>(tipis.SelectMany(t => t.Residents));
        var seen = new Dictionary<int, int>();
        // A stable sort, as Array.prototype.sort is: by the person's place in their family, then by family.
        var order = s.People
            .Where(p => !housed.Contains(p.Id))
            .Select(p => (p, n: seen[p.Family] = (seen.TryGetValue(p.Family, out var v) ? v : -1) + 1))
            .ToList()
            .OrderBy(e => e.n).ThenBy(e => e.p.Family)
            .ToList();
        int beds = State.TipiBeds;
        bool Free(Building t) => t.Residents.Count < beds;
        foreach (var (p, _) in order)
        {
            var t = tipis.Find(b => Free(b) && b.Residents.Any(id => byId[id].Family == p.Family))
                ?? tipis.Find(b => Free(b) && b.Residents.Count == 0)
                ?? tipis.Find(Free);
            if (t != null)
            {
                t.Residents.Add(p.Id);
                p.Home = t.Id;
            }
            else p.Home = null;
        }
    }
}
