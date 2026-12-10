using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Text.Json;
using CampFire.Sim;
using Godot;

namespace CampFire.Tools;

/// <summary>
/// GP1b: checks the C# rng, map and path ports against a TypeScript reference and times them (the C# twin of the
/// GP1 GDScript bench). Run headless from games/survival after <c>dotnet build godot/CampFire.csproj</c>:
///   godot_console --headless --path godot res://tools/BenchSim.tscn -- &lt;ref.json&gt; [rounds]
/// The reference is written by <c>node --import tsx scripts/parity/gp1-ref.ts &lt;ref.json&gt;</c>; GP2's harnesses replace it.
/// </summary>
public partial class BenchSim : Node
{
    int _failures;

    // GP1's C# column (ms per round, .NET 10.0.6 Release console app, EliteBook): the 2x limit for this bench.
    static readonly Dictionary<string, double> Gp1Csharp = new()
    {
        ["rng 50 000 draws"] = 0.13,
        ["generateMap x 5 seeds"] = 0.85,
        ["200 path queries"] = 29.0,
        ["200 path queries (masks)"] = 16.5,
    };

    public override void _Ready()
    {
        var args = OS.GetCmdlineUserArgs();
        if (args.Length == 0)
        {
            GD.PrintErr("usage: -- <ref.json> [rounds]");
            GetTree().Quit(2);
            return;
        }
        int rounds = args.Length > 1 ? int.Parse(args[1]) : 5;
        using var refDoc = JsonDocument.Parse(File.ReadAllText(args[0]));
        var rf = refDoc.RootElement;
        GD.Print($"Godot {Engine.GetVersionInfo()["string"]}, .NET {System.Environment.Version}, {OS.GetProcessorName()}");

        // 1. rng: 10 000 draws per seed.
        int drawsChecked = 0;
        foreach (var entry in rf.GetProperty("rng").EnumerateArray())
        {
            var r = new Rng(entry.GetProperty("seed").GetInt64());
            int i = 0;
            foreach (var want in entry.GetProperty("draws").EnumerateArray())
            {
                double got = r.Next() * 4294967296.0;
                if (got != want.GetDouble())
                {
                    Fail($"rng seed {entry.GetProperty("seed")} draw {i}: {got} != {want}");
                    break;
                }
                i++;
                drawsChecked++;
            }
        }
        GD.Print($"rng: {drawsChecked} draws checked");

        // 2. hypot (V8's algorithm) against Math.hypot; non-integer floats arrive as IEEE-754 hex.
        int hypBad = 0, hypCount = 0;
        foreach (var h in rf.GetProperty("hypot").EnumerateArray())
        {
            hypCount++;
            if (Js.Hypot(h[0].GetDouble(), Js.F64(h[1].GetString()!)) != Js.F64(h[2].GetString()!)) hypBad++;
        }
        if (hypBad > 0) Fail($"hypot: {hypBad} of {hypCount} differ");
        GD.Print($"hypot: {hypCount} samples checked");

        // 3. maps.
        var cfg = Data.Load("map");
        int mapCount = 0;
        foreach (var want in rf.GetProperty("maps").EnumerateArray())
        {
            mapCount++;
            var got = GameMap.Generate(want.GetProperty("seed").GetInt64(), cfg);
            string diff = DiffMap(got, want);
            if (diff != "") Fail($"map[{want.GetProperty("seed")}]: {diff}");
        }
        GD.Print($"maps: {mapCount} seeds checked");

        // 4. path queries on the seed 1 map, building footprints blocked.
        var paths = rf.GetProperty("paths");
        var m = GameMap.Generate(paths.GetProperty("seed").GetInt64(), cfg);
        int n = m.Size;
        var tileDefs = cfg.GetProperty("tiles");
        var buildings = Data.Load("buildings").GetProperty("types");
        var blocked = new byte[n * n];
        var foot = new List<Prebuilt> { new() { Type = "fire", At = (m.Fire[0], m.Fire[1]) } };
        foot.AddRange(m.Prebuilt);
        foreach (var b in foot)
        {
            var sz = buildings.GetProperty(b.Type).GetProperty("size");
            for (int dy = 0; dy < sz[1].GetInt32(); dy++)
                for (int dx = 0; dx < sz[0].GetInt32(); dx++)
                    blocked[(b.At.Y + dy) * n + b.At.X + dx] = 1;
        }
        var passable = new Dictionary<string, bool>();
        var tileCost = new Dictionary<string, double>();
        foreach (var t in tileDefs.EnumerateObject())
        {
            passable[t.Name] = t.Value.GetProperty("passable").GetBoolean();
            tileCost[t.Name] = t.Value.GetProperty("cost").GetDouble();
        }
        var mask = new byte[n * n];
        var costs = new double[n * n];
        for (int i = 0; i < n * n; i++)
        {
            mask[i] = (byte)(passable[m.Tiles[i]] && blocked[i] == 0 ? 1 : 0);
            costs[i] = tileCost[m.Tiles[i]];
        }
        Func<int, int, bool> open = (x, y) => passable[m.Tiles[y * n + x]] && blocked[y * n + x] == 0;
        Func<int, double> cost = i => tileCost[m.Tiles[i]];
        var queries = paths.GetProperty("queries").EnumerateArray().ToArray();
        var from = new (double X, double Y)[queries.Length];
        var to = new (int X, int Y)[queries.Length];
        for (int q = 0; q < queries.Length; q++)
        {
            from[q] = (queries[q].GetProperty("from")[0].GetDouble(), queries[q].GetProperty("from")[1].GetDouble());
            to[q] = (queries[q].GetProperty("to")[0].GetInt32(), queries[q].GetProperty("to")[1].GetInt32());
        }
        for (int q = 0; q < queries.Length; q++)
        {
            var want = queries[q].GetProperty("path");
            string label = $"path {from[q]}->{to[q]}";
            string da = DiffPath(PathFinder.FindGridPath(n, open, cost, from[q], to[q], 16000), want);
            string db = DiffPath(PathFinder.FindGridPathMasks(n, mask, costs, from[q], to[q], 16000), want);
            if (da != "") Fail($"{label} (delegates): {da}");
            if (db != "") Fail($"{label} (masks): {db}");
        }
        GD.Print($"paths: {queries.Length} queries checked, both variants");

        // 5. timings: 1 warm-up round, then the mean of `rounds` rounds (ms per round).
        long[] seeds = { 1, 2, 3, 7, 99 };
        var times = new List<(string Label, double Ms)>
        {
            ("rng 50 000 draws", Time(rounds, () =>
            {
                double sink = 0;
                foreach (long s in seeds) { var r = new Rng(s); for (int i = 0; i < 10000; i++) sink += r.Next(); }
                GC.KeepAlive(sink);
            })),
            ("generateMap x 5 seeds", Time(rounds, () => { foreach (long s in seeds) GameMap.Generate(s, cfg); })),
            ("200 path queries", Time(rounds, () => { for (int q = 0; q < queries.Length; q++) PathFinder.FindGridPath(n, open, cost, from[q], to[q], 16000); })),
            ("200 path queries (masks)", Time(rounds, () => { for (int q = 0; q < queries.Length; q++) PathFinder.FindGridPathMasks(n, mask, costs, from[q], to[q], 16000); })),
        };

        var nodeMs = new Dictionary<string, double>();
        foreach (var t in rf.GetProperty("node").GetProperty("timings").EnumerateArray())
            nodeMs[t.GetProperty("label").GetString()!] = t.GetProperty("ms").GetDouble();
        GD.Print($"\n| Work | Node {rf.GetProperty("node").GetProperty("version")} (ms) | C# in Godot (ms) | C# / Node | GP1 C# (ms) | C# / GP1 C# |");
        GD.Print("|---|---|---|---|---|---|");
        foreach (var (label, ms) in times)
        {
            double nm = nodeMs.GetValueOrDefault(label.Replace(" (masks)", ""), 0.0);
            double g1 = Gp1Csharp[label];
            GD.Print($"| {label} | {nm:F2} | {ms:F2} | {(nm > 0 ? ms / nm : 0):F2}x | {g1:F2} | {ms / g1:F2}x |");
        }
        GD.Print($"\n{(_failures == 0 ? "ALL CHECKS PASSED" : _failures + " CHECK(S) FAILED")}");
        GetTree().Quit(_failures == 0 ? 0 : 1);
    }

