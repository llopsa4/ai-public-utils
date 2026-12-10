using System;
using System.Collections.Generic;
using System.Linq;

namespace CampFire.Sim;

/// <summary>Port of src/sim/upgrades.ts (DESIGN-upgrades.md): the daily gift by Wotakuye band, and buying.</summary>
public static class Upgrades
{
    static Defs.UpgradeDef Def(string id) =>
        Defs.Cur.UpgradeDefs.TryGetValue(id, out var d) ? d : throw new KeyNotFoundException($"unknown upgrade {id}");

    /// <summary>Upgrade ids in data order.</summary>
    public static List<string> UpgradeIds => Defs.Cur.UpgradeIds;

    public static string UpgradeLabel(string id) => Def(id).Label;

    /// <summary>Gift value and goods, in data order (<c>gift</c> is the gift value).</summary>
    public static List<(string Res, double Amount)> UpgradeCost(string id) => Def(id).Cost;

    public static bool HasUpgrade(GameState s, string id) => s.Upgrades.Contains(id);

    /// <summary>Build points a worker adds per tick, times this: 1.5 with the tools upgrade, else 1.</summary>
    public static double BuildSpeed(GameState s) => HasUpgrade(s, "tools") ? Def("tools").BuildSpeed!.Value : 1;

    /// <summary>Gift value a band earns at a day start.</summary>
    public static double GiftForBand(string band) => Defs.Cur.GiftPerDay.TryGetValue(band, out var g) ? g : 0;

    /// <summary>The upgrade an upgrade needs before it can be bought (tier 2 needs a tier 1), or null.</summary>
    public static string? RequiresOf(string id) => Def(id).Requires;

    /// <summary>The tier 1 upgrade this one needs and the camp does not own yet, or null.</summary>
    public static string? MissingRequirement(GameState s, string id)
    {
        var req = RequiresOf(id);
        return req != null && !HasUpgrade(s, req) ? req : null;
    }

    /// <summary>The building type whose panel sells an upgrade (DESIGN-upgrades-3.md `## Upgrade homes`).</summary>
    public static string HomeOf(string id) => Def(id).Home;

    /// <summary>The Wotakuye band an upgrade needs to be bought (the Fantasy tier needs United), or null.</summary>
    public static string? BandOf(string id) => Def(id).Band;

    /// <summary>The upgrades sold at a building type, in data order; empty for most types.</summary>
    public static List<string> UpgradesOf(string type) => UpgradeIds.Where(id => HomeOf(id) == type).ToList();

    /// <summary>True when the camp has no finished building of the upgrade's home type.</summary>
    public static bool MissingHome(GameState s, string id) => !s.Buildings.Any(b => b.Type == HomeOf(id) && b.Done);

    /// <summary>The band the camp must reach to buy an upgrade, when it is not in it now; else null.</summary>
    public static string? MissingBand(GameState s, string id)
    {
        var need = BandOf(id);
        return need != null && Economy.UnityBand(s).Name != need ? need : null;
    }

    /// <summary>What blocks buying apart from the price: <c>Needs &lt;upgrade label&gt;</c>, <c>Needs United</c>, <c>Needs a finished &lt;building&gt;</c>; null when only the price may be in the way.</summary>
    public static string? UpgradeNeeds(GameState s, string id)
    {
        var req = MissingRequirement(s, id);
        if (req != null) return $"Needs {UpgradeLabel(req)}";
        var band = MissingBand(s, id);
        if (band != null) return $"Needs {band}";
        if (MissingHome(s, id)) return $"Needs a finished {Buildings.BuildingName(HomeOf(id))}";
        return null;
    }

    /// <summary>What the camp still lacks for an upgrade, e.g. <c>["gift 2", "wood 5"]</c>; empty when it can be bought.</summary>
    public static List<string> MissingFor(GameState s, string id)
    {
        var outList = new List<string>();
        foreach (var (res, need) in UpgradeCost(id))
        {
            double have = res == "gift" ? s.Gift : s.Store[res];
            if (have < need) outList.Add($"{res} {Js.Str(Math.Ceiling(need - have))}");
        }
        return outList;
    }

    /// <summary>The Fantasy power upgrades (spirit lodge), in data order: the ones with a `power` entry.</summary>
    public static List<string> PowerIds => UpgradeIds.Where(id => Def(id).IsPower).ToList();

    public static bool IsPower(string id) => Defs.Cur.UpgradeDefs.TryGetValue(id, out var d) && d.IsPower;

    /// <summary>True when a power is cast at a clicked point (bison charge, storm caller) rather than at once.</summary>
    public static bool PowerAims(string id) => Def(id).PowerAims;

    /// <summary>True once a power has been cast since the last wave warning started.</summary>
    public static bool PowerSpent(GameState s, string id) => s.PowersUsed.Contains(id);

    /// <summary>True when the camp is in the Steady band or a better one, which a cast needs.</summary>
    public static bool SteadyEnough(GameState s)
    {
        var names = Defs.Cur.Bands.Select(b => b.Name).ToList();
        return names.IndexOf(Economy.UnityBand(s).Name) >= names.IndexOf(Defs.Cur.CastBand);
    }

    /// <summary>Why a power cannot be cast now (a short sentence), or null when it can. <paramref name="at"/> is the clicked tile for aimed powers.</summary>
    public static string? CastError(GameState s, string id, (int X, int Y)? at = null)
    {
        if (!IsPower(id) || !HasUpgrade(s, id)) return "That power isn't known yet.";
        if (PowerSpent(s, id)) return $"{UpgradeLabel(id)} is spent until the next wave warning.";
        if (!SteadyEnough(s)) return $"The camp is too {Economy.UnityBand(s).Name.ToLowerInvariant()} to call {UpgradeLabel(id)}.";
        if (PowerAims(id) && at == null) return $"{UpgradeLabel(id)} needs a point on the map.";
        return null;
    }

    /// <summary>
    /// Casts a power once per wave (the cast order, so it works while paused). Marks it spent and toasts the refusal or the
    /// call; the spirit warriors and guardian wolves appear at once; the bison lane and the storm start at the point.
    /// Returns false when refused.
    /// </summary>
    public static bool CastPower(GameState s, string id, (int X, int Y)? at = null)
    {
        var error = CastError(s, id, at);
        if (error != null)
        {
            State.AddMessage(s, error);
            return false;
        }
        s.PowersUsed.Add(id);
        Allies.CallAllies(s, id);
        Effects.StartEffect(s, id, at);
        State.AddMessage(s, $"{UpgradeLabel(id)} called.");
        return true;
    }

    /// <summary>Buys an upgrade once: takes the gift value and goods and toasts it. False when owned or short.</summary>
    public static bool BuyUpgrade(GameState s, string id)
    {
        if (!Defs.Cur.UpgradeDefs.ContainsKey(id) || HasUpgrade(s, id) || UpgradeNeeds(s, id) != null || MissingFor(s, id).Count > 0) return false;
        foreach (var (res, need) in UpgradeCost(id))
        {
            if (res == "gift") s.Gift -= need;
            else s.Store[res] -= need;
        }
        s.Upgrades.Add(id);
        int? horses = Def(id).StartHorses;
        if (horses is int h and not 0) s.Horses = Math.Min(State.HorseCap(s), s.Horses + h);
        State.AddMessage(s, Def(id).Toast);
        return true;
    }
}
