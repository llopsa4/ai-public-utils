using System;
using System.Collections.Generic;
using System.Linq;
using CampFire.Render;
using CampFire.Sim;
using Godot;

namespace CampFire.Views;

/// <summary>
/// The ground and what grows on it (src/render/terrainView.ts; art/SPEC.md sections 6 and 7): a ground tile per map tile (a
/// bank where grass meets water), spill overlays where forest or berry ground meets grass, trees, a stump where one was
/// felled, bushes on berry tiles and a few rocks and tufts. All of it follows the season.
/// <para>
/// The ground is kept in 16 x 16-tile chunks (a chunk is one <see cref="Node2D"/> that keeps its draw commands: the
/// picture of every tile and its spills, drawn once and re-recorded only when a tile or the season changes), and
/// what stands on it (trees, bushes, props, stumps) is a sprite in <c>standing</c>, the world's y-sorted layer, ordered by
/// its foot like the people and buildings. What is off screen is hidden each frame (<see cref="Cull"/>).
/// </para>
/// <para>
/// A key with no art yet keeps its code placeholder (the ground tiles and the trees) or is left out (banks, spills, stumps,
/// bushes, rocks, tufts), so the game looks as before without art.
/// </para>
/// </summary>
public partial class TerrainView : Node2D
{
    /// <summary>World pixels kept visible beyond the camera: a tree's height, a tile's width, and a frame or two of panning.</summary>
    public const float CullMargin = 256;
    /// <summary>Ground tiles per chunk side.</summary>
    public const int Chunk = 16;
    /// <summary>Ground tiles are drawn this much larger than their diamond so neighbours overlap and no seam is left between them.</summary>
    const float SeamGrow = 1 + 2f / Iso.TileW;

    /// <summary>One picture a chunk draws: a texture, the rectangle it covers (world pixels) and its tint.</summary>
    readonly record struct Piece(Texture2D? Tex, Rect2 Rect, Color Mod);

    /// <summary>A sprite standing on a tile and the key and variant it shows.</summary>
    sealed class Standing
    {
        public Sprite2D Img = null!;
        public string Key = "";
        public int Variant;
    }

    /// <summary>A square of ground tiles drawn together. It keeps no texture of its own: it re-records its pieces when dirty.</summary>
    sealed partial class ChunkNode : Node2D
    {
        public float Left, Top, Right, Bottom;
        public readonly List<int> Tiles = new();
        public TerrainView Owner = null!;

        public override void _Draw() => Owner.Paint(this);
    }

    readonly int _size;
    readonly long _seed;
    readonly Node2D _standing;
    readonly Piece[] _ground;
    readonly string?[] _groundFrame;
    readonly Dictionary<int, List<Piece>> _spills = new();
    readonly List<ChunkNode> _chunks = new();
    readonly ChunkNode[] _chunkOf;
    readonly Dictionary<int, Standing> _trees = new(), _stumps = new(), _bushes = new(), _props = new();
    readonly HashSet<int> _seenBuildings = new();
    string _season;
    bool _made;
    string _culledView = "";

    /// <summary>The map's size, for the viewers that frame it.</summary>
    public int Size => _size;

    /// <summary>
    /// Builds the whole ground and every standing sprite of a state's map. <paramref name="standing"/> is the world's y-sorted
    /// layer: the trees, bushes and props are its children (this node itself holds only the chunks, below everything).
    /// </summary>
    public TerrainView(GameState state, Node2D standing)
    {
        Name = "Terrain";
        _standing = standing;
        _size = state.Map.Size;
        _seed = state.Map.Seed;
        _season = Seasons.SeasonAt(state.Tick);
        _ground = new Piece[_size * _size];
        _groundFrame = new string?[_size * _size];
        _chunkOf = new ChunkNode[_size * _size];
        MakeChunks();
        foreach (var b in state.Buildings) _seenBuildings.Add(b.Id);
        var covered = new HashSet<int>();
        foreach (var b in state.Buildings)
            foreach (var (fx, fy) in State.FootprintOf(b.Type, b.X, b.Y)) covered.Add(fy * _size + fx);
        var grid = Grid.Of(state.Map);
        for (int y = 0; y < _size; y++)
        {
            for (int x = 0; x < _size; x++)
            {
                int i = y * _size + x;
                SkinGround(grid, x, y);
                string type = state.Map.Tiles[i];
                if (type == "forest") AddTree(grid, x, y);
                else if (type == "berry") AddBush(x, y);
                else if (!covered.Contains(i)) AddProp(grid, x, y);
            }
        }
        foreach (var c in _chunks) c.QueueRedraw();
    }

