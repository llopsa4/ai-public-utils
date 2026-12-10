using System;
using System.Collections.Generic;
using System.Runtime.CompilerServices;

namespace CampFire.Sim;

/// <summary>
/// Port of src/sim/jobs.ts (DESIGN-slice.md `## Jobs`): a worker cycles walk -> work -> walk to the store -> deliver. Gather
/// (berry tiles and gathering spots), chop, hunt, haul, build, dry, heal and the stations (scout, drill, tend).
/// </summary>
public static class Jobs
{
    /// <summary>A job that works one tile for one resource (TypeScript `TILE_JOBS`).</summary>
    readonly record struct TileJob(string Res, string Tile, double Rate, double Carry);

    static TileJob? TileJobOf(string kind)
    {
        var d = Defs.Cur;
        return kind switch
        {
            "gather" => new TileJob(Res.Food, "berry", d.GatherRate, d.GatherCarry),
            "chop" => new TileJob(Res.Wood, "forest", d.ChopRate, d.ChopCarry),
            _ => null,
        };
    }

    static int Retry => Defs.Cur.StoreRetryTicks;

    /// <summary>Work units per tick: base rate x age x Wotakuye x hunger (x1.5 at a gathering spot; gathering x the season).</summary>
    public static double WorkRate(GameState s, Person p, string kind)
    {
        double? bas = kind == "build" ? Defs.Cur.BuildRate : TileJobOf(kind)?.Rate;
        if (bas == null || !People.CanWork(p, kind)) return 0;
        double rate = bas.Value * Defs.Cur.Ages[p.Age].Rate * Economy.UnityWork(s) * (p.Hunger >= Economy.HungryAt ? Economy.HungryWork : 1);
        if (kind == "build") rate *= Upgrades.BuildSpeed(s);
        if (kind == "gather")
        {
            rate *= Seasons.Seasonal(s, "gatherRate");
            if (p.Job?.Building != null) rate *= Defs.Cur.GatherSpotBonus;
        }
        return rate;
    }

    static Building? BuildingOf(GameState s, int? id) => id == null ? null : s.Buildings.Find(b => b.Id == id);

    static bool TileHasResource(GameState s, Job job)
    {
        var def = TileJobOf(job.Kind);
        if (def == null || job.Tile is not (int tx, int ty)) return false;
        int i = ty * s.Map.Size + tx;
        return s.Map.Tiles[i] == def.Value.Tile && s.Map.Amount[i] > 1e-6;
    }

    /// <summary>The nearest forest tile with wood within `searchRadius` of a tile (ties: first in row order).</summary>
    static (int X, int Y)? NearbyForest(GameState s, (int X, int Y) from)
    {
        double r = Defs.Cur.ChopSearchRadius;
        (int X, int Y)? best = null;
        double bestD = double.PositiveInfinity;
        for (int y = from.Y - (int)r; y <= from.Y + (int)r; y++)
            for (int x = from.X - (int)r; x <= from.X + (int)r; x++)
            {
                if (x < 0 || y < 0 || x >= s.Map.Size || y >= s.Map.Size) continue;
                int i = y * s.Map.Size + x;
                if (s.Map.Tiles[i] != "forest" || s.Map.Amount[i] <= 1e-6) continue;
                double d = Js.Hypot(x - from.X, y - from.Y);
                if (d <= r && d < bestD)
                {
                    bestD = d;
                    best = (x, y);
                }
            }
        return best;
    }

    /// <summary>The fullest berry tile within a gathering spot's radius (ties: first in row order).</summary>
    static (int X, int Y)? PickSpotTile(GameState s, Building spot)
    {
        double r = Defs.Cur.GatherSpotRadius;
        double cx = spot.X + 0.5;
        double cy = spot.Y + 0.5;
        (int X, int Y)? best = null;
        double bestAmount = 1e-6;
        for (int y = (int)Math.Floor(cy - r); y <= (int)Math.Ceiling(cy + r); y++)
            for (int x = (int)Math.Floor(cx - r); x <= (int)Math.Ceiling(cx + r); x++)
            {
                if (x < 0 || y < 0 || x >= s.Map.Size || y >= s.Map.Size) continue;
                int i = y * s.Map.Size + x;
                if (s.Map.Tiles[i] != "berry" || Js.Hypot(x - cx, y - cy) > r) continue;
                if (s.Map.Amount[i] > bestAmount)
                {
                    bestAmount = s.Map.Amount[i];
                    best = (x, y);
                }
            }
        return best;
    }

