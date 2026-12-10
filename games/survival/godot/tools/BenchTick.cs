using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Text.Json.Nodes;
using CampFire.Sim;
using CampFire.Tests;
using Godot;

namespace CampFire.Tools;

/// <summary>
/// GP7 tick bench, Godot side (the TypeScript side is scripts/parity/bench-tick.ts, which also writes the AC9 states):
///   godot_console --headless --path godot res://tools/BenchTick.tscn -- [rounds]
/// wave8: the full run (tests/traces/run.json) replayed to tick 28 800, then every tick to the result is timed.
/// ac9: the 200-person camp read from tests/bench/ac9.start.json.gz, 600 ticks timed, and the end state checked against
/// tests/bench/ac9.end.json.gz. Exit code 0 when the end states match and the budgets hold (wave 8 mean ≤ 2 ms, AC9 mean ≤ 5.4 ms).
/// </summary>
public partial class BenchTick : Node
{
    const long Wave8From = 28800;
    const int Ac9Ticks = 600;
    const double Wave8Budget = 2.0, Ac9Budget = 5.4;

    public override void _Ready()
    {
        try
        {
            GetTree().Quit(Run());
        }
        catch (Exception e)
        {
            GD.PrintErr($"bench crashed: {e}");
            GetTree().Quit(3);
        }
    }

    static int Run()
    {
        int rounds = int.TryParse(OS.GetCmdlineUserArgs().FirstOrDefault(), out var r) ? r : 3;
        int failed = 0;
        double worstWave8 = 0, worstAc9 = 0;
        for (int round = 1; round <= rounds; round++)
        {
            var (w, wonAt) = Wave8();
            GD.Print($"round {round}: wave8 {Stats(w)} (result at tick {wonAt})");
            var (a, match) = Ac9();
            GD.Print($"round {round}: ac9   {Stats(a)}; end state {(match ?? "matches TypeScript")}");
            if (match != null) failed++;
            worstWave8 = Math.Max(worstWave8, w.Average());
            worstAc9 = Math.Max(worstAc9, a.Average());
        }
        bool ok = worstWave8 <= Wave8Budget && worstAc9 <= Ac9Budget;
        GD.Print($"{(ok ? "ok  " : "FAIL")} worst round means: wave8 {worstWave8:F3} ms (budget {Wave8Budget}), ac9 {worstAc9:F3} ms (budget {Ac9Budget})");
        return failed > 0 || !ok ? 1 : 0;
    }

    static (List<double>, long) Wave8()
    {
        var scenario = JsonNode.Parse(File.ReadAllText(ProjectSettings.GlobalizePath("res://tests/traces/run.json")))!.AsObject();
        var run = new FightRun(scenario, full: true);
        var due = new Dictionary<long, JsonArray>();
        foreach (var o in scenario["orders"]!.AsArray())
        {
            long t = Codec.Long(o!["tick"]);
            if (!due.TryGetValue(t, out var list)) due[t] = list = new JsonArray();
            foreach (var x in o["orders"]!.AsArray()) list.Add(x!.DeepClone());
        }
        var s = run.S;
        var ms = new List<double>();
        var sw = new Stopwatch();
        while (s.Result == null)
        {
            if (due.TryGetValue(s.Tick, out var orders)) run.Queue((JsonArray)orders.DeepClone());
            bool timed = s.Tick >= Wave8From;
            sw.Restart();
            Tick.Step(s, 1);
            sw.Stop();
            if (timed) ms.Add(sw.Elapsed.TotalMilliseconds);
        }
        return (ms, s.Tick);
    }

    static JsonNode ReadGz(string res)
    {
        using var gz = new GZipStream(File.OpenRead(ProjectSettings.GlobalizePath(res)), CompressionMode.Decompress);
        using var reader = new StreamReader(gz);
        return JsonNode.Parse(reader.ReadToEnd())!;
    }

    static (List<double>, string?) Ac9()
    {
        var start = ReadGz("res://tests/bench/ac9.start.json.gz");
        var args = new JsonArray(start);
        var s = new Codec.Decoder(args).Get<GameState>(args[0]);
        var ms = new List<double>();
        var sw = new Stopwatch();
        for (int i = 0; i < Ac9Ticks; i++)
        {
            sw.Restart();
            Tick.Step(s, 1);
            sw.Stop();
            ms.Add(sw.Elapsed.TotalMilliseconds);
        }
        var end = ReadGz("res://tests/bench/ac9.end.json.gz");
        return (ms, Codec.Compare(end, Codec.Encode(s), end, null, "ac9"));
    }

    static string Stats(List<double> ms)
    {
        var sorted = ms.OrderBy(x => x).ToList();
        double p99 = sorted[Math.Min(sorted.Count - 1, (int)(sorted.Count * 0.99))];
        return $"mean {ms.Average():F3} ms, p99 {p99:F3} ms, max {sorted[^1]:F3} ms over {ms.Count} ticks";
    }
}
