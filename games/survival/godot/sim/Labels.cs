using System;
using System.Collections.Generic;
using System.Linq;

namespace CampFire.Sim;

/// <summary>
/// Port of src/sim/labels.ts (DESIGN-upgrades-3.md `## Labels (Dakota)`): the labels shown to the player. A Dakota word is
/// filled in only after the user approves it in CULTURE.md; until then the label is the English one.
/// </summary>
public static class Labels
{
    /// <summary>"Dakota (English)" when there is a Dakota word, else the English alone.</summary>
    public static string LabelText(string english, string? dakota)
    {
        var word = dakota?.Trim();
        return !string.IsNullOrEmpty(word) ? $"{word} ({english})" : english;
    }

    static string SentenceCase(string text) => text.Length == 0 ? text : char.ToUpperInvariant(text[0]) + text[1..];

    /// <summary>The English label of an upgrade or a building type ("Hunting dogs", "Healers' lodge").</summary>
    public static string EnglishLabel(string id) =>
        Defs.Cur.UpgradeDefs.TryGetValue(id, out var u) ? u.Label : SentenceCase(Buildings.BuildingName(id));

    /// <summary>What the UI shows for an upgrade or building id. Hovering it shows <see cref="EnglishLabel"/>.</summary>
    public static string DisplayLabel(string id)
    {
        var d = Defs.Cur;
        string? dakota = d.UpgradeDefs.TryGetValue(id, out var u) ? u.Dakota : d.Types.TryGetValue(id, out var t) ? t.Dakota : null;
        return LabelText(EnglishLabel(id), dakota);
    }

    /// <summary>
    /// <c>Carrying: 5 wood</c> for one person, the totals per resource for several; "" when nobody carries anything. A
    /// hunter's hides ride along with the food and count as hides.
    /// </summary>
    public static string CarryText(IEnumerable<Person> people)
    {
        var order = new List<string>();
        var totals = new Dictionary<string, double>();
        void Add(string res, double amount)
        {
            if (amount <= 0) return;
            if (!totals.ContainsKey(res))
            {
                order.Add(res);
                totals[res] = 0;
            }
            totals[res] += amount;
        }
        foreach (var p in people)
        {
            Add(p.Carry.Res, p.Carry.Amount);
            Add(Res.Hides, p.Carry.Hides ?? 0);
        }
        var parts = order
            .Select(res => (res, n: Math.Floor(totals[res])))
            .Where(e => e.n > 0)
            .Select(e => $"{Js.Str(e.n)} {(e.res == Res.Hides && e.n == 1 ? "hide" : e.res)}")
            .ToList();
        return parts.Count > 0 ? $"Carrying: {string.Join(", ", parts)}" : "";
    }
}
