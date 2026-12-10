using System;
using System.Collections.Generic;
using System.Linq;
using CampFire.Render;
using CampFire.Sim;
using Godot;

namespace CampFire.Views;

/// <summary>
/// The sprite of every building, following the state (src/scenes/Game.ts <c>syncBuildings</c> and <c>syncFlame</c>; art/SPEC.md
/// section 5): the frame of its build stage, then finished or winter; a barricade by the neighbours it touches; the drying
/// rack looping. Without final art a site is faint and firms up as it is built. A finished fire or fire pit carries a flame
/// when <c>fx_flame</c> has art.
/// <para>
/// A building is a <see cref="Node2D"/> at its footprint centre (the world y-sorted layer orders it by that y, as the
/// Phaser depth does) holding its <see cref="BuildingNode.Body"/> sprite, the flame above it and, when the store is open, its
/// items.
/// </para>
/// </summary>
public sealed partial class BuildingNode : Node2D
{
    /// <summary>The building's picture (art scale and anchor offset); the open store changes its texture.</summary>
    public Sprite2D Body = null!;
    /// <summary>The flame loop on a fire, or null; hidden when it has no art or the building is a site.</summary>
    public Sprite2D? Flame;
    /// <summary>The frame the body shows now, so a texture is set only when the frame changes.</summary>
    public string? Frame;
    public int BuildingId;
    public string Key = "";
}

public sealed class BuildingsView
{
    readonly Node2D _standing;
    readonly int _size;
    readonly Dictionary<int, BuildingNode> _views = new();

    public BuildingsView(Node2D standing, int mapSize)
    {
        _standing = standing;
        _size = mapSize;
    }

    /// <summary>The view of a building by id, or null.</summary>
    public BuildingNode? Get(int id) => _views.GetValueOrDefault(id);

    /// <summary>The frame each building shows now, by id, and the buildings whose flame shows (for the checks and the debug hook).</summary>
    public (Dictionary<int, string> Frames, List<int> Flames) Shown() =>
        (_views.Where(v => v.Value.Frame != null).ToDictionary(v => v.Key, v => v.Value.Frame!),
         _views.Where(v => v.Value.Flame is { Visible: true }).Select(v => v.Key).ToList());

    /// <summary>
    /// Per frame: makes, re-frames and frees the building sprites. <paramref name="timeMs"/> is the scene's time (loops),
    /// <paramref name="openStore"/> the store showing its inside now (the store hover owns that sprite).
    /// </summary>
    public void Sync(GameState s, double timeMs, int? openStore)
    {
        var alive = new HashSet<int>();
        bool winter = Seasons.SeasonAt(s.Tick) == "winter";
        var walls = new HashSet<(int, int)>();
        foreach (var b in s.Buildings) if (b.Type == "barricade") walls.Add((b.X, b.Y));
        foreach (var b in s.Buildings)
        {
            alive.Add(b.Id);
            string key = b.Type == "fire" ? "fire_central" : $"building_{b.Type}";
            var def = Defs.Cur.Types[b.Type];
            if (!_views.TryGetValue(b.Id, out var node))
            {
                var (w, h) = def.Size;
                var at = Iso.TileToWorld(b.X + (w - 1) / 2.0, b.Y + (h - 1) / 2.0, _size);
                node = new BuildingNode { Name = $"{b.Type}{b.Id}", BuildingId = b.Id, Key = key, Position = new Vector2((float)at.X, (float)at.Y) };
                node.Body = Art.SpriteFor(key, Vector2.Zero);
                node.AddChild(node.Body);
                _standing.AddChild(node);
                _views[b.Id] = node;
            }
            double points = def.BuildPoints > 0 ? def.BuildPoints : 1;
            if (b.Id == openStore)
            {
                // The open store shows its inside (StoreHover owns the sprite); the frame is picked again when it closes.
                node.Frame = null;
                node.Body.Modulate = Colors.White;
            }
            else
            {
                string state = BuildingArt.BuildingState(b.Built, points, b.Done, winter);
                int mask = b.Type == "barricade" ? BuildingArt.BarricadeMask((x, y) => walls.Contains((x, y)), b.X, b.Y) : 0;
                string frame = BuildingArt.BuildingFrame(key, state, mask, timeMs, b.Id * 0.37);
                if (node.Frame != frame)
                {
                    Art.Apply(node.Body, key, frame);
                    node.Frame = frame;
                }
                float alpha = b.Done || Art.FromAtlas(key, frame) ? 1 : (float)(0.35 + 0.5 * Math.Min(1, b.Built / points));
                node.Body.Modulate = new Color(1, 1, 1, alpha);
            }
            SyncFlame(node, b, timeMs);
        }
        foreach (int id in _views.Keys.ToList())
        {
            if (alive.Contains(id)) continue;
            _views[id].QueueFree();
            _views.Remove(id);
        }
    }

    /// <summary>The flame loop on a finished fire or fire pit, anchored on the footprint centre (the hearth); none without art.</summary>
    static void SyncFlame(BuildingNode node, Building b, double timeMs)
    {
        if (!BuildingArt.Flames.TryGetValue(b.Type, out double scale)) return;
        string frame = BuildingArt.FlameFrame(timeMs, b.Id * 0.37);
        bool show = b.Done && Art.FromAtlas("fx_flame", frame);
        if (!show)
        {
            if (node.Flame != null) node.Flame.Visible = false;
            return;
        }
        if (node.Flame == null)
        {
            node.Flame = Art.SpriteFor("fx_flame", Vector2.Zero, frame);
            node.AddChild(node.Flame);
        }
        Art.Apply(node.Flame, "fx_flame", frame);
        node.Flame.Scale = new Vector2((float)(0.5 * scale), (float)(0.5 * scale));
        node.Flame.Visible = true;
    }
}
