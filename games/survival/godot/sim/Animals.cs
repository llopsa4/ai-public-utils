using System;
using System.Collections.Generic;
using System.Linq;

namespace CampFire.Sim;

/// <summary>What a hunter lifts off a carcass (`takeLoad`).</summary>
public sealed class Load
{
    public double Meat, Hides;
}

/// <summary>
/// Port of src/sim/animals.ts (DESIGN-hunting.md `## Wild game`): deer and bison herds that wander, flee when shot, die into
/// carcasses and respawn at the map edge. They never attack. Herds draw from their own random stream.
/// </summary>
public static class Animals
{
    /// <summary>The animals and carcasses; a state from before wild game has none.</summary>
    public static List<Animal> AnimalsOf(GameState s) => s.Animals ??= new();

    public static Wild WildOf(GameState s) =>
        s.Wild ??= new Wild { Rng = new Rng(unchecked((uint)s.Seed ^ 0x5bd1e995u)), NextId = 1, NextHerd = 1 };

    public static List<Animal> LiveAnimals(GameState s) => AnimalsOf(s).Where(a => !a.Dead).ToList();
    public static List<Animal> Carcasses(GameState s) => AnimalsOf(s).Where(a => a.Dead && (a.Meat > 1e-9 || a.Hides > 0)).ToList();

    public static Animal? AnimalById(GameState s, int? id) => id == null ? null : AnimalsOf(s).Find(a => a.Id == id);

    /// <summary>How far from the fire hunters spot game: 22 tiles, 26 with Hunting dogs.</summary>
    public static double SpottingDistance(GameState s) =>
        Upgrades.HasUpgrade(s, "dogs") ? Defs.Cur.DogsSpotting : Defs.Cur.Spotting;

    public static (int X, int Y) AnimalTile(Animal a) => ((int)Js.Round(a.X), (int)Js.Round(a.Y));

    /// <summary>Up to `n` distinct walkable tiles round a centre, nearest first.</summary>
    static List<(int X, int Y)> HerdTiles(GameState s, (int X, int Y) c, int n)
    {
        var o = new List<(int X, int Y)>();
        for (int r = 0; r <= 4 && o.Count < n; r++)
            for (int y = c.Y - r; y <= c.Y + r && o.Count < n; y++)
                for (int x = c.X - r; x <= c.X + r && o.Count < n; x++)
                    if (Math.Max(Math.Abs(x - c.X), Math.Abs(y - c.Y)) == r && People.Walkable(s, x, y)) o.Add((x, y));
        return o;
    }

    /// <summary>Adds a herd of `kind` round a centre tile; returns how many animals were placed.</summary>
    public static int AddHerd(GameState s, string kind, (int X, int Y) centre)
    {
        var w = WildOf(s);
        var def = Defs.Cur.Animals[kind];
        int herd = w.NextHerd++;
        var tiles = HerdTiles(s, centre, def.Herd);
        foreach (var (x, y) in tiles)
            AnimalsOf(s).Add(new Animal
            {
                Id = w.NextId++, Kind = kind, Herd = herd, X = x, Y = y, Hp = def.Hp, Dead = false, Meat = def.Meat, Hides = def.Hides,
                Fleeing = 0, Path = new(),
            });
        return tiles.Count;
    }

    /// <summary>A random walkable tile matching `ok`, or null after a bounded number of draws.</summary>
    static (int X, int Y)? RandomTile(GameState s, Func<int, int, bool> ok)
    {
        int n = s.Map.Size;
        var r = WildOf(s).Rng;
        for (int tries = 0; tries < 400; tries++)
        {
            int x = (int)Math.Floor(r.Next() * n);
            int y = (int)Math.Floor(r.Next() * n);
            if (People.Walkable(s, x, y) && ok(x, y)) return (x, y);
        }
        return null;
    }

