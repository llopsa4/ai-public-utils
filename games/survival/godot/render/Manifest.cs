using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Serialization;
using Godot;

namespace CampFire.Render;

/// <summary>One animation of a manifest key: frame count, speed and whether it loops (art/SPEC.md section 9).</summary>
public sealed class AnimDef
{
    public int Frames;
    public double Fps;
    public bool Loop;
}

/// <summary>Today's code-drawn placeholder of a key: its size and anchor, used until the key is final.</summary>
public sealed class PlaceholderDef
{
    public int[] Size = Array.Empty<int>();
    public double[] Anchor = Array.Empty<double>();
}

/// <summary>
/// One entry of the asset manifest v2 (<c>art/manifest.json</c>, src/render/manifest.ts <c>ManifestEntry</c>). Member names
/// camelCase to the JSON keys, so the parity encoder writes the TypeScript shape back. A key the file always holds (even as
/// null) is a plain member; one the file may leave out carries <c>WhenWritingNull</c>.
/// </summary>
public sealed class ManifestEntry
{
    /// <summary>Atlas group (ground, plants, buildings, man, ...); null only for legacy keys.</summary>
    public string? Atlas;
    /// <summary>Cell size of one frame at 2x, in px: [w, h].</summary>
    public int[]? Cell;
    /// <summary>Origin as a fraction of the cell: [x, y]; always a whole pixel.</summary>
    public double[]? Anchor;
    public string[] Layers = Array.Empty<string>();
    /// <summary>1 or 8.</summary>
    public int Facings;
    public Dictionary<string, AnimDef>? Anims;
    public bool Seasons;
    public string[]? States;
    /// <summary>Variants, masks or edges; for building keys with states, per state.</summary>
    public int? Variants;
    /// <summary>Explicit index names when they are not 0..variants-1 (bank masks 1-15, spill edges).</summary>
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public string[]? Indices;
    /// <summary>9-slice corner size, for interface pieces.</summary>
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public int? Slice;
    /// <summary>Cursors also come as a 2x file.</summary>
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public bool? Retina;
    public int Border;
    public bool Ground;
    /// <summary>placeholder or final.</summary>
    public string Status = "placeholder";
    public string? Batch;
    public int Revision;
    public string? ApprovedBy;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public PlaceholderDef? Placeholder;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public bool? Legacy;
}

/// <summary>
/// The asset manifest (src/render/manifest.ts): read from <c>res://art/manifest.json</c> (the git-ignored copy
/// <c>npm run godot:sync</c> makes) and, when that is missing, from the single source <c>../art/manifest.json</c>.
/// </summary>
public static class Manifest
{
    public static readonly string[] Facings = { "s", "sw", "w", "nw", "n", "ne", "e", "se" };
    public static readonly string[] Seasons = { "spring", "summer", "autumn", "winter" };
    public static readonly string[] BuildingStates = { "stage1", "stage2", "stage3", "finished", "winter" };

    static Dictionary<string, ManifestEntry>? _all;

    /// <summary>Every key of the manifest, in file order.</summary>
    public static Dictionary<string, ManifestEntry> All => _all ??= Load();

    static Dictionary<string, ManifestEntry> Load()
    {
        string path = ProjectSettings.GlobalizePath("res://art/manifest.json");
        if (!File.Exists(path))
            path = Path.GetFullPath(Path.Combine(ProjectSettings.GlobalizePath("res://"), "../art/manifest.json"));
        var options = new JsonSerializerOptions { IncludeFields = true, PropertyNamingPolicy = JsonNamingPolicy.CamelCase };
        return JsonSerializer.Deserialize<Dictionary<string, ManifestEntry>>(File.ReadAllText(path), options)!;
    }

    /// <summary>The entry of a key; throws for an unknown one, as TypeScript does.</summary>
    public static ManifestEntry Entry(string key) =>
        All.TryGetValue(key, out var e) ? e : throw new InvalidOperationException($"Unknown art key: {key}");

    /// <summary>The origin the game draws a key with: the placeholder's until the key is final.</summary>
    public static (double X, double Y) AnchorOf(string key)
    {
        var e = Entry(key);
        var a = e.Status == "final" || e.Placeholder == null ? e.Anchor : e.Placeholder.Anchor;
        if (a == null) throw new InvalidOperationException($"Art key {key} has no anchor");
        return (a[0], a[1]);
    }

    /// <summary>A frame number as two digits ("03"), as String(n).padStart(2, '0').</summary>
    public static string Pad(long n) => n.ToString(System.Globalization.CultureInfo.InvariantCulture).PadLeft(2, '0');
}
