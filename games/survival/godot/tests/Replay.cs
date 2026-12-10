using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Text.Json.Nodes;
using CampFire.Sim;
using Godot;

namespace CampFire.Tests;

/// <summary>
/// What a port returns for one golden call: its result and the arguments as they stand after the call, encoded in the
/// TypeScript shape (<see cref="Codec.Encode"/>). Leave an <see cref="After"/> slot null for an argument the port does not
/// change; it is then checked against the argument as it was.
/// </summary>
public sealed record Outcome(JsonNode? Result, JsonNode?[] After)
{
    public static Outcome Of(JsonNode? result, int args) => new(result, new JsonNode?[args]);
}

/// <summary>
/// Golden-call replay (GP2). A row that ports a TypeScript module registers one port per exported function and constant
/// (<see cref="Ports"/>); the runner then replays every line of <c>res://tests/golden/&lt;area&gt;-&lt;module&gt;.jsonl.gz</c>
/// (written by <c>npm run godot:golden</c>) through them. A registered module must cover every function and constant its
/// file holds; a module with no ports is reported as pending, not failed.
/// </summary>
public static class Replay
{
    public delegate Outcome Port(JsonArray args);

    static readonly Dictionary<string, Dictionary<string, Port>> Fns = new();
    static readonly Dictionary<string, Dictionary<string, Func<JsonNode?>>> Consts = new();

    public static void Fn(string module, string name, Port port)
    {
        if (!Fns.TryGetValue(module, out var d)) Fns[module] = d = new();
        d[name] = port;
    }

    public static void Const(string module, string name, Func<JsonNode?> value)
    {
        if (!Consts.TryGetValue(module, out var d)) Consts[module] = d = new();
        d[name] = value;
    }

    public sealed class Report
    {
        public string Module = "";
        public int Passed, Failed, Pending, Skipped;
        public List<string> Mismatches = new();
        public bool Ported;
    }

    public static List<Report> RunAll(string dir, string? only)
    {
        var reports = new List<Report>();
        foreach (var file in Directory.GetFiles(dir, "*.jsonl.gz").OrderBy(f => f, StringComparer.Ordinal))
        {
            string name = Path.GetFileName(file)[..^".jsonl.gz".Length];
            int dash = name.IndexOf('-');
            string module = name[..dash] + "/" + name[(dash + 1)..];
            if (only != null && !module.Contains(only)) continue;
            reports.Add(RunModule(module, file));
        }
        return reports;
    }

    static Report RunModule(string module, string file)
    {
        var r = new Report { Module = module };
        Fns.TryGetValue(module, out var fns);
        Consts.TryGetValue(module, out var consts);
        r.Ported = fns != null || consts != null;
        foreach (var line in ReadLines(file))
        {
            var o = JsonNode.Parse(line)!.AsObject();
            if (!r.Ported)
            {
                r.Pending++;
                continue;
            }
            string? miss = o.ContainsKey("const") ? CheckConst(o, consts) : CheckCall(o, fns, ref r.Skipped);
            if (miss == "skip") continue;
            if (miss == null) r.Passed++;
            else
            {
                r.Failed++;
                if (r.Mismatches.Count < 5) r.Mismatches.Add(miss);
            }
        }
        return r;
    }

    static string? CheckConst(JsonObject o, Dictionary<string, Func<JsonNode?>>? consts)
    {
        string name = o["const"]!.GetValue<string>();
        if (consts == null || !consts.TryGetValue(name, out var get)) return $"const {name}: no port";
        return Codec.Compare(o["value"], get(), o["value"], null, $"const {name}");
    }

    static string? CheckCall(JsonObject o, Dictionary<string, Port>? fns, ref int skipped)
    {
        string fn = o["fn"]!.GetValue<string>();
        string where = $"{fn} ({o["file"]?.GetValue<string>()})";
        if (fns == null || !fns.TryGetValue(fn, out var port)) return $"{where}: no port";
        var args = o["args"]!.AsArray();
        if (Codec.HasFunction(args))
        {
            skipped++;
            return "skip";
        }
        int n = args.Count;
        Outcome got;
        try
        {
            if (o["data"] is JsonArray data)
                foreach (var d in data)
                {
                    var p = d!.AsArray();
                    bool remove = Codec.IsTag(p[2], "$u");
                    Data.Patch(p[0]!.GetValue<string>(), p[1]!.AsArray().Select(x => x!).ToList(), remove ? null : Codec.Plain(p[2]), remove);
                }
            got = port((JsonArray)args.DeepClone());
        }
        catch (Exception e) when (o.ContainsKey("throws"))
        {
            _ = e;
            return null;
        }
        catch (Exception e)
        {
            return $"{where}: threw {e.GetType().Name}: {e.Message}";
        }
        finally
        {
            Data.Reset();
        }
        if (o.ContainsKey("throws")) return $"{where}: expected a throw ({o["throws"]})";

        // Both sides as one graph [arg0 after, ..., result], so a result that points into an argument resolves.
        var after = o["after"] as JsonObject;
        var exp = new JsonArray();
        var act = new JsonArray();
        for (int i = 0; i < n; i++)
        {
            exp.Add((after?[i.ToString()] ?? args[i])?.DeepClone());
            act.Add((i < got.After.Length && got.After[i] != null ? got.After[i] : args[i])?.DeepClone());
        }
        exp.Add(o["result"]?.DeepClone());
        act.Add(got.Result?.DeepClone());
        for (int i = 0; i < n; i++)
            if (after?[i.ToString()] != null && (i >= got.After.Length || got.After[i] == null))
                return $"{where}: argument {i} changes in TypeScript but the port reports no change";
        for (int i = 0; i <= n; i++)
            if (Codec.Compare(exp[i], act[i], exp, act, i < n ? $"{where} argument {i}" : $"{where} result") is string m) return m;
        return null;
    }

    static IEnumerable<string> ReadLines(string file)
    {
        using var gz = new GZipStream(File.OpenRead(file), CompressionMode.Decompress);
        using var reader = new StreamReader(gz);
        while (reader.ReadLine() is string line)
            if (line.Length > 0) yield return line;
    }

    public static string Dir => ProjectSettings.GlobalizePath("res://tests/golden");

    /// <summary>Wider reference calls in the same format, written by scripts/parity/render-ref.ts (GP8).</summary>
    public static string FixturesDir => ProjectSettings.GlobalizePath("res://tests/fixtures");
}
