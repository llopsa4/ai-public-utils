using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json.Nodes;
using CampFire.Sim;

namespace CampFire.Tests;

/// <summary>GP3 golden-call ports: state, people, seasons, effects, allies, occupancy.</summary>
public static partial class Ports
{
    static void WorldCore()
    {
        StatePorts();
        PeoplePorts();
        SeasonPorts();
        EffectPorts();
        AllyPorts();
        OccupancyPorts();
    }

    // ---- helpers ----

    /// <summary>A call's result and the given arguments as they stand after it (null: not changed by the port).</summary>
    static Outcome Out(object? result, params object?[] after) =>
        new(result == Void ? new JsonObject { ["$u"] = 1 } : Codec.Encode(result), after.Select(x => x == null ? null : Codec.Encode(x)).ToArray());

    /// <summary>The result of a function that returns nothing (TypeScript undefined).</summary>
    static readonly object Void = new();

    static (int X, int Y) TileArg(JsonNode root, JsonNode? n)
    {
        n = Codec.Resolve(root, n);
        return (Codec.Int(n![0]), Codec.Int(n[1]));
    }

    static JsonNode DataNode(string file, params string[] path)
    {
        var el = Data.Load(file);
        foreach (var p in path) el = el.GetProperty(p);
        return JsonNode.Parse(el.GetRawText())!;
    }

    static string Str(JsonNode? n) => n!.GetValue<string>();

    static Replay.Port NotReplayable(string why) => _ => throw new InvalidOperationException(why);

    // ---- src/sim/state.ts ----

    static void StatePorts()
    {
        const string m = "sim/state";
        Replay.Const(m, "TICKS_PER_SECOND", () => State.TicksPerSecond);
        Replay.Const(m, "FALLEN_TICKS", () => State.FallenTicks);
        Replay.Const(m, "DAY_TICKS", () => State.DayTicks);
        Replay.Const(m, "START_STORE", () => Codec.Encode(State.StartStore));
        Replay.Const(m, "TIPI_BEDS", () => State.TipiBeds);
        Replay.Fn(m, "footprint", a =>
        {
            (int X, int Y)? size = a.Count > 2 && a[2] != null && !Codec.IsTag(a[2], "$u") ? TileArg(a, a[2]) : null;
            return Out(State.Footprint(Codec.Int(a[0]), Codec.Int(a[1]), size), null, null, null);
        });
        Replay.Fn(m, "footprintOf", a => Out(State.FootprintOf(Str(a[0]), Codec.Int(a[1]), Codec.Int(a[2])), null, null, null));
        Replay.Fn(m, "addBuilding", a =>
        {
            var s = new Codec.Decoder(a).Get<GameState>(a[0]);
            var b = State.AddBuilding(s, Str(a[1]), Codec.Int(a[2]), Codec.Int(a[3]), a[4]!.GetValue<bool>());
            return Out(b, s, null, null, null, null);
        });
        Replay.Fn(m, "createState", a => Out(State.CreateState(Codec.Long(a[0])), (object?)null));
        Replay.Fn(m, "addMessage", a =>
        {
            var s = new Codec.Decoder(a).Get<GameState>(a[0]);
            State.AddMessage(s, Str(a[1]));
            return Out(Void, s, null);
        });
        Replay.Fn(m, "storeCap", a => Out(State.StoreCap(new Codec.Decoder(a).Get<GameState>(a[0]), Str(a[1])), null, null));
        Replay.Fn(m, "freeHorses", a => Out(State.FreeHorses(new Codec.Decoder(a).Get<GameState>(a[0])), (object?)null));
        Replay.Fn(m, "horseCap", a => Out(State.HorseCap(new Codec.Decoder(a).Get<GameState>(a[0])), (object?)null));
    }

    // ---- src/sim/people.ts ----