    static (int X, int Y) OwnTile(Person p) => ((int)Js.Round(p.X), (int)Js.Round(p.Y));

    /// <summary>
    /// Waits for a free tile (DESIGN-hunting.md `## No shared standing tile`): stays put when no one else holds the
    /// person's tile, else walks to the nearest free one; tries again after Retry. The job is kept.
    /// </summary>
    static void WaitNearby(GameState s, Person p)
    {
        var held = Occupancy.HeldTiles(s, p.Id);
        var own = OwnTile(p);
        if (People.Walkable(s, own.X, own.Y) && !Occupancy.IsHeld(s, held, own))
        {
            p.Task = People.IdleTask(Retry);
            return;
        }
        var t = Occupancy.NearestFreeTile(s, own.X, own.Y, held);
        if (t == null || !People.BeginWalk(s, p, t.Value, "idle")) p.Task = People.IdleTask(Retry);
    }

    enum Go { Walk, Wait, Fail }

    /// <summary>
    /// Walks to a free tile on a building's ring: Walk when on the way, Wait when the ring is full (the person waits nearby,
    /// job kept), Fail when there is no ring tile or no path.
    /// </summary>
    static Go GoToRing(GameState s, Person p, Building b, string goal)
    {
        var r = Buildings.RingState(s, p.X, p.Y, p.Id, b);
        if (r.Full)
        {
            WaitNearby(s, p);
            return Go.Wait;
        }
        return r.Tile is { } t && People.BeginWalk(s, p, t, goal) ? Go.Walk : Go.Fail;
    }

    static void StartDeliver(GameState s, Person p)
    {
        var store = Buildings.NearestBuilding(s, p.X, p.Y, "store");
        if (store == null || GoToRing(s, p, store, "deliver") == Go.Fail) p.Task = People.IdleTask(Retry);
    }

    static int WanderDelay(GameState s) => Defs.Cur.WanderIdleMin + (int)Math.Floor(s.Rng.Next() * Defs.Cur.WanderIdleSpan);

    /// <summary>Elders and children stroll within 3 tiles of their tipi (or the fire).</summary>
    static void Wander(GameState s, Person p)
    {
        var home = s.Buildings.Find(b => b.Id == p.Home) ?? s.Buildings.Find(b => b.Type == "fire")!;
        var (cx, cy) = home.Type == "fire" ? s.Map.CampCentre() : ((int)Js.Round(home.X + 0.5), (int)Js.Round(home.Y + 0.5));
        int r = (int)Defs.Cur.WanderTileRadius;
        var held = Occupancy.HeldTiles(s, p.Id);
        for (int tries = 0; tries < 6; tries++)
        {
            int x = cx + (int)Math.Floor(s.Rng.Next() * (2 * r + 1)) - r;
            int y = cy + (int)Math.Floor(s.Rng.Next() * (2 * r + 1)) - r;
            if (Js.Hypot(x - cx, y - cy) <= r && People.Walkable(s, x, y) && !Occupancy.IsHeld(s, held, (x, y)) && People.BeginWalk(s, p, (x, y), "idle")) return;
        }
        p.Task = People.IdleTask(Defs.Cur.WanderIdleMin);
    }

    static bool Loaded(Person p) => p.Carry.Amount > 1e-9 || (p.Carry.Hides ?? 0) > 1e-9;

    /// <summary>True when a store has room for some of what the person carries.</summary>
    static bool StoreHasRoom(GameState s, Person p)
    {
        bool Room(string res) => State.StoreCap(s, res) - s.Store[res] > 1e-9;
        return (p.Carry.Amount > 1e-9 && Room(p.Carry.Res)) || ((p.Carry.Hides ?? 0) > 1e-9 && Room(Res.Hides));
    }

    /// <summary>
    /// Holding goods that no store can take (DESIGN-hunting.md `## Full store`): the person keeps them, stops waiting at the
    /// store and delivers once there is room.
    /// </summary>
    public static bool StoreBlocked(GameState s, Person p) => Loaded(p) && !StoreHasRoom(s, p);

    // People already told `Store is full` while still holding the goods. Kept outside GameState on purpose: saving is parked
    // (PLAN.md), and the toast is only a message.
    static readonly ConditionalWeakTable<Person, object> ToldFull = new();
    static readonly object Marker = new();

