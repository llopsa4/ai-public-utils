using System;
using System.Collections.Generic;
using Godot;

namespace CampFire.Render;

/// <summary>What a manifest key looks like on the screen: a texture, its scale, and where its origin sits.</summary>
public readonly record struct ArtPick(Texture2D? Texture, float Scale, Vector2 Origin, bool FromAtlas)
{
    /// <summary>The Sprite2D <c>Offset</c> that puts the origin on the sprite's position (the sprite is not centred).</summary>
    public Vector2 Offset => -Origin;
}

/// <summary>
/// Draws a manifest key (src/render/art.ts): from its atlas frame (final art, or a stand-in with <c>--standins</c>) at scale
/// 0.5, else from its exported code placeholder at scale 1 (art/SPEC.md sections 1 and 9). Every place that shows a key
/// goes through here, so replacing an asset needs no change in the scenes.
/// </summary>
public static class Art
{
    static readonly HashSet<string> Warned = new();

    /// <summary>True when the key's frame comes from an atlas rather than from its code placeholder.</summary>
    public static bool FromAtlas(string key, string? frame = null)
    {
        var e = Manifest.Entry(key);
        if (e.Atlas == null || e.Anchor == null) return false;
        if (e.Status != "final" && !Atlas.Standins) return false;
        return Atlas.HasFrame(e.Atlas, frame ?? Frames.DefaultFrame(key));
    }

    /// <summary>
    /// The picture of a key: the atlas frame (<paramref name="frame"/> defaults to the key's first frame) at scale 0.5 with the
    /// manifest anchor on the cell, else the placeholder at scale 1 with its own anchor. The texture is null (with a warning
    /// once) when the key has neither. <paramref name="second"/> picks the second family's placeholder of a person.
    /// </summary>
    public static ArtPick Pick(string key, string? frame = null, bool second = false)
    {
        var e = Manifest.Entry(key);
        if (FromAtlas(key, frame))
        {
            var tex = Atlas.Frame(e.Atlas!, frame ?? Frames.DefaultFrame(key))!;
            return new ArtPick(tex, Atlas.ArtScale, new Vector2((float)(e.Anchor![0] * e.Cell![0]), (float)(e.Anchor[1] * e.Cell[1])), true);
        }
        var ph = Atlas.Placeholder(key, second) ?? (second ? Atlas.Placeholder(key) : null);
        if (ph == null)
        {
            if (Warned.Add(key)) GD.Print($"art: {key} has no final art and no placeholder (run with --standins)");
            return new ArtPick(null, 1, Vector2.Zero, false);
        }
        var (ax, ay) = Manifest.AnchorOf(key);
        var size = ph.GetSize();
        return new ArtPick(ph, 1, new Vector2((float)(ax * size.X), (float)(ay * size.Y)), false);
    }

    /// <summary>Gives a sprite the key's picture, scale and origin (the sprite is set not centred). Returns the sprite.</summary>
    public static Sprite2D Apply(Sprite2D sprite, string key, string? frame = null, bool second = false)
    {
        var p = Pick(key, frame, second);
        sprite.Centered = false;
        sprite.Texture = p.Texture;
        sprite.Scale = new Vector2(p.Scale, p.Scale);
        sprite.Offset = p.Offset;
        return sprite;
    }

    /// <summary>A new sprite showing a key at a position (the anchor sits on the position).</summary>
    public static Sprite2D SpriteFor(string key, Vector2 at, string? frame = null)
    {
        var s = new Sprite2D { Position = at };
        return Apply(s, key, frame);
    }
}
