using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text.Json;
using CampFire.Render;
using CampFire.Sim;
using CampFire.Views;
using Godot;

namespace CampFire.Tools;

/// <summary>
/// A camp to look at: a new game plus a few edits, written as JSON so the Phaser build can be set up the same way
/// (<c>scripts/parity/phaser-shot.ts</c> reads the same files). Fields, all optional:
/// <code>
/// { "seed": 1, "season": "winter", "tick": 0,
///   "add":   [ { "type": "tipi", "x": 38, "y": 50, "built": 0.5 }, { "type": "fire_pit", "x": 40, "y": 40 } ],   // no "built" = finished
///   "store": 1.0,            // every store resource at this share of its capacity
///   "hover": "store",        // the pointer rests on the first finished store
///   "fell":  12,             // the 12 forest tiles nearest the camp are felled (ties: lower tile index)
///   "at":    "camp",         // "camp" (the fire) or [tileX, tileY]
///   "zoom":  1 }
/// </code>
/// People, animals and enemies are not drawn by GP10's views, so a camp to compare has none (Phaser's side clears them too).
/// </summary>
public sealed class Scenario
{
    public long Seed;
    public string? Season;
    public int? StartTick;
    public List<(string Type, int X, int Y, double? Built)> Add = new();
    public double? Store;
    public bool Hover;
    public int Fell;
    public (double X, double Y)? At;
    public double Zoom = 1;

    public static Scenario Read(string path)
    {
        using var doc = JsonDocument.Parse(File.ReadAllText(path));
        var r = doc.RootElement;
        var s = new Scenario { Seed = Data.Load("map").GetProperty("start").GetProperty("seed").GetInt64() };
        if (r.TryGetProperty("seed", out var seed)) s.Seed = seed.GetInt64();
        if (r.TryGetProperty("season", out var season)) s.Season = season.GetString();
        if (r.TryGetProperty("tick", out var tick)) s.StartTick = tick.GetInt32();
        if (r.TryGetProperty("add", out var add))
            foreach (var a in add.EnumerateArray())
                s.Add.Add((a.GetProperty("type").GetString()!, a.GetProperty("x").GetInt32(), a.GetProperty("y").GetInt32(),
                           a.TryGetProperty("built", out var b) ? b.GetDouble() : null));
        if (r.TryGetProperty("store", out var store)) s.Store = store.GetDouble();
        if (r.TryGetProperty("hover", out var hover)) s.Hover = hover.GetString() == "store";
        if (r.TryGetProperty("fell", out var fell)) s.Fell = fell.GetInt32();
        if (r.TryGetProperty("zoom", out var zoom)) s.Zoom = zoom.GetDouble();
        if (r.TryGetProperty("at", out var at) && at.ValueKind == JsonValueKind.Array) s.At = (at[0].GetDouble(), at[1].GetDouble());
        return s;
    }

    /// <summary>The state the scenario describes (a new game, then its edits).</summary>
    public GameState Build()
    {
        var s = Tick.NewGame(Seed);
        if (Season != null)
        {
            var order = Data.Load("seasons").GetProperty("order").EnumerateArray().Select(e => e.GetString()!).ToList();
            s.Tick = order.IndexOf(Season) * Data.Load("seasons").GetProperty("ticksPerSeason").GetInt32();
        }
        if (StartTick != null) s.Tick = StartTick.Value;
        foreach (var (type, x, y, built) in Add)
        {
            var b = State.AddBuilding(s, type, x, y, built == null);
            if (built != null)
            {
                double points = Defs.Cur.Types[type].BuildPoints;
                b.Built = built.Value * (points > 0 ? points : 1);
            }
        }
        if (Store is { } share)
            foreach (var res in Stores.Resources) s.Store[res] = share * State.StoreCap(s, res);
        // The people, wild herds and enemies are GP11 and GP12; nothing here draws them.
        s.People.Clear();
        s.Animals?.Clear();
        s.Enemies.Clear();
        s.Paused = true;
        return s;
    }

