using System;
using System.Collections.Generic;
using System.Text.Json;

namespace CampFire.Sim;

/// <summary>One prebuilt building of the start camp ({type, at}).</summary>
public sealed class Prebuilt
{
    public string Type = "";
    public (int X, int Y) At;
}

/// <summary>
/// The map's tile names ("grass", "river", ...), written like a string[] (map.tiles[i] = "grass"). Alongside the names it
/// keeps each tile's passability and step cost from map.json, so walkable checks and path searches need no name lookup.
/// </summary>
public sealed class TileGrid : IReadOnlyList<string>
{
    readonly string[] _names;
    readonly bool[] _passable;
    readonly double[] _cost;
    int _version = -1;

    public TileGrid(string[] names)
    {
        _names = names;
        _passable = new bool[names.Length];
        _cost = new double[names.Length];
    }

    public int Count => _names.Length;
    public int Length => _names.Length;

    public string this[int i]
    {
        get => _names[i];
        set
        {
            _names[i] = value;
            if (_version == Data.Version) Derive(i, Defs.Cur);
        }
    }

    /// <summary>True when tile i can be walked on (map.json `passable`); ignores buildings.</summary>
    public bool Passable(int i)
    {
        Fresh();
        return _passable[i];
    }

    /// <summary>The per-tile passability and step costs (read only; current for the data as it stands).</summary>
    public (bool[] Passable, double[] Cost) Derived()
    {
        Fresh();
        return (_passable, _cost);
    }

    void Fresh()
    {
        if (_version == Data.Version) return;
        var d = Defs.Cur;
        for (int i = 0; i < _names.Length; i++) Derive(i, d);
        _version = Data.Version;
    }

    void Derive(int i, Defs d)
    {
        var t = d.Tiles[_names[i]];
        _passable[i] = t.Passable;
        _cost[i] = t.Cost;
    }

    public IEnumerator<string> GetEnumerator() => ((IEnumerable<string>)_names).GetEnumerator();
    System.Collections.IEnumerator System.Collections.IEnumerable.GetEnumerator() => _names.GetEnumerator();
}

/// <summary>The TypeScript GameMap shape: tiles are names ("grass", "river", ...), amounts are wood or food left.</summary>
public sealed class GameMap
{
    public long Seed;
    public int Size;
    public TileGrid Tiles = new(Array.Empty<string>());
    public double[] Amount = Array.Empty<double>();
    public int[] Fire = new int[2];
    public List<Prebuilt> Prebuilt = new();

    public int TileIndex(int x, int y) => y * Size + x;
    public bool InBounds(int x, int y) => x >= 0 && y >= 0 && x < Size && y < Size;

    /// <summary>Half the side of the square council fire: 2 for the 4x4 plaza.</summary>
    public static int FireHalf() => Data.Load("buildings").GetProperty("types").GetProperty("fire").GetProperty("size")[0].GetInt32() / 2;

    /// <summary>The camp centre: the fire's top-left tile plus half its side (24, 24 for the slice).</summary>
    public static (int X, int Y) CampCentre(int fireX, int fireY)
    {
        int h = FireHalf();
        return (fireX + h, fireY + h);
    }

    public (int X, int Y) CampCentre() => CampCentre(Fire[0], Fire[1]);

    static bool Water(string t) => t == "river" || t == "ford";

    static (int A, int B) Pair(JsonElement e) => (e[0].GetInt32(), e[1].GetInt32());

