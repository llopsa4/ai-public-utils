using System.Linq;
using System.Text.Json.Nodes;
using CampFire.Sim;

namespace CampFire.Tests;

/// <summary>GP6 golden-call ports: jobs and orders.</summary>
public static partial class Ports
{
    static void JobsAndOrders()
    {
        JobPorts();
        OrderPorts();
        TickPorts();
    }

    // ---- src/sim/tick.ts (GP7) ----

    static void TickPorts()
    {
        const string m = "sim/tick";
        Replay.Fn(m, "newGame", a => Out(Sim.Tick.NewGame(Codec.Long(a[0])), (object?)null));
        Replay.Fn(m, "step", a =>
        {
            var s = State0(a, out _);
            Sim.Tick.Step(s, Given(a, 1) ? Codec.Int(a[1]) : 1);
            return Out(Void, s, null);
        });
    }

    // ---- src/sim/jobs.ts ----

    static void JobPorts()
    {
        const string m = "sim/jobs";
        Replay.Fn(m, "workRate", a =>
        {
            var s = State0(a, out var d);
            return Out(Sim.Jobs.WorkRate(s, d.Get<Person>(a[1]), Str(a[2])), null, null, null);
        });
        Replay.Fn(m, "storeBlocked", a =>
        {
            var s = State0(a, out var d);
            return Out(Sim.Jobs.StoreBlocked(s, d.Get<Person>(a[1])), null, null);
        });
        Replay.Fn(m, "stepPerson", a =>
        {
            var s = State0(a, out var d);
            Sim.Jobs.StepPerson(s, d.Get<Person>(a[1]));
            return Out(Void, s, null);
        });
        Replay.Fn(m, "stepCorrals", a =>
        {
            var s = State0(a, out _);
            Sim.Jobs.StepCorrals(s);
            return Out(Void, s);
        });
    }

    // ---- src/sim/orders.ts ----

    static void OrderPorts()
    {
        const string m = "sim/orders";
        Replay.Fn(m, "queueOrders", a =>
        {
            var s = State0(a, out var d);
            var queued = d.Get<System.Collections.Generic.List<Order>>(a[1]);
            int before = s.Orders.Count;
            Sim.Orders.QueueOrders(s, queued);
            // The pushed orders are now the same objects as the argument's: TypeScript records them as refs into the state.
            var refs = new JsonArray(queued.Select((_, i) => (JsonNode?)new JsonObject { ["$ref"] = new JsonArray(0, "orders", before + i) }).ToArray());
            return new Outcome(Codec.Encode(new JsonObject { ["$u"] = 1 }), new JsonNode?[] { Codec.Encode(s), refs });
        });
        Replay.Fn(m, "flushOrders", a =>
        {
            var s = State0(a, out _);
            Sim.Orders.FlushOrders(s);
            return Out(Void, s);
        });
        Replay.Fn(m, "spreadTargets", a =>
        {
            var s = State0(a, out var d);
            var movers = Given(a, 3) ? d.Get<System.Collections.Generic.List<int>>(a[3]).ToArray() : System.Array.Empty<int>();
            return Out(Sim.Orders.SpreadTargets(s, TileArg(a, a[1]), Codec.Int(a[2]), movers), null, null, null, null);
        });
        Replay.Fn(m, "applyOrder", a =>
        {
            var s = State0(a, out var d);
            Sim.Orders.ApplyOrder(s, d.Get<Order>(a[1]));
            return Out(Void, s, null);
        });
    }
}