    static void PeoplePorts()
    {
        const string m = "sim/people";
        Replay.Const(m, "ages", () => DataNode("jobs", "ages"));
        Replay.Fn(m, "speedOf", a => Out(People.SpeedOf(new Codec.Decoder(a).Get<Person>(a[0])), (object?)null));
        Replay.Fn(m, "canWork", a => Out(People.CanWork(new Codec.Decoder(a).Get<Person>(a[0]), Str(a[1])), null, null));
        Replay.Fn(m, "releaseJob", a =>
        {
            var p = new Codec.Decoder(a).Get<Person>(a[0]);
            People.ReleaseJob(p);
            return Out(Void, p);
        });
        Replay.Fn(m, "idleTask", a => Out(a.Count > 0 && a[0] != null && !Codec.IsTag(a[0], "$u") ? People.IdleTask(Codec.Num(a[0])) : People.IdleTask(),
            new object?[a.Count]));
        Replay.Fn(m, "walkable", a => Out(People.Walkable(new Codec.Decoder(a).Get<GameState>(a[0]), Codec.Int(a[1]), Codec.Int(a[2])), null, null, null));
        Replay.Fn(m, "findPath", a =>
        {
            var s = new Codec.Decoder(a).Get<GameState>(a[0]);
            return Out(People.FindPath(s, (Codec.Num(a[1]![0]), Codec.Num(a[1]![1])), TileArg(a, a[2])), null, null, null);
        });
        Replay.Fn(m, "findGridPath", NotReplayable("findGridPath takes callbacks; every call is skipped"));
        Replay.Fn(m, "beginWalk", a =>
        {
            var d = new Codec.Decoder(a);
            var s = d.Get<GameState>(a[0]);
            var p = d.Get<Person>(a[1]);
            string? goal = a[3] == null || Codec.IsTag(a[3], "$u") ? null : Str(a[3]);
            var target = TileArg(a, a[2]);
            bool ok = People.BeginWalk(s, p, target, goal);
            // The target array now sits in p.task too, so the recorder writes it as a ref: same value, reported as "after".
            return Out(ok, s, p, target, null);
        });
        Replay.Fn(m, "movePerson", a =>
        {
            var d = new Codec.Decoder(a);
            var s = d.Get<GameState>(a[0]);
            var p = d.Get<Person>(a[1]);
            return Out(People.MovePerson(s, p), s, p);
        });
        Replay.Fn(m, "sexForId", a => Out(People.SexForId(Codec.Int(a[0])), (object?)null));
        Replay.Fn(m, "sexOf", a =>
        {
            var sex = a[0]!["sex"];
            return Out(People.SexOf(Codec.Int(a[0]!["id"]), sex == null || Codec.IsTag(sex, "$u") ? null : Str(sex)), (object?)null);
        });
        Replay.Fn(m, "makePerson", a =>
        {
            var s = new Codec.Decoder(a).Get<GameState>(a[0]);
            var p = People.MakePerson(s, Codec.Int(a[1]), Str(a[2]), Str(a[3]), Codec.Num(a[4]), Codec.Num(a[5]));
            return Out(p, s, null, null, null, null, null);
        });
        Replay.Fn(m, "spawnSpots", a => Out(People.SpawnSpots(new Codec.Decoder(a).Get<GameState>(a[0])), (object?)null));
        Replay.Fn(m, "removePerson", a =>
        {
            var s = new Codec.Decoder(a).Get<GameState>(a[0]);
            People.RemovePerson(s, Codec.Int(a[1]));
            return Out(Void, s, null);
        });
        Replay.Fn(m, "pickName", a => Out(People.PickName(new Codec.Decoder(a).Get<GameState>(a[0])), (object?)null));
        Replay.Fn(m, "spawnPeople", a =>
        {
            var s = new Codec.Decoder(a).Get<GameState>(a[0]);
            People.SpawnPeople(s);
            return Out(Void, s);
        });
        Replay.Fn(m, "assignHousing", a =>
        {
            var s = new Codec.Decoder(a).Get<GameState>(a[0]);
            People.AssignHousing(s);
            return Out(Void, s);
        });
    }

    // ---- src/sim/seasons.ts ----

    static void SeasonPorts()
    {
        const string m = "sim/seasons";
        static int TickOf(JsonNode? s) => Codec.Int(s!["tick"]);
        Replay.Const(m, "SEASONS", () => new JsonArray(Seasons.Order.Select(x => (JsonNode?)x).ToArray()));
        Replay.Fn(m, "seasonAt", a => Out(Seasons.SeasonAt(Codec.Int(a[0])), (object?)null));
        Replay.Fn(m, "seasonOf", a => Out(Seasons.SeasonAt(TickOf(a[0])), (object?)null));
        Replay.Fn(m, "seasonLabel", a => Out(Seasons.SeasonLabel(Str(a[0])), (object?)null));
        Replay.Fn(m, "yearOf", a => Out(Seasons.YearOf(TickOf(a[0])), (object?)null));
        Replay.Fn(m, "dayInSeason", a => Out(Seasons.DayInSeason(TickOf(a[0])), (object?)null));
        Replay.Fn(m, "seasonal", a => Out(Seasons.Seasonal(TickOf(a[0]), Str(a[1])), null, null));
        Replay.Fn(m, "seasonStarts", a => Out(Seasons.SeasonStarts(Codec.Int(a[0])), (object?)null));
        Replay.Fn(m, "announceSeason", a =>
        {
            var s = new Codec.Decoder(a).Get<GameState>(a[0]);
            Seasons.AnnounceSeason(s);
            return Out(Void, s);
        });
    }

    // ---- src/sim/effects.ts ----