    /// <summary>Port of generateMap (src/sim/map.ts); <paramref name="cfg"/> is the parsed map.json.</summary>
    public static GameMap Generate(long seed, JsonElement cfg)
    {
        int n = cfg.GetProperty("size").GetInt32();
        var r = new Rng(seed);
        var tiles = new string[n * n];
        Array.Fill(tiles, "grass");
        var amount = new double[n * n];
        var camp = cfg.GetProperty("camp");
        int fireX = camp.GetProperty("fire")[0].GetInt32(), fireY = camp.GetProperty("fire")[1].GetInt32();
        var (cx0, cy0) = CampCentre(fireX, fireY);
        int clearRadius = camp.GetProperty("clearRadius").GetInt32();

        // 1-2. River north to south through the west half.
        var river = cfg.GetProperty("river");
        int width = river.GetProperty("width").GetInt32();
        int rx = river.GetProperty("startMin").GetInt32() + (int)Math.Floor(r.Next() * river.GetProperty("startSpan").GetInt32());
        var (clampLo, clampHi) = Pair(river.GetProperty("clamp"));
        for (int y = 0; y < n; y++)
        {
            for (int w = 0; w < width; w++) tiles[y * n + rx + w] = "river";
            double p = r.Next();
            rx += p < 0.25 ? -1 : (p < 0.75 ? 0 : 1);
            rx = Math.Min(clampHi, Math.Max(clampLo, rx));
        }

        // 3. Fords: both river tiles on two rows.
        foreach (var row in river.GetProperty("fordRows").EnumerateArray())
        {
            var (rowStart, rowSpan) = Pair(row);
            int y = rowStart + (int)Math.Floor(r.Next() * rowSpan);
            for (int x = 0; x < n; x++)
                if (tiles[y * n + x] == "river") tiles[y * n + x] = "ford";
        }

        // 5. Forest clusters.
        var forest = cfg.GetProperty("forest");
        var tileDefs = cfg.GetProperty("tiles");
        int woodAmount = tileDefs.TryGetProperty("forest", out var forestDef) && forestDef.TryGetProperty("wood", out var wood) ? wood.GetInt32() : 30;
        int clusters = forest.GetProperty("clusters").GetInt32();
        double minDist = forest.GetProperty("minDistFromCamp").GetDouble();
        var (rMin, rMax) = Pair(forest.GetProperty("radius"));
        double density = forest.GetProperty("density").GetDouble();
        for (int c = 0; c < clusters; c++)
        {
            int fx = 0, fy = 0;
            for (int tries = 0; tries < 20; tries++)
            {
                fx = (int)Math.Floor(r.Next() * n);
                fy = (int)Math.Floor(r.Next() * n);
                if (Js.Hypot(fx - cx0, fy - cy0) >= minDist && !Water(tiles[fy * n + fx])) break;
            }
            int radius = rMin + (int)Math.Floor(r.Next() * (rMax - rMin + 1));
            for (int y = fy - radius; y <= fy + radius; y++)
            {
                for (int x = fx - radius; x <= fx + radius; x++)
                {
                    if (x < 0 || y < 0 || x >= n || y >= n || Js.Hypot(x - fx, y - fy) > radius || Water(tiles[y * n + x])) continue;
                    if (r.Next() < density)
                    {
                        tiles[y * n + x] = "forest";
                        amount[y * n + x] = woodAmount;
                    }
                }
            }
        }

        // 4. Camp clearing: no forest or berries near the fire (the river is never overwritten).
        for (int y = 0; y < n; y++)
        {
            for (int x = 0; x < n; x++)
            {
                if (Math.Max(Math.Abs(x - cx0), Math.Abs(y - cy0)) <= clearRadius && (tiles[y * n + x] == "forest" || tiles[y * n + x] == "berry"))
                {
                    tiles[y * n + x] = "grass";
                    amount[y * n + x] = 0;
                }
            }
        }

        // 6. Berry patches: centre, 4 orthogonal neighbours and (tilesPerPatch - 5) random diagonals.
        int berryAmount = tileDefs.TryGetProperty("berry", out var berryDef) && berryDef.TryGetProperty("food", out var food) ? food.GetInt32() : 40;
        int[][] orth = { new[] { 0, 0 }, new[] { 1, 0 }, new[] { -1, 0 }, new[] { 0, 1 }, new[] { 0, -1 } };
        int[][] diag = { new[] { 1, 1 }, new[] { 1, -1 }, new[] { -1, 1 }, new[] { -1, -1 } };
        var berry = cfg.GetProperty("berry");
        int tilesPerPatch = berry.GetProperty("tilesPerPatch").GetInt32();
        // The near ring first (as on the small map), then the outer ring.
        var rings = new List<(int Patches, int DMin, int DMax)>();
        {
            var (a, b) = Pair(berry.GetProperty("distFromCamp"));
            rings.Add((berry.GetProperty("patches").GetInt32(), a, b));
        }
        if (berry.TryGetProperty("outer", out var outer))
        {
            var (a, b) = Pair(outer.GetProperty("distFromCamp"));
            rings.Add((outer.GetProperty("patches").GetInt32(), a, b));
        }
        // Scratch buffers reused across tries: the shuffled diagonal order and the patch cells (no allocation per try).
        var order = new int[diag.Length];
        var cellX = new int[tilesPerPatch];
        var cellY = new int[tilesPerPatch];
        foreach (var (patches, dMin, dMax) in rings)
        {
            for (int p = 0; p < patches; p++)
            {
                for (int tries = 0; tries < 400; tries++)
                {
                    int px = 1 + (int)Math.Floor(r.Next() * (n - 2));
                    int py = 1 + (int)Math.Floor(r.Next() * (n - 2));
                    // Shuffle the diagonals (Fisher-Yates) and keep the first few.
                    for (int i = 0; i < order.Length; i++) order[i] = i;
                    for (int i = order.Length - 1; i > 0; i--)
                    {
                        int j = (int)Math.Floor(r.Next() * (i + 1));
                        (order[i], order[j]) = (order[j], order[i]);
                    }
                    double dc = Js.Hypot(px - cx0, py - cy0);
                    if (dc < dMin || dc > dMax) continue;
                    int count = 0;
                    foreach (var o in orth) { cellX[count] = px + o[0]; cellY[count] = py + o[1]; count++; }
                    for (int i = 0; i < tilesPerPatch - orth.Length; i++) { cellX[count] = px + diag[order[i]][0]; cellY[count] = py + diag[order[i]][1]; count++; }
                    bool valid = true;
                    for (int c = 0; c < count; c++)
                    {
                        int x = cellX[c], y = cellY[c];
                        if (x < 0 || y < 0 || x >= n || y >= n || Math.Max(Math.Abs(x - cx0), Math.Abs(y - cy0)) <= clearRadius) { valid = false; break; }
                        string t = tiles[y * n + x];
                        if (!(t == "grass" || t == "forest")) { valid = false; break; }
                    }
                    if (!valid) continue;
                    for (int c = 0; c < count; c++)
                    {
                        tiles[cellY[c] * n + cellX[c]] = "berry";
                        amount[cellY[c] * n + cellX[c]] = berryAmount;
                    }
                    break;
                }
            }
        }

        // 7. Start position: the fire and the prebuilt buildings are fixed in the data.
        var map = new GameMap { Seed = seed, Size = n, Tiles = new TileGrid(tiles), Amount = amount, Fire = new[] { fireX, fireY } };
        foreach (var b in camp.GetProperty("prebuilt").EnumerateArray())
        {
            var (bx, by) = Pair(b.GetProperty("at"));
            map.Prebuilt.Add(new Prebuilt { Type = b.GetProperty("type").GetString()!, At = (bx, by) });
        }
        return map;
    }
}
