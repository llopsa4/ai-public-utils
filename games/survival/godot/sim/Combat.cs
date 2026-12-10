using System;
using System.Collections.Generic;
using System.Linq;

namespace CampFire.Sim;

/// <summary>The finished barricades as a wall grid, and what a wolf needs to go round or break them.</summary>
public sealed class Walls
{
    public byte[] Grid = Array.Empty<byte>();
    public Dictionary<int, Building> ByTile = new();
    /// <summary>Changes whenever a barricade is finished or broken, so wolves replan.</summary>
    public string Key = "";
}

/// <summary>
/// Port of src/sim/combat.ts (DESIGN-slice.md `## Combat`): drafted people fight by stance, wolves hunt the nearest person,
/// everyone else flees to the fire. Wolves walk in straight lines, and round finished barricades by A*.
/// </summary>
public static class Combat
{
    const double FleeSpeedDefault = 0.2;

    public static Dictionary<string, Defs.EnemyDef> Enemies => Defs.Cur.Enemies;

    /// <summary>
    /// A drafted hunter or archer shoots a bow (the bows and dogs upgrades apply to both), a lancer thrusts a
    /// lance, any other drafted adult swings a club.
    /// </summary>
    public static Defs.Fighter FighterOf(GameState s, Person p)
    {
        var f = Defs.Cur.Fighters;
        if (p.Society == f["lancer"].Society) return p.Mounted ? f["rider"] : f["lancer"];
        var baseDef = p.Society == f["bow"].Society ? f["bow"] : p.Society == f["archer"].Society ? f["archer"] : null;
        if (baseDef == null) return f["club"];
        var bow = baseDef.Copy();
        if (Upgrades.HasUpgrade(s, "bows"))
        {
            bow.Range = Defs.Cur.BowRange;
            bow.Damage = Defs.Cur.BowDamage;
        }
        if (Upgrades.HasUpgrade(s, "dogs")) bow.Accuracy += Defs.Cur.DogsBowAccuracy;
        return bow;
    }

    public static Enemy? EnemyById(GameState s, int? id) => id == null ? null : s.Enemies.Find(e => e.Id == id);

    static (int X, int Y) FireCentre(GameState s) => s.Map.CampCentre();

    static double Dist(double ax, double ay, double bx, double by) => Js.Hypot(ax - bx, ay - by);

    /// <summary>Walks straight toward a point, one tile of speed per tick at most; stays put when the way is shut.</summary>
    static void StepStraight(GameState s, Person p, double x, double y)
    {
        double d = Dist(p.X, p.Y, x, y);
        if (d < 1e-9) return;
        double k = Math.Min(1, People.SpeedOf(p) / d);
        double nx = p.X + (x - p.X) * k;
        double ny = p.Y + (y - p.Y) * k;
        if (People.Walkable(s, (int)Js.Round(nx), (int)Js.Round(ny)))
        {
            p.X = nx;
            p.Y = ny;
        }
    }

    /// <summary>The enemy a drafted person should fight now: an explicit order first, else by stance.</summary>
    static Enemy? PickTarget(GameState s, Person p, Defs.Fighter f)
    {
        var ordered = EnemyById(s, p.AttackTarget);
        if (ordered != null) return ordered;
        p.AttackTarget = null;
        var fire = FireCentre(s);
        var d = Defs.Cur;
        Enemy? best = null;
        double bestD = double.PositiveInfinity;
        foreach (var e in s.Enemies)
        {
            double dist = Dist(p.X, p.Y, e.X, e.Y);
            // A wolf already running away is only worth a shot when it is within reach.
            if (e.Fleeing && dist > f.Range) continue;
            bool ok = p.Stance == "hold" ? dist <= f.Range
                : p.Stance == "defend" ? Dist(e.X, e.Y, fire.X, fire.Y) <= d.DefendRadius
                : dist <= d.ChaseSight;
            if (ok && dist < bestD)
            {
                best = e;
                bestD = dist;
            }
        }
        return best;
    }

    static bool SameTile((int X, int Y)? a, (int X, int Y) b) => a is { } t && t.X == b.X && t.Y == b.Y;

