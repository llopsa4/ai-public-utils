using System;
using System.Collections.Generic;
using System.Linq;
using CampFire.Sim;

namespace CampFire.Render;

/// <summary>A map's side and tile names (src/render/terrain.ts <c>TileGrid</c>); the tiles are the map's, row by row.</summary>
public readonly record struct Grid(int Size, IReadOnlyList<string> Tiles)
{
    public static Grid Of(GameMap m) => new(m.Size, m.Tiles);
}

/// <summary>A key and the atlas frame it shows.</summary>
public readonly record struct TileArt(string Key, string Frame);

/// <summary>A spill overlay on a grass tile: spill_forest or spill_berry, over one edge.</summary>
public readonly record struct Spill(string Key, string Edge);

/// <summary>A rock or a tuft on a plain grass tile.</summary>
public readonly record struct Prop(string Key, int Variant);

/// <summary>
/// Terrain art picks (src/render/terrain.ts; art/SPEC.md sections 6 and 7): which ground frame, bank mask, spill edges,
/// tree species and prop each tile gets. Nothing here touches the sim's random stream: picks are hashes of the map seed and
/// the tile.
/// </summary>
public static class Terrain
{
    /// <summary>The four tile edges, in the order of the spec's masks: NE = (x, y-1), SE = (x+1, y), SW = (x, y+1), NW = (x-1, y).</summary>
    public static readonly string[] Edges = { "ne", "se", "sw", "nw" };

    static readonly Dictionary<string, (int X, int Y)> Offset = new()
    {
        ["ne"] = (0, -1), ["se"] = (1, 0), ["sw"] = (0, 1), ["nw"] = (-1, 0),
    };

    /// <summary>The bit of an edge in a bank mask (the same numbers as the barricade masks).</summary>
    public static readonly Dictionary<string, int> EdgeBit = new() { ["ne"] = 1, ["se"] = 2, ["sw"] = 4, ["nw"] = 8 };

    /// <summary>Share of free grass tiles that carry a boulder or a tuft.</summary>
    public const double RockShare = 0.012;
    public const double TuftShare = 0.09;

    /// <summary>Small deterministic hash in [0, 1) so tiles vary without touching the sim RNG.</summary>
    public static double Hash01(double x, double y, double k)
    {
        // The sum is exact in a double (below 2^53) as in JavaScript; Math.imul then takes its low 32 bits.
        double sum = x * 374761393 + y * 668265263 + k * 2246822519;
        int h = unchecked((int)(long)sum) * 1274126177;
        unchecked
        {
            h = (h ^ (int)((uint)h >> 13)) * 1103515245;
            return (uint)(h ^ (int)((uint)h >> 16)) / 4294967296.0;
        }
    }

    /// <summary>An integer in [0, n) from the map seed, the tile and a salt (a different salt gives an independent pick).</summary>
    public static int Pick(long seed, int x, int y, int salt, int n) =>
        (int)Math.Floor(Hash01(x, y, salt + Math.Abs(seed) % 100003 * 31) * n);

    public static bool IsWater(string? t) => t == "river" || t == "ford";

    /// <summary>The tile type at (x, y), or null off the map.</summary>
    public static string? TileAt(Grid g, int x, int y) =>
        x < 0 || y < 0 || x >= g.Size || y >= g.Size ? null : g.Tiles[y * g.Size + x];

    /// <summary>The tile across an edge.</summary>
    public static (int X, int Y) Across(string edge, int x, int y) => (x + Offset[edge].X, y + Offset[edge].Y);

    /// <summary>
    /// The bank mask of a tile: the sum of the edge bits whose neighbour is water (river or ford). 0 for a water tile and for a
    /// tile with no water neighbour (it draws the plain ground tile). Diagonal-only water is ignored (SPEC section 6).
    /// </summary>
    public static int BankMask(Grid g, int x, int y)
    {
        if (IsWater(TileAt(g, x, y))) return 0;
        int mask = 0;
        foreach (var e in Edges)
        {
            var (nx, ny) = Across(e, x, y);
            if (IsWater(TileAt(g, nx, ny))) mask |= EdgeBit[e];
        }
        return mask;
    }

