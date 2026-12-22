using System;
using System.Collections.Generic;
using System.Linq;
using CampFire.Sim;

namespace CampFire.Render;

/// <summary>An animation and its playback speed (1 for every state; fleeing plays walk at normal pace, since QM3).</summary>
public readonly record struct AnimPick(string Anim, double Rate);

/// <summary>
/// Which picture a person shows (src/render/personArt.ts; art/SPEC.md section 4, art/STYLE.md section 5): the model key,
/// the facing from screen-space movement, the animation for their state and job, and the frame at a moment.
/// </summary>
public static class PersonArt
{
    /// <summary>The model of a person: man, woman, elder man, elder woman, or the one child model.</summary>
    public static string PersonKey(int id, string age, string? sex = null)
    {
        if (age == "child") return "person_child";
        string s = People.SexOf(id, sex) == "female" ? "woman" : "man";
        return age == "elder" ? $"person_elder_{s}" : $"person_{s}";
    }

    /// <summary>Screen movement (world px) below this length keeps the previous facing.</summary>
    const double Still = 0.05;

    /// <summary>
    /// The facing for a screen-space movement (x right, y down the screen), one of 8 sectors of 45 degrees: s is down the
    /// screen, e to the right. A movement too small to read keeps <paramref name="prev"/>.
    /// </summary>
    public static string FacingFrom(double dx, double dy, string prev = "s")
    {
        if (Js.Hypot(dx, dy) < Still) return prev;
        // Angle from straight down, turning towards the left (s 0, sw 45, w 90, ... se 315), as Facings lists them.
        double deg = Math.Atan2(-dx, dy) * 180 / Math.PI;
        int sector = (int)Js.Round(deg / 45);
        return Manifest.Facings[((sector % 8) + 8) % 8];
    }

    /// <summary>A drafted person's attack, as combat's fighterOf picks the fighter: bow for hunters and archers, lance for lancers, else a club.</summary>
    public static string WeaponOf(string? society)
    {
        if (society == "lancers") return "thrust";
        return society == "hunters" || society == "archers" ? "shoot" : "strike";
    }

    /// <summary>True while a fighter or hunter is in a fight: standing, and their weapon has fired in the last cooldown.</summary>
    static bool Attacking(Person p)
    {
        if (p.Cooldown <= 0 || p.Task.Step == "walk" || p.Task.Step == "flee") return false;
        return p.Drafted || p.Job?.Kind == "hunt";
    }

    /// <summary>The state/job-to-animation map (art/STYLE.md section 5). Dying is not here: the view plays die on its own.</summary>
    public static AnimPick AnimFor(Person p, List<Building> buildings)
    {
        string step = p.Task.Step;
        if (step == "flee") return new AnimPick("walk", 1);
        if (Attacking(p)) return new AnimPick(p.Drafted ? WeaponOf(p.Society) : "shoot", 1);
        if (step == "walk") return new AnimPick(p.Carry.Amount > 0 ? "carry_walk" : "walk", 1);
        if (Sim.Buildings.IsSitting(p, buildings)) return new AnimPick("sit", 1);
        if (step == "work" && p.Job != null && !p.Drafted)
        {
            switch (p.Job.Kind)
            {
                case "chop": return new AnimPick("chop", 1);
                case "gather": return new AnimPick("gather", 1);
                case "build":
                {
                    // A builder swings only while the site has all its materials; otherwise they stand waiting for the haulers.
                    var site = buildings.Find(b => b.Id == p.Job.Building);
                    return new AnimPick(site != null && !site.Done && Sim.Buildings.MaterialsComplete(site) ? "build" : "idle", 1);
                }
                case "dry": return new AnimPick("scrape", 1);
                case "heal":
                case "tend": return new AnimPick("tend", 1);
                case "drill": return new AnimPick(WeaponOf(p.Society), 1);
                default: return new AnimPick("idle", 1);
            }
        }
        return new AnimPick("idle", 1);
    }

    /// <summary>The animation the model really has: elders and children lack the fighting and chopping ones, so they idle.</summary>
    public static string Playable(string key, string anim)
    {
        var anims = Manifest.Entry(key).Anims;
        return anims != null && anims.ContainsKey(anim) ? anim : "idle";
    }

    /// <summary>The frame index of an animation <paramref name="ms"/> after it started: loops wrap, a holding one (die) stops on its last frame.</summary>
    public static int FrameAt(string key, string anim, double ms, double rate = 1)
    {
        var anims = Manifest.Entry(key).Anims;
        if (anims == null || !anims.TryGetValue(anim, out var a)) return 0;
        double n = Math.Floor(Math.Max(0, ms) * a.Fps * rate / 1000);
        return a.Loop ? (int)(n % a.Frames) : (int)Math.Min(n, a.Frames - 1);
    }

    /// <summary>How long a holding animation takes to reach its last frame, in ms (0 for an unknown one).</summary>
    public static double AnimLength(string key, string anim)
    {
        var anims = Manifest.Entry(key).Anims;
        return anims != null && anims.TryGetValue(anim, out var a) ? (a.Frames - 1) * 1000.0 / a.Fps : 0;
    }

    /// <summary>The atlas frame name (pattern A, art/SPEC.md section 8).</summary>
    public static string PersonFrame(string key, string layer, string anim, string facing, int n) =>
        $"{key}/{layer}/{anim}/{facing}/{Manifest.Pad(n)}";

    /// <summary>A #rrggbb family colour as a tint number (0xRRGGBB).</summary>
    public static int TintOf(string hex) => Convert.ToInt32(hex.Replace("#", ""), 16);
}
