using System;
using System.Collections.Generic;
using System.Linq;

namespace CampFire.Sim;

/// <summary>
/// Port of src/sim/economy.ts (DESIGN-slice.md `## Economy`, `## Wotakuye`): hunger, the evenly shared meal, starvation,
/// deaths, the unity meter and its day-start effects. Constants are read from <see cref="Defs.Cur"/> on each use, as the
/// TypeScript reads the data objects the tests patch in place.
/// </summary>
public static class Economy
{
    public static List<Defs.BandDef> Bands => Defs.Cur.Bands;
    public static double HungryAt => Defs.Cur.HungryAt;
    public static double HungryWork => Defs.Cur.HungryWork;
    /// <summary>Food units one pemmican feeds.</summary>
    public static double PemmicanValue => Defs.Cur.PemmicanValue;

    /// <summary>Adds to the unity meter, keeping it within its minimum and maximum.</summary>
    public static void ChangeUnity(GameState s, double delta)
    {
        var d = Defs.Cur;
        s.Wotakuye = Math.Min(d.WotakuyeMax, Math.Max(d.WotakuyeMin, s.Wotakuye + delta));
    }

    /// <summary>The band the meter is in now (Quarrelling, Strained, Steady, United).</summary>
    public static Defs.BandDef UnityBand(GameState s)
    {
        var bands = Defs.Cur.Bands;
        var band = bands[0];
        foreach (var b in bands) if (s.Wotakuye >= b.From) band = b;
        return band;
    }

    /// <summary>The work-rate multiplier of the current band.</summary>
    public static double UnityWork(GameState s) => UnityBand(s).Work;

    /// <summary>Food one meal needs for everyone alive (18 for the start camp; x1.25 in winter).</summary>
    public static double MealNeed(GameState s)
    {
        var ages = Defs.Cur.Ages;
        double sum = 0;
        foreach (var p in s.People) sum += ages[p.Age].Meal;
        return sum * Seasons.Seasonal(s, "mealNeed");
    }

    /// <summary>The one slice rule, feed evenly: everyone eats a full meal, or the same share of one.</summary>
    static void Meal(GameState s)
    {
        var d = Defs.Cur;
        double need = MealNeed(s);
        if (need <= 0) return;
        // Raw food goes first (it spoils); pemmican, worth more per unit, covers what is left.
        double foodEaten = Math.Min(s.Store[Res.Food], need);
        double pemEaten = Math.Min(s.Store[Res.Pemmican], (need - foodEaten) / d.PemmicanValue);
        double eaten = foodEaten + pemEaten * d.PemmicanValue;
        bool full = eaten >= need - 1e-9;
        double share = full ? 1 : eaten / need;
        s.Store[Res.Food] -= foodEaten;
        s.Store[Res.Pemmican] -= pemEaten;
        foreach (var p in s.People) p.Hunger = Math.Max(0, p.Hunger - d.MealRelief * share);
        if (full) ChangeUnity(s, d.EvMealFull);
        else
        {
            ChangeUnity(s, d.EvMealShortBase + d.EvMealShortScale * (1 - share));
            State.AddMessage(s, share == 0 ? "The store is empty: nobody ate." : "Not enough food: everyone ate a little.");
        }
    }

    /// <summary>Hunger rises, hunger 100 hurts, a fed person heals, and anyone at 0 health dies.</summary>
    static void HungerAndHealth(GameState s)
    {
        var d = Defs.Cur;
        foreach (var p in s.People)
        {
            p.Hunger = Math.Min(100, p.Hunger + d.HungerPerTick);
            if (p.Hunger >= 100) p.Health -= d.HealthStarveDamage;
            else if (p.Hunger < d.HealthRegenBelowHunger) p.Health = Math.Min(d.HealthMax, p.Health + d.HealthRegen);
        }
        foreach (var p in s.People.Where(q => q.Health <= 0).ToList())
        {
            People.RemovePerson(s, p.Id);
            ChangeUnity(s, d.EvDeath);
            State.AddMessage(s, $"{p.Name} has died.");
        }
    }

    static int[] FamilyCounts(GameState s)
    {
        var counts = new int[Defs.Cur.Families];
        foreach (var p in s.People) counts[p.Family]++;
        return counts;
    }

