using System;
using System.Collections.Generic;
using System.Linq;
using CampFire.Sim;

namespace CampFire.Render;

/// <summary>Where an item stands in the open store: a pixel offset from the store's centre and a depth offset.</summary>
public readonly record struct ItemSlotPos(double Dx, double Dy, double Depth);

/// <summary>
/// The pure part of the open store on hover (src/render/stores.ts; DESIGN-upgrades-3.md `## Open store on hover`): pointing at
/// a finished store swaps its sprite for a cutaway and shows small isometric items inside, one for each fortieth of the
/// camp's capacity. The hover view that draws them is GP10; this file only holds the counts and positions.
/// </summary>
public static class Stores
{
    /// <summary>The resources in the order the store shows them.</summary>
    public static readonly string[] Resources = { "food", "wood", "hides", "pemmican" };

    /// <summary>The small prop that stands for one portion of each resource (a basket of fruit, a log, a bundle of hides, a bag).</summary>
    public static readonly Dictionary<string, string> ItemKey = new()
    {
        ["food"] = "item_basket", ["wood"] = "item_log", ["hides"] = "item_hides", ["pemmican"] = "item_bag",
    };

    /// <summary>A full camp store shows this many items of a resource (a portion is then cap / 40: 20 food, 15 wood, 4 hides, 10 pemmican).</summary>
    public const int MaxItems = 40;

    /// <summary>The open store's floor, as drawn by building_store_open: a diamond this far from its centre to each corner.</summary>
    const double FloorHw = 100;
    const double FloorHh = 50;

    /// <summary>Where each resource's quarter of the floor starts, in floor coordinates (a: along the right-down edge, b: along the left-down one).</summary>
    static readonly Dictionary<string, (double A, double B)> Quarter = new()
    {
        ["food"] = (0.06, 0.06), ["wood"] = (0.52, 0.06), ["hides"] = (0.06, 0.52), ["pemmican"] = (0.52, 0.52),
    };

    const double QuarterSize = 0.42;

    /// <summary>A quarter holds a grid of 5 x 4 slots, and a second layer of items goes on top of the first.</summary>
    const int Cols = 5;
    const int Rows = 4;
    const double LayerPx = 6;

    /// <summary>How far below the pointer's tile the roof still counts: the store is drawn about 50 px taller than its floor.</summary>
    public const double RoofPx = 28;

    /// <summary>How many items show for <paramref name="amount"/> of a resource when the camp holds at most <paramref name="cap"/> of it: ceil(40 x amount / cap), 0 when empty.</summary>
    public static int ItemCount(double amount, double cap)
    {
        if (cap <= 0 || amount <= 0) return 0;
        return (int)Math.Min(MaxItems, Math.Ceiling(MaxItems * amount / cap - 1e-9));
    }

    /// <summary>
    /// Where the <paramref name="i"/>th item (0-39) of a resource stands: a pixel offset from the open store's centre (the foot
    /// of the item), and a depth offset so items nearer the viewer draw over the ones behind. The first 20 items fill the
    /// grid back to front; the next 20 sit on top of them.
    /// </summary>
    public static ItemSlotPos ItemSlot(string res, int i)
    {
        int layer = i >= Cols * Rows ? 1 : 0;
        int j = i % (Cols * Rows);
        var (a0, b0) = Quarter[res];
        double a = a0 + ((j % Cols) + 0.5) * (QuarterSize / Cols);
        double b = b0 + ((j / Cols) + 0.5) * (QuarterSize / Rows);
        return new ItemSlotPos((a - b) * FloorHw, (a + b - 1) * FloorHh - layer * LayerPx, (a + b) + layer * 0.001);
    }

    /// <summary>The finished store under a world point (its floor, or its roof just above), or null.</summary>
    public static int? StoreAt(GameState s, double wx, double wy)
    {
        var stores = s.Buildings.Where(b => b.Type == "store" && b.Done).ToList();
        foreach (var (px, py) in new[] { (wx, wy), (wx, wy + RoofPx) })
        {
            var t = Iso.WorldToTile(px, py, s.Map.Size);
            foreach (var b in stores)
                if (State.FootprintOf(b.Type, b.X, b.Y).Any(f => f.X == t.X && f.Y == t.Y)) return b.Id;
        }
        return null;
    }
}