    /// <summary>
    /// A drafted person's turn. Returns true when they fought or closed in this tick; false lets the
    /// normal walk/idle code run (walking to a `move` order, or back to their post).
    /// </summary>
    public static bool StepFighter(GameState s, Person p)
    {
        var f = FighterOf(s, p);
        var target = PickTarget(s, p, f);
        if (target == null)
        {
            var post = p.Post;
            if (post is { } po && Dist(p.X, p.Y, po.X, po.Y) > 0.6 && !(p.Task.Step == "walk" && SameTile(p.Task.Target, po)))
                People.BeginWalk(s, p, po, "idle");
            return false;
        }
        double d = Dist(p.X, p.Y, target.X, target.Y);
        if (d <= f.Range)
        {
            if (p.Task.Step == "walk") p.Task = People.IdleTask();
            if (p.Cooldown <= 0)
            {
                if (s.Rng.Next() < f.Accuracy) target.Hp -= f.Damage;
                p.Cooldown = f.Cooldown;
            }
            return true;
        }
        if (p.Stance == "hold" && p.AttackTarget == null) return false;
        var tile = ((int)Js.Round(target.X), (int)Js.Round(target.Y));
        bool near = p.Task.Step == "walk" && p.Task.Target is { } tt && Js.Hypot(tt.X - tile.Item1, tt.Y - tile.Item2) <= 2;
        if (!near && !People.BeginWalk(s, p, tile, "idle"))
        {
            StepStraight(s, p, target.X, target.Y);
            return true;
        }
        if (People.MovePerson(s, p) == "blocked") p.Task = People.IdleTask();
        return true;
    }

    /// <summary>The nearest map edge point from a position.</summary>
    static (double X, double Y) EdgePoint(int size, Enemy e)
    {
        int n = size - 1;
        var opts = new (double D, double X, double Y)[]
        {
            (e.X, 0, e.Y), (n - e.X, n, e.Y), (e.Y, e.X, 0), (n - e.Y, e.X, n),
        };
        var best = opts[0];
        for (int i = 1; i < opts.Length; i++) if (opts[i].D < best.D) best = opts[i];
        return (best.X, best.Y);
    }

    static void EnemyStep(Enemy e, double speed, double x, double y)
    {
        double d = Js.Hypot(x - e.X, y - e.Y);
        if (d <= speed)
        {
            e.X = x;
            e.Y = y;
        }
        else
        {
            e.X += (x - e.X) / d * speed;
            e.Y += (y - e.Y) / d * speed;
        }
    }

    /// <summary>A finished trap takes the first wolf standing on it: 25 damage, then the trap is gone.</summary>
    static void SpringTraps(GameState s)
    {
        var d = Defs.Cur;
        foreach (var trap in s.Buildings.Where(b => b.Type == "trap" && b.Done).ToList())
        {
            var victim = s.Enemies.Find(e => e.Hp > 0 && Js.Hypot(e.X - trap.X, e.Y - trap.Y) <= d.TrapRadius);
            if (victim == null) continue;
            victim.Hp -= d.TrapDamage;
            Buildings.RemoveBuilding(s, trap.Id);
            State.AddMessage(s, "A trap sprang on a wolf.");
        }
    }

    /// <summary>0.5 for a wolf within 3 tiles of any finished fire pit (pits do not stack), else 1.</summary>
    static double PitSlowOf(GameState s, Enemy e)
    {
        var d = Defs.Cur;
        return s.Buildings.Any(b => b.Type == "fire_pit" && b.Done && Js.Hypot(e.X - b.X, e.Y - b.Y) <= d.PitSlowRadius) ? d.PitSlow : 1;
    }

    /// <summary>The finished barricades as a wall grid (the only tiles a wolf cannot cross), or null when there are none.</summary>
    public static Walls? WallsOf(GameState s)
    {
        var bars = s.Buildings.Where(b => b.Type == "barricade" && b.Done).ToList();
        if (bars.Count == 0) return null;
        int n = s.Map.Size;
        var w = new Walls { Grid = new byte[n * n] };
        foreach (var b in bars)
        {
            w.Grid[b.Y * n + b.X] = 1;
            w.ByTile[b.Y * n + b.X] = b;
        }
        w.Key = string.Join(",", bars.Select(b => b.Id));
        return w;
    }