    static void TellFull(GameState s, Person p)
    {
        if (ToldFull.TryGetValue(p, out _)) return;
        ToldFull.Add(p, Marker);
        State.AddMessage(s, "Store is full");
    }

    /// <summary>True when the person can deliver now; otherwise they are blocked and told so once.</summary>
    static bool CanDeliver(GameState s, Person p)
    {
        if (StoreHasRoom(s, p)) return true;
        TellFull(s, p);
        return false;
    }

    /// <summary>How much of `res` a site still needs, not counting loads already on their way.</summary>
    static double SiteNeeds(Building site, string res) =>
        Math.Max(0, Defs.Cur.Types[site.Type].CostOf(res) - (site.Delivered.TryGetValue(res, out var got) ? got : 0));

    /// <summary>True when the site needs some of what the person carries.</summary>
    static bool SiteTakes(Building site, Person p) =>
        (p.Carry.Amount > 1e-9 && SiteNeeds(site, p.Carry.Res) > 1e-9) || ((p.Carry.Hides ?? 0) > 1e-9 && SiteNeeds(site, Res.Hides) > 1e-9);

    /// <summary>Puts what the site needs from the person's load into it; the rest stays carried.</summary>
    static void DropAtSite(Building site, Person p)
    {
        double Put(string res, double have)
        {
            double n = Math.Min(have, SiteNeeds(site, res));
            if (n > 0) site.Delivered[res] = (site.Delivered.TryGetValue(res, out var got) ? got : 0) + n;
            return n;
        }
        if (p.Carry.Amount > 1e-9) p.Carry.Amount -= Put(p.Carry.Res, p.Carry.Amount);
        double hides = p.Carry.Hides ?? 0;
        if (hides > 1e-9) p.Carry.Hides = hides - Put(Res.Hides, hides);
        if (p.Carry.Amount < 1e-9) p.Carry.Amount = 0;
        if ((p.Carry.Hides ?? 0) < 1e-9) p.Carry.Hides = 0;
    }

    /// <summary>Drops a building job whose building is gone or in the wrong state (finished site, unfinished lodge).</summary>
    static void ValidateBuildingJob(GameState s, Person p)
    {
        var job = p.Job;
        if (job == null || job.Building == null) return;
        var b = BuildingOf(s, job.Building);
        bool working = job.Kind is "gather" or "hunt" or "dry" or "heal" or "scout" or "drill" or "tend";
        if (job.Kind == "build" && b != null && b.Done) LeaveSite(s, p, b);
        else if (b == null || (working ? !b.Done : b.Done)) People.ReleaseJob(p);
    }

    /// <summary>A builder whose site is finished: on to the next segment of its barricade line, else free.</summary>
    static void LeaveSite(GameState s, Person p, Building? site)
    {
        var next = site != null ? Buildings.NextLineSite(s, site, p.Id) : null;
        if (next != null) p.Job = new Job { Kind = "build", Building = next.Id, Tile = null };
        else People.ReleaseJob(p);
        p.Task = People.IdleTask();
    }

    static void DecideHaul(GameState s, Person p, Building site)
    {
        if (Loaded(p))
        {
            if (SiteTakes(site, p))
            {
                if (GoToRing(s, p, site, "drop") == Go.Fail) p.Task = People.IdleTask(Retry);
            }
            else if (CanDeliver(s, p)) StartDeliver(s, p);
            else
            {
                // Goods the site does not need and no store can take: leave the haul to someone with free hands.
                People.ReleaseJob(p);
                p.Task = People.IdleTask(Retry);
            }
            return;
        }
        var load = Buildings.NextHaulLoad(s, site, p.Id);
        var store = Buildings.NearestBuilding(s, p.X, p.Y, "store");
        if (load == null || store == null || GoToRing(s, p, store, "pickup") == Go.Fail)
        {
            People.ReleaseJob(p);
            p.Task = People.IdleTask(Retry);
        }
    }

    static void DecideBuild(GameState s, Person p, Building site)
    {
        if (GoToRing(s, p, site, "work") == Go.Fail)
        {
            People.ReleaseJob(p);
            p.Task = People.IdleTask(Retry);
        }
    }

