using System;
using System.Collections.Generic;
using System.Linq;
using CampFire.Render;
using Godot;

namespace CampFire.Tools;

/// <summary>
/// GP9: shows every manifest key from its art, its grey stand-in or its exported placeholder, and checks that every frame the
/// manifest promises resolves to a picture.
/// <code>
///   godot --path godot res://tools/Viewer.tscn -- [--standins] [--zoom=1] [--page=0] [--key=&lt;key&gt;] [--family=0|1]
///                                                  [--y=&lt;scroll px&gt;] [--shot=&lt;file.png&gt;] [--layout=&lt;file.json&gt;] [--nolabels]
///   godot --headless --path godot res://tools/Viewer.tscn -- --check [--standins] [--verbose]
/// </code>
/// With no key: an overview, one cell per manifest key (its first frame, at its drawing scale: art 0.5, placeholder 1) in
/// manifest order; PageUp / PageDown flip the screens, Esc quits. With <c>--key</c>: the sheet of one key, every animation
/// (a row) in every facing (a column) playing, or every state, season and frame laid out. <c>--shot</c> saves the window
/// to a PNG after a few frames and quits (needs a window: not headless). <c>--check</c> runs headless, prints how many keys
/// draw from art, stand-ins or placeholders and lists those with no picture; exit 1 when a frame that must exist does not.
/// </summary>
public partial class Viewer : Node2D
{
    const int Gap = 10;
    const int LabelH = 14;
    const int MinCell = 92;

    readonly Dictionary<string, string> _args = new();
    readonly List<AnimCell> _anim = new();
    Color[] _family = Array.Empty<Color>();
    float _zoom = 1;
    string? _shot;
    int _framesLeft = 4;
    ulong _t0;

    sealed class AnimCell
    {
        public string Key = "", Anim = "", Facing = "";
        public Sprite2D Base = null!;
        public Sprite2D? Cloth;
    }

    public override void _Ready()
    {
        foreach (var a in OS.GetCmdlineUserArgs())
        {
            var kv = a.TrimStart('-').Split('=', 2);
            _args[kv[0]] = kv.Length > 1 ? kv[1] : "1";
        }
        Atlas.ReadArgs();
        Atlas.Load();
        if (_args.ContainsKey("check"))
        {
            GetTree().Quit(Check(_args.ContainsKey("verbose")));
            return;
        }
        _family = Sim.Data.Load("map").GetProperty("start").GetProperty("familyColors").EnumerateArray()
            .Select(e => new Color(e.GetString()!)).ToArray();
        _zoom = _args.TryGetValue("zoom", out var z) ? float.Parse(z, System.Globalization.CultureInfo.InvariantCulture) : 1f;
        _shot = _args.GetValueOrDefault("shot");
        _labels = !_args.ContainsKey("nolabels");
        if (_args.TryGetValue("y", out var sy)) _scrollY = -float.Parse(sy, System.Globalization.CultureInfo.InvariantCulture);
        RenderingServer.SetDefaultClearColor(new Color(0.17f, 0.165f, 0.14f));
        Build();
        _t0 = Time.GetTicksMsec();
        GD.Print($"viewer: {Atlas.FrameCount} atlas frames in {Atlas.Groups.Count} groups{(Atlas.Standins ? " (stand-ins)" : "")}, window {GetWindow().Size}");
    }

    int _page;
    float _scrollY;
    readonly List<object> _layout = new();
    bool _labels = true;

    void Build()
    {
        foreach (var c in GetChildren()) c.QueueFree();
        _anim.Clear();
        Scale = new Vector2(_zoom, _zoom);
        Position = new Vector2(0, _scrollY);
        if (_args.TryGetValue("key", out var key)) KeySheet(key);
        else
        {
            if (_args.TryGetValue("page", out var p)) _page = int.Parse(p);
            Overview();
        }
    }

    // ---- overview ----

    /// <summary>One entry of the overview: a key, its cell size and where it goes.</summary>
    record Cell(string Key, ArtPick Pick, float W, float H, Vector2 Pos, int Page);

