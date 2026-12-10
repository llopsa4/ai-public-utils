using System;
using System.Collections.Generic;
using System.Linq;

namespace CampFire.Sim;

/// <summary>The text of the Wotakuye tooltip.</summary>
public sealed class WotakuyeHelpText
{
    /// <summary>The band the camp is in now.</summary>
    public string Band = "";
    /// <summary>What is true of this camp right now (about, since meals and the day start interact).</summary>
    public List<string> Live = new();
    /// <summary>The standing rules; the current band's line starts with <c>&gt;</c>.</summary>
    public List<string> Rules = new();
}

/// <summary>
/// Port of src/sim/help.ts (DESIGN-upgrades.md `## Wotakuye help`): live numbers and the rules, all read from the data
/// files so the text cannot contradict the game.
/// </summary>
public static class Help
{
    static string Signed(double n) => n > 0 ? $"+{Js.Str(n)}" : Js.Str(n);

    static readonly Dictionary<string, string> Effect = new()
    {
        ["newcomer"] = "newcomers join",
        ["leave"] = "an adult leaves each day",
    };

    static List<string> LiveLines(GameState s)
    {
        var d = Defs.Cur;
        var band = Economy.UnityBand(s);
        var lines = new List<string>();

        int unhoused = s.People.Count(p => p.Home == null);
        lines.Add(unhoused == 0
            ? "Everyone has a bed."
            : $"{unhoused} {(unhoused == 1 ? "person has" : "people have")} no bed: {Signed(Js.Round(unhoused * Economy.ColdPerPerson(s) * 10) / 10)} at the next day start.");

        double need = Economy.MealNeed(s);
        double have = s.Store[Res.Food] + s.Store[Res.Pemmican] * d.PemmicanValue;
        if (need > 0)
        {
            if (have >= need - 1e-9) lines.Add($"Next meal: {Signed(d.EvMealFull)} (the store covers it).");
            else
            {
                double share = have / need;
                double delta = d.EvMealShortBase + d.EvMealShortScale * (1 - share);
                lines.Add($"Next meal: {Js.Str(Math.Ceiling(need - have))} food short, about {Signed(Js.Round(delta))}.");
            }
        }

        lines.Add($"Gift tomorrow: {Signed(Upgrades.GiftForBand(band.Name))} ({band.Name}).");

        int i = d.Bands.FindIndex(b => b.Name == band.Name);
        if (i + 1 < d.Bands.Count)
        {
            var up = d.Bands[i + 1];
            lines.Add($"{Js.Str(Math.Ceiling(up.From - s.Wotakuye))} more to {up.Name} (at {Js.Str(up.From)}).");
        }
        if (i > 0) lines.Add($"{band.Name} holds down to {Js.Str(band.From)}.");
        return lines;
    }

    static List<string> RuleLines(GameState s)
    {
        var d = Defs.Cur;
        var unhoused = d.Seasons.GetProperty("unhousedPerDay");
        double meals = (double)State.DayTicks / d.MealEvery;
        var lines = new List<string>
        {
            $"Full meal: {Signed(d.EvMealFull)} ({Js.Str(meals)} a day)",
            $"Short meal: {Signed(d.EvMealShortBase)}, down to {Signed(d.EvMealShortBase + d.EvMealShortScale)} with no food",
            $"A death: {Signed(d.EvDeath)}",
            $"No bed, each person each day: {Signed(unhoused.GetProperty("spring").GetDouble())} (winter {Signed(unhoused.GetProperty("winter").GetDouble())})",
            $"Wave beaten: {Signed(d.EvWaveCleanNoDeaths)}, or {Signed(d.EvWaveCleanWithDeaths)} if someone died",
        };
        string current = Economy.UnityBand(s).Name;
        for (int i = d.Bands.Count - 1; i >= 0; i--)
        {
            var b = d.Bands[i];
            double to = i + 1 < d.Bands.Count ? d.Bands[i + 1].From - 1 : d.WotakuyeMax;
            string effect = b.DayEffect != null ? $", {(Effect.TryGetValue(b.DayEffect, out var e) ? e : b.DayEffect)}" : "";
            double gift = Upgrades.GiftForBand(b.Name);
            lines.Add($"{(b.Name == current ? "> " : "  ")}{b.Name} {Js.Str(b.From)}-{Js.Str(to)}: work x{Js.Str(b.Work)}{effect}{(gift != 0 ? $", gift {Signed(gift)} a day" : "")}");
        }
        return lines;
    }

    /// <summary>The tooltip text for the Wotakuye bar.</summary>
    public static WotakuyeHelpText WotakuyeHelp(GameState s) => new()
    {
        Band = Economy.UnityBand(s).Name,
        Live = LiveLines(s),
        Rules = RuleLines(s),
    };
}
