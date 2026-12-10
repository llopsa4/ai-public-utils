using CampFire.Sim;

namespace CampFire.Render;

/// <summary>A point in pixels or fractional tiles ({x, y}).</summary>
public readonly record struct Pt(double X, double Y);

/// <summary>A whole tile ({x, y}).</summary>
public readonly record struct TileXY(int X, int Y);

/// <summary>A width and a height ({w, h}).</summary>
public readonly record struct Size2(double W, double H);

/// <summary>
/// Isometric 2:1 projection (src/render/iso.ts; DESIGN-slice.md `## Map`). Tile (x, y) centre -> world pixels; the world
/// origin is offset so tile (0, 0) sits at (size * 32, 32) and the whole map is inside positive space.
/// </summary>
public static class Iso
{
    public const int TileW = 64;
    public const int TileH = 32;

    /// <summary>The map side when a caller does not pass one (the game always does).</summary>
    static int DefaultSize => Data.Load("map").GetProperty("size").GetInt32();

    public static Pt TileToWorld(double x, double y, int? size = null)
    {
        int n = size ?? DefaultSize;
        return new Pt((x - y) * (TileW / 2) + n * (TileW / 2), (x + y) * (TileH / 2) + TileH);
    }

    /// <summary>Fractional tile coordinates under a world point.</summary>
    public static Pt WorldToTileF(double wx, double wy, int? size = null)
    {
        int n = size ?? DefaultSize;
        double sx = wx - n * (TileW / 2);
        double sy = wy - TileH;
        return new Pt(sy / TileH + sx / TileW, sy / TileH - sx / TileW);
    }

    /// <summary>The tile whose diamond contains a world point.</summary>
    public static TileXY WorldToTile(double wx, double wy, int? size = null)
    {
        var t = WorldToTileF(wx, wy, size);
        return new TileXY((int)System.Math.Floor(t.X + 0.5), (int)System.Math.Floor(t.Y + 0.5));
    }

    /// <summary>World size of the whole map in pixels.</summary>
    public static Size2 WorldBounds(int? size = null)
    {
        int n = size ?? DefaultSize;
        return new Size2(n * TileW, n * TileH);
    }
}