    void Overview()
    {
        var size = GetViewportRect().Size / _zoom;
        var cells = new List<Cell>();
        float x = Gap, y = Gap, rowH = 0;
        int page = 0;
        foreach (var key in Manifest.All.Keys)
        {
            var pick = Art.Pick(key);
            var cell = Manifest.Entry(key).Cell ?? new[] { 32, 32 };
            // The drawn size: the cell for art, the texture for a placeholder.
            var drawn = pick.Texture == null ? new Vector2(MinCell, 24) : pick.Texture.GetSize() * pick.Scale;
            float w = Math.Max(drawn.X, MinCell), h = drawn.Y + LabelH;
            if (x + w + Gap > size.X) { x = Gap; y += rowH + Gap; rowH = 0; }
            if (y + h + Gap > size.Y && rowH > 0 || y + h + Gap > size.Y && x > Gap)
            {
                page++;
                x = Gap; y = Gap; rowH = 0;
            }
            cells.Add(new Cell(key, pick, w, h, new Vector2(x, y), page));
            x += w + Gap;
            rowH = Math.Max(rowH, h);
            _ = cell;
        }
        int pages = page + 1;
        _page = Math.Clamp(_page, 0, pages - 1);
        foreach (var c in cells.Where(c => c.Page == _page))
        {
            var drawn = c.Pick.Texture == null ? new Vector2(MinCell, 24) : c.Pick.Texture.GetSize() * c.Pick.Scale;
            var top = c.Pos + new Vector2((c.W - drawn.X) / 2, 0);
            AddKey(c.Key, c.Pick, top + c.Pick.Origin * c.Pick.Scale);
            Label(c.Key + (c.Pick.FromAtlas ? "" : c.Pick.Texture == null ? "  (none)" : "  (placeholder)"), c.Pos + new Vector2(0, c.H - LabelH + 1), c.W);
        }
        Label($"page {_page + 1} / {pages}   {(Atlas.Standins ? "stand-ins   " : "")}PageUp / PageDown", new Vector2(Gap, size.Y - 14), size.X);
    }

    /// <summary>Adds a key's picture at an origin: an atlas frame with a tinted cloth layer for people, else its placeholder.</summary>
    void AddKey(string key, ArtPick pick, Vector2 at, bool second = false)
    {
        if (pick.Texture == null)
        {
            var box = new ColorRect { Color = new Color(0.55f, 0.15f, 0.15f, 0.8f), Position = at - new Vector2(MinCell / 2f, 0), Size = new Vector2(MinCell, 24) };
            AddChild(box);
            return;
        }
        var e = Manifest.Entry(key);
        var s = Sprite(pick, at);
        _layout.Add(new { key, x = at.X * _zoom, y = at.Y * _zoom, art = pick.FromAtlas, family = FamilyIndex() });
        if (pick.FromAtlas && e.Layers.Contains("cloth") && e.Anims != null)
        {
            string frame = Frames.DefaultFrame(key);
            var cloth = Art.Pick(key, frame.Replace("/base/", "/cloth/"));
            if (cloth.Texture != null) Sprite(cloth, at).Modulate = _family[Math.Min(FamilyIndex(), _family.Length - 1)];
        }
        _ = s;
        _ = second;
    }

    int FamilyIndex() => _args.TryGetValue("family", out var f) ? int.Parse(f) : 0;

    Sprite2D Sprite(ArtPick pick, Vector2 at)
    {
        var s = new Sprite2D { Texture = pick.Texture, Centered = false, Position = at, Offset = pick.Offset, Scale = new Vector2(pick.Scale, pick.Scale) };
        AddChild(s);
        return s;
    }

    void Label(string text, Vector2 at, float width)
    {
        if (!_labels) return;
        var l = new Label { Text = text, Position = at, Size = new Vector2(width, LabelH), ClipText = true };
        l.AddThemeFontSizeOverride("font_size", 10);
        l.AddThemeColorOverride("font_color", new Color(0.9f, 0.83f, 0.64f));
        AddChild(l);
    }

    // ---- one key ----

