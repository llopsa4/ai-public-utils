using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using Godot;

namespace CampFire.Render;

/// <summary>
/// The art atlases and the exported placeholders (src/render/atlases.ts and art.ts; art/SPEC.md sections 8 and 9).
/// <para>
/// Atlases are Phaser multiatlas files, <c>res://art/atlas/&lt;group&gt;.json</c> with their pages. Each frame becomes an
/// <see cref="AtlasTexture"/> whose margin restores the trimmed cell, so the manifest anchor (a fraction of the cell) is
/// the frame's origin. With <see cref="Standins"/> on (<c>--standins</c>), the grey stand-ins of <c>art/standins/atlas/</c>
/// are loaded <i>instead</i> of the real atlases, as <c>?standins</c> does in the browser.
/// </para>
/// <para>
/// Until a key is <c>final</c> the game draws its code placeholder, exported to <c>res://art/placeholders/&lt;key&gt;.png</c>
/// by <c>npm run godot:sync</c> (<c>scripts/parity/export-placeholders.mjs</c>): at scale 1, with the placeholder's own anchor.
/// </para>
/// </summary>
public static class Atlas
{
    /// <summary>True when the grey stand-in atlases are used instead of the real ones.</summary>
    public static bool Standins;

    /// <summary>The scale final art is drawn at: the atlas is at 2x (art/SPEC.md section 1).</summary>
    public const float ArtScale = 0.5f;

    static Dictionary<string, Dictionary<string, AtlasTexture>>? _groups;
    static readonly Dictionary<string, Texture2D?> Placeholders = new();

    /// <summary>The atlas groups loaded so far (empty until <see cref="Load"/>).</summary>
    public static IReadOnlyCollection<string> Groups => (IReadOnlyCollection<string>?)_groups?.Keys ?? Array.Empty<string>();

    /// <summary>Total frames over every group.</summary>
    public static int FrameCount => _groups?.Values.Sum(g => g.Count) ?? 0;

    /// <summary>Reads <c>--standins</c> from the command line (after <c>--</c>).</summary>
    public static void ReadArgs()
    {
        Standins = OS.GetCmdlineUserArgs().Contains("--standins");
    }

    /// <summary>Loads every atlas of the current mode. Safe to call twice; call again after changing <see cref="Standins"/> with <see cref="Reset"/>.</summary>
    public static void Load()
    {
        if (_groups != null) return;
        _groups = new Dictionary<string, Dictionary<string, AtlasTexture>>();
        string dir = AtlasDir();
        if (!Directory.Exists(dir)) return;
        foreach (var file in Directory.GetFiles(dir, "*.json").OrderBy(f => f, StringComparer.Ordinal))
            _groups[Path.GetFileNameWithoutExtension(file)] = LoadGroup(file);
    }

    /// <summary>Forgets every loaded atlas and placeholder (a viewer switching to stand-ins).</summary>
    public static void Reset()
    {
        _groups = null;
        Placeholders.Clear();
    }

    /// <summary>The folder of the atlases for the current mode: the synced copy, else the single source in art/.</summary>
    static string AtlasDir()
    {
        string res = ProjectSettings.GlobalizePath("res://");
        if (Standins) return Path.GetFullPath(Path.Combine(res, "../art/standins/atlas"));
        string synced = Path.Combine(res, "art/atlas");
        return Directory.Exists(synced) ? synced : Path.GetFullPath(Path.Combine(res, "../art/atlas"));
    }

    static Dictionary<string, AtlasTexture> LoadGroup(string jsonFile)
    {
        var frames = new Dictionary<string, AtlasTexture>();
        using var doc = JsonDocument.Parse(File.ReadAllText(jsonFile));
        foreach (var sheet in doc.RootElement.GetProperty("textures").EnumerateArray())
        {
            string page = Path.Combine(Path.GetDirectoryName(jsonFile)!, sheet.GetProperty("image").GetString()!);
            var image = Image.LoadFromFile(page) ?? throw new FileNotFoundException($"Atlas page missing: {page}");
            var texture = ImageTexture.CreateFromImage(image);
            foreach (var f in sheet.GetProperty("frames").EnumerateArray())
            {
                var src = f.GetProperty("frame");
                var trim = f.GetProperty("spriteSourceSize");
                var full = f.GetProperty("sourceSize");
                int sw = src.GetProperty("w").GetInt32(), sh = src.GetProperty("h").GetInt32();
                frames[f.GetProperty("filename").GetString()!] = new AtlasTexture
                {
                    Atlas = texture,
                    Region = new Rect2(src.GetProperty("x").GetInt32(), src.GetProperty("y").GetInt32(), sw, sh),
                    // The cell is the original frame; the margin puts the trimmed pixels back where they were in it.
                    Margin = new Rect2(trim.GetProperty("x").GetInt32(), trim.GetProperty("y").GetInt32(),
                        full.GetProperty("w").GetInt32() - sw, full.GetProperty("h").GetInt32() - sh),
                };
            }
        }
        return frames;
    }

    public static bool HasFrame(string group, string frame) =>
        _groups != null && _groups.TryGetValue(group, out var g) && g.ContainsKey(frame);

    public static AtlasTexture? Frame(string group, string frame) =>
        _groups != null && _groups.TryGetValue(group, out var g) && g.TryGetValue(frame, out var t) ? t : null;

    /// <summary>The frame names of a loaded group (empty for an unknown one).</summary>
    public static IEnumerable<string> FrameNames(string group) =>
        _groups != null && _groups.TryGetValue(group, out var g) ? g.Keys : Enumerable.Empty<string>();

    /// <summary>
    /// The exported placeholder of a key (<paramref name="second"/>: the second family's, <c>&lt;key&gt;__b</c>), or null when
    /// the key has none (it then shows its grey stand-in, or nothing).
    /// </summary>
    public static Texture2D? Placeholder(string key, bool second = false)
    {
        string name = second ? key + "__b" : key;
        if (Placeholders.TryGetValue(name, out var cached)) return cached;
        string res = ProjectSettings.GlobalizePath("res://");
        string file = Path.Combine(res, "art/placeholders", name + ".png");
        if (!File.Exists(file)) file = Path.Combine(res, "../art/placeholders", name + ".png");
        Texture2D? tex = null;
        if (File.Exists(file) && Image.LoadFromFile(file) is { } img) tex = ImageTexture.CreateFromImage(img);
        Placeholders[name] = tex;
        return tex;
    }
}
