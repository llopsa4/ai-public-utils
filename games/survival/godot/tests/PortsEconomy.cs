using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json.Nodes;
using CampFire.Sim;

namespace CampFire.Tests;

/// <summary>GP4 golden-call ports: buildings, upgrades, economy, labels, help.</summary>
public static partial class Ports
{
    static void BuildingsAndEconomy()
    {
        BuildingPorts();
        UpgradePorts();
        EconomyPorts();
        LabelPorts();
        HelpPorts();
    }

    static bool Given(JsonArray a, int i) => a.Count > i && a[i] != null && !Codec.IsTag(a[i], "$u");

    static GameState State0(JsonArray a, out Codec.Decoder d)
    {
        d = new Codec.Decoder(a);
        return d.Get<GameState>(a[0]);
    }

    /// <summary>x and y of a `{x, y}` argument (a person or a plain point).</summary>
    static (double X, double Y) Point(JsonArray a, int i)
    {
        var n = Codec.Resolve(a, a[i])!;
        return (Codec.Num(n["x"]), Codec.Num(n["y"]));
    }

    // ---- src/sim/buildings.ts ----

    static void BuildingPorts()
    {
        const string m = "sim/buildings";
        Replay.Const(m, "BUILDABLE", () => new JsonArray(Sim.Buildings.Buildable.Select(x => (JsonNode?)x).ToArray()));
        Replay.Const(m, "buildingDefs", () => DataNode("buildings", "types"));
        Replay.Fn(m, "buildingName", a => Out(Sim.Buildings.BuildingName(Str(a[0])), (object?)null));
        Replay.Fn(m, "placementError", a => Out(Sim.Buildings.PlacementError(State0(a, out _), Str(a[1]), Codec.Int(a[2]), Codec.Int(a[3])), null, null, null, null));
        Replay.Fn(m, "lineTiles", a => Out(Sim.Buildings.LineTiles(TileArg(a, a[0]), TileArg(a, a[1])), null, null));
        Replay.Fn(m, "lineSites", a =>
        {
            var r = Sim.Buildings.LineSites(State0(a, out _), Str(a[1]), TileArg(a, a[2]), TileArg(a, a[3]));
            var result = new JsonObject
            {
                ["tiles"] = Codec.Encode(r.Tiles),
                ["ok"] = Codec.Encode(r.Ok),
                ["error"] = r.Error,
            };
            return Out(result, null, null, null, null);
        });
        Replay.Fn(m, "placeBuilding", a =>
        {
            var s = State0(a, out _);
            var (b, error) = Sim.Buildings.PlaceBuilding(s, Str(a[1]), Codec.Int(a[2]), Codec.Int(a[3]));
            var result = new JsonObject();
            if (b != null) result["building"] = Codec.Encode(b);
            if (error != null) result["error"] = error;
            return Out(result, s, null, null, null);
        });
        Replay.Fn(m, "nextLineSite", a =>
        {
            var s = State0(a, out var d);
            return Out(Sim.Buildings.NextLineSite(s, d.Get<Building>(a[1]), Codec.Int(a[2])), null, null, null);
        });
        Replay.Fn(m, "cancelSite", a =>
        {
            var s = State0(a, out _);
            return Out(Sim.Buildings.CancelSite(s, Codec.Int(a[1])), s, null);
        });
        Replay.Fn(m, "removeBuilding", a =>
        {
            var s = State0(a, out _);
            Sim.Buildings.RemoveBuilding(s, Codec.Int(a[1]));
            return Out(Void, s, null);
        });
        Replay.Fn(m, "materialsComplete", a => Out(Sim.Buildings.MaterialsComplete(new Codec.Decoder(a).Get<Building>(a[0])), (object?)null));
        Replay.Fn(m, "nextHaulLoad", a =>
        {
            var s = State0(a, out var d);
            return Out(Sim.Buildings.NextHaulLoad(s, d.Get<Building>(a[1]), Codec.Int(a[2])), null, null, null);
        });
        Replay.Fn(m, "countJobs", a =>
            Out(Sim.Buildings.CountJobs(State0(a, out _), Codec.Int(a[1]), Str(a[2]), Given(a, 3) ? Codec.Int(a[3]) : -1), null, null, null, null));
        Replay.Fn(m, "ringState", a =>
        {
            var s = State0(a, out var d);
            var (fx, fy) = Point(a, 1);
            var from = Codec.Resolve(a, a[1])!;
            int? id = from["id"] == null || Codec.IsTag(from["id"], "$u") ? null : Codec.Int(from["id"]);
            var r = Sim.Buildings.RingState(s, fx, fy, id, d.Get<Building>(a[2]));
            return Out(r.Tile is { } t ? new JsonArray(t.X, t.Y) : r.Full ? JsonValue.Create("full") : null, null, null, null);
        });
        Replay.Fn(m, "ringSpot", a =>
        {
            var s = State0(a, out var d);
            var (fx, fy) = Point(a, 1);
            var from = Codec.Resolve(a, a[1])!;
            int? id = from["id"] == null || Codec.IsTag(from["id"], "$u") ? null : Codec.Int(from["id"]);
            return Out(Sim.Buildings.RingSpot(s, fx, fy, id, d.Get<Building>(a[2])), null, null, null);
        });
        Replay.Fn(m, "standsAt", a =>
        {
            var (px, py) = Point(a, 0);
            return Out(Sim.Buildings.StandsAt(px, py, new Codec.Decoder(a).Get<Building>(a[1])), null, null);
        });
        Replay.Fn(m, "plazaOf", a => Out(Sim.Buildings.PlazaOf(State0(a, out _).Buildings), (object?)null));
        Replay.Fn(m, "isSitting", a =>
        {
            var d = new Codec.Decoder(a);
            return Out(Sim.Buildings.IsSitting(d.Get<Person>(a[0]), d.Get<List<Building>>(a[1])), null, null);
        });
        Replay.Fn(m, "nearestBuilding", a =>
        {
            var (fx, fy) = Point(a, 1);
            return Out(Sim.Buildings.NearestBuilding(State0(a, out _), fx, fy, Str(a[2])), null, null, null);
        });
        Replay.Fn(m, "findAutoWork", a =>
        {
            var s = State0(a, out var d);
            return Out(Sim.Buildings.FindAutoWork(s, d.Get<Person>(a[1])), null, null);
        });
        Replay.Fn(m, "assignWorkers", a =>
        {
            var s = State0(a, out var d);
            var ids = d.Get<List<int>>(a[1]);
            return Out(Sim.Buildings.AssignWorkers(s, ids, Codec.Int(a[2])), s, null, null);
        });
        Replay.Fn(m, "syncWorkers", a =>
        {
            var s = State0(a, out _);
            Sim.Buildings.SyncWorkers(s);
            return Out(Void, s);
        });
    }