    /// <summary>The hunter's bow, whatever their society (<see cref="Combat.FighterOf"/> for a hunter: Better bows and Hunting dogs apply).</summary>
    static Defs.Fighter HuntBow(GameState s, Person p) => Combat.FighterOf(s, new Person { Society = "hunters", Mounted = false });

    static double Dist(Person a, Animal b) => Js.Hypot(a.X - b.X, a.Y - b.Y);

    /// <summary>
    /// What a hunter goes for (DESIGN-hunting.md `## Hunting`): their chosen animal or carcass while it lasts, else the nearest
    /// carcass with meat or hides left, else the nearest live animal within spotting distance of the fire.
    /// </summary>
    static Animal? HuntTarget(GameState s, Person p)
    {
        var job = p.Job!;
        var chosen = Animals.AnimalById(s, job.Animal.Has ? job.Animal.Value : null);
        if (chosen != null && (!chosen.Dead || chosen.Meat > 1e-9 || chosen.Hides > 0)) return chosen;
        job.Animal = new Opt<int?>(null);
        Animal? Nearest(List<Animal> list)
        {
            Animal? best = null;
            foreach (var a in list) if (best == null || Dist(p, a) < Dist(p, best) - 1e-12) best = a;
            return best;
        }
        var carcass = Nearest(Animals.Carcasses(s));
        if (carcass != null) return carcass;
        var fire = s.Map.CampCentre();
        double reach = Animals.SpottingDistance(s);
        return Nearest(Animals.LiveAnimals(s).FindAll(a => Js.Hypot(a.X - fire.X, a.Y - fire.Y) <= reach));
    }

    /// <summary>With nothing to hunt, the hunter waits by the fire and looks again every 50 ticks.</summary>
    static void WaitByFire(GameState s, Person p)
    {
        int look = Defs.Cur.LookTicks;
        var plaza = Buildings.PlazaOf(s.Buildings);
        if (plaza == null || (Buildings.StandsAt(p.X, p.Y, plaza) && !Occupancy.IsHeld(s, Occupancy.HeldTiles(s, p.Id), OwnTile(p))))
        {
            p.Task = People.IdleTask(look);
            return;
        }
        if (GoToRing(s, p, plaza, "idle") == Go.Fail) p.Task = People.IdleTask(look);
        else if (p.Task.Step == "idle") p.Task.Timer = look;
    }

    static void DecideHunt(GameState s, Person p)
    {
        int look = Defs.Cur.LookTicks;
        if (Loaded(p))
        {
            // A load of meat goes to the nearest store; a full store keeps it in the hunter's hands (`## Full store`).
            if (CanDeliver(s, p)) StartDeliver(s, p);
            else p.Task = People.IdleTask(Retry);
            return;
        }
        var a = HuntTarget(s, p);
        if (a == null)
        {
            WaitByFire(s, p);
            return;
        }
        p.Job!.Animal = new Opt<int?>(a.Id);
        if (a.Dead)
        {
            // Fetch the next load: walk beside the carcass.
            var stand = Occupancy.FreeTileAt(s, p, ((int)Js.Round(a.X), (int)Js.Round(a.Y)));
            if (stand == null || !People.BeginWalk(s, p, stand.Value, "pickup"))
            {
                p.Job!.Animal = new Opt<int?>(null);
                p.Task = People.IdleTask(look);
            }
        }
        // A live animal: `StepHunter` closes in and shoots.
    }

    /// <summary>
    /// A hunter after a live animal: walks into bow range and shoots (one roll per shot, as in a fight). True while it handled
    /// the tick; false lets the normal job code run (no live target, a load to carry).
    /// </summary>
    static bool StepHunter(GameState s, Person p)
    {
        if (p.Job?.Kind != "hunt" || Loaded(p) || p.Task.Step == "deliver") return false;
        if (p.Task.Step == "walk" && p.Task.Goal != "idle") return false; // delivering, fetching or going to the fire
        var a = Animals.AnimalById(s, p.Job.Animal.Has ? p.Job.Animal.Value : null);
        if (a == null || a.Dead) return false;
        var bow = HuntBow(s, p);
        if (Dist(p, a) <= bow.Range)
        {
            if (p.Task.Step == "walk") p.Task = People.IdleTask();
            if (p.Cooldown <= 0)
            {
                if (s.Rng.Next() < bow.Accuracy) Animals.HurtAnimal(s, a, bow.Damage, p.X, p.Y);
                else Animals.HurtAnimal(s, a, 0, p.X, p.Y); // a miss startles the herd too
                p.Cooldown = bow.Cooldown;
            }
            return true;
        }
        var tile = Animals.AnimalTile(a);
        var t = p.Task.Target;
        bool near = p.Task.Step == "walk" && t is { } tt && Js.Hypot(tt.X - tile.X, tt.Y - tile.Y) <= 1.5;
        if (!near && !People.BeginWalk(s, p, tile, "idle"))
        {
            p.Job.Animal = new Opt<int?>(null);
            p.Task = People.IdleTask(Defs.Cur.LookTicks);
            return true;
        }
        if (People.MovePerson(s, p) == "blocked") p.Task = People.IdleTask(Retry);
        return true;
    }