    /// <summary>
    /// The first barricade a straight walk from a to b runs into, or null when the way is clear. A diagonal step
    /// between two tiles is shut when either tile beside it is a barricade (as in A*), so a diagonal line holds.
    /// </summary>
    public static Building? FirstWallOnLine(int n, Walls w, double ax, double ay, double bx, double by)
    {
        Building? WallAt(int x, int y) => x >= 0 && y >= 0 && x < n && y < n && w.Grid[y * n + x] != 0 ? w.ByTile[y * n + x] : null;
        int steps = (int)Math.Max(1, Math.Ceiling(Js.Hypot(bx - ax, by - ay) / 0.25));
        int px = (int)Js.Round(ax);
        int py = (int)Js.Round(ay);
        for (int i = 1; i <= steps; i++)
        {
            int tx = (int)Js.Round(ax + (bx - ax) * i / steps);
            int ty = (int)Js.Round(ay + (by - ay) * i / steps);
            if (tx == px && ty == py) continue;
            var hit = WallAt(tx, ty) ?? (tx != px && ty != py ? (WallAt(tx, py) ?? WallAt(px, ty)) : null);
            if (hit != null) return hit;
            px = tx;
            py = ty;
        }
        return null;
    }

    /// <summary>The walls for this tick's wolves, read again when one of them breaks a barricade.</summary>
    sealed class WolfWalls
    {
        public Walls? Walls;
    }

    /// <summary>A wolf bites a barricade it is breaking; at 0 hp the barricade is gone and every wolf replans.</summary>
    static void BiteBarricade(GameState s, WolfWalls w, Enemy e, Building bar, Defs.EnemyDef def)
    {
        if (e.Cooldown > 0) return;
        e.Cooldown = def.Cooldown;
        if (s.Rng.Next() >= def.Accuracy) return;
        bar.Hp = (bar.Hp ?? 0) - def.Damage;
        if (bar.Hp <= 0)
        {
            Buildings.RemoveBuilding(s, bar.Id);
            State.AddMessage(s, "A barricade broke.");
            w.Walls = WallsOf(s);
        }
    }

    /// <summary>
    /// Moves a wolf one tick toward a point. With no barricade on the straight line it walks straight, as before.
    /// Otherwise it follows an A* path where only finished barricades are walls, planned again when the barricades
    /// change or the goal moves more than a tile; with no way round it breaks the first barricade on its line in.
    /// </summary>
    static void MoveWolf(GameState s, WolfWalls w, Enemy e, Defs.EnemyDef def, double speed, double x, double y)
    {
        int n = s.Map.Size;
        var walls = w.Walls;
        var blocker = walls == null ? null : FirstWallOnLine(n, walls, e.X, e.Y, x, y);
        if (walls == null || blocker == null)
        {
            e.Path = null;
            e.Goal = null;
            e.Walls = null;
            e.Siege = new Opt<int?>(null);
            EnemyStep(e, speed, x, y);
            return;
        }
        int Clamp(double v) => (int)Math.Min(n - 1, Math.Max(0, Js.Round(v)));
        var goal = (X: Clamp(x), Y: Clamp(y));
        bool stale = e.Path == null || e.Walls != walls.Key || e.Goal is not { } g
            || Math.Max(Math.Abs(g.X - goal.X), Math.Abs(g.Y - goal.Y)) > 1;
        if (stale)
        {
            var grid = walls.Grid;
            var path = PathFinder.FindGridPath(n, (tx, ty) => grid[ty * n + tx] == 0, _ => 1, (e.X, e.Y), goal, n * n);
            e.Path = path == null ? new() : new List<(int X, int Y)>(path);
            e.Goal = goal;
            e.Walls = walls.Key;
            e.Siege = path != null ? new Opt<int?>(null) : new Opt<int?>(blocker.Id);
        }
        if (e.Siege.Has && e.Siege.Value != null)
        {
            var bar = s.Buildings.Find(b => b.Id == e.Siege.Value);
            if (bar == null)
            {
                e.Siege = new Opt<int?>(null);
                e.Path = null;
                return;
            }
            if (Js.Hypot(bar.X - e.X, bar.Y - e.Y) > def.Range + 0.5) EnemyStep(e, speed, bar.X, bar.Y);
            else BiteBarricade(s, w, e, bar, def);
            return;
        }
        if (e.Path!.Count == 0)
        {
            EnemyStep(e, speed, x, y);
            return;
        }
        var next = e.Path[0];
        EnemyStep(e, speed, next.X, next.Y);
        if (e.X == next.X && e.Y == next.Y) e.Path.RemoveAt(0);
    }

