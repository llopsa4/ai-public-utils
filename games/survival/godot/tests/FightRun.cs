using System;
using System.Linq;
using System.Text.Json.Nodes;
using CampFire.Sim;
using SimState = CampFire.Sim.State;

namespace CampFire.Tests;

/// <summary>
/// The fight-only run of scripts/parity/fight.ts (GP5): people who fight or flee, wild game, allies, effects, wolves, the
/// economy and waves, with draft / stance / attack as the only orders. Scenario traces with `"mode": "fight"` replay through
/// it; `"mode": "work"` starts from the same set-up camp and steps the real tick (<see cref="Sim.Tick"/>).
/// </summary>
public sealed class FightRun : Trace.IRun
{
    readonly GameState _s;
    /// <summary>True for the `work` mode: the whole tick of tick.ts (jobs, orders), not the fight-only loop.</summary>
    readonly bool _full;

    public FightRun(JsonObject scenario, bool full = false)
    {
        _full = full;
        var s = SimState.CreateState(Codec.Long(scenario["seed"]));
        People.SpawnPeople(s);
        People.AssignHousing(s);
        Sim.Animals.SpawnStartHerds(s);
        var setup = scenario["setup"] as JsonObject ?? new JsonObject();
        var added = (setup["buildings"] as JsonArray ?? new JsonArray())
            .Select(b => SimState.AddBuilding(s, Str(b!["type"]), Codec.Int(b["x"]), Codec.Int(b["y"]), true)).ToList();
        foreach (var u in setup["upgrades"] as JsonArray ?? new JsonArray()) s.Upgrades.Add(Str(u));
        s.Horses = setup["horses"] is { } h ? Codec.Int(h) : 0;
        foreach (var kv in setup["store"] as JsonObject ?? new JsonObject()) s.Store[kv.Key] = Codec.Num(kv.Value);
        if (setup["gift"] is { } gift) s.Gift = Codec.Num(gift);
        foreach (var g in setup["society"] as JsonArray ?? new JsonArray())
            foreach (var id in g!["ids"]!.AsArray()) s.People.First(p => p.Id == Codec.Int(id)).Society = Str(g["society"]);
        foreach (var q in setup["people"] as JsonArray ?? new JsonArray())
        {
            var p = s.People.First(x => x.Id == Codec.Int(q!["id"]));
            p.X = Codec.Num(q["x"]);
            p.Y = Codec.Num(q["y"]);
            if (q["job"] is JsonObject j) p.Job = new Job { Kind = Str(j["kind"]), Building = added[Codec.Int(j["building"])].Id };
        }
        _s = s;
    }

    static string Str(JsonNode? n) => n!.GetValue<string>();

    /// <summary>The live state (the GP7 bench reads the tick and the result).</summary>
    public GameState S => _s;

    static readonly GameMap NoMap = new();

    public JsonNode State(bool big = true)
    {
        if (big) return Codec.Encode(_s)!;
        var (map, blocked) = (_s.Map, _s.Blocked);
        _s.Map = NoMap;
        _s.Blocked = Array.Empty<bool>();
        try
        {
            var o = Codec.Encode(_s)!.AsObject();
            o.Remove("map");
            o.Remove("blocked");
            return o;
        }
        finally
        {
            (_s.Map, _s.Blocked) = (map, blocked);
        }
    }

    public void Queue(JsonArray orders)
    {
        var d = new Codec.Decoder(orders);
        Sim.Orders.QueueOrders(_s, orders.Select(o => d.Get<Order>(o)));
    }

    public void Step()
    {
        var s = _s;
        if (_full)
        {
            Sim.Tick.Step(s, 1);
            return;
        }
        if (s.Result != null) return;
        Sim.Orders.FlushOrders(s);
        foreach (var p in s.People.ToList()) StepPerson(s, p);
        Sim.Animals.StepAnimals(s);
        Allies.StepAllies(s);
        Effects.StepEffects(s);
        Combat.StepEnemies(s);
        s.Tick++;
        Economy.StepEconomy(s);
        Waves.StepWaves(s);
    }

    static void StepPerson(GameState s, Person p)
    {
        if (p.Cooldown > 0) p.Cooldown--;
        if (p.Drafted)
        {
            if (Combat.StepFighter(s, p) || p.Task.Step != "walk") return;
        }
        else if (s.Enemies.Count > 0 || p.Task.Step == "flee")
        {
            if (Combat.StepFlee(s, p)) return;
        }
        if (p.Task.Step != "walk") return;
        var r = People.MovePerson(s, p);
        if (r == "moving") return;
        p.Task = People.IdleTask(r == "blocked" ? Defs.Cur.StoreRetryTicks : 0);
    }
}