    void MakeChunks()
    {
        const float hw = Iso.TileW / 2f, hh = Iso.TileH / 2f;
        for (int y0 = 0; y0 < _size; y0 += Chunk)
        {
            for (int x0 = 0; x0 < _size; x0 += Chunk)
            {
                int x1 = Math.Min(_size, x0 + Chunk) - 1;
                int y1 = Math.Min(_size, y0 + Chunk) - 1;
                var c = new ChunkNode
                {
                    Owner = this,
                    Name = $"Chunk{x0 / Chunk}_{y0 / Chunk}",
                    Left = (x0 - y1) * hw + _size * hw - hw,
                    Top = (x0 + y0) * hh + Iso.TileH - hh,
                    Right = (x1 - y0) * hw + _size * hw + hw,
                    Bottom = (x1 + y1) * hh + Iso.TileH + hh,
                };
                AddChild(c);
                _chunks.Add(c);
                for (int y = y0; y <= y1; y++)
                {
                    for (int x = x0; x <= x1; x++)
                    {
                        c.Tiles.Add(y * _size + x);
                        _chunkOf[y * _size + x] = c;
                    }
                }
            }
        }
    }

    /// <summary>Draws a chunk: the ground and bank piece of every tile first, then the spills over them.</summary>
    void Paint(ChunkNode c)
    {
        foreach (int i in c.Tiles)
        {
            var p = _ground[i];
            if (p.Tex != null) c.DrawTextureRect(p.Tex, p.Rect, false, p.Mod);
        }
        foreach (int i in c.Tiles)
        {
            if (!_spills.TryGetValue(i, out var list)) continue;
            foreach (var p in list) c.DrawTextureRect(p.Tex!, p.Rect, false, p.Mod);
        }
    }

    /// <summary>Per frame: a new season re-skins everything; a new building clears the props under it.</summary>
    public void Update(GameState state)
    {
        string season = Seasons.SeasonAt(state.Tick);
        if (season != _season)
        {
            _season = season;
            ReskinAll(state.Map);
        }
        foreach (var b in state.Buildings)
        {
            if (!_seenBuildings.Add(b.Id)) continue;
            foreach (var (fx, fy) in State.FootprintOf(b.Type, b.X, b.Y)) Drop(_props, fy * _size + fx);
        }
    }

    /// <summary>
    /// Per frame: only what is near the camera is visible. <paramref name="view"/> is the camera's world rectangle; the margin
    /// covers a tall tree or a tile's own size.
    /// </summary>
    public void Cull(Rect2 view)
    {
        // A pass costs little, but it is skipped while the camera has not moved a pixel and nothing new was made.
        string where = $"{Math.Round(view.Position.X)},{Math.Round(view.Position.Y)},{Math.Round(view.Size.X)},{Math.Round(view.Size.Y)}";
        if (where == _culledView && !_made) return;
        _culledView = where;
        _made = false;
        float left = view.Position.X - CullMargin, right = view.End.X + CullMargin;
        float top = view.Position.Y - CullMargin, bottom = view.End.Y + CullMargin;
        foreach (var c in _chunks)
        {
            bool on = c.Right >= left && c.Left <= right && c.Bottom >= top && c.Top <= bottom;
            if (c.Visible != on) c.Visible = on;
        }
        foreach (var group in new[] { _trees, _stumps, _bushes, _props })
        {
            foreach (var s in group.Values)
            {
                var p = s.Img.Position;
                bool on = p.X >= left && p.X <= right && p.Y >= top && p.Y <= bottom;
                if (s.Img.Visible != on) s.Img.Visible = on;
            }
        }
    }

    /// <summary>The map changed (a felled tree): the tree goes, a stump stays, and the tile and its neighbours are redrawn.</summary>
    public void Refresh(GameState state)
    {
        var grid = Grid.Of(state.Map);
        foreach (int i in _trees.Keys.ToList())
        {
            if (state.Map.Tiles[i] == "forest") continue;
            _trees[i].Img.QueueFree();
            _trees.Remove(i);
            AddStump(i % _size, i / _size);
            foreach (var (dx, dy) in new[] { (0, 0), (0, -1), (1, 0), (0, 1), (-1, 0) })
            {
                int x = i % _size + dx, y = i / _size + dy;
                if (x >= 0 && y >= 0 && x < _size && y < _size) SkinGround(grid, x, y);
            }
        }
    }

    /// <summary>The frame a tile's ground piece shows now (null for a tile that does not exist), for the tests and debugging.</summary>
    public string? GroundFrame(int x, int y) =>
        x < 0 || y < 0 || x >= _size || y >= _size ? null : _groundFrame[y * _size + x];

    /// <summary>Counts of what is drawn, for the debug hook and the checks.</summary>
    public (int Ground, int Spills, int Trees, int Stumps, int Bushes, int Props, int Chunks, int ChunksShown) Counts() =>
        (_ground.Length, _spills.Values.Sum(l => l.Count), _trees.Count, _stumps.Count, _bushes.Count, _props.Count,
         _chunks.Count, _chunks.Count(c => c.Visible));

    /// <summary>The standing sprite of a group on a tile (the checks read its key and frame), or null.</summary>
    public (string Key, int Variant, Vector2 At)? StandingAt(string group, int x, int y)
    {
        var map = group switch { "tree" => _trees, "stump" => _stumps, "bush" => _bushes, _ => _props };
        return map.TryGetValue(y * _size + x, out var s) ? (s.Key, s.Variant, s.Img.Position) : null;
    }