    /// <summary>The first index of the largest (or smallest) count, as <c>counts.indexOf(Math.max(...counts))</c> finds it.</summary>
    static int FirstIndexOf(int[] counts, bool largest)
    {
        int best = counts[0], at = 0;
        for (int i = 1; i < counts.Length; i++)
            if (largest ? counts[i] > best : counts[i] < best)
            {
                best = counts[i];
                at = i;
            }
        return at;
    }

    /// <summary>Quarrelling: one adult of the larger family leaves the camp (no death, no unity penalty).</summary>
    static void Leave(GameState s)
    {
        int family = FirstIndexOf(FamilyCounts(s), true);
        var adults = s.People.Where(p => p.Family == family && p.Age == "adult").ToList();
        if (adults.Count == 0) return;
        var p = adults[(int)Math.Floor(s.Rng.Next() * adults.Count)];
        People.RemovePerson(s, p.Id);
        State.AddMessage(s, $"{p.Name} has left the camp.");
    }

    /// <summary>United: an adult joins the smaller family when a bed is free and the store has food.</summary>
    static void Newcomer(GameState s, Defs.BandDef band)
    {
        int beds = s.Buildings.Where(b => b.Type == "tipi" && b.Done).Sum(b => State.TipiBeds - b.Residents.Count);
        if (beds <= 0 || s.Store[Res.Food] < (band.NewcomerMinFood ?? 0)) return;
        int family = FirstIndexOf(FamilyCounts(s), false);
        var taken = new HashSet<(int, int)>(s.People.Select(p => ((int)Js.Round(p.X), (int)Js.Round(p.Y))));
        var spots = People.SpawnSpots(s).Where(t => !taken.Contains(t)).ToList();
        if (spots.Count == 0) return;
        var (x, y) = spots[(int)Math.Floor(s.Rng.Next() * spots.Count)];
        var p = People.MakePerson(s, family, "adult", People.PickName(s), x, y);
        s.People.Add(p);
        People.AssignHousing(s);
        State.AddMessage(s, $"{p.Name} joins the camp.");
    }

    /// <summary>Raw food rots a little each day (never pemmican); a toast when summer takes a lot.</summary>
    static void Spoil(GameState s)
    {
        double lost = Math.Floor(s.Store[Res.Food] * Seasons.Seasonal(s, "spoilPerDay"));
        if (lost <= 0) return;
        s.Store[Res.Food] -= lost;
        if (Seasons.SeasonOf(s) == "summer" && lost >= Defs.Cur.SpoilToastMin) State.AddMessage(s, "Some food spoiled in the heat.");
    }

    /// <summary>Unity lost per unhoused person at day start; each staffed healer eases the cold by 1, down to -1.</summary>
    public static double ColdPerPerson(GameState s)
    {
        double cold = Seasons.Seasonal(s, "unhousedPerDay");
        if (cold >= -1) return cold;
        int healers = s.People.Count(p => p.Job?.Kind == "heal");
        return Math.Min(-1, cold + healers * Defs.Cur.HealColdEase);
    }

    /// <summary>At the start of a day: the season, spoilage, beds, the unhoused cost unity, then the band's effect.</summary>
    static void DayStart(GameState s)
    {
        var d = Defs.Cur;
        Seasons.AnnounceSeason(s);
        Spoil(s);
        People.AssignHousing(s);
        ChangeUnity(s, ColdPerPerson(s) * s.People.Count(p => p.Home == null));
        var band = UnityBand(s);
        // Spring newcomers also come at Steady, not only at United.
        bool springWelcome = Seasons.SeasonOf(s) == "spring" && s.Wotakuye >= d.NewcomerMinWotakuyeSpring;
        if (band.DayEffect == "leave") Leave(s);
        else if (band.DayEffect == "newcomer") Newcomer(s, band);
        else if (springWelcome) Newcomer(s, d.Bands.First(b => b.DayEffect == "newcomer"));
        // Gift value comes last, from the band the camp ends the morning in.
        s.Gift += Upgrades.GiftForBand(UnityBand(s).Name);
    }

    /// <summary>One economy tick; call after <c>s.Tick</c> has advanced, so <c>tick % 600 == 0</c> is a meal time.</summary>
    public static void StepEconomy(GameState s)
    {
        HungerAndHealth(s);
        if (s.Tick % Defs.Cur.MealEvery == 0) Meal(s);
        if (s.Tick % 1200 == 0) DayStart(s);
    }
}