    /// <summary>
    /// A drying trip (DESIGN-seasons.md): take 6 food from the nearest store, carry it to the rack, work 200 ticks, bring 4
    /// pemmican back. Anything else carried is just delivered.
    /// </summary>
    static void DecideDry(GameState s, Person p, Building rack)
    {
        double take = Defs.Cur.DryTake;
        if (Loaded(p))
        {
            if (p.Carry.Res == Res.Food && p.Carry.Amount >= take - 1e-9)
            {
                if (GoToRing(s, p, rack, "work") == Go.Fail) p.Task = People.IdleTask(Retry);
            }
            else if (CanDeliver(s, p)) StartDeliver(s, p);
            else p.Task = People.IdleTask(Retry);
            return;
        }
        var store = s.Store[Res.Food] >= take - 1e-9 ? Buildings.NearestBuilding(s, p.X, p.Y, "store") : null;
        if (store == null || GoToRing(s, p, store, "take") == Go.Fail) p.Task = People.IdleTask(Retry);
    }

    /// <summary>The most wounded person below the healing line (ties to the first in people order), other than the healer.</summary>
    static Person? MostWounded(GameState s, Person healer)
    {
        Person? best = null;
        foreach (var q in s.People)
        {
            if (q.Id == healer.Id || q.Health >= Defs.Cur.HealBelow) continue;
            if (best == null || q.Health < best.Health) best = q;
        }
        return best;
    }

    /// <summary>A healing trip (DESIGN-upgrades.md): walk to the most wounded person, work, treat whoever is near.</summary>
    static void DecideHeal(GameState s, Person p)
    {
        var patient = MostWounded(s, p);
        // The patient holds their own tile, so the healer stands beside it.
        var tile = patient != null ? Occupancy.FreeTileAt(s, p, OwnTile(patient)) : null;
        if (tile == null || !People.BeginWalk(s, p, tile.Value, "work")) p.Task = People.IdleTask(Defs.Cur.HealTicks);
    }

    /// <summary>A scout, a drilling warrior or a horse tender: waits on the ring of the building and makes nothing itself.</summary>
    static void DecideStation(GameState s, Person p, Building lodge)
    {
        if (Buildings.StandsAt(p.X, p.Y, lodge) && !Occupancy.IsHeld(s, Occupancy.HeldTiles(s, p.Id), OwnTile(p)))
        {
            p.Task = People.IdleTask(Retry);
            return;
        }
        if (GoToRing(s, p, lodge, "work") == Go.Fail) p.Task = People.IdleTask(Retry);
    }

