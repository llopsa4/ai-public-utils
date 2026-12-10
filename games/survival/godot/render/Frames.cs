using System.Linq;

using System.Collections.Generic;

namespace CampFire.Render;

/// <summary>One frame a key must have (scripts/art/lib.mjs <c>expectedFrames</c>): its atlas name, delivered file, layer and size.</summary>
public sealed class ExpectedFrame
{
    public string Name = "";
    public string File = "";
    public string? Layer;
    public int[] Size = System.Array.Empty<int>();
}

/// <summary>The frame a key shows when the caller names none (src/render/frames.ts; art/SPEC.md section 8).</summary>
public static class Frames
{
    /// <summary>The first index of a seasonal or masked key: its explicit indices, else 0.</summary>
    static string FirstIndex(string key) => Manifest.Entry(key).Indices?.FirstOrDefault() ?? "0";

    /// <summary>The default frame name of a key: summer, the first variant, the finished state, the first animation, facing s.</summary>
    public static string DefaultFrame(string key)
    {
        var e = Manifest.Entry(key);
        if (e.Facings == 8)
        {
            string anim = e.Anims?.Keys.FirstOrDefault() ?? "idle";
            return $"{key}/{e.Layers[0]}/{anim}/{Manifest.Facings[0]}/{Manifest.Pad(0)}";
        }
        if (e.Seasons) return $"{key}/{Manifest.Seasons[1]}/{FirstIndex(key)}";
        if (e.States != null)
        {
            string state = e.States.Contains("finished") ? "finished" : e.States[0];
            if (e.Atlas == "ui") return $"{key}/{state}";
            return $"{key}/{state}/{(e.Variants is > 0 ? FirstIndex(key) : Manifest.Pad(0))}";
        }
        string? first = e.Anims?.Keys.FirstOrDefault();
        return first != null ? $"{key}/{first}/{Manifest.Pad(0)}" : key;
    }

    /// <summary>Index names of a key's variants: its explicit indices, else 0..variants-1.</summary>
    static IEnumerable<string> IndicesOf(ManifestEntry e) =>
        e.Indices ?? Enumerable.Range(0, e.Variants ?? 1).Select(i => i.ToString());

    /// <summary>
    /// Every frame a key must deliver (art/SPEC.md section 8; a port of the art validator's <c>expectedFrames</c>): the viewer
    /// shows them and <c>Viewer --check</c> verifies each resolves to a picture.
    /// </summary>
    public static List<ExpectedFrame> Expected(string key)
    {
        var e = Manifest.Entry(key);
        var o = new List<ExpectedFrame>();
        int cw = e.Cell![0], ch = e.Cell[1];
        void Add(string name, string file, string? layer = null, int[]? size = null) =>
            o.Add(new ExpectedFrame { Name = name, File = file, Layer = layer, Size = size ?? new[] { cw, ch } });
        bool still = e.Anims == null && e.States == null && !e.Seasons && e.Facings == 1;
        if (e.Facings == 8)
        {
            // Pattern A: <key>/<layer>/<anim>/<facing>/<nn>
            foreach (var layer in e.Layers)
                foreach (var (anim, d) in e.Anims ?? new())
                    foreach (var f in Manifest.Facings)
                        for (int i = 0; i < d.Frames; i++)
                            Add($"{key}/{layer}/{anim}/{f}/{Manifest.Pad(i)}", $"{layer}_{anim}_{f}_{Manifest.Pad(i)}.png", layer);
        }
        else if (e.Seasons)
        {
            // Pattern C: <key>/<season>/<index>
            foreach (var s in Manifest.Seasons)
                foreach (var idx in IndicesOf(e)) Add($"{key}/{s}/{idx}", $"{s}_{idx}.png");
        }
        else if (e.Atlas == "ui" || still)
        {
            // Pattern D: single images; ui states are <state>.png
            if (e.States != null)
                foreach (var s in e.States) Add($"{key}/{s}", $"{s}.png");
            else
            {
                Add(key, $"{key}.png");
                if (e.Retina == true) Add($"{key}@2x", $"{key}_2x.png", null, new[] { cw * 2, ch * 2 });
            }
        }
        else if (e.States != null)
        {
            // Pattern B with states: <key>/<state>/<nn>; with variants (barricade masks) <state>_<mask>.png
            foreach (var s in e.States)
            {
                if (e.Variants is > 0)
                {
                    var idxs = e.Indices ?? Enumerable.Range(0, e.Variants.Value).Select(i => i.ToString());
                    foreach (var idx in idxs) Add($"{key}/{s}/{idx}", $"{s}_{idx}.png");
                }
                else
                {
                    int n = e.Anims != null && e.Anims.TryGetValue(s, out var a) ? a.Frames : 1;
                    for (int i = 0; i < n; i++) Add($"{key}/{s}/{Manifest.Pad(i)}", $"{s}_{Manifest.Pad(i)}.png");
                }
            }
        }
        else
        {
            // Pattern B with animations only (one facing): <key>/<anim>/<nn>
            foreach (var (anim, d) in e.Anims ?? new())
                for (int i = 0; i < d.Frames; i++) Add($"{key}/{anim}/{Manifest.Pad(i)}", $"{anim}_{Manifest.Pad(i)}.png");
        }
        return o;
    }
}