    /// <summary>The start herds: 2 of deer and 1 of bison 14-22 tiles from the fire, then 9 more 23-44 tiles out.</summary>
    public static void SpawnStartHerds(GameState s)
    {
        var d = Defs.Cur;
        var (cx, cy) = s.Map.CampCentre();
        foreach (var (kinds, lo, hi) in new[] { (d.StartHerds, d.StartDist.Lo, d.StartDist.Hi), (d.OuterHerds, d.OuterDist.Lo, d.OuterDist.Hi) })
            foreach (var kind in kinds)
            {
                var c = RandomTile(s, (x, y) =>
                {
                    double dist = Js.Hypot(x - cx, y - cy);
                    return dist >= lo && dist <= hi;
                });
                if (c is { } at) AddHerd(s, kind, at);
            }
    }

    /// <summary>A map-edge tile for a new herd.</summary>
    static (int X, int Y)? EdgeTile(GameState s)
    {
        int n = s.Map.Size;
        return RandomTile(s, (x, y) => x <= 1 || y <= 1 || x >= n - 2 || y >= n - 2);
    }

    /// <summary>
    /// At a day start: every 2 days (4 in winter), while fewer than `cap` animals live, a new herd comes in at a map edge
    /// with the season's `huntSuccess` as its chance (capped at 1).
    /// </summary>
    static void Respawn(GameState s)
    {
        var d = Defs.Cur;
        if (s.Tick == 0 || s.Tick % State.DayTicks != 0) return;
        int day = s.Tick / State.DayTicks;
        int every = Seasons.SeasonOf(s) == "winter" ? d.WinterRespawnDays : d.RespawnDays;
        if (day % every != 0 || LiveAnimals(s).Count >= d.AnimalCap) return;
        var r = WildOf(s).Rng;
        if (r.Next() >= Math.Min(1, Seasons.Seasonal(s, "huntSuccess"))) return;
        string kind = r.Next() < d.BisonChance ? "bison" : "deer";
        var at = EdgeTile(s);
        if (at is { } t) AddHerd(s, kind, t);
    }

    static void PathTo(GameState s, Animal a, (int X, int Y) to)
    {
        var path = PathFinder.FindGridPath(s.Map.Size, (x, y) => People.Walkable(s, x, y), _ => 1, (a.X, a.Y), to, 2000);
        a.Path = path == null ? new() : new List<(int X, int Y)>(path);
    }

    /// <summary>The nearest walkable tile to a point (a flight or wander target off the map or in the river).</summary>
    static (int X, int Y)? NearestWalkable(GameState s, double x, double y)
    {
        int n = s.Map.Size;
        int cx = (int)Math.Min(n - 1, Math.Max(0, Js.Round(x)));
        int cy = (int)Math.Min(n - 1, Math.Max(0, Js.Round(y)));
        for (int r = 0; r <= 6; r++)
            for (int dy = -r; dy <= r; dy++)
                for (int dx = -r; dx <= r; dx++)
                    if (Math.Max(Math.Abs(dx), Math.Abs(dy)) == r && People.Walkable(s, cx + dx, cy + dy)) return (cx + dx, cy + dy);
        return null;
    }

    /// <summary>The herd of a shot animal runs away from the shooter for a while.</summary>
    public static void Startle(GameState s, Animal a, double fromX, double fromY)
    {
        var d = Defs.Cur;
        var herd = AnimalsOf(s).Where(b => !b.Dead && b.Herd == a.Herd).ToList();
        double dx = a.X - fromX;
        double dy = a.Y - fromY;
        double len = Js.Hypot(dx, dy);
        if (len == 0 || double.IsNaN(len)) len = 1;
        dx /= len;
        dy /= len;
        foreach (var b in herd)
        {
            b.Fleeing = d.FleeTicks;
            var t = NearestWalkable(s, b.X + dx * d.FleeDist, b.Y + dy * d.FleeDist);
            if (t is { } tile) PathTo(s, b, tile);
        }
    }

