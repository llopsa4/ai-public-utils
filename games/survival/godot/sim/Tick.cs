using System;
using System.Collections.Generic;

namespace CampFire.Sim;

/// <summary>
/// src/sim/tick.ts: the simulation loop, a fixed tick of 10 per second; orders are applied at the start of each tick.
/// </summary>
public static class Tick
{
    /// <summary>A fresh run: map, buildings, 20 people housed as far as the tipis allow.</summary>
    public static GameState NewGame(long seed)
    {
        var s = State.CreateState(seed);
        People.SpawnPeople(s);
        People.AssignHousing(s);
        Animals.SpawnStartHerds(s);
        return s;
    }

    /// <summary>Queues orders for the next tick (re-exported by tick.ts from orders.ts).</summary>
    public static void QueueOrders(GameState s, IEnumerable<Order> orders) => Orders.QueueOrders(s, orders);

    static void StepOnce(GameState s)
    {
        Orders.FlushOrders(s);
        // Berries regrow slowly up to their maximum.
        var berry = Defs.Cur.Tiles["berry"];
        var tiles = s.Map.Tiles;
        var amount = s.Map.Amount;
        for (int i = 0; i < tiles.Count; i++)
            if (tiles[i] == "berry" && amount[i] < berry.Food) amount[i] = Math.Min(berry.Food, amount[i] + berry.Regrow);
        // TypeScript's for-of over s.people sees people added during the loop and skips none removed after the cursor;
        // an index loop over the live list does the same.
        var people = s.People;
        for (int i = 0; i < people.Count; i++) Jobs.StepPerson(s, people[i]);
        Buildings.SyncWorkers(s);
        Jobs.StepCorrals(s);
        Animals.StepAnimals(s);
        Allies.StepAllies(s);
        Effects.StepEffects(s);
        Combat.StepEnemies(s);
        s.Tick++;
        Economy.StepEconomy(s);
        Waves.StepWaves(s);
    }

    /// <summary>Advances the simulation by `n` ticks; a finished run (`state.result`) stops advancing.</summary>
    public static void Step(GameState s, int n = 1)
    {
        for (int i = 0; i < n && s.Result == null; i++) StepOnce(s);
    }
}
