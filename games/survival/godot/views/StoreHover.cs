using System;
using System.Collections.Generic;
using System.Linq;
using CampFire.Render;
using CampFire.Sim;
using Godot;

namespace CampFire.Views;

/// <summary>
/// The open store on hover (src/render/stores.ts <c>StoreHover</c>; DESIGN-upgrades-3.md `## Open store on hover`): pointing at
/// a finished store swaps its sprite for a cutaway and shows small isometric items inside: a basket of fruit, log, bundle of
/// hides or bag of pemmican for each fortieth of the camp's capacity. Visual only: it reads the state and changes nothing.
/// <para>
/// The items are sprites of one container that is a child of the store's node, after its body, so they draw over the cutaway;
/// the container's children are kept in the order of their depth (nearer the viewer later), as Phaser sorts them.
/// </para>
/// </summary>
public sealed class StoreHover
{
    int? _open;
    Node2D? _box;
    readonly Dictionary<string, List<Sprite2D>> _items = Stores.Resources.ToDictionary(r => r, _ => new List<Sprite2D>());

    /// <summary>The id of the store showing its inside now, and how many items of each resource show (for the checks), or null.</summary>
    public (int Id, Dictionary<string, int> Items)? Shown()
    {
        if (_open == null) return null;
        return (_open.Value, Stores.Resources.ToDictionary(r => r, r => _items[r].Count(i => i.Visible)));
    }

    /// <summary>Call every frame with the building views and the world point under the pointer (null when none).</summary>
    public void Update(GameState s, BuildingsView views, Vector2? world)
    {
        int? id = world is { } w ? Stores.StoreAt(s, w.X, w.Y) : null;
        var view = id is { } sid ? views.Get(sid) : null;
        if (id == null || view == null)
        {
            Close(views);
            return;
        }
        if (_open != null && _open != id) Close(views);
        _open = id;
        Art.Apply(view.Body, "building_store_open");
        if (_box == null || !GodotObject.IsInstanceValid(_box)) NewBox();
        if (_box!.GetParent() == null) view.AddChild(_box);
        else if (_box.GetParent() != view) _box.Reparent(view, false);
        _box.Visible = true;
        var order = new List<(double Depth, Sprite2D Img)>();
        foreach (string res in Stores.Resources)
        {
            int n = Stores.ItemCount(s.Store[res], State.StoreCap(s, res));
            var list = _items[res];
            for (int i = 0; i < Math.Max(n, list.Count); i++)
            {
                if (i >= n)
                {
                    list[i].Visible = false;
                    continue;
                }
                if (i >= list.Count || !GodotObject.IsInstanceValid(list[i]))
                {
                    var img = Art.SpriteFor(Stores.ItemKey[res], Vector2.Zero);
                    _box.AddChild(img);
                    if (i < list.Count) list[i] = img; else list.Add(img);
                }
                var slot = Stores.ItemSlot(res, i);
                list[i].Position = new Vector2((float)slot.Dx, (float)slot.Dy);
                list[i].Visible = true;
                order.Add((slot.Depth, list[i]));
            }
        }
        // Nearer the viewer draws later; the sort is stable, so a tie keeps the order the items were made in.
        int at = 0;
        foreach (var (_, img) in order.OrderBy(o => o.Depth)) _box.MoveChild(img, at++);
    }

    void NewBox()
    {
        _box = new Node2D { Name = "StoreItems" };
        foreach (var list in _items.Values) list.Clear();
    }

    /// <summary>The store's roof comes back and the items go.</summary>
    void Close(BuildingsView views)
    {
        if (_open is { } id && views.Get(id) is { } view) Art.Apply(view.Body, "building_store");
        _open = null;
        if (_box != null && GodotObject.IsInstanceValid(_box)) _box.Visible = false;
    }
}