    // ---- src/sim/upgrades.ts ----

    static void UpgradePorts()
    {
        const string m = "sim/upgrades";
        Replay.Const(m, "UPGRADE_IDS", () => Codec.Encode(Sim.Upgrades.UpgradeIds));
        Replay.Const(m, "POWER_IDS", () => Codec.Encode(Sim.Upgrades.PowerIds));
        Replay.Fn(m, "upgradeLabel", a => Out(Sim.Upgrades.UpgradeLabel(Str(a[0])), (object?)null));
        Replay.Fn(m, "hasUpgrade", a => Out(Sim.Upgrades.HasUpgrade(State0(a, out _), Str(a[1])), null, null));
        Replay.Fn(m, "buildSpeed", a => Out(Sim.Upgrades.BuildSpeed(State0(a, out _)), (object?)null));
        Replay.Fn(m, "giftForBand", a => Out(Sim.Upgrades.GiftForBand(Str(a[0])), (object?)null));
        Replay.Fn(m, "missingRequirement", a => Out(Sim.Upgrades.MissingRequirement(State0(a, out _), Str(a[1])), null, null));
        Replay.Fn(m, "homeOf", a => Out(Sim.Upgrades.HomeOf(Str(a[0])), (object?)null));
        Replay.Fn(m, "bandOf", a => Out(Sim.Upgrades.BandOf(Str(a[0])), (object?)null));
        Replay.Fn(m, "upgradesOf", a => Out(Sim.Upgrades.UpgradesOf(Str(a[0])), (object?)null));
        Replay.Fn(m, "missingHome", a => Out(Sim.Upgrades.MissingHome(State0(a, out _), Str(a[1])), null, null));
        Replay.Fn(m, "missingBand", a => Out(Sim.Upgrades.MissingBand(State0(a, out _), Str(a[1])), null, null));
        Replay.Fn(m, "upgradeNeeds", a => Out(Sim.Upgrades.UpgradeNeeds(State0(a, out _), Str(a[1])), null, null));
        Replay.Fn(m, "missingFor", a => Out(Sim.Upgrades.MissingFor(State0(a, out _), Str(a[1])), null, null));
        Replay.Fn(m, "castError", a =>
            Out(Sim.Upgrades.CastError(State0(a, out _), Str(a[1]), Given(a, 2) ? TileArg(a, a[2]) : null), null, null, null));
        Replay.Fn(m, "castPower", a =>
        {
            var s = State0(a, out _);
            return Out(Sim.Upgrades.CastPower(s, Str(a[1]), Given(a, 2) ? TileArg(a, a[2]) : null), s, null, null);
        });
        Replay.Fn(m, "buyUpgrade", a =>
        {
            var s = State0(a, out _);
            return Out(Sim.Upgrades.BuyUpgrade(s, Str(a[1])), s, null);
        });
    }