    /// <summary>
    /// Fells the forest tiles nearest the camp. Called after the views exist, so the terrain view sees the trees fall and leaves
    /// stumps (as Phaser's capture does); it bumps the map version, which the viewer answers with a refresh.
    /// </summary>
    public void ApplyFell(GameState s)
    {
        if (Fell <= 0) return;
        var (cx, cy) = s.Map.CampCentre();
        var forest = Enumerable.Range(0, s.Map.Tiles.Count).Where(i => s.Map.Tiles[i] == "forest")
            .OrderBy(i => Math.Pow(i % s.Map.Size - cx, 2) + Math.Pow(i / s.Map.Size - cy, 2)).ThenBy(i => i).Take(Fell).ToList();
        foreach (int i in forest) s.Map.Tiles[i] = "grass";
        s.MapVersion++;
    }

    /// <summary>The camera centre in world pixels: the fire's footprint centre, or the given tile.</summary>
    public Vector2 Centre(GameState s)
    {
        var (cx, cy) = s.Map.CampCentre();
        (double X, double Y) t = At ?? (cx - 0.5, cy - 0.5);
        var w = Iso.TileToWorld(t.X, t.Y, s.Map.Size);
        return new Vector2((float)w.X, (float)w.Y);
    }

    /// <summary>Where the pointer rests: the middle of the first finished store (its footprint centre), or null.</summary>
    public static Vector2? StorePoint(GameState s)
    {
        var b = s.Buildings.FirstOrDefault(x => x.Type == "store" && x.Done);
        if (b == null) return null;
        var (w, h) = Defs.Cur.Types["store"].Size;
        var at = Iso.TileToWorld(b.X + (w - 1) / 2.0, b.Y + (h - 1) / 2.0, s.Map.Size);
        return new Vector2((float)at.X, (float)at.Y);
    }
}

/// <summary>
/// GP10: the world as the Godot views draw it: the ground, trees, bushes, props, buildings and the open store.
/// <code>
///   godot --path godot res://tools/WorldViewer.tscn -- [--scenario=&lt;file.json&gt;] [--zoom=1] [--at=&lt;tileX&gt;,&lt;tileY&gt;]
///                                                      [--season=winter] [--standins] [--shot=&lt;file.png&gt;]
/// </code>
/// WASD or the arrow keys pan, the wheel zooms, the pointer over a finished store opens it, Esc quits. <c>--shot</c> saves the
/// window to a PNG after a few frames and quits (needs a window, not headless). With no scenario: the start camp.
/// </summary>
public partial class WorldViewer : Node2D
{
    readonly Dictionary<string, string> _args = new();
    GameState _state = null!;
    Scenario _scenario = new();
    TerrainView _terrain = null!;
    BuildingsView _buildings = null!;
    StoreHover _stores = new();
    Camera2D _camera = null!;
    string? _shot;
    int _framesLeft = 6;
    int _seenMapVersion;
    Vector2? _forcedPointer;

    public override void _Ready()
    {
        foreach (var a in OS.GetCmdlineUserArgs())
        {
            var kv = a.TrimStart('-').Split('=', 2);
            _args[kv[0]] = kv.Length > 1 ? kv[1] : "1";
        }
        Atlas.ReadArgs();
        Atlas.Load();
        _scenario = _args.TryGetValue("scenario", out var path) ? Scenario.Read(path) : new Scenario { Seed = Data.Load("map").GetProperty("start").GetProperty("seed").GetInt64() };
        if (_args.TryGetValue("season", out var season)) _scenario.Season = season;
        if (_args.TryGetValue("zoom", out var z)) _scenario.Zoom = double.Parse(z, CultureInfo.InvariantCulture);
        if (_args.TryGetValue("at", out var at))
        {
            var p = at.Split(',');
            _scenario.At = (double.Parse(p[0], CultureInfo.InvariantCulture), double.Parse(p[1], CultureInfo.InvariantCulture));
        }
        _shot = _args.GetValueOrDefault("shot");
        _state = _scenario.Build();
        _seenMapVersion = _state.MapVersion;

        RenderingServer.SetDefaultClearColor(new Color(0.13f, 0.165f, 0.12f));
        var standing = new Node2D { Name = "Standing", YSortEnabled = true };
        _terrain = new TerrainView(_state, standing);
        AddChild(_terrain);
        AddChild(standing);
        _buildings = new BuildingsView(standing, _state.Map.Size);
        _scenario.ApplyFell(_state); // after the views: a felled tree leaves a stump, and _Process refreshes the terrain
        _camera = new Camera2D { Zoom = new Vector2((float)_scenario.Zoom, (float)_scenario.Zoom), Position = _scenario.Centre(_state) };
        AddChild(_camera);
        if (_scenario.Hover) _forcedPointer = Scenario.StorePoint(_state);
        GD.Print($"world viewer: seed {_state.Map.Seed}, {_state.Map.Size}x{_state.Map.Size}, {_state.Buildings.Count} buildings, season {Seasons.SeasonAt(_state.Tick)}, zoom {_scenario.Zoom}{(Atlas.Standins ? " (stand-ins)" : "")}");
    }

