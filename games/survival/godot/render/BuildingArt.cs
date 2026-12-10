using System;
using System.Collections.Generic;
using System.Linq;

namespace CampFire.Render;

/// <summary>
/// Which frame a building shows (src/render/buildingArt.ts; art/SPEC.md section 5): stage1 to stage3 while it is built, then
/// finished, or winter in the winter season; a barricade picks its piece by the neighbours it touches; the drying rack
/// loops; the fire and fire pits carry a flame.
/// </summary>
public static class BuildingArt
{
    /// <summary>A building's state label: stage1 below 34% built, stage2 below 67%, stage3 below 100%, then finished or winter.</summary>
    public static string BuildingState(double built, double points, bool done, bool winter)
    {
        if (done) return winter ? "winter" : "finished";
        double f = points > 0 ? built / points : 0;
        return f < 0.34 ? "stage1" : f < 0.67 ? "stage2" : "stage3";
    }

    /// <summary>The state a key really has: a key without a winter (or the asked) state shows finished, or its first state.</summary>
    static string StateOf(string key, string state)
    {
        var states = Manifest.Entry(key).States ?? Array.Empty<string>();
        if (states.Contains(state)) return state;
        if (state == "winter" && states.Contains("finished")) return "finished";
        return states.Contains("finished") ? "finished" : (states.Length > 0 ? states[0] : state);
    }

    /// <summary>A barricade's mask: NE (x, y-1) = 1, SE (x+1, y) = 2, SW (x, y+1) = 4, NW (x-1, y) = 8 when that tile holds a barricade.</summary>
    public static int BarricadeMask(Func<int, int, bool> has, int x, int y) =>
        (has(x, y - 1) ? 1 : 0) | (has(x + 1, y) ? 2 : 0) | (has(x, y + 1) ? 4 : 0) | (has(x - 1, y) ? 8 : 0);

    /// <summary>The loop frame number of an animation at <paramref name="ms"/> of scene time, offset by <paramref name="phase"/> so a crowd of them is not in step.</summary>
    public static int LoopFrame(int frames, double fps, double ms, double phase = 0) =>
        (int)(Math.Floor(ms / 1000 * fps + phase) % frames);

    /// <summary>
    /// The atlas frame a building key shows: its state (and, for a masked key such as the barricade, its mask); a state with
    /// an animation (the drying rack) takes the loop frame at <paramref name="ms"/>. The mask is ignored for keys without masks.
    /// </summary>
    public static string BuildingFrame(string key, string state, int mask = 0, double ms = 0, double phase = 0)
    {
        var e = Manifest.Entry(key);
        string st = StateOf(key, state);
        if (e.Variants is > 0) return $"{key}/{st}/{mask}";
        int n = 0;
        if (e.Anims != null && e.Anims.TryGetValue(st, out var anim)) n = LoopFrame(anim.Frames, anim.Fps, ms, phase);
        return $"{key}/{st}/{Manifest.Pad(n)}";
    }

    /// <summary>The flame loop's frame (fx_flame) at <paramref name="ms"/>.</summary>
    public static string FlameFrame(double ms, double phase = 0)
    {
        var anims = Manifest.Entry("fx_flame").Anims;
        int n = anims != null && anims.TryGetValue("loop", out var loop) ? LoopFrame(loop.Frames, loop.Fps, ms, phase) : 0;
        return $"fx_flame/loop/{Manifest.Pad(n)}";
    }

    /// <summary>Buildings that carry a flame (finished only) and the flame's scale relative to the art scale: the fire pit's is half.</summary>
    public static readonly Dictionary<string, double> Flames = new() { ["fire"] = 1, ["fire_pit"] = 0.5 };
}