    static void EffectPorts()
    {
        const string m = "sim/effects";
        Replay.Const(m, "STORM_RADIUS", () => Codec.F(Effects.StormRadius));
        Replay.Const(m, "BISON_HALF_WIDTH", () => Codec.F(Effects.BisonHalfWidth));
        Replay.Fn(m, "isEffectPower", a => Out(Effects.IsEffectPower(Str(a[0])), (object?)null));
        Replay.Fn(m, "effectsOf", a =>
        {
            var s = new Codec.Decoder(a).Get<GameState>(a[0]);
            return Out(Effects.EffectsOf(s), s);
        });
        Replay.Fn(m, "bisonDirection", a => Out(Effects.BisonDirection(Codec.Int(a[0]), TileArg(a, a[1])), null, null));
        Replay.Fn(m, "bisonLane", a =>
        {
            var (start, dir, run) = Effects.BisonLane(Codec.Int(a[0]), TileArg(a, a[1]));
            return Out(new JsonObject { ["start"] = Codec.Encode(start), ["dir"] = Codec.Encode(dir), ["run"] = Codec.F(run) }, null, null);
        });
        Replay.Fn(m, "startEffect", a =>
        {
            var s = new Codec.Decoder(a).Get<GameState>(a[0]);
            (int X, int Y)? at = a.Count > 2 && a[2] != null && !Codec.IsTag(a[2], "$u") ? TileArg(a, a[2]) : null;
            return Out(Effects.StartEffect(s, Str(a[1]), at), s, null, null);
        });
        Replay.Fn(m, "stormSlow", a =>
        {
            var d = new Codec.Decoder(a);
            var s = d.Get<GameState>(a[0]);
            return Out(Effects.StormSlow(s, d.Get<Enemy>(a[1])), s, null);
        });
        Replay.Fn(m, "stepEffects", a =>
        {
            var s = new Codec.Decoder(a).Get<GameState>(a[0]);
            Effects.StepEffects(s);
            return Out(Void, s);
        });
    }

    // ---- src/sim/allies.ts ----

    static void AllyPorts()
    {
        const string m = "sim/allies";
        Replay.Const(m, "ALLIES", () => DataNode("enemies", "allies"));
        Replay.Fn(m, "allyKindOf", a => Out((object?)Allies.AllyKindOf(Str(a[0])) ?? Void, (object?)null));
        Replay.Fn(m, "alliesOf", a =>
        {
            var s = new Codec.Decoder(a).Get<GameState>(a[0]);
            return Out(Allies.AlliesOf(s), s);
        });
        Replay.Fn(m, "callAllies", a =>
        {
            var s = new Codec.Decoder(a).Get<GameState>(a[0]);
            return Out(Allies.CallAllies(s, Str(a[1])), s, null);
        });
        Replay.Fn(m, "stepAllies", a =>
        {
            var s = new Codec.Decoder(a).Get<GameState>(a[0]);
            Allies.StepAllies(s);
            return Out(Void, s);
        });
    }

    // ---- src/sim/occupancy.ts ----

    static void OccupancyPorts()
    {
        const string m = "sim/occupancy";
        Replay.Fn(m, "heldTile", a => Out(Occupancy.HeldTile(new Codec.Decoder(a).Get<Person>(a[0])), (object?)null));
        Replay.Fn(m, "heldTiles", a =>
        {
            var s = new Codec.Decoder(a).Get<GameState>(a[0]);
            var except = a.Skip(1).Select(Codec.Int).ToArray();
            return Out(Occupancy.HeldTiles(s, except), new object?[a.Count]);
        });
        Replay.Fn(m, "isHeld", a =>
        {
            var d = new Codec.Decoder(a);
            return Out(Occupancy.IsHeld(d.Get<GameState>(a[0]), d.Get<HashSet<int>>(a[1]), TileArg(a, a[2])), null, null, null);
        });
        Replay.Fn(m, "nearestFreeTile", a =>
        {
            var d = new Codec.Decoder(a);
            var s = d.Get<GameState>(a[0]);
            var from = Codec.Resolve(a, a[1]);
            double fx, fy;
            if (from is JsonArray fa) (fx, fy) = (Codec.Num(fa[0]), Codec.Num(fa[1]));
            else (fx, fy) = (Codec.Num(from!["x"]), Codec.Num(from!["y"]));
            return Out(Occupancy.NearestFreeTile(s, fx, fy, d.Get<HashSet<int>>(a[2])), null, null, null);
        });
        Replay.Fn(m, "freeTileAt", a =>
        {
            var d = new Codec.Decoder(a);
            var s = d.Get<GameState>(a[0]);
            return Out(Occupancy.FreeTileAt(s, d.Get<Person>(a[1]), TileArg(a, a[2])), null, null, null);
        });
    }
}
