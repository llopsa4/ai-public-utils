using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Text.Json.Nodes;
using Godot;

namespace CampFire.Tests;

/// <summary>
/// Scene-trace replay (GP2). A trace (<c>res://tests/traces/&lt;name&gt;.trace.jsonl.gz</c>, written by
/// <c>scripts/parity/trace.ts</c>) holds a scenario, the state after <c>newGame</c> and one patch per tick. The runner
/// rebuilds the expected state tick by tick and, once the tick is ported (<see cref="Sim"/>), compares the C# state with
/// it every tick. Until then it checks only that the file reads back whole: each patched state's <c>tick</c> must equal
/// the tick its line names.
/// </summary>
public static class Trace
{
    /// <summary>One run of the ported sim, driven by the trace runner.</summary>
    public interface IRun
    {
        /// <summary>The whole state in the TypeScript shape, encoded as codec.ts does without refs; `big` false leaves
        /// the `map` and `blocked` members out (large, and they change rarely, so the runner compares them only now and then).</summary>
        JsonNode State(bool big = true);
        /// <summary>Queues orders (TypeScript `Order` objects, encoded) for the next step.</summary>
        void Queue(JsonArray orders);
        /// <summary>One `step(s, 1)`.</summary>
        void Step();
    }

    /// <summary>Starts a run of the real tick from a new camp (`newGame(seed)`, GP7).</summary>
    public static Func<long, IRun>? Sim = seed => new FightRun(new JsonObject { ["seed"] = seed }, full: true);

    /// <summary>Runs for scenarios with a `mode`: a partial tick a sim row ports before the whole one (GP5: "fight").</summary>
    public static readonly Dictionary<string, Func<JsonObject, IRun>> Modes = new()
    {
        ["fight"] = s => new FightRun(s),
        ["work"] = s => new FightRun(s, full: true),
    };

    public sealed class Report
    {
        public string Name = "";
        public int Ticks;
        public bool Compared;
        public string? Error;
    }

    public static List<Report> RunAll(string dir, string? only)
    {
        var reports = new List<Report>();
        if (!Directory.Exists(dir)) return reports;
        foreach (var file in Directory.GetFiles(dir, "*.trace.jsonl.gz").OrderBy(f => f, StringComparer.Ordinal))
        {
            string name = Path.GetFileName(file)[..^".trace.jsonl.gz".Length];
            if (only != null && !name.Contains(only)) continue;
            reports.Add(Run(name, file));
        }
        return reports;
    }

    static Report Run(string name, string file)
    {
        var r = new Report { Name = name };
        using var gz = new GZipStream(File.OpenRead(file), CompressionMode.Decompress);
        using var reader = new StreamReader(gz);
        var head = JsonNode.Parse(reader.ReadLine()!)!.AsObject();
        var scenario = head["scenario"]!.AsObject();
        JsonNode? expected = head["state"]!.DeepClone();
        var due = new Dictionary<long, JsonArray>();
        foreach (var o in scenario["orders"]?.AsArray() ?? new JsonArray())
        {
            long t = Codec.Long(o!["tick"]);
            if (!due.TryGetValue(t, out var list)) due[t] = list = new JsonArray();
            foreach (var x in o["orders"]!.AsArray()) list.Add(x!.DeepClone());
        }
        var run = scenario["mode"] is { } mode ? Modes[mode.GetValue<string>()](scenario.AsObject()) : Sim?.Invoke(Codec.Long(scenario["seed"]));
        r.Compared = run != null;
        long total = Codec.Long(scenario["ticks"]);
        if (run != null && Check(expected, run, true, "tick 0") is string m0) return Fail(r, m0);
        while (reader.ReadLine() is string line)
        {
            if (line.Length == 0) continue;
            var o = JsonNode.Parse(line)!.AsObject();
            long t = Codec.Long(o["t"]);
            if (run != null)
            {
                long before = Codec.Long(expected!["tick"]);
                if (due.TryGetValue(before, out var orders)) run.Queue((JsonArray)orders.DeepClone());
                run.Step();
            }
            expected = Codec.Patch(expected, o["d"]!.AsArray());
            if (Codec.Long(expected!["tick"]) != t) return Fail(r, $"line {r.Ticks + 2}: the patched state says tick {expected["tick"]}, the line says {t}");
            r.Ticks++;
            if (run != null && Check(expected, run, t % 500 == 0 || t == total, $"tick {t}") is string m)
                return Fail(r, m);
        }
        if (r.Ticks != Codec.Long(scenario["ticks"])) return Fail(r, $"{r.Ticks} steps in the file, the scenario asks for {scenario["ticks"]}");
        return r;
    }

    /// <summary>Compares the state of a run with the expected one; `map` and `blocked` (large) only when `big` is true.</summary>
    static string? Check(JsonNode? expected, IRun run, bool big, string where)
    {
        var obj = expected!.AsObject();
        JsonNode? map = null, blocked = null;
        if (!big)
        {
            if (obj.TryGetPropertyValue("map", out map)) obj.Remove("map");
            if (obj.TryGetPropertyValue("blocked", out blocked)) obj.Remove("blocked");
        }
        try
        {
            return Codec.Compare(expected, run.State(big), expected, null, where);
        }
        finally
        {
            if (map != null) obj["map"] = map;
            if (blocked != null) obj["blocked"] = blocked;
        }
    }

    static Report Fail(Report r, string why)
    {
        r.Error = why;
        return r;
    }

    public static string Dir => ProjectSettings.GlobalizePath("res://tests/traces");
}