    /// <summary>Chooses the next step for an idle person.</summary>
    static void Decide(GameState s, Person p)
    {
        var t = p.Task;
        if (t.Timer > 0)
        {
            t.Timer--;
            return;
        }
        ValidateBuildingJob(s, p);
        var job = p.Job;
        switch (job?.Kind)
        {
            case "haul":
                DecideHaul(s, p, BuildingOf(s, job.Building)!);
                return;
            case "build":
                DecideBuild(s, p, BuildingOf(s, job.Building)!);
                return;
            case "hunt":
                DecideHunt(s, p);
                return;
            case "dry":
                DecideDry(s, p, BuildingOf(s, job.Building)!);
                return;
            case "heal":
                DecideHeal(s, p);
                return;
            case "scout" or "drill" or "tend":
                DecideStation(s, p, BuildingOf(s, job.Building)!);
                return;
        }

        var def = job != null ? TileJobOf(job.Kind) : null;
        if (job != null && def != null)
        {
            if (job.Building != null)
            {
                // A gathering spot: take the fullest berry tile in its radius, again whenever one runs out.
                if (job.Tile == null || !TileHasResource(s, job)) job.Tile = PickSpotTile(s, BuildingOf(s, job.Building)!);
                if (job.Tile == null)
                {
                    if (Loaded(p)) StartDeliver(s, p);
                    else p.Task = People.IdleTask(Retry);
                    return;
                }
            }
            else if (!TileHasResource(s, job))
            {
                // An emptied tile: a woodcutter moves to the nearest forest tile, anyone else stops.
                var next = job.Kind == "chop" && job.Tile is { } from ? NearbyForest(s, from) : null;
                if (next != null) job.Tile = next;
                else People.ReleaseJob(p);
                job = p.Job;
            }
        }
        var tdef = job != null ? TileJobOf(job.Kind) : null;
        bool handsFull = false;
        if (Loaded(p))
        {
            bool full = tdef != null && p.Carry.Amount >= tdef.Value.Carry - 1e-9;
            bool other = tdef != null && p.Carry.Amount > 1e-9 && p.Carry.Res != tdef.Value.Res;
            if (tdef == null || other || full)
            {
                if (CanDeliver(s, p))
                {
                    StartDeliver(s, p);
                    return;
                }
                // A full store (`## Full store`): no job means other free work below; a tree or bush waits until a
                // store has room, with the person standing at it rather than at the store.
                handsFull = tdef != null;
            }
        }
        if (job != null && job.Tile is { } jt && tdef != null)
        {
            if (handsFull)
            {
                var standFull = Occupancy.FreeTileAt(s, p, jt);
                if (standFull is { } sf && sf.X == (int)Js.Round(p.X) && sf.Y == (int)Js.Round(p.Y)) p.Task = People.IdleTask(Retry);
                else if (standFull == null || !People.BeginWalk(s, p, standFull.Value, "idle")) p.Task = People.IdleTask(Retry);
                return;
            }
            // Another worker on the same tree or bush: work it from the nearest free tile beside it.
            var stand = Occupancy.FreeTileAt(s, p, jt);
            if (stand == null || !People.BeginWalk(s, p, stand.Value, "work"))
            {
                People.ReleaseJob(p);
                State.AddMessage(s, $"{p.Name} can't reach that spot.");
            }
            return;
        }
        if (p.Age == "adult")
        {
            var auto = Buildings.FindAutoWork(s, p);
            if (auto != null)
            {
                p.Job = auto;
                return;
            }
        }
        if (GoSit(s, p)) return;
        if (p.Age != "adult") Wander(s, p);
    }

    /// <summary>
    /// Nothing to do: sit on a free tile of the council plaza's ring (DESIGN-hunting.md `## Council plaza`). True when the
    /// person sits or is walking there; false when the ring is full or missing (they wait or wander as before).
    /// </summary>
    static bool GoSit(GameState s, Person p)
    {
        var plaza = Buildings.PlazaOf(s.Buildings);
        if (plaza == null) return false;
        // Adults look for work again every tick; elders and children rest between looks.
        int rest = p.Age == "adult" ? 0 : Retry;
        if (Buildings.StandsAt(p.X, p.Y, plaza) && !Occupancy.IsHeld(s, Occupancy.HeldTiles(s, p.Id), OwnTile(p)))
        {
            p.Task = People.IdleTask(rest);
            return true;
        }
        var r = Buildings.RingState(s, p.X, p.Y, p.Id, plaza);
        return !r.Full && r.Tile is { } tile && People.BeginWalk(s, p, tile, "idle");
    }

    static void FinishSite(GameState s, Building site)
    {
        var def = Defs.Cur.Types[site.Type];
        site.Done = true;
        if (def.BuildPoints > 0) site.Built = def.BuildPoints;
        // A barricade line finishes segment by segment; one toast each would bury the others.
        if (!def.Line) State.AddMessage(s, $"The {Buildings.BuildingName(site.Type)} is finished.");
    }

