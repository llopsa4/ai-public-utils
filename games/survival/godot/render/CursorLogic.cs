using System;
using CampFire.Sim;

namespace CampFire.Render;

/// <summary>What the cursor depends on (all read by the Select scene each frame).</summary>
public sealed class CursorContext
{
    /// <summary>The pointer is over a panel, button, minimap or the top bar.</summary>
    public bool OverUi;
    /// <summary>A building is being placed, and whether the ghost's tile is valid.</summary>
    public bool Placing;
    public bool PlaceOk;
    /// <summary>A power is being aimed at the map.</summary>
    public bool Aiming;
    /// <summary>Somebody is selected (a right-click would move or order them).</summary>
    public bool HasSelection;
    /// <summary>At least one selected person is drafted.</summary>
    public bool HasDrafted;
    /// <summary>The pointer is over a wolf.</summary>
    public bool OverEnemy;
}

/// <summary>The pure part of the cursors (src/render/cursorLogic.ts): which cursor shows and its hotspot.</summary>
public static class CursorLogic
{
    public static readonly string[] CursorKinds = { "pointer", "move", "attack", "build", "invalid" };

    /// <summary>Which cursor the pointer shows (pure).</summary>
    public static string PickCursor(CursorContext c)
    {
        if (c.OverUi) return "pointer";
        if (c.Placing) return c.PlaceOk ? "build" : "invalid";
        if (c.Aiming) return "attack";
        if (c.HasDrafted && c.OverEnemy) return "attack";
        if (c.HasSelection) return "move";
        return "pointer";
    }

    /// <summary>The hotspot in px (1x), from the manifest anchor of the 32 x 32 cursor.</summary>
    public static (int X, int Y) CursorHotspot(string kind)
    {
        var e = Manifest.Entry($"cursor_{kind}");
        double ax = e.Anchor?[0] ?? 0, ay = e.Anchor?[1] ?? 0;
        double cw = e.Cell?[0] ?? 32, ch = e.Cell?[1] ?? 32;
        return ((int)Js.Round(ax * cw), (int)Js.Round(ay * ch));
    }

    /// <summary>The CSS cursor value of the web build: an image-set (1x and 2x) or a plain url, then the hotspot and a fallback keyword. Kept for the golden calls; Godot sets cursors from images.</summary>
    public static string CursorCss(string url1, string? url2, (int X, int Y) hotspot, string fallback = "default")
    {
        string image = url2 != null ? $"image-set(url(\"{url1}\") 1x, url(\"{url2}\") 2x)" : $"url(\"{url1}\")";
        return $"{image} {hotspot.X} {hotspot.Y}, {fallback}";
    }
}
