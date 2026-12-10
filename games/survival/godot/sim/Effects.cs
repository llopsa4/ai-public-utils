using System;
using System.Collections.Generic;
using System.Linq;

namespace CampFire.Sim;

/// <summary>Port of src/sim/effects.ts: the bison charge and the storm, aimed at a point; they hurt wolves only.</summary>
public static class Effects
{
    /// <summary>The running effects of a state; made on first use.</summary>
    public static List<PowerEffect> EffectsOf(GameState s) => s.Effects ??= new();

    /// <summary>The power ids that make an effect rather than allies.</summary>
    public static bool IsEffectPower(string power) => power == "bison_charge" || power == "storm_caller";

    public static double StormRadius => Defs.Cur.StormRadius;
    public static double BisonHalfWidth => Defs.Cur.BisonHalfWidth;

    /// <summary>The unit direction a herd runs when aimed at `at`: away from the nearest map edge, across the map.</summary>
    public static (int X, int Y) BisonDirection(int size, (int X, int Y) at)
    {
        int n = size - 1;
        var opts = new (int D, (int X, int Y) Dir)[] { (at.X, (1, 0)), (n - at.X, (-1, 0)), (at.Y, (0, 1)), (n - at.Y, (0, -1)) };
        var best = opts[0];
        for (int i = 1; i < opts.Length; i++)
            if (opts[i].D < best.D) best = opts[i];
        return best.Dir;
    }

    /// <summary>Where a herd aimed at `at` starts, its direction and how far it runs.</summary>
    public static ((int X, int Y) Start, (int X, int Y) Dir, double Run) BisonLane(int size, (int X, int Y) at)
    {
        var d = Defs.Cur;
        int n = size - 1;
        var dir = BisonDirection(size, at);
        int Clamp(double v) => (int)Math.Min(n, Math.Max(0, v));
        var start = (Clamp(at.X - dir.X * d.BisonStartBefore), Clamp(at.Y - dir.Y * d.BisonStartBefore));
        return (start, dir, d.BisonRun);
    }

    /// <summary>Starts the effect of a power at a point; true when the power makes one (false for the ally powers).</summary>
    public static bool StartEffect(GameState s, string power, (int X, int Y)? at)
    {
        if (at is not (int, int) p || !IsEffectPower(power)) return false;
        var d = Defs.Cur;
        if (power == "storm_caller")
        {
            EffectsOf(s).Add(new PowerEffect { Id = s.NextEnemyId++, Kind = "storm", X = p.X, Y = p.Y, Dx = 0, Dy = 0, Expires = s.Tick + (int)d.StormTicks });
            return true;
        }
        var (start, dir, run) = BisonLane(s.Map.Size, p);
        EffectsOf(s).Add(new PowerEffect
        {
            Id = s.NextEnemyId++, Kind = "bison", X = start.X, Y = start.Y, Dx = dir.X, Dy = dir.Y,
            Expires = s.Tick + (int)Math.Ceiling(run / d.BisonSpeed) + 1,
        });
        return true;
    }

    /// <summary>The storm's speed factor for a wolf inside any running storm (storms do not stack), else 1.</summary>
    public static double StormSlow(GameState s, Enemy e)
    {
        var d = Defs.Cur;
        foreach (var f in EffectsOf(s))
            if (f.Kind == "storm" && Js.Hypot(e.X - f.X, e.Y - f.Y) <= d.StormRadius) return d.StormSpeedFactor;
        return 1;
    }

    /// <summary>One tick: herds move and hit the wolves they touch once; storms hurt the wolves inside; spent effects go.</summary>
    public static void StepEffects(GameState s)
    {
        var list = EffectsOf(s);
        if (list.Count == 0) return;
        var d = Defs.Cur;
        foreach (var f in list)
        {
            if (f.Kind == "bison")
            {
                f.X += f.Dx * d.BisonSpeed;
                f.Y += f.Dy * d.BisonSpeed;
                foreach (var e in s.Enemies)
                {
                    if (e.Hp <= 0 || f.Hit.Contains(e.Id)) continue;
                    double along = (e.X - f.X) * f.Dx + (e.Y - f.Y) * f.Dy;
                    double across = Math.Abs((e.X - f.X) * f.Dy - (e.Y - f.Y) * f.Dx);
                    if (across <= d.BisonHalfWidth && Math.Abs(along) <= d.BisonDepth)
                    {
                        e.Hp -= d.BisonDamage;
                        f.Hit.Add(e.Id);
                    }
                }
            }
            else
            {
                foreach (var e in s.Enemies)
                    if (e.Hp > 0 && Js.Hypot(e.X - f.X, e.Y - f.Y) <= d.StormRadius) e.Hp -= d.StormDamagePerTick;
            }
        }
        s.Effects = list.Where(f => s.Tick < f.Expires).ToList();
    }
}
