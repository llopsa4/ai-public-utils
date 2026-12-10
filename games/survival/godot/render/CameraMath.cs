using System;
using CampFire.Sim;

namespace CampFire.Render;

/// <summary>Pure camera maths (src/render/camera.ts): pan, edge scroll, wheel zoom around the cursor.</summary>
public static class CameraMath
{
    /// <summary>Keeps the view centre on the map (bounds w x h).</summary>
    public static (double X, double Y) ClampCenter(double cx, double cy, double w, double h) =>
        (Math.Min(w, Math.Max(0, cx)), Math.Min(h, Math.Max(0, cy)));

    public static double ClampZoom(double z, double min, double max) => Math.Min(max, Math.Max(min, z));

    /// <summary>One wheel notch: scrolling up (negative deltaY) zooms in.</summary>
    public static double ZoomStep(double z, double deltaY, double step, double min, double max)
    {
        if (deltaY == 0) return z;
        double next = Js.Round((z + (deltaY < 0 ? step : -step)) * 100) / 100;
        return ClampZoom(next, min, max);
    }

    /// <summary>Direction (-1, 0 or 1 per axis) of edge scrolling for a pointer inside a w x h view.</summary>
    public static (int X, int Y) EdgeDirection(double px, double py, double w, double h, double edge) =>
        (px <= edge ? -1 : px >= w - edge ? 1 : 0, py <= edge ? -1 : py >= h - edge ? 1 : 0);

    /// <summary>World-pixel movement for a held direction; diagonals are not faster; slower when zoomed in.</summary>
    public static (double X, double Y) PanVector(double dx, double dy, double dtMs, double zoom, double pxPerSec)
    {
        if (dx == 0 && dy == 0) return (0, 0);
        double len = Js.Hypot(dx, dy);
        double d = pxPerSec * dtMs / 1000 / zoom;
        return (dx / len * d, dy / len * d);
    }

    /// <summary>
    /// New view centre after zooming from <paramref name="zoom"/> to <paramref name="newZoom"/> so the world point under
    /// the pointer (px, py in a vw x vh viewport) stays under the pointer.
    /// </summary>
    public static (double X, double Y) ZoomAtCursor(
        double cx, double cy, double zoom, double px, double py, double vw, double vh, double newZoom)
    {
        double ox = px - vw / 2;
        double oy = py - vh / 2;
        return (cx + ox / zoom - ox / newZoom, cy + oy / zoom - oy / newZoom);
    }
}
