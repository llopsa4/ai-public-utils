using System;
using System.Collections.Generic;
using System.Linq;

namespace CampFire.Sim;

/// <summary>What the wave banner shows (`waveBanner`).</summary>
public sealed class WaveBannerInfo
{
    public string Text = "";
    public int? Seconds;
}

/// <summary>
/// Port of src/sim/waves.ts (DESIGN-slice.md `## Waves`): a warning 30 s ahead, wolves spawning along one map edge,
/// and the end of the run.
/// </summary>
public static class Waves
{
    /// <summary>Spawn tiles on an edge: passable tiles of the segment around `centre`, widening if it is all water.</summary>
    static List<(int X, int Y)> EdgeTiles(GameState s, string edge, int centre, int spread)
    {
        int n = s.Map.Size;
        (int X, int Y) At(int k) => edge == "north" ? (k, 0) : edge == "south" ? (k, n - 1) : (n - 1, k);
        for (int extra = 0; extra < n; extra++)
        {
            int lo = centre - (spread - 1) / 2 - extra;
            int hi = centre + spread / 2 + extra;
            var tiles = new List<(int X, int Y)>();
            for (int k = Math.Max(0, lo); k <= Math.Min(n - 1, hi); k++)
            {
                var t = At(k);
                if (Defs.Cur.Tiles[s.Map.Tiles[t.Y * n + t.X]].Passable) tiles.Add(t);
            }
            if (tiles.Count > 0) return tiles;
        }
        return new() { At(centre) };
    }

    /// <summary>True when a completed scouts' lodge has at least one scout standing at it.</summary>
    public static bool ScoutsStaffed(GameState s) =>
        s.Buildings.Any(b => b.Type == "scouts_lodge" && b.Done
            && s.People.Any(p => p.Job?.Kind == "scout" && p.Job.Building == b.Id && Buildings.StandsAt(p.X, p.Y, b)));

    /// <summary>"9 and a leader": the wolves of a wave and its pack leaders, as a scouted banner says it.</summary>
    static string CountText(int i)
    {
        var groups = Defs.Cur.Waves[i].Groups;
        int Count(string kind) => groups.Where(g => g.Enemy == kind).Sum(g => g.Count);
        int wolves = Count("wolf");
        int leaders = Count("pack_leader");
        return leaders == 0 ? $"{wolves}" : leaders == 1 ? $"{wolves} and a leader" : $"{wolves} and {leaders} leaders";
    }

    /// <summary>"north" or "north and east": where a wave comes from.</summary>
    static string EdgeText(WaveRun run) => run.Edge2.Has && run.Edge2.Value != null ? $"{run.Edge} and {run.Edge2.Value}" : $"{run.Edge}";

    static void Warn(GameState s, int i, bool scouted)
    {
        var d = Defs.Cur;
        var run = s.Waves[i];
        run.Scouted = scouted;
        double jitter = d.EdgeJitter;
        double PickCentre() => Math.Floor(s.Map.Size / 2.0) + Math.Floor(s.Rng.Next() * (2 * jitter + 1)) - jitter;
        run.Edge = d.WaveEdges[(int)Math.Floor(s.Rng.Next() * d.WaveEdges.Length)];
        run.Centre = PickCentre();
        run.Edge2 = new Opt<string?>(null);
        if (d.Waves[i].Edges >= 2)
        {
            var others = d.WaveEdges.Where(e => e != run.Edge).ToArray();
            run.Edge2 = new Opt<string?>(others[(int)Math.Floor(s.Rng.Next() * others.Length)]);
            run.Centre2 = PickCentre();
        }
        run.Phase = "warning";
        s.PowersUsed = new(); // the spirit powers recharge when a wave warning starts
        State.AddMessage(s, scouted
            ? $"Scouts: wolves coming from the {EdgeText(run)}: {CountText(i)}."
            : $"Scouts: wolves coming from the {EdgeText(run)}.");
    }

    static void Spawn(GameState s, int i)
    {
        var run = s.Waves[i];
        var def = Defs.Cur.Waves[i];
        var sides = new List<List<(int X, int Y)>> { EdgeTiles(s, run.Edge!, (int)run.Centre, def.Spread) };
        if (run.Edge2.Has && run.Edge2.Value != null)
            sides.Add(EdgeTiles(s, run.Edge2.Value, (int)(run.Centre2 ?? run.Centre), def.Spread));
        foreach (var group in def.Groups)
            for (int k = 0; k < group.Count; k++)
            {
                // Each group is split evenly between the sides; with an odd count the first side gets the extra one.
                var tiles = sides[k % sides.Count];
                var (x, y) = tiles[(int)Math.Floor(s.Rng.Next() * tiles.Count)];
                s.Enemies.Add(new Enemy
                {
                    Id = s.NextEnemyId++, Kind = group.Enemy, X = x, Y = y, Hp = Defs.Cur.Enemies[group.Enemy].Hp, Cooldown = 0,
                    Fleeing = false, Wave = i,
                });
            }
        run.Phase = "active";
    }

    /// <summary>Runs once per tick, after `s.Tick` has advanced: warnings, arrivals, wave end and the run's result.</summary>
    public static void StepWaves(GameState s)
    {
        var d = Defs.Cur;
        for (int i = 0; i < d.Waves.Count; i++)
        {
            var def = d.Waves[i];
            var run = s.Waves[i];
            if (run.Phase == "pending" && s.Tick == def.At - d.ScoutedWarningTicks && ScoutsStaffed(s)) Warn(s, i, true);
            else if (run.Phase == "pending" && s.Tick >= def.At - d.WarningTicks) Warn(s, i, false);
            if (run.Phase == "warning" && s.Tick >= def.At) Spawn(s, i);
            if (run.Phase == "active" && !s.Enemies.Any(e => e.Wave == i))
            {
                run.Phase = "defeated";
                State.AddMessage(s, $"Wave {i + 1} is defeated.");
            }
        }
        var fire = s.Buildings.Find(b => b.Type == "fire");
        if (s.People.Count == 0 || (fire?.Hp != null && fire.Hp <= 0)) s.Result = "lost";
        else if (s.Waves[d.WinAfterWave - 1].Phase == "defeated") s.Result = "won";
    }

    /// <summary>What the wave banner shows: the warning with its countdown, or the wave under way; null otherwise.</summary>
    public static WaveBannerInfo? WaveBanner(GameState s)
    {
        var d = Defs.Cur;
        for (int i = 0; i < s.Waves.Count; i++)
        {
            var run = s.Waves[i];
            if (run.Phase == "warning")
            {
                int seconds = (int)Math.Max(0, Math.Ceiling((d.Waves[i].At - s.Tick) / 10.0));
                string text = run.Scouted ? $"Wolves from the {EdgeText(run)}: {CountText(i)}" : $"Scouts: wolves coming from the {EdgeText(run)}";
                return new WaveBannerInfo { Text = text, Seconds = seconds };
            }
        }
        int active = s.Waves.FindIndex(w => w.Phase == "active");
        return active >= 0 ? new WaveBannerInfo { Text = $"Wave {active + 1}", Seconds = null } : null;
    }
}