    /// <summary>A shot at an animal: damage, and the herd takes flight; a dead animal becomes a carcass.</summary>
    public static void HurtAnimal(GameState s, Animal a, double damage, double fromX, double fromY)
    {
        if (a.Dead) return;
        a.Hp -= damage;
        if (a.Hp <= 0)
        {
            a.Hp = 0;
            a.Dead = true;
            a.Fleeing = 0;
            a.Path = new();
            a.X = Js.Round(a.X);
            a.Y = Js.Round(a.Y);
        }
        Startle(s, a, fromX, fromY);
    }

    /// <summary>A calm herd picks a new spot within 4 tiles of where it stands, each animal a tile of its own.</summary>
    static void Wander(GameState s, List<Animal> herd)
    {
        double sx = 0, sy = 0;
        foreach (var a in herd) sx += a.X;
        foreach (var a in herd) sy += a.Y;
        double cx = sx / herd.Count;
        double cy = sy / herd.Count;
        var r = WildOf(s).Rng;
        double R = Defs.Cur.WanderRadius;
        double tx = cx + (r.Next() * 2 - 1) * R;
        double ty = cy + (r.Next() * 2 - 1) * R;
        var c = NearestWalkable(s, tx, ty);
        if (c is not { } centre) return;
        var tiles = HerdTiles(s, centre, herd.Count);
        for (int i = 0; i < herd.Count; i++)
            if (i < tiles.Count) PathTo(s, herd[i], tiles[i]);
    }

    static void Move(GameState s, Animal a)
    {
        var def = Defs.Cur.Animals[a.Kind];
        double budget = a.Fleeing > 0 ? def.FleeSpeed : def.WanderSpeed;
        while (budget > 1e-9 && a.Path.Count > 0)
        {
            var (wx, wy) = a.Path[0];
            if (!People.Walkable(s, wx, wy))
            {
                // A building went up in the way: stop here; the next wander picks a new path.
                a.Path = new();
                return;
            }
            double dx = wx - a.X;
            double dy = wy - a.Y;
            double d = Js.Hypot(dx, dy);
            if (d <= budget)
            {
                a.X = wx;
                a.Y = wy;
                budget -= d;
                a.Path.RemoveAt(0);
            }
            else
            {
                a.X += dx / d * budget;
                a.Y += dy / d * budget;
                budget = 0;
            }
        }
    }

    /// <summary>One tick of wild game: respawn, wandering, flight, and empty carcasses removed.</summary>
    public static void StepAnimals(GameState s)
    {
        Respawn(s);
        var list = AnimalsOf(s);
        var herds = new Dictionary<int, List<Animal>>();
        var order = new List<int>();
        foreach (var a in list)
        {
            if (a.Dead) continue;
            if (!herds.TryGetValue(a.Herd, out var h))
            {
                herds[a.Herd] = h = new();
                order.Add(a.Herd);
            }
            h.Add(a);
        }
        foreach (int id in order)
        {
            var herd = herds[id];
            bool calm = herd.All(a => a.Fleeing == 0 && a.Path.Count == 0);
            if (calm && (s.Tick + id * 53) % Defs.Cur.WanderEvery == 0) Wander(s, herd);
        }
        foreach (var a in list)
        {
            if (a.Dead) continue;
            Move(s, a);
            if (a.Fleeing > 0) a.Fleeing--;
        }
        for (int i = list.Count - 1; i >= 0; i--)
        {
            var a = list[i];
            if (a.Dead && a.Meat <= 1e-9 && a.Hides <= 0) list.RemoveAt(i);
        }
    }

    /// <summary>Takes the next load off a carcass: up to 10 meat, and all the hides with the first load.</summary>
    public static Load TakeLoad(Animal a)
    {
        double meat = Math.Min(Defs.Cur.AnimalLoad, a.Meat);
        double hides = a.Hides;
        a.Meat -= meat;
        a.Hides = 0;
        if (a.Meat < 1e-9) a.Meat = 0;
        return new Load { Meat = meat, Hides = hides };
    }
}
