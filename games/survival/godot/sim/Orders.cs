using System;
using System.Collections.Generic;
using System.Linq;

namespace CampFire.Sim;

/// <summary>
/// Port of src/sim/orders.ts (DESIGN-slice.md `## Orders`): the scenes queue orders and they are applied at the start of the
/// next tick.
/// </summary>
public static class Orders
{
    /// <summary>Queues orders; they take effect at the start of the next tick (or at once while paused).</summary>
    public static void QueueOrders(GameState s, IEnumerable<Order> orders) => s.Orders.AddRange(orders);

    /// <summary>Applies and clears the queue. The game scene calls this alone while the game is paused.</summary>
    public static void FlushOrders(GameState s)
    {
        if (s.Orders.Count == 0) return;
        var list = s.Orders;
        s.Orders = new();
        foreach (var o in list) ApplyOrder(s, o);
    }

    static List<Person> PeopleOf(GameState s, IEnumerable<int>? ids)
    {
        var found = new List<Person>();
        foreach (int id in ids ?? Enumerable.Empty<int>())
        {
            var p = s.People.Find(q => q.Id == id);
            if (p != null) found.Add(p);
        }
        return found;
    }

    /// <summary>
    /// `n` distinct walkable tiles gathered around a target, nearest first (ties: row order), so a group ordered to one spot
    /// spreads out instead of stacking. Tiles held by anyone outside <paramref name="movers"/> are skipped
    /// (DESIGN-hunting.md `## No shared standing tile`). With `n` = 1 it is the target itself when free, or the nearest free
    /// walkable tile. Fewer than `n` only when the map has no more free tiles.
    /// </summary>
    public static List<(int X, int Y)> SpreadTargets(GameState s, (int X, int Y) to, int n, params int[] movers)
    {
        var held = Occupancy.HeldTiles(s, movers);
        for (int reach = (int)Math.Ceiling(Math.Sqrt(Math.Max(1, n))) + 2; ; reach *= 2)
        {
            var tiles = new List<((int X, int Y) T, double D)>();
            for (int y = to.Y - reach; y <= to.Y + reach; y++)
                for (int x = to.X - reach; x <= to.X + reach; x++)
                    if (People.Walkable(s, x, y) && !Occupancy.IsHeld(s, held, (x, y))) tiles.Add(((x, y), Js.Hypot(x - to.X, y - to.Y)));
            if (tiles.Count >= n || reach >= s.Map.Size)
            {
                // Every tile is distinct, so the order is total: ties on distance go to the row, then the column.
                tiles.Sort((a, b) =>
                {
                    double d = a.D - b.D;
                    if (d != 0) return d < 0 ? -1 : 1;
                    return a.T.Y != b.T.Y ? a.T.Y - b.T.Y : a.T.X - b.T.X;
                });
                return tiles.Take(n).Select(e => e.T).ToList();
            }
        }
    }

    static void OrderMove(GameState s, List<int> ids, (int X, int Y) at)
    {
        int n = s.Map.Size;
        var to = (Math.Min(n - 1, Math.Max(0, (int)Js.Round(at.X))), Math.Min(n - 1, Math.Max(0, (int)Js.Round(at.Y))));
        var who = PeopleOf(s, ids);
        var targets = SpreadTargets(s, to, who.Count, who.Select(p => p.Id).ToArray());
        for (int i = 0; i < who.Count; i++)
        {
            var p = who[i];
            // A drafted person keeps the job to go back to when undrafted.
            if (!p.Drafted) People.ReleaseJob(p);
            if (i >= targets.Count || !People.BeginWalk(s, p, targets[i], "idle")) State.AddMessage(s, $"{p.Name} can't reach there.");
            else if (p.Drafted)
            {
                p.Post = targets[i];
                p.AttackTarget = null;
            }
        }
    }

