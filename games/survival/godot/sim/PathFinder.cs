using System;
using System.Collections.Generic;

namespace CampFire.Sim;

/// <summary>
/// Port of <c>findGridPath</c> (src/sim/people.ts): A* on 8 neighbours, diagonals cost x1.4, no corner-cutting,
/// at most <c>maxExpanded</c> expanded nodes. Returns the tiles to walk through (without the start tile), or
/// null when there is no path. Starting on the target gives [target].
///
/// One algorithm, two ways to describe the grid: <see cref="FindGridPath"/> keeps the TypeScript signature
/// (<c>open(x, y)</c> and <c>tileCost(i)</c> delegates); <see cref="FindGridPathMasks"/> reads a walkable mask
/// and a cost array (GP3's <c>findPath</c> uses this one; the caller keeps the mask current).
/// </summary>
public static class PathFinder
{
    static readonly (int Dx, int Dy)[] Dirs = { (1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1) };

    interface IGrid
    {
        bool Open(int x, int y);
        double Cost(int i);
    }

    readonly struct DelegateGrid : IGrid
    {
        readonly Func<int, int, bool> _open;
        readonly Func<int, double> _cost;
        public DelegateGrid(Func<int, int, bool> open, Func<int, double> cost) { _open = open; _cost = cost; }
        public bool Open(int x, int y) => _open(x, y);
        public double Cost(int i) => _cost(i);
    }

    readonly struct MaskGrid : IGrid
    {
        readonly int _n;
        readonly byte[] _mask;
        readonly double[] _cost;
        public MaskGrid(int n, byte[] mask, double[] cost) { _n = n; _mask = mask; _cost = cost; }
        public bool Open(int x, int y) => _mask[y * _n + x] != 0;
        public double Cost(int i) => _cost[i];
    }

    public static (int X, int Y)[]? FindGridPath(int n, Func<int, int, bool> open, Func<int, double> tileCost,
        (double X, double Y) from, (int X, int Y) to, int maxExpanded)
        => Search(n, new DelegateGrid(open, tileCost), from, to, maxExpanded);

    public static (int X, int Y)[]? FindGridPathMasks(int n, byte[] openMask, double[] tileCost,
        (double X, double Y) from, (int X, int Y) to, int maxExpanded)
        => Search(n, new MaskGrid(n, openMask, tileCost), from, to, maxExpanded);

    static (int X, int Y)[]? Search<TGrid>(int n, TGrid grid, (double X, double Y) from, (int X, int Y) to, int maxExpanded)
        where TGrid : struct, IGrid
    {
        int sx = Math.Min(n - 1, Math.Max(0, (int)Js.Round(from.X)));
        int sy = Math.Min(n - 1, Math.Max(0, (int)Js.Round(from.Y)));
        int tx = to.X, ty = to.Y;
        if (!(tx >= 0 && ty >= 0 && tx < n && ty < n && grid.Open(tx, ty))) return null;
        if (sx == tx && sy == ty) return new[] { (tx, ty) };

        int size = n * n;
        var g = new double[size];
        Array.Fill(g, double.PositiveInfinity);
        var parent = new int[size];
        Array.Fill(parent, -1);
        var closed = new bool[size];
        // Binary min-heap on (f, tile index); the index breaks ties, as in the TypeScript.
        var hf = new double[256];
        var hi = new int[256];
        int hn = 0;

        void Push(double f, int idx)
        {
            if (hn == hf.Length)
            {
                Array.Resize(ref hf, hn * 2);
                Array.Resize(ref hi, hn * 2);
            }
            int k = hn++;
            hf[k] = f;
            hi[k] = idx;
            while (k > 0)
            {
                int up = (k - 1) >> 1;
                if (!(hf[k] < hf[up] || (hf[k] == hf[up] && hi[k] < hi[up]))) break;
                (hf[k], hf[up]) = (hf[up], hf[k]);
                (hi[k], hi[up]) = (hi[up], hi[k]);
                k = up;
            }
        }

        int Pop()
        {
            int top = hi[0];
            hn--;
            if (hn > 0)
            {
                hf[0] = hf[hn];
                hi[0] = hi[hn];
                int k = 0;
                while (true)
                {
                    int l = 2 * k + 1, rr = l + 1, m = k;
                    if (l < hn && (hf[l] < hf[m] || (hf[l] == hf[m] && hi[l] < hi[m]))) m = l;
                    if (rr < hn && (hf[rr] < hf[m] || (hf[rr] == hf[m] && hi[rr] < hi[m]))) m = rr;
                    if (m == k) break;
                    (hf[k], hf[m]) = (hf[m], hf[k]);
                    (hi[k], hi[m]) = (hi[m], hi[k]);
                    k = m;
                }
            }
            return top;
        }

        int start = sy * n + sx;
        int goal = ty * n + tx;
        g[start] = 0.0;
        {
            int hdx = Math.Abs(sx - tx), hdy = Math.Abs(sy - ty);
            Push(hdx + hdy - 0.6 * Math.Min(hdx, hdy), start);
        }
        int expanded = 0;
        while (hn > 0)
        {
            int cur = Pop();
            if (closed[cur]) continue;
            closed[cur] = true;
            if (cur == goal) break;
            expanded++;
            if (expanded > maxExpanded) return null;
            int cx = cur % n, cy = cur / n;
            foreach (var (dx, dy) in Dirs)
            {
                int nx = cx + dx, ny = cy + dy;
                if (nx < 0 || ny < 0 || nx >= n || ny >= n || !grid.Open(nx, ny)) continue;
                bool diagonal = dx != 0 && dy != 0;
                // cx + dx and cy + dy are inside the grid here, since nx and ny are.
                if (diagonal && (!grid.Open(nx, cy) || !grid.Open(cx, ny))) continue;
                int ni = ny * n + nx;
                if (closed[ni]) continue;
                double cost = g[cur] + grid.Cost(ni) * (diagonal ? 1.4 : 1.0);
                if (cost < g[ni])
                {
                    g[ni] = cost;
                    parent[ni] = cur;
                    int ex = Math.Abs(nx - tx), ey = Math.Abs(ny - ty);
                    Push(cost + (ex + ey - 0.6 * Math.Min(ex, ey)), ni);
                }
            }
        }
        if (!closed[goal]) return null;
        var path = new List<(int X, int Y)>();
        for (int i = goal; i != start; i = parent[i]) path.Add((i % n, i / n));
        path.Reverse();
        return path.ToArray();
    }
}
