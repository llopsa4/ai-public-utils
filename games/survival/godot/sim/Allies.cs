using System;
using System.Collections.Generic;
using System.Linq;

namespace CampFire.Sim;

/// <summary>
/// Port of src/sim/allies.ts: spirit warriors and guardian wolves appear at the fire, fight the nearest wolf in sight
/// for a while, then vanish. They never harm people.
/// </summary>
public static class Allies
{
    /// <summary>The allies of a state; made on first use.</summary>
    public static List<Ally> AlliesOf(GameState s) => s.Allies ??= new();

    /// <summary>The ally kind a power calls, or null for a power that calls none (bison, storm).</summary>
    public static string? AllyKindOf(string power)
    {
        foreach (var (kind, def) in Defs.Cur.Allies)
            if (def.Power == power) return kind;
        return null;
    }

    static double Dist(double ax, double ay, double bx, double by) => Js.Hypot(ax - bx, ay - by);

    /// <summary>Calls the allies of a power around the fire; how many came (0 for a power with no allies).</summary>
    public static int CallAllies(GameState s, string power)
    {
        string? kind = AllyKindOf(power);
        if (kind == null) return 0;
        var def = Defs.Cur.Ally(kind);
        var (fx, fy) = s.Map.CampCentre();
        int half = GameMap.FireHalf();
        var list = AlliesOf(s);
        for (int i = 0; i < def.Count; i++)
        {
            double angle = (double)i / def.Count * Math.PI * 2;
            list.Add(new Ally
            {
                Id = s.NextEnemyId++, Kind = kind, X = fx + Math.Cos(angle) * (half + 1), Y = fy + Math.Sin(angle) * (half + 1),
                Hp = def.Hp, Cooldown = 0, Expires = s.Tick + def.Ticks,
            });
        }
        return def.Count;
    }

    static void StepToward(Ally a, double speed, double x, double y)
    {
        double d = Js.Hypot(x - a.X, y - a.Y);
        if (d <= speed)
        {
            a.X = x;
            a.Y = y;
        }
        else
        {
            a.X += (x - a.X) / d * speed;
            a.Y += (y - a.Y) / d * speed;
        }
    }

    /// <summary>The nearest wolf in sight; one already running away only counts when it is within reach.</summary>
    static Enemy? PickEnemy(GameState s, Ally a, Defs.AllyDef def)
    {
        Enemy? best = null;
        double bestD = double.PositiveInfinity;
        foreach (var e in s.Enemies)
        {
            if (e.Hp <= 0) continue;
            double d = Dist(a.X, a.Y, e.X, e.Y);
            if (d > def.Sight || (e.Fleeing && d > def.Range)) continue;
            if (d < bestD)
            {
                best = e;
                bestD = d;
            }
        }
        return best;
    }

    /// <summary>One tick for every ally: strike or close in on the nearest wolf, else wait near the fire; gone when spent or dead.</summary>
    public static void StepAllies(GameState s)
    {
        var list = AlliesOf(s);
        if (list.Count == 0) return;
        var (fx, fy) = s.Map.CampCentre();
        int half = GameMap.FireHalf();
        foreach (var a in list)
        {
            var def = Defs.Cur.Ally(a.Kind);
            if (a.Cooldown > 0) a.Cooldown--;
            var target = PickEnemy(s, a, def);
            if (target == null)
            {
                if (Js.Hypot(fx - a.X, fy - a.Y) > half + 1.5) StepToward(a, def.Speed, fx, fy);
                continue;
            }
            if (Dist(a.X, a.Y, target.X, target.Y) <= def.Range)
            {
                if (a.Cooldown <= 0)
                {
                    if (s.Rng.Next() < def.Accuracy) target.Hp -= def.Damage;
                    a.Cooldown = def.Cooldown;
                }
            }
            else StepToward(a, def.Speed, target.X, target.Y);
        }
        s.Allies = list.Where(a => a.Hp > 0 && s.Tick < a.Expires).ToList();
    }
}