    Rect2 CameraView()
    {
        var size = GetViewportRect().Size / _camera.Zoom;
        return new Rect2(_camera.GetScreenCenterPosition() - size / 2, size);
    }

    public override void _Process(double delta)
    {
        if (_shot == null) Pan(delta);
        if (_state.MapVersion != _seenMapVersion)
        {
            _seenMapVersion = _state.MapVersion;
            _terrain.Refresh(_state);
        }
        _terrain.Update(_state);
        _terrain.Cull(CameraView());
        Vector2? pointer = _forcedPointer ?? (_shot == null ? GetGlobalMousePosition() : null);
        _stores.Update(_state, _buildings, pointer);
        _buildings.Sync(_state, Time.GetTicksMsec(), _stores.Shown()?.Id);
        if (_shot != null && --_framesLeft == 0) Capture();
    }

    void Pan(double delta)
    {
        float dx = (Input.IsKeyPressed(Key.D) || Input.IsKeyPressed(Key.Right) ? 1 : 0) - (Input.IsKeyPressed(Key.A) || Input.IsKeyPressed(Key.Left) ? 1 : 0);
        float dy = (Input.IsKeyPressed(Key.S) || Input.IsKeyPressed(Key.Down) ? 1 : 0) - (Input.IsKeyPressed(Key.W) || Input.IsKeyPressed(Key.Up) ? 1 : 0);
        if (dx == 0 && dy == 0) return;
        var (mx, my) = CameraMath.PanVector(dx, dy, delta * 1000, _camera.Zoom.X, 900);
        Move(_camera.Position.X + mx, _camera.Position.Y + my);
    }

    void Move(double x, double y)
    {
        var b = Iso.WorldBounds(_state.Map.Size);
        var (cx, cy) = CameraMath.ClampCenter(x, y, b.W, b.H);
        _camera.Position = new Vector2((float)cx, (float)cy);
    }

    public override void _UnhandledInput(InputEvent ev)
    {
        if (ev is InputEventMouseButton { Pressed: true } m && m.ButtonIndex is MouseButton.WheelUp or MouseButton.WheelDown)
        {
            double dy = m.ButtonIndex == MouseButton.WheelUp ? -100 : 100;
            double next = CameraMath.ZoomStep(_camera.Zoom.X, dy, 0.1, 0.5, 2);
            if (next == _camera.Zoom.X) return;
            var size = GetViewportRect().Size;
            var c = _camera.GetScreenCenterPosition();
            var (cx, cy) = CameraMath.ZoomAtCursor(c.X, c.Y, _camera.Zoom.X, m.Position.X, m.Position.Y, size.X, size.Y, next);
            _camera.Zoom = new Vector2((float)next, (float)next);
            Move(cx, cy);
        }
        else if (ev is InputEventKey { Pressed: true, Keycode: Key.Escape }) GetTree().Quit();
    }

    void Capture()
    {
        var path = _shot!;
        _shot = null;
        GetViewport().GetTexture().GetImage().SavePng(path);
        GD.Print($"world viewer: saved {path}");
        GetTree().Quit();
    }
}
