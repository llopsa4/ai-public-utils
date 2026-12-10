using System.Collections.Generic;
using System.Linq;
using System.Text.Json.Nodes;
using CampFire.Sim;

namespace CampFire.Tests;

/// <summary>GP5 golden-call ports: animals, combat, waves.</summary>
public static partial class Ports
{
    static void AnimalsCombatWaves()
    {
        AnimalPorts();
        CombatPorts();
        WavePorts();
    }

    /// <summary>A result that TypeScript leaves `undefined` when there is none.</summary>
    static object? OrVoid(object? x) => x ?? Void;

    // ---- src/sim/animals.ts ----

    static void AnimalPorts()
    {
        const string m = "sim/animals";
        Replay.Const(m, "ANIMALS", () => DataNode("animals", "kinds"));
        Replay.Const(m, "ANIMAL_DATA", () => DataNode("animals"));
        Replay.Fn(m, "animalsOf", a =>
        {
            var s = State0(a, out _);
            return Out(Sim.Animals.AnimalsOf(s), s);
        });
        Replay.Fn(m, "liveAnimals", a =>
        {
            var s = State0(a, out _);
            return Out(Sim.Animals.LiveAnimals(s), s);
        });
        Replay.Fn(m, "carcasses", a =>
        {
            var s = State0(a, out _);
            return Out(Sim.Animals.Carcasses(s), s);
        });
        Replay.Fn(m, "animalById", a =>
        {
            var s = State0(a, out _);
            return Out(OrVoid(Sim.Animals.AnimalById(s, Given(a, 1) ? Codec.Int(a[1]) : null)), s, null);
        });
        Replay.Fn(m, "spottingDistance", a => Out(Sim.Animals.SpottingDistance(State0(a, out _)), (object?)null));
        Replay.Fn(m, "addHerd", a =>
        {
            var s = State0(a, out _);
            return Out(Sim.Animals.AddHerd(s, Str(a[1]), TileArg(a, a[2])), s, null, null);
        });
        Replay.Fn(m, "hurtAnimal", a =>
        {
            var s = State0(a, out var d);
            var (fx, fy) = Point(a, 3);
            Sim.Animals.HurtAnimal(s, d.Get<Animal>(a[1]), Codec.Num(a[2]), fx, fy);
            return Out(Void, s, null, null, null);
        });
        Replay.Fn(m, "spawnStartHerds", a =>
        {
            var s = State0(a, out _);
            Sim.Animals.SpawnStartHerds(s);
            return Out(Void, s);
        });
        Replay.Fn(m, "stepAnimals", a =>
        {
            var s = State0(a, out _);
            Sim.Animals.StepAnimals(s);
            return Out(Void, s);
        });
        Replay.Fn(m, "takeLoad", a =>
        {
            var animal = new Codec.Decoder(a).Get<Animal>(a[0]);
            return Out(Sim.Animals.TakeLoad(animal), animal);
        });
    }

    // ---- src/sim/combat.ts ----

    /// <summary>A Walls in the TypeScript shape: a Uint8Array grid, a Map of building by tile, a key.</summary>
    static JsonNode? WallsNode(Walls? w) => w == null ? null : new JsonObject
    {
        ["grid"] = new JsonObject { ["$ta"] = "Uint8Array", ["v"] = new JsonArray(w.Grid.Select(b => (JsonNode?)(int)b).ToArray()) },
        ["byTile"] = new JsonObject
        {
            ["$map"] = new JsonArray(w.ByTile.Select(kv => (JsonNode?)new JsonArray(kv.Key, Codec.Encode(kv.Value))).ToArray()),
        },
        ["key"] = w.Key,
    };

    static Walls WallsArg(JsonArray a, int i)
    {
        var d = new Codec.Decoder(a);
        var n = Codec.Resolve(a, a[i])!;
        var w = new Walls
        {
            Grid = n["grid"]!["v"]!.AsArray().Select(x => (byte)Codec.Int(x)).ToArray(),
            Key = Str(n["key"]),
        };
        foreach (var e in n["byTile"]!["$map"]!.AsArray())
            w.ByTile[Codec.Int(e![0])] = d.Get<Building>(e[1]);
        return w;
    }

    static void CombatPorts()
    {
        const string m = "sim/combat";
        Replay.Const(m, "ENEMIES", () => DataNode("enemies", "enemies"));
        Replay.Fn(m, "fighterOf", a =>
        {
            var s = State0(a, out var d);
            return Out(Sim.Combat.FighterOf(s, d.Get<Person>(a[1])), null, null);
        });
        Replay.Fn(m, "wallsOf", a => Out(WallsNode(Sim.Combat.WallsOf(State0(a, out _))), (object?)null));
        Replay.Fn(m, "firstWallOnLine", a =>
            Out(Sim.Combat.FirstWallOnLine(Codec.Int(a[0]), WallsArg(a, 1), Codec.Num(a[2]), Codec.Num(a[3]), Codec.Num(a[4]), Codec.Num(a[5])),
                null, null, null, null, null, null));
        Replay.Fn(m, "stepEnemies", a =>
        {
            var s = State0(a, out _);
            Sim.Combat.StepEnemies(s);
            return Out(Void, s);
        });
        Replay.Fn(m, "stepFighter", a =>
        {
            var s = State0(a, out var d);
            return Out(Sim.Combat.StepFighter(s, d.Get<Person>(a[1])), s, null);
        });
        Replay.Fn(m, "stepFlee", a =>
        {
            var s = State0(a, out var d);
            return Out(Sim.Combat.StepFlee(s, d.Get<Person>(a[1])), s, null);
        });
    }

    // ---- src/sim/waves.ts ----

    static void WavePorts()
    {
        const string m = "sim/waves";
        Replay.Fn(m, "scoutsStaffed", a => Out(Sim.Waves.ScoutsStaffed(State0(a, out _)), (object?)null));
        Replay.Fn(m, "stepWaves", a =>
        {
            var s = State0(a, out _);
            Sim.Waves.StepWaves(s);
            return Out(Void, s);
        });
        Replay.Fn(m, "waveBanner", a => Out(Sim.Waves.WaveBanner(State0(a, out _)), (object?)null));
    }
}
