using System.Collections.Generic;
using System.IO;
using System.Text.Json;
using System.Text.Json.Nodes;
using Godot;

namespace CampFire.Sim;

/// <summary>
/// Loads the game's JSON data from <c>res://data/</c> (the git-ignored copy <c>npm run godot:sync</c> makes of
/// <c>src/data/</c>) and falls back to the single source <c>../src/data/</c> when the copy is missing. System.Text.Json
/// parses decimals exactly, so non-integer floats need no hex workaround here (unlike GDScript's JSON parser, GP1).
/// <para>
/// Golden calls may run with a test's in-memory change to the data (the TypeScript tests' <c>stepFed</c> turns spoilage
/// off): the replay applies it with <see cref="Patch"/> and undoes it with <see cref="Reset"/>. Code that caches values
/// derived from the data must re-derive them when <see cref="Version"/> changes.
/// </para>
/// </summary>
public static class Data
{
    static readonly Dictionary<string, JsonElement> Cache = new();
    static readonly HashSet<string> Patched = new();

    /// <summary>Bumped by every patch and reset.</summary>
    public static int Version { get; private set; }

    public static JsonElement Load(string name)
    {
        if (Cache.TryGetValue(name, out var cached)) return cached;
        string path = ProjectSettings.GlobalizePath("res://data/" + name + ".json");
        if (!File.Exists(path))
            path = Path.GetFullPath(Path.Combine(ProjectSettings.GlobalizePath("res://"), "../src/data/" + name + ".json"));
        using var doc = JsonDocument.Parse(File.ReadAllText(path));
        var el = doc.RootElement.Clone();
        Cache[name] = el;
        return el;
    }

    /// <summary>Sets (or, with <paramref name="remove"/>, deletes) one value inside a data file, in memory only.</summary>
    public static void Patch(string name, IReadOnlyList<JsonNode> path, JsonNode? value, bool remove = false)
    {
        var root = JsonNode.Parse(Load(name).GetRawText())!;
        if (path.Count == 0) root = value?.DeepClone()!;
        else
        {
            JsonNode at = root;
            for (int i = 0; i < path.Count - 1; i++) at = Step(at, path[i])!;
            var last = path[^1];
            if (last.GetValueKind() == JsonValueKind.Number) at.AsArray()[last.GetValue<int>()] = value?.DeepClone();
            else if (remove) at.AsObject().Remove(last.GetValue<string>());
            else at.AsObject()[last.GetValue<string>()] = value?.DeepClone();
        }
        Cache[name] = JsonSerializer.SerializeToElement(root);
        Patched.Add(name);
        Version++;
    }

    /// <summary>Drops every patch: the next <see cref="Load"/> reads the files again.</summary>
    public static void Reset()
    {
        if (Patched.Count == 0) return;
        foreach (var name in Patched) Cache.Remove(name);
        Patched.Clear();
        Version++;
    }

    static JsonNode? Step(JsonNode at, JsonNode step) =>
        step.GetValueKind() == JsonValueKind.Number ? at.AsArray()[step.GetValue<int>()] : at.AsObject()[step.GetValue<string>()];
}