    static void DoWork(GameState s, Person p)
    {
        var job = p.Job;
        if (job == null)
        {
            p.Task = People.IdleTask();
            return;
        }
        var d = Defs.Cur;
        if (job.Kind == "build")
        {
            var site = BuildingOf(s, job.Building);
            if (site == null || site.Done)
            {
                LeaveSite(s, p, site);
                return;
            }
            if (!Buildings.MaterialsComplete(site)) return; // wait for the haulers
            site.Built += WorkRate(s, p, "build");
            double points = d.Types[site.Type].BuildPoints;
            if (site.Built >= (points > 0 ? points : double.PositiveInfinity)) FinishSite(s, site);
            return;
        }
        if (job.Kind is "scout" or "drill" or "tend")
        {
            p.Task = People.IdleTask(Retry);
            return;
        }
        if (job.Kind == "heal")
        {
            if (p.Task.Timer > 0)
            {
                p.Task.Timer--;
                return;
            }
            Person? best = null;
            foreach (var q in s.People)
            {
                if (q.Id == p.Id || q.Health >= d.HealBelow || Js.Hypot(q.X - p.X, q.Y - p.Y) > d.HealReach) continue;
                if (best == null || q.Health < best.Health) best = q;
            }
            if (best != null) best.Health = Math.Min(d.HealthMax, best.Health + d.HealAmount);
            p.Task = People.IdleTask();
            return;
        }
        if (job.Kind == "dry")
        {
            if (p.Task.Timer > 0)
            {
                p.Task.Timer--;
                return;
            }
            if (p.Carry.Res == Res.Food && p.Carry.Amount >= d.DryTake - 1e-9) p.Carry = new Carry { Res = Res.Pemmican, Amount = d.DryGive, Hides = 0 };
            p.Task = People.IdleTask();
            return;
        }
        var def = TileJobOf(job.Kind);
        if (def == null || job.Tile == null || !TileHasResource(s, job))
        {
            p.Task = People.IdleTask();
            return;
        }
        var tj = def.Value;
        if (p.Carry.Res != tj.Res && p.Carry.Amount > 1e-9)
        {
            p.Task = People.IdleTask(); // other goods in hand: deliver them first
            return;
        }
        var (tx, ty) = job.Tile.Value;
        int i = ty * s.Map.Size + tx;
        if (p.Carry.Res != tj.Res) p.Carry = new Carry { Res = tj.Res, Amount = 0, Hides = p.Carry.Hides ?? 0 };
        double take = Math.Min(Math.Min(WorkRate(s, p, job.Kind), s.Map.Amount[i]), tj.Carry - p.Carry.Amount);
        p.Carry.Amount += take;
        s.Map.Amount[i] -= take;
        if (s.Map.Amount[i] <= 1e-9)
        {
            s.Map.Amount[i] = 0;
            if (s.Map.Tiles[i] == "forest")
            {
                s.Map.Tiles[i] = "grass";
                s.MapVersion++;
            }
        }
        if (p.Carry.Amount >= tj.Carry - 1e-9) p.Task = People.IdleTask();
    }

    static void DoDeliver(GameState s, Person p)
    {
        var t = p.Task;
        if (t.Timer > 0)
        {
            t.Timer--;
            return;
        }
        string res = p.Carry.Res;
        double put = Math.Min(p.Carry.Amount, Math.Max(0, State.StoreCap(s, res) - s.Store[res]));
        s.Store[res] += put;
        p.Carry.Amount -= put;
        double hides = p.Carry.Hides ?? 0;
        double putHides = Math.Min(hides, Math.Max(0, State.StoreCap(s, Res.Hides) - s.Store[Res.Hides]));
        s.Store[Res.Hides] += putHides;
        p.Carry.Hides = hides - putHides;
        if (p.Carry.Amount < 1e-9) p.Carry.Amount = 0;
        if (p.Carry.Hides < 1e-9) p.Carry.Hides = 0;
        if (Loaded(p)) TellFull(s, p); // one failed delivery: stop waiting, keep the goods (`## Full store`)
        p.Task = People.IdleTask();
    }

