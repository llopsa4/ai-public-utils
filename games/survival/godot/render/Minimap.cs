using System;
using System.Collections.Generic;

namespace CampFire.Render;

/// <summary>A rectangle in minimap pixels.</summary>
public readonly record struct MiniRect(double X, double Y, double W, double H);

/// <summary>
/// Pure minimap maths (src/render/minimap.ts; DESIGN-map.md `## Minimap`). The minimap is the whole isometric map drawn at
/// 1/32 scale: 192 x 96 px on the 96 x 96 map. One minimap pixel is 32 world pixels, so a tile is a 2 x 1 px diamond.
/// </summary>
public static class Minimap
{
    /// <summary>World pixels per minimap pixel.</summary>
    public const int MiniScale = 32;

    /// <summary>Minimap pixels of a map <paramref name="size"/> tiles a side.</summary>
    public static Size2 MiniSize(int size) => new((double)size * Iso.TileW / MiniScale, (double)size * Iso.TileH / MiniScale);

    /// <summary>A world point in minimap pixels. The world's top edge is half a tile above tile (0, 0)'s centre.</summary>
    public static Pt WorldToMini(double wx, double wy) => new(wx / MiniScale, (wy - Iso.TileH / 2) / MiniScale);

    public static Pt MiniToWorld(double mx, double my) => new(mx * MiniScale, my * MiniScale + Iso.TileH / 2);

    /// <summary>Where a (fractional) tile's centre sits on the minimap.</summary>
    public static Pt TileToMini(double x, double y, int size)
    {
        var w = Iso.TileToWorld(x, y, size);
        return WorldToMini(w.X, w.Y);
    }

    /// <summary>The tile under a minimap point, or null outside the map (the corners of the rectangle are empty).</summary>
    public static TileXY? MiniToTile(double mx, double my, int size)
    {
        var w = MiniToWorld(mx, my);
        var t = Iso.WorldToTile(w.X, w.Y, size);
        return t.X < 0 || t.Y < 0 || t.X >= size || t.Y >= size ? null : t;
    }

    /// <summary>The camera's visible world area (x, y, width, height in world pixels) as a minimap rectangle, clipped to the minimap.</summary>
    public static MiniRect ViewRect(double vx, double vy, double width, double height, int size)
    {
        var m = MiniSize(size);
        var a = WorldToMini(vx, vy);
        var b = WorldToMini(vx + width, vy + height);
        double x0 = Math.Max(0, Math.Min(m.W, a.X));
        double y0 = Math.Max(0, Math.Min(m.H, a.Y));
        double x1 = Math.Max(0, Math.Min(m.W, b.X));
        double y1 = Math.Max(0, Math.Min(m.H, b.Y));
        return new MiniRect(x0, y0, x1 - x0, y1 - y0);
    }

    /// <summary>
    /// RGBA pixels (row by row, <see cref="MiniSize"/> wide) of the terrain: each pixel takes the colour of the tile under its
    /// centre; pixels outside the diamond are fully transparent. <paramref name="colors"/> maps a tile type to 0xRRGGBB.
    /// </summary>
    public static byte[] TerrainPixels(IReadOnlyList<string> tiles, int size, IReadOnlyDictionary<string, int> colors)
    {
        var m = MiniSize(size);
        int w = (int)m.W, h = (int)m.H;
        var o = new byte[w * h * 4];
        for (int py = 0; py < h; py++)
        {
            for (int px = 0; px < w; px++)
            {
                var t = MiniToTile(px + 0.5, py + 0.5, size);
                if (t == null) continue;
                if (!colors.TryGetValue(tiles[t.Value.Y * size + t.Value.X], out int c)) continue;
                int i = (py * w + px) * 4;
                o[i] = (byte)((c >> 16) & 0xff);
                o[i + 1] = (byte)((c >> 8) & 0xff);
                o[i + 2] = (byte)(c & 0xff);
                o[i + 3] = 255;
            }
        }
        return o;
    }
}