    static void OrderAssignTile(GameState s, Order o)
    {
        int n = s.Map.Size;
        var tile = o.Tile!.Value;
        int i = tile.Y * n + tile.X;
        string want = o.Job == "gather" ? "berry" : "forest";
        bool skippedDrafted = false;
        var refused = new List<Person>();
        foreach (var p in PeopleOf(s, o.Ids))
        {
            if (p.Drafted)
            {
                skippedDrafted = true;
                continue;
            }
            // A tile outside the map has no type (TypeScript reads undefined there).
            if (!People.CanWork(p, o.Job!) || i < 0 || i >= s.Map.Tiles.Count || s.Map.Tiles[i] != want || s.Map.Amount[i] <= 1e-6)
            {
                refused.Add(p);
                continue;
            }
            People.ReleaseJob(p);
            p.Job = new Job { Kind = o.Job!, Building = null, Tile = tile };
            p.Task = People.IdleTask();
        }
        // One message per order, not one per person.
        if (refused.Count == 1) State.AddMessage(s, $"{refused[0].Name} can't {o.Job} there.");
        else if (refused.Count > 1) State.AddMessage(s, $"{refused.Count} people can't {o.Job} there.");
        if (skippedDrafted) State.AddMessage(s, "Drafted people can't take work orders.");
    }

    static void OrderAssignBuilding(GameState s, List<int> ids, int buildingId)
    {
        var b = s.Buildings.Find(q => q.Id == buildingId);
        if (b == null) State.AddMessage(s, "That building is gone.");
        else if (!b.Done) AssignSite(s, ids, b.Id);
        else Buildings.AssignWorkers(s, ids, buildingId);
    }

    /// <summary>A site takes any adult as a builder (max 3 a site); material hauling is picked up by itself.</summary>
    static void AssignSite(GameState s, IEnumerable<int> ids, int siteId)
    {
        foreach (var p in PeopleOf(s, ids))
        {
            if (p.Drafted || !People.CanWork(p, "build") || Buildings.CountJobs(s, siteId, "build", p.Id) >= Defs.Cur.BuildMaxPerSite) continue;
            People.ReleaseJob(p);
            p.Job = new Job { Kind = "build", Building = siteId, Tile = null };
            p.Task = People.IdleTask();
        }
    }

    /// <summary>
    /// Places a site, or each segment of a dragged line in order (DESIGN-hunting.md `## Villager panel and building`). The
    /// segments share a `lineId`. Up to 3 of `builders` (adults who are not drafted, nearest the site first) build the first
    /// site at once; the rest of the selection keeps its jobs, and a toast says how many joined.
    /// </summary>
    static void OrderPlace(GameState s, Order o)
    {
        Building? first = null;
        var at = o.At!.Value;
        foreach (var t in new[] { at }.Concat(o.Line ?? Enumerable.Empty<(int X, int Y)>()))
        {
            var b = Buildings.PlaceBuilding(s, o.BuildingType, t.X, t.Y).Building;
            if (b == null) continue;
            if (o.Line is { Count: > 0 }) b.LineId = first?.Id ?? b.Id;
            first ??= b;
        }
        if (first == null || o.Builders is not { Count: > 0 }) return;
        var site = first;
        double Sd(Person p) => Js.Hypot(p.X - site.X, p.Y - site.Y);
        var able = PeopleOf(s, o.Builders)
            .Where(p => !p.Drafted && People.CanWork(p, "build"))
            .ToList();
        // Array.prototype.sort is stable; the ids break every tie unless a person is listed twice.
        able = able.OrderBy(p => p, Comparer<Person>.Create((a, b) =>
        {
            double d = Sd(a) - Sd(b);
            return d != 0 ? (d < 0 ? -1 : 1) : a.Id - b.Id;
        })).Take(Defs.Cur.BuildMaxPerSite).ToList();
        AssignSite(s, able.Select(p => p.Id), site.Id);
        State.AddMessage(s, $"{able.Count} of {o.Builders.Count} joined the build");
    }