    /// <summary>The spill overlays a grass tile draws: one per edge whose neighbour is a forest or berry tile.</summary>
    public static List<Spill> SpillsOf(Grid g, int x, int y)
    {
        var o = new List<Spill>();
        if (TileAt(g, x, y) != "grass") return o;
        foreach (var edge in Edges)
        {
            var (nx, ny) = Across(edge, x, y);
            string? t = TileAt(g, nx, ny);
            if (t == "forest") o.Add(new Spill("spill_forest", edge));
            else if (t == "berry") o.Add(new Spill("spill_berry", edge));
        }
        return o;
    }

    /// <summary>The atlas frame of a seasonal still (SPEC section 8 pattern C): key/season/index.</summary>
    public static string SeasonFrame(string key, string season, string index) => $"{key}/{season}/{index}";

    public static string SeasonFrame(string key, string season, int index) => $"{key}/{season}/{index}";

    /// <summary>The plain ground a tile draws: its type's tile in one of 4 variants picked from the map seed (the bank is <see cref="BankArt"/>).</summary>
    public static TileArt GroundArt(Grid g, long seed, int x, int y, string season)
    {
        string type = TileAt(g, x, y) ?? "grass";
        string key = $"tile_{type}";
        return new TileArt(key, SeasonFrame(key, season, Pick(seed, x, y, 11, 4)));
    }

    /// <summary>The bank frame of a grass tile beside water, or null (no mask, or not grass: forest and berry floors keep their own).</summary>
    public static TileArt? BankArt(Grid g, int x, int y, string season)
    {
        if (TileAt(g, x, y) != "grass") return null;
        int mask = BankMask(g, x, y);
        return mask == 0 ? null : new TileArt("bank_river", SeasonFrame("bank_river", season, mask));
    }

    /// <summary>True when water lies within <paramref name="r"/> tiles (Chebyshev), the test for the cottonwood and willow.</summary>
    public static bool NearWater(Grid g, int x, int y, int r = 2)
    {
        for (int dy = -r; dy <= r; dy++)
            for (int dx = -r; dx <= r; dx++)
                if (IsWater(TileAt(g, x + dx, y + dy))) return true;
        return false;
    }

    /// <summary>The tree on a forest tile: bur oak or basswood, or cottonwood or willow within 2 tiles of water; by the map seed.</summary>
    public static string TreeKey(Grid g, long seed, int x, int y)
    {
        string[] pair = NearWater(g, x, y) ? new[] { "tree_cottonwood", "tree_willow" } : new[] { "tree_bur_oak", "tree_basswood" };
        return pair[Pick(seed, x, y, 21, 2)];
    }

    /// <summary>Which of the tree's 2 variants this tile shows.</summary>
    public static int TreeVariant(long seed, int x, int y) => Pick(seed, x, y, 22, 2);

    /// <summary>The bush standing on a berry tile (its first frame variant is <see cref="BushVariant"/>).</summary>
    public static string BushKey(long seed, int x, int y) => Pick(seed, x, y, 31, 2) == 0 ? "bush_chokecherry" : "bush_plum";

    public static int BushVariant(long seed, int x, int y) => Pick(seed, x, y, 32, 2);

    /// <summary>A rock or a tuft on a plain grass tile (no bank, no spill neighbours), or null.</summary>
    public static Prop? PropOf(Grid g, long seed, int x, int y)
    {
        if (TileAt(g, x, y) != "grass" || BankMask(g, x, y) != 0 || SpillsOf(g, x, y).Count > 0) return null;
        double r = Hash01(x, y, 41 + Math.Abs(seed) % 100003 * 31);
        if (r < RockShare) return new Prop("rock_boulder", Pick(seed, x, y, 42, 3));
        if (r < RockShare + TuftShare) return new Prop("tuft_grass", Pick(seed, x, y, 43, 3));
        return null;
    }
}