    void KeySheet(string key)
    {
        var e = Manifest.Entry(key);
        float y = Gap;
        string note = e.Status == "final" ? "final art" : e.Placeholder != null ? "placeholder (code drawing)" : "no art yet";
        Label($"{key}   atlas {e.Atlas}   cell {e.Cell?[0]}x{e.Cell?[1]}   anchor {e.Anchor?[0]},{e.Anchor?[1]}   {note}{(Atlas.Standins ? "   (stand-ins)" : "")}", new Vector2(Gap, y), 1800);
        y += LabelH + Gap;
        if (!Art.FromAtlas(key))
        {
            var pick = Art.Pick(key);
            AddKey(key, pick, new Vector2(Gap, y) + pick.Origin * pick.Scale);
            if (e.Facings == 8 && Atlas.Placeholder(key, true) is { } b)
            {
                var second = Art.Pick(key, null, true);
                AddKey(key, second, new Vector2(Gap + 60, y) + second.Origin * second.Scale);
            }
            return;
        }
        var frames = Frames.Expected(key).Where(f => f.Layer != "cloth").ToList();
        var rows = new Dictionary<string, List<ExpectedFrame>>();
        foreach (var f in frames)
        {
            string rest = f.Name.Length > key.Length ? f.Name[(key.Length + 1)..] : "";
            string row = e.Facings == 8 ? rest.Split('/')[1] : rest.Contains('/') ? rest[..rest.IndexOf('/')] : "";
            if (!rows.TryGetValue(row, out var list)) rows[row] = list = new List<ExpectedFrame>();
            list.Add(f);
        }
        foreach (var (row, list) in rows)
        {
            float x = Gap + 70, rowH = 0;
            Label(row, new Vector2(Gap, y + 4), 66);
            // An 8-facing row plays its animation, one cell per facing; any other row shows every frame side by side.
            IEnumerable<ExpectedFrame> shown = e.Facings == 8 ? list.Where(f => f.Name.EndsWith("/00")) : list;
            foreach (var f in shown)
            {
                var pick = Art.Pick(key, f.Name);
                if (pick.Texture == null) continue;
                var drawn = pick.Texture.GetSize() * pick.Scale;
                var at = new Vector2(x, y) + pick.Origin * pick.Scale;
                var s = Sprite(pick, at);
                if (e.Facings == 8)
                {
                    var parts = f.Name.Split('/');
                    var cell = new AnimCell { Key = key, Anim = parts[2], Facing = parts[3], Base = s };
                    if (e.Layers.Contains("cloth"))
                    {
                        var cl = Art.Pick(key, f.Name.Replace("/base/", "/cloth/"));
                        cell.Cloth = Sprite(cl, at);
                        cell.Cloth.Modulate = _family[Math.Min(FamilyIndex(), _family.Length - 1)];
                    }
                    _anim.Add(cell);
                }
                x += drawn.X + Gap;
                rowH = Math.Max(rowH, drawn.Y);
                if (x > GetViewportRect().Size.X / _zoom - drawn.X && !(e.Facings == 8))
                {
                    x = Gap + 70;
                    y += rowH + Gap;
                    rowH = 0;
                }
            }
            y += rowH + Gap;
        }
    }

    public override void _Process(double delta)
    {
        if (_anim.Count > 0)
        {
            double ms = Time.GetTicksMsec() - _t0;
            foreach (var c in _anim)
            {
                int n = PersonArt.FrameAt(c.Key, c.Anim, ms);
                c.Base.Texture = Atlas.Frame(Manifest.Entry(c.Key).Atlas!, PersonArt.PersonFrame(c.Key, "base", c.Anim, c.Facing, n)) ?? c.Base.Texture;
                if (c.Cloth != null)
                    c.Cloth.Texture = Atlas.Frame(Manifest.Entry(c.Key).Atlas!, PersonArt.PersonFrame(c.Key, "cloth", c.Anim, c.Facing, n)) ?? c.Cloth.Texture;
            }
        }
        if (_shot != null && --_framesLeft == 0) Capture();
    }