    /// <summary>
    /// Right-click an animal or a carcass (DESIGN-hunting.md `## Hunting`): adults hunt that animal, or fetch the carcass's
    /// next load. A lodge hunter keeps the lodge; drafted fighters keep to wolves.
    /// </summary>
    static void OrderHunt(GameState s, List<int> ids, int animalId)
    {
        var a = Animals.AnimalById(s, animalId);
        if (a == null || (a.Dead && a.Meat <= 1e-9 && a.Hides <= 0))
        {
            State.AddMessage(s, "That animal is gone.");
            return;
        }
        int refused = 0;
        foreach (var p in PeopleOf(s, ids))
        {
            if (p.Drafted) continue;
            if (!People.CanWork(p, "hunt"))
            {
                refused++;
                continue;
            }
            if (p.Job?.Kind == "hunt") p.Job.Animal = new Opt<int?>(a.Id);
            else
            {
                People.ReleaseJob(p);
                p.Job = new Job { Kind = "hunt", Building = null, Tile = null, Animal = new Opt<int?>(a.Id) };
            }
            // A load in hand goes to the store first; otherwise the hunt starts now.
            if (p.Task.Step != "deliver") p.Task = People.IdleTask();
        }
        if (refused > 0) State.AddMessage(s, refused == 1 ? "Only adults can hunt." : $"{refused} people can't hunt.");
    }

    static void OrderDraft(GameState s, List<int> ids, bool on)
    {
        int adults = 0;
        foreach (var p in PeopleOf(s, ids))
        {
            if (!Defs.Cur.Ages[p.Age].Draft) continue;
            adults++;
            if (p.Drafted == on) continue;
            p.Drafted = on;
            // A drafted lancer takes a free horse when the camp can ride; undrafting gives it back.
            p.Mounted = on && p.Society == "lancers" && Upgrades.HasUpgrade(s, "riders") && State.FreeHorses(s) > 0;
            // Drafting stops whatever they were doing; the job stays and resumes when undrafted.
            p.Task = People.IdleTask();
            p.AttackTarget = null;
            // The post is the person's own tile, or the nearest free one when someone else holds it.
            p.Post = on ? Occupancy.FreeTileAt(s, p, ((int)Js.Round(p.X), (int)Js.Round(p.Y))) : null;
        }
        if (adults == 0) State.AddMessage(s, "Only adults can be drafted.");
    }

    public static void ApplyOrder(GameState s, Order o)
    {
        switch (o.Type)
        {
            case "place":
                OrderPlace(s, o);
                return;
            case "cancel":
                Buildings.CancelSite(s, o.BuildingId);
                return;
            case "move":
                OrderMove(s, o.Ids!, o.To!.Value);
                return;
            case "assign":
                if (o.Building != null) OrderAssignBuilding(s, o.Ids!, o.BuildingId);
                else OrderAssignTile(s, o);
                return;
            case "draft":
                OrderDraft(s, o.Ids!, o.On!.Value);
                return;
            case "attack":
                // Only drafted people take it; the others keep working (or fleeing).
                if (s.Enemies.Any(e => e.Id == o.Enemy)) foreach (var p in PeopleOf(s, o.Ids)) if (p.Drafted) p.AttackTarget = o.Enemy;
                return;
            case "hunt":
                OrderHunt(s, o.Ids!, o.Animal!.Value);
                return;
            case "stance":
                foreach (var p in PeopleOf(s, o.Ids)) if (p.Drafted) p.Stance = o.Stance!;
                return;
            case "speed":
                if (o.Value is 1 or 2 or 4) s.Speed = o.Value.Value;
                return;
            case "pause":
                s.Paused = o.On!.Value;
                return;
            case "buy":
                if (Upgrades.UpgradeIds.Contains(o.Upgrade!)) Upgrades.BuyUpgrade(s, o.Upgrade!);
                return;
            case "cast":
                Upgrades.CastPower(s, o.Power!, o.At);
                return;
        }
    }
}