    /// <summary>What happens when a walk ends, by the walk's goal.</summary>
    static void Arrive(GameState s, Person p)
    {
        string? goal = p.Task.Goal;
        var job = p.Job;
        var site = job != null && job.Kind == "haul" ? BuildingOf(s, job.Building) : null;
        var d = Defs.Cur;
        switch (goal)
        {
            case "work":
                // A builder holding goods the site still needs puts them in (`## Full store`).
                if (job?.Kind == "build" && Loaded(p))
                {
                    var b = BuildingOf(s, job.Building);
                    if (b != null && !b.Done) DropAtSite(b, p);
                }
                p.Task = new Task
                {
                    Step = "work", Target = null, Path = new(), Goal = null,
                    Timer = job?.Kind == "dry" ? d.DryTicks : job?.Kind == "heal" ? d.HealTicks : 0,
                };
                break;
            case "take":
                // At the store: the food for one batch, if it is still there.
                if (job?.Kind == "dry" && s.Store[Res.Food] >= d.DryTake - 1e-9)
                {
                    s.Store[Res.Food] -= d.DryTake;
                    p.Carry = new Carry { Res = Res.Food, Amount = d.DryTake, Hides = 0 };
                }
                p.Task = People.IdleTask();
                break;
            case "deliver":
                p.Task = new Task { Step = "deliver", Target = null, Path = new(), Timer = 0, Goal = null };
                break;
            case "pickup":
                if (job?.Kind == "hunt")
                {
                    // Beside a carcass: lift the next load (all the hides ride on the first).
                    var a = Animals.AnimalById(s, job.Animal.Has ? job.Animal.Value : null);
                    if (a != null && a.Dead && Dist(p, a) <= 1.6)
                    {
                        var load = Animals.TakeLoad(a);
                        p.Carry = new Carry { Res = Res.Food, Amount = load.Meat, Hides = load.Hides };
                    }
                    p.Task = People.IdleTask();
                    break;
                }
                var haul = site != null && !site.Done ? Buildings.NextHaulLoad(s, site, p.Id) : null;
                if (haul != null) p.Carry = new Carry { Res = haul.Res, Amount = haul.Amount, Hides = 0 };
                else People.ReleaseJob(p);
                p.Task = People.IdleTask();
                break;
            case "drop":
                // What the site does not need stays carried and goes back to the store.
                if (site != null && !site.Done) DropAtSite(site, p);
                p.Task = People.IdleTask();
                break;
            default:
                p.Task = People.IdleTask(p.Age == "adult" ? 0 : WanderDelay(s));
                break;
        }
    }

    /// <summary>Advances one person by one tick.</summary>
    public static void StepPerson(GameState s, Person p)
    {
        if (p.Cooldown > 0) p.Cooldown--;
        if (!StoreBlocked(s, p)) ToldFull.Remove(p);
        if (p.Drafted)
        {
            // A drafted person fights, or walks where ordered; their job waits and resumes when undrafted.
            if (Combat.StepFighter(s, p) || p.Task.Step != "walk") return;
        }
        else if (s.Enemies.Count > 0 || p.Task.Step == "flee")
        {
            if (Combat.StepFlee(s, p)) return;
        }
        if (!p.Drafted && StepHunter(s, p)) return;
        switch (p.Task.Step)
        {
            case "idle":
                Decide(s, p);
                break;
            case "walk":
            {
                if (p.Job?.Building != null)
                {
                    // A finished site or a cancelled building ends the trip at once.
                    ValidateBuildingJob(s, p);
                    if (p.Job == null)
                    {
                        p.Task = People.IdleTask();
                        break;
                    }
                }
                string r = People.MovePerson(s, p);
                if (r == "moving") break;
                if (r == "blocked") p.Task = People.IdleTask(Retry);
                else Arrive(s, p);
                break;
            }
            case "work":
                DoWork(s, p);
                break;
            case "deliver":
                DoDeliver(s, p);
                break;
        }
    }

    /// <summary>
    /// Horse breeding (DESIGN-upgrades-3.md `## Horses and riders`): a corral with a tender on its ring gathers tended time;
    /// each 3600 ticks adds a horse while the corrals have room. At the cap the time waits, full.
    /// </summary>
    public static void StepCorrals(GameState s)
    {
        double need = Defs.Cur.TendTicksPerHorse;
        foreach (var b in s.Buildings)
        {
            if (b.Type != "horse_corral" || !b.Done) continue;
            bool tended = s.People.Exists(p => !p.Drafted && p.Job?.Kind == "tend" && p.Job.Building == b.Id && Buildings.StandsAt(p.X, p.Y, b));
            if (tended) b.Tended = Math.Min(need, b.Tended + 1);
            if (b.Tended >= need && s.Horses < State.HorseCap(s))
            {
                b.Tended -= need;
                s.Horses++;
                State.AddMessage(s, "A foal was born.");
            }
        }
    }
}