    void Capture()
    {
        var path = _shot!;
        _shot = null;
        GetViewport().GetTexture().GetImage().SavePng(path);
        GD.Print($"viewer: saved {path}");
        if (_args.TryGetValue("layout", out var lay))
            System.IO.File.WriteAllText(lay, System.Text.Json.JsonSerializer.Serialize(_layout));
        GetTree().Quit();
    }

    public override void _UnhandledInput(InputEvent ev)
    {
        // A key sheet taller than the window scrolls with the wheel or Up / Down.
        if (ev is InputEventMouseButton { Pressed: true } m && m.ButtonIndex is MouseButton.WheelUp or MouseButton.WheelDown)
        {
            Position += new Vector2(0, m.ButtonIndex == MouseButton.WheelUp ? 60 : -60);
            return;
        }
        if (ev is not InputEventKey { Pressed: true } k) return;
        if (k.Keycode == Key.Down) Position += new Vector2(0, -60);
        if (k.Keycode == Key.Up) Position += new Vector2(0, 60);
        if (k.Keycode == Key.Escape) GetTree().Quit();
        else if (k.Keycode == Key.Pagedown && !_args.ContainsKey("key")) { _page++; Build(); }
        else if (k.Keycode == Key.Pageup && !_args.ContainsKey("key")) { _page = Math.Max(0, _page - 1); Build(); }
    }

    // ---- check ----

    /// <summary>Headless: every key resolves to art, a stand-in or a placeholder, and every promised frame exists at its cell size.</summary>
    public static int Check(bool verbose)
    {
        int art = 0, placeholder = 0, none = 0, frames = 0, bad = 0;
        var noPicture = new List<string>();
        foreach (var (key, e) in Manifest.All)
        {
            if (e.Legacy == true) continue;
            bool atlasKey = e.Status == "final" || Atlas.Standins;
            if (atlasKey && e.Atlas != null)
            {
                var missing = new List<string>();
                int sized = 0;
                foreach (var f in Frames.Expected(key))
                {
                    frames++;
                    var tex = Atlas.Frame(e.Atlas, f.Name);
                    if (tex == null) { missing.Add(f.Name); continue; }
                    var s = tex.GetSize();
                    if ((int)s.X != f.Size[0] || (int)s.Y != f.Size[1]) sized++;
                }
                if (missing.Count == 0 && sized == 0) { art++; if (verbose) GD.Print($"art         {key}"); continue; }
                // A key that is final must have every frame; a stand-in set may lack keys (it is dev tooling), reported as none.
                if (e.Status == "final" || Atlas.Standins)
                {
                    GD.PrintErr($"{(e.Status == "final" ? "BAD" : "gap")}  {key}: {missing.Count} frames missing, {sized} with the wrong size (first: {missing.FirstOrDefault()})");
                    if (e.Status == "final") bad++;
                    if (Atlas.Standins && e.Status != "final") { none++; noPicture.Add(key); }
                    continue;
                }
            }
            var ph = Atlas.Placeholder(key);
            if (ph != null)
            {
                var want = e.Placeholder!.Size;
                if ((int)ph.GetWidth() != want[0] || (int)ph.GetHeight() != want[1])
                {
                    GD.PrintErr($"BAD  {key}: placeholder PNG is {ph.GetWidth()}x{ph.GetHeight()}, the manifest says {want[0]}x{want[1]}");
                    bad++;
                }
                placeholder++;
                if (verbose) GD.Print($"placeholder {key}");
            }
            else
            {
                none++;
                noPicture.Add(key);
                if (verbose) GD.Print($"none        {key}");
            }
        }
        GD.Print($"viewer --check{(Atlas.Standins ? " --standins" : "")}: {Manifest.All.Count(k => k.Value.Legacy != true)} keys: {art} from atlas, {placeholder} from placeholder, {none} with no picture; {frames} atlas frames checked, {bad} bad");
        if (noPicture.Count > 0) GD.Print($"no picture: {string.Join(", ", noPicture)}");
        return bad == 0 ? 0 : 1;
    }
}