    static double Time(int rounds, Action f)
    {
        f();
        var sw = Stopwatch.StartNew();
        for (int i = 0; i < rounds; i++) f();
        return sw.Elapsed.TotalMilliseconds / rounds;
    }

    void Fail(string msg)
    {
        _failures++;
        if (_failures <= 20) GD.PrintErr("MISMATCH " + msg);
    }

    /// <summary>First difference between a generated map and the reference, or "" when equal.</summary>
    static string DiffMap(GameMap got, JsonElement want)
    {
        if (got.Seed != want.GetProperty("seed").GetInt64()) return "seed";
        if (got.Size != want.GetProperty("size").GetInt32()) return "size";
        var tiles = want.GetProperty("tiles").EnumerateArray().Select(e => e.GetString()).ToArray();
        var amount = want.GetProperty("amount").EnumerateArray().Select(e => e.GetInt32()).ToArray();
        if (tiles.Length != got.Tiles.Length || amount.Length != got.Amount.Length) return "length";
        for (int i = 0; i < tiles.Length; i++)
        {
            if (tiles[i] != got.Tiles[i]) return $"tiles[{i}]: {got.Tiles[i]} != {tiles[i]}";
            if (amount[i] != got.Amount[i]) return $"amount[{i}]: {got.Amount[i]} != {amount[i]}";
        }
        var fire = want.GetProperty("fire");
        if (got.Fire[0] != fire[0].GetInt32() || got.Fire[1] != fire[1].GetInt32()) return "fire";
        var pre = want.GetProperty("prebuilt").EnumerateArray().ToArray();
        if (pre.Length != got.Prebuilt.Count) return "prebuilt length";
        for (int i = 0; i < pre.Length; i++)
        {
            var at = pre[i].GetProperty("at");
            var p = got.Prebuilt[i];
            if (p.Type != pre[i].GetProperty("type").GetString() || p.At.X != at[0].GetInt32() || p.At.Y != at[1].GetInt32()) return $"prebuilt[{i}]";
        }
        return "";
    }

    static string DiffPath((int X, int Y)[]? got, JsonElement want)
    {
        if (want.ValueKind == JsonValueKind.Null) return got == null ? "" : "expected no path";
        if (got == null) return "expected a path, got none";
        if (got.Length != want.GetArrayLength()) return $"length {got.Length} != {want.GetArrayLength()}";
        int i = 0;
        foreach (var step in want.EnumerateArray())
        {
            if (got[i].X != step[0].GetInt32() || got[i].Y != step[1].GetInt32()) return $"step {i}: {got[i]} != [{step[0]}, {step[1]}]";
            i++;
        }
        return "";
    }
}