    // ---- src/sim/economy.ts ----

    static void EconomyPorts()
    {
        const string m = "sim/economy";
        Replay.Const(m, "BANDS", () => DataNode("resources", "wotakuye", "bands"));
        Replay.Const(m, "EV", () => DataNode("resources", "wotakuye", "events"));
        Replay.Const(m, "HUNGRY_AT", () => Codec.F(Sim.Economy.HungryAt));
        Replay.Const(m, "HUNGRY_WORK", () => Codec.F(Sim.Economy.HungryWork));
        Replay.Const(m, "PEMMICAN_VALUE", () => Codec.F(Sim.Economy.PemmicanValue));
        Replay.Fn(m, "unityBand", a => Out(Sim.Economy.UnityBand(State0(a, out _)), (object?)null));
        Replay.Fn(m, "unityWork", a => Out(Sim.Economy.UnityWork(State0(a, out _)), (object?)null));
        Replay.Fn(m, "mealNeed", a => Out(Sim.Economy.MealNeed(State0(a, out _)), (object?)null));
        Replay.Fn(m, "coldPerPerson", a => Out(Sim.Economy.ColdPerPerson(State0(a, out _)), (object?)null));
        Replay.Fn(m, "stepEconomy", a =>
        {
            var s = State0(a, out _);
            Sim.Economy.StepEconomy(s);
            return Out(Void, s);
        });
    }

    // ---- src/sim/labels.ts ----

    static void LabelPorts()
    {
        const string m = "sim/labels";
        Replay.Fn(m, "labelText", a => Out(Sim.Labels.LabelText(Str(a[0]), Given(a, 1) ? Str(a[1]) : null), null, null));
        Replay.Fn(m, "englishLabel", a => Out(Sim.Labels.EnglishLabel(Str(a[0])), (object?)null));
        Replay.Fn(m, "displayLabel", a => Out(Sim.Labels.DisplayLabel(Str(a[0])), (object?)null));
        Replay.Fn(m, "carryText", a => Out(Sim.Labels.CarryText(new Codec.Decoder(a).Get<List<Person>>(a[0])), (object?)null));
    }

    // ---- src/sim/help.ts ----

    static void HelpPorts()
    {
        Replay.Fn("sim/help", "wotakuyeHelp", a => Out(Sim.Help.WotakuyeHelp(State0(a, out _)), (object?)null));
    }
}