    void ReskinAll(GameMap map)
    {
        var grid = Grid.Of(map);
        for (int y = 0; y < _size; y++)
            for (int x = 0; x < _size; x++) SkinGround(grid, x, y);
        foreach (var group in new[] { _trees, _stumps, _bushes, _props })
            foreach (var s in group.Values) Art.Apply(s.Img, s.Key, Terrain.SeasonFrame(s.Key, _season, s.Variant));
    }

    /// <summary>The piece a key's frame draws at a tile centre, scaled by <paramref name="grow"/> about the anchor.</summary>
    Piece PieceOf(string key, string frame, Pt at, float grow, Color mod)
    {
        var pick = Art.Pick(key, frame);
        if (pick.Texture == null) return new Piece(null, default, mod);
        float scale = pick.Scale * grow;
        var size = pick.Texture.GetSize() * scale;
        var pos = new Vector2((float)at.X, (float)at.Y) - pick.Origin * scale;
        return new Piece(pick.Texture, new Rect2(pos, size), mod);
    }

    /// <summary>Sets the ground piece of one tile (its bank, else its tile variant) and its spill overlays.</summary>
    void SkinGround(Grid grid, int x, int y)
    {
        int i = y * _size + x;
        var art = Terrain.BankArt(grid, x, y, _season);
        if (art is { } bank && !Art.FromAtlas(bank.Key, bank.Frame)) art = null; // no bank art yet: the plain grass tile
        var a = art ?? Terrain.GroundArt(grid, _seed, x, y, _season);
        var w = Iso.TileToWorld(x, y, _size);
        // A hard-edged diamond drawn at half size has half-transparent edge pixels, and the chunk under it is empty, so every shared edge
        // would show a faint dark seam when the view is magnified. Each ground tile overlaps its neighbours by a pixel instead.
        var mod = Colors.White;
        if (Manifest.Entry(a.Key).Status == "placeholder")
        {
            // A placeholder tile gets a little brightness noise so the flat colour is not a grid (final art needs none).
            float v = (0xff - (int)Math.Floor(Terrain.Hash01(x, y, 1) * 22)) / 255f;
            mod = new Color(v, v, v);
        }
        _ground[i] = PieceOf(a.Key, a.Frame, w, SeamGrow, mod);
        _groundFrame[i] = a.Frame;

        _spills.Remove(i);
        var made = new List<Piece>();
        foreach (var sp in Terrain.SpillsOf(grid, x, y))
        {
            string frame = Terrain.SeasonFrame(sp.Key, _season, sp.Edge);
            if (!Art.FromAtlas(sp.Key, frame)) continue; // spills have no placeholder
            made.Add(PieceOf(sp.Key, frame, w, 1, Colors.White));
        }
        if (made.Count > 0) _spills[i] = made;
        _chunkOf[i].QueueRedraw();
    }

    /// <summary>A standing sprite on a tile, jittered a little, ordered by its foot; nothing when its art does not exist yet.</summary>
    void Stand(Dictionary<int, Standing> group, string key, int variant, int x, int y, double dx, double dy, bool placeholder)
    {
        string frame = Terrain.SeasonFrame(key, _season, variant);
        if (!placeholder && !Art.FromAtlas(key, frame)) return;
        var w = Iso.TileToWorld(x, y, _size);
        var img = Art.SpriteFor(key, new Vector2((float)(w.X + dx), (float)(w.Y + dy)), frame);
        _standing.AddChild(img);
        group[y * _size + x] = new Standing { Img = img, Key = key, Variant = variant };
        _made = true;
    }

    void AddTree(Grid g, int x, int y)
    {
        double jx = (Terrain.Hash01(x, y, 2) - 0.5) * 16;
        double jy = (Terrain.Hash01(x, y, 3) - 0.5) * 6;
        // Trees keep a code placeholder, so they are always drawn.
        Stand(_trees, Terrain.TreeKey(g, _seed, x, y), Terrain.TreeVariant(_seed, x, y), x, y, jx, 8 + jy, true);
    }

    void AddStump(int x, int y)
    {
        double jx = (Terrain.Hash01(x, y, 2) - 0.5) * 16;
        double jy = (Terrain.Hash01(x, y, 3) - 0.5) * 6;
        Stand(_stumps, "stump_tree", 0, x, y, jx, 8 + jy, false);
    }

    void AddBush(int x, int y)
    {
        double jx = (Terrain.Hash01(x, y, 4) - 0.5) * 10;
        double jy = (Terrain.Hash01(x, y, 5) - 0.5) * 4;
        Stand(_bushes, Terrain.BushKey(_seed, x, y), Terrain.BushVariant(_seed, x, y), x, y, jx, 6 + jy, false);
    }

    void AddProp(Grid g, int x, int y)
    {
        if (Terrain.PropOf(g, _seed, x, y) is not { } prop) return;
        double jx = (Terrain.Hash01(x, y, 6) - 0.5) * 24;
        double jy = (Terrain.Hash01(x, y, 7) - 0.5) * 8;
        Stand(_props, prop.Key, prop.Variant, x, y, jx, 8 + jy, false);
    }

    static void Drop(Dictionary<int, Standing> group, int i)
    {
        if (!group.Remove(i, out var s)) return;
        s.Img.QueueFree();
    }
}
