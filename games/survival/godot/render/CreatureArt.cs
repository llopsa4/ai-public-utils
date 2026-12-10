using System;
using System.Collections.Generic;
using System.Linq;

namespace CampFire.Render;

/// <summary>How a creature moved over the last sim ticks the view saw: moving at all, and tiles per tick.</summary>
public readonly record struct Motion(bool Moving, double Speed);

/// <summary>How the one wolf model is drawn for a kind.</summary>
public readonly record struct WolfLook(double Scale, int Tint, double Alpha, bool Glow);

/// <summary>A corral horse's standing spot, as a tile offset from the corral's centre, with a facing.</summary>
public readonly record struct CorralSpot(double Dx, double Dy, string Facing);

/// <summary>A horse shown in a corral: which corral and slot, its tile position and facing.</summary>
public readonly record struct CorralHorse(int Corral, int Slot, double X, double Y, string Facing);

/// <summary>A corral's id and centre tile.</summary>
public readonly record struct CorralAt(int Id, double Cx, double Cy);

/// <summary>
/// Which picture a wolf, game animal, horse, rider, carcass, ally or effect shows (src/render/creatureArt.ts; art/SPEC.md
/// sections 3 and 4, art/STYLE.md section 6): the animation for its state and movement, the wolf looks, the carcass stage,
/// the corral spots and the one-facing frame names.
/// </summary>
public static class CreatureArt
{
    /// <summary>A creature at or above this many tiles per tick runs; below it walks (a wolf slowed by a storm or a fire pit).</summary>
    public const double RunFrom = 0.12;

    /// <summary>The pack leader 1.4x and darker, the guardian pale with a glow.</summary>
    public static WolfLook WolfLookOf(string kind)
    {
        if (kind == "pack_leader") return new WolfLook(1.4, 0x8c8682, 1, false);
        if (kind == "guardian") return new WolfLook(1, 0xd6ecff, 0.9, true);
        return new WolfLook(1, 0xffffff, 1, false);
    }

    /// <summary>A wolf's (or guardian's) animation: run when moving fast or fleeing, walk when slowed, attack while its bite cools down, else idle.</summary>
    public static AnimPick WolfAnim(bool fleeing, double cooldown, Motion m)
    {
        if (m.Moving) return new AnimPick(fleeing || m.Speed >= RunFrom ? "run" : "walk", 1);
        if (!fleeing && cooldown > 0) return new AnimPick("attack", 1);
        return new AnimPick("idle", 1);
    }

    /// <summary>Calm and still: grazing two thirds of the time, standing the rest, in 5 s spells offset per animal.</summary>
    public static AnimPick RestAnim(int id, double ms) =>
        new(Math.Floor(ms / 5000 + id * 0.37) % 3 == 0 ? "idle" : "graze", 1);

    /// <summary>A deer's or bison's animation: run while fleeing, walk while wandering, else graze or stand.</summary>
    public static AnimPick GameAnim(int id, double fleeing, Motion m, double ms)
    {
        if (m.Moving) return new AnimPick(fleeing > 0 ? "run" : "walk", 1);
        return RestAnim(id, ms);
    }

    /// <summary>A mounted lancer's animation from the person's pick: walking or fleeing is a gallop, any attack a lance thrust, anything else idle.</summary>
    public static AnimPick RiderAnim(AnimPick pick)
    {
        if (pick.Anim == "walk" || pick.Anim == "carry_walk") return new AnimPick("gallop", 1);
        if (pick.Anim == "shoot" || pick.Anim == "thrust" || pick.Anim == "strike") return new AnimPick("thrust", 1);
        return new AnimPick("idle", 1);
    }

    /// <summary>The carcass stage: whole until a load is taken, half while meat is left, bones when only hides (or nothing) are left.</summary>
    public static string CarcassStage(double meat, double max)
    {
        if (meat <= 1e-9) return "stage3";
        return meat >= max - 1e-9 ? "stage1" : "stage2";
    }

    /// <summary>The carcass key of an animal kind.</summary>
    public static string CarcassKey(string kind) => $"carcass_{kind}";

    /// <summary>A carcass frame (pattern B: one still per stage).</summary>
    public static string CarcassFrame(string kind, string stage) => $"{CarcassKey(kind)}/{stage}/00";

    /// <summary>The frame of a one-facing animation (pattern B) <paramref name="ms"/> after it started: a loop wraps, a one-shot holds its last frame.</summary>
    public static string OnceFrame(string key, string anim, double ms, double phase = 0)
    {
        var anims = Manifest.Entry(key).Anims;
        if (anims == null || !anims.TryGetValue(anim, out var a)) return $"{key}/{anim}/00";
        double n = Math.Floor(Math.Max(0, ms) * a.Fps / 1000 + phase);
        return $"{key}/{anim}/{Manifest.Pad((long)(a.Loop ? n % a.Frames : Math.Min(n, a.Frames - 1)))}";
    }

    /// <summary>How long a one-shot (pattern B) runs in ms, to its last frame's end.</summary>
    public static double OnceLength(string key, string anim)
    {
        var anims = Manifest.Entry(key).Anims;
        return anims != null && anims.TryGetValue(anim, out var a) ? a.Frames * 1000.0 / a.Fps : 0;
    }

    /// <summary>True when a creature that vanished was last seen on the map's border: a fleeing wolf that ran off.</summary>
    public static bool OffMap(double x, double y, int size) => x <= 0 || y <= 0 || x >= size - 1 || y >= size - 1;

    /// <summary>Where corral horses stand: six spots inside the rail fence, each with a facing so the herd does not all look one way.</summary>
    public static readonly CorralSpot[] CorralSpots =
    {
        new(-0.45, -0.2, "se"),
        new(0.3, -0.5, "sw"),
        new(0.5, 0.25, "w"),
        new(-0.2, 0.45, "ne"),
        new(0.05, -0.05, "e"),
        new(-0.55, 0.5, "n"),
    };

    /// <summary>
    /// The horses shown in the corrals: the free horses fill the finished corrals in id order, up to <paramref name="cap"/>
    /// each (and never more than the six spots). Returns one entry per horse.
    /// </summary>
    public static List<CorralHorse> CorralHorses(IEnumerable<CorralAt> corrals, double free, double cap)
    {
        var o = new List<CorralHorse>();
        double left = Math.Max(0, Math.Floor(free));
        foreach (var c in corrals.OrderBy(c => c.Id))
        {
            double n = Math.Min(Math.Min(left, cap), CorralSpots.Length);
            for (int i = 0; i < n; i++)
            {
                var s = CorralSpots[i];
                o.Add(new CorralHorse(c.Id, i, c.Cx + s.Dx, c.Cy + s.Dy, s.Facing));
            }
            left -= n;
            if (left <= 0) break;
        }
        return o;
    }

    /// <summary>The seven bison of a stampede, abreast across the lane (tile positions), side by side along the run's perpendicular.</summary>
    public static List<Pt> HerdSpots(double x, double y, double dx, double dy, double halfWidth)
    {
        var o = new List<Pt>();
        for (int i = -3; i <= 3; i++)
        {
            double t = i / 3.0 * halfWidth;
            o.Add(new Pt(x + t * dy, y - t * dx));
        }
        return o;
    }

    /// <summary>A tile-space direction as a screen-space one (isometric 64 x 32), for picking a facing.</summary>
    public static Pt ScreenDir(double dx, double dy) => new((dx - dy) * 32, (dx + dy) * 16);
}
