using System.Linq;
using System.Text.Json.Nodes;
using CampFire.Sim;

namespace CampFire.Tests;

/// <summary>
/// Golden-call ports: each one decodes a call's TypeScript arguments, runs the C# port and encodes what came out in the
/// TypeScript shape (<see cref="Replay"/>). Each port row (GP3 onwards) adds its modules here, one method per module.
/// </summary>
public static partial class Ports
{
    public static void RegisterAll()
    {
        Rng();
        Map();
        WorldCore();
        BuildingsAndEconomy();
        AnimalsCombatWaves();
        JobsAndOrders();
        RenderMaths();
    }

    /// <summary>src/sim/rng.ts: the state is {"s": uint32}.</summary>
    static void Rng()
    {
        Replay.Fn("sim/rng", "makeRng", a => Outcome.Of(RngNode(new Sim.Rng(Codec.Long(a[0]))), 1));
        Replay.Fn("sim/rng", "rngNext", a =>
        {
            var r = new Sim.Rng(Codec.Long(a[0]!["s"]));
            double x = r.Next();
            return new Outcome(Codec.F(x), new[] { RngNode(r) });
        });
    }

    static JsonNode RngNode(Sim.Rng r) => new JsonObject { ["s"] = r.S };

    /// <summary>src/sim/map.ts.</summary>
    static void Map()
    {
        Replay.Const("sim/map", "FIRE_HALF", () => GameMap.FireHalf());
        Replay.Fn("sim/map", "campCentre", a =>
        {
            var fire = a[0]!["fire"]!.AsArray();
            var (x, y) = GameMap.CampCentre(Codec.Int(fire[0]), Codec.Int(fire[1]));
            return Outcome.Of(new JsonArray(x, y), 1);
        });
        Replay.Fn("sim/map", "tileIndex", a => Outcome.Of(Codec.Int(a[2]) * Codec.Int(a[0]!["size"]) + Codec.Int(a[1]), 3));
        Replay.Fn("sim/map", "inBounds", a =>
        {
            var m = new GameMap { Size = Codec.Int(a[0]!["size"]) };
            return Outcome.Of(m.InBounds(Codec.Int(a[1]), Codec.Int(a[2])), 3);
        });
        Replay.Fn("sim/map", "generateMap", a => Outcome.Of(MapNode(GameMap.Generate(Codec.Long(a[0]), Codec.Element(a[1]))), 2));
    }

    /// <summary>A GameMap in the TypeScript shape ({seed, size, tiles, amount, fire, prebuilt: [{type, at}]}).</summary>
    public static JsonNode MapNode(GameMap m) => new JsonObject
    {
        ["seed"] = m.Seed,
        ["size"] = m.Size,
        ["tiles"] = new JsonArray(m.Tiles.Select(t => (JsonNode?)t).ToArray()),
        ["amount"] = new JsonArray(m.Amount.Select(v => (JsonNode?)v).ToArray()),
        ["fire"] = new JsonArray(m.Fire[0], m.Fire[1]),
        ["prebuilt"] = new JsonArray(m.Prebuilt.Select(p => (JsonNode?)new JsonObject
        {
            ["type"] = p.Type,
            ["at"] = new JsonArray(p.At.X, p.At.Y),
        }).ToArray()),
    };
}
