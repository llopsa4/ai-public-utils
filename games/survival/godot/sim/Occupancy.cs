using System;
using System.Collections.Generic;

namespace CampFire.Sim;

/// <summary>
/// Port of src/sim/occupancy.ts: anyone standing still holds a tile of their own; walkers hold the tile they are walking
/// to. Spot pickers skip held tiles.
/// </summary>
public static class Occupancy
{
    /// <summary>The tile a person holds: a drafted person their post, a walker their goal, else where they stand.</summary>
    public static (int X, int Y) HeldTile(Person q)
    {
        if (q.Drafted && q.Post is (int, int) post) return post;
        if (q.Task.Target is (int, int) target) return target;
        return ((int)Js.Round(q.X), (int)Js.Round(q.Y));
    }

    /// <summary>Tile indices (y * size + x) held by everyone except <paramref name="exceptIds"/>, in people order.</summary>
    public static HashSet<int> HeldTiles(GameState s, params int[] exceptIds)
    {
        var held = new HashSet<int>();
        foreach (var q in s.People)
        {
            if (Array.IndexOf(exceptIds, q.Id) >= 0) continue;
            var (x, y) = HeldTile(q);
            held.Add(y * s.Map.Size + x);
        }
        return held;
    }

    public static bool IsHeld(GameState s, HashSet<int> held, (int X, int Y) t) => held.Contains(t.Y * s.Map.Size + t.X);

    /// <summary>The nearest walkable tile not in <paramref name="held"/> (ties: row order), or null when the map is full.</summary>
    public static (int X, int Y)? NearestFreeTile(GameState s, double fx, double fy, HashSet<int> held)
    {
        int n = s.Map.Size;
        (int X, int Y)? best = null;
        double bestD = double.PositiveInfinity;
        for (int y = 0; y < n; y++)
            for (int x = 0; x < n; x++)
            {
                if (held.Contains(y * n + x) || !People.Walkable(s, x, y)) continue;
                double d = Js.Hypot(x - fx, y - fy);
                if (d < bestD - 1e-9)
                {
                    bestD = d;
                    best = (x, y);
                }
            }
        return best;
    }

    /// <summary>`tile` when no one else holds it, else the nearest free tile beside it.</summary>
    public static (int X, int Y)? FreeTileAt(GameState s, Person p, (int X, int Y) tile)
    {
        var held = HeldTiles(s, p.Id);
        return IsHeld(s, held, tile) ? NearestFreeTile(s, tile.X, tile.Y, held) : tile;
    }
}