    /// <summary>One tick for every wolf: flee, bite the nearest person in sight, or head for the fire.</summary>
    public static void StepEnemies(GameState s)
    {
        var gone = new HashSet<int>();
        s.Enemies = s.Enemies.Where(e => e.Hp > 0).ToList(); // shot dead earlier this tick
        SpringTraps(s);
        s.Enemies = s.Enemies.Where(e => e.Hp > 0).ToList(); // a trap may have killed one
        var walls = new WolfWalls { Walls = WallsOf(s) };
        foreach (var e in s.Enemies)
        {
            var def = Enemies[e.Kind];
            double slow = PitSlowOf(s, e) * Effects.StormSlow(s, e);
            if (e.Cooldown > 0) e.Cooldown--;
            if (!e.Fleeing && e.Hp < def.Hp * def.FleeBelow) e.Fleeing = true;
            if (e.Fleeing)
            {
                var (ex, ey) = EdgePoint(s.Map.Size, e);
                MoveWolf(s, walls, e, def, (def.FleeSpeed ?? FleeSpeedDefault) * slow, ex, ey);
                if (e.X <= 0 || e.Y <= 0 || e.X >= s.Map.Size - 1 || e.Y >= s.Map.Size - 1) gone.Add(e.Id);
                continue;
            }
            // The nearest person or ally in sight (allies are fair game, like people).
            object? target = null;
            double tx = 0, ty = 0;
            double best = double.PositiveInfinity;
            foreach (var t in s.People)
            {
                double d = Dist(t.X, t.Y, e.X, e.Y);
                if (d <= def.Sight && d < best)
                {
                    target = t;
                    tx = t.X;
                    ty = t.Y;
                    best = d;
                }
            }
            foreach (var t in Allies.AlliesOf(s))
            {
                double d = Dist(t.X, t.Y, e.X, e.Y);
                if (d <= def.Sight && d < best)
                {
                    target = t;
                    tx = t.X;
                    ty = t.Y;
                    best = d;
                }
            }
            if (target == null)
            {
                var (fx, fy) = FireCentre(s);
                if (Js.Hypot(fx - e.X, fy - e.Y) > GameMap.FireHalf() + 1) MoveWolf(s, walls, e, def, def.Speed * slow, fx, fy);
                continue;
            }
            if (best <= def.Range)
            {
                if (e.Cooldown <= 0)
                {
                    if (s.Rng.Next() < def.Accuracy)
                    {
                        if (target is Person pe) pe.Health -= def.Damage;
                        else ((Ally)target).Hp -= def.Damage;
                    }
                    e.Cooldown = def.Cooldown;
                }
            }
            else MoveWolf(s, walls, e, def, def.Speed * slow, tx, ty);
        }
        s.Enemies = s.Enemies.Where(e => e.Hp > 0 && !gone.Contains(e.Id)).ToList();
    }

    static double NearestEnemyDist(GameState s, Person p)
    {
        double best = double.PositiveInfinity;
        foreach (var e in s.Enemies) best = Math.Min(best, Dist(p.X, p.Y, e.X, e.Y));
        return best;
    }

    /// <summary>
    /// Undrafted people run to the fire when a wolf comes within `triggerDist`, and go back to work
    /// `resumeTicks` after no wolf is within `safeDist`. Returns true while they are fleeing.
    /// </summary>
    public static bool StepFlee(GameState s, Person p)
    {
        var d = Defs.Cur;
        double near = NearestEnemyDist(s, p);
        if (p.Task.Step != "flee")
        {
            if (near > d.FleeTrigger) return false;
            var fire = s.Buildings.Find(b => b.Type == "fire");
            // Each takes a free ring tile round the plaza; when the ring is full, the nearest free tile outside it.
            (int X, int Y)? spot = null;
            if (fire != null)
            {
                spot = Buildings.RingSpot(s, p, fire);
                if (spot == null)
                {
                    var c = FireCentre(s);
                    spot = Occupancy.NearestFreeTile(s, c.X, c.Y, Occupancy.HeldTiles(s, p.Id));
                }
            }
            if (spot is not { } sp || !People.BeginWalk(s, p, sp, "idle")) return false;
            p.Task.Step = "flee";
            p.Task.Timer = d.FleeResume;
            return true;
        }
        if (near <= d.FleeSafe) p.Task.Timer = d.FleeResume;
        else if (--p.Task.Timer <= 0)
        {
            p.Task = People.IdleTask();
            return false;
        }
        if (p.Task.Path.Count > 0 && People.MovePerson(s, p) != "moving") p.Task.Path = new();
        return true;
    }
}
