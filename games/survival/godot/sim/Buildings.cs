using System;
using System.Collections.Generic;
using System.Linq;

namespace CampFire.Sim;

/// <summary>A load a hauler should fetch for a site.</summary>
public sealed class HaulLoad
{
    public string Res = "";
    public double Amount;
}

/// <summary>What <see cref="Buildings.RingState"/> found: a free tile, <c>Full</c> (walkable tiles, all held), or neither.</summary>
public readonly record struct Ring((int X, int Y)? Tile, bool Full);

/// <summary>The tiles of a dragged line and which of them can take a site (<see cref="Buildings.LineSites"/>).</summary>
public sealed class LineSitesResult
{
    public List<(int X, int Y)> Tiles = new();
    public List<bool> Ok = new();
    public string? Error;
}

/// <summary>
/// Port of src/sim/buildings.ts (DESIGN-slice.md `## Buildings`): placement, construction sites, workers, auto-work. The
/// person-level walking and working is in jobs.ts (GP6).
/// </summary>
public static class Buildings
{
    /// <summary>The types the player can place, in menu order.</summary>
    public static List<string> Buildable
    {
        get
        {
            var d = Defs.Cur;
            return d.TypeOrder.Where(k => d.Types[k].Buildable).ToList();
        }
    }

    static readonly Dictionary<string, string> Names = new()
    {
        ["tipi"] = "tipi", ["gathering_spot"] = "gathering spot", ["hunting_lodge"] = "hunting lodge", ["store"] = "store",
        ["fire"] = "fire", ["drying_rack"] = "drying rack", ["horse_corral"] = "horse corral", ["healers_lodge"] = "healers' lodge",
        ["scouts_lodge"] = "scouts' lodge", ["lancers_lodge"] = "lancers' lodge", ["archers_lodge"] = "archers' lodge",
        ["trap"] = "trap", ["fire_pit"] = "fire pit", ["barricade"] = "barricade", ["spirit_lodge"] = "spirit lodge",
    };

    public static string BuildingName(string type) => Names.TryGetValue(type, out var n) ? n : type;

    /// <summary>Why a building cannot be placed there (a short sentence), or null when it can.</summary>
    public static string? PlacementError(GameState s, string type, int x, int y)
    {
        var d = Defs.Cur;
        if (!d.Types.TryGetValue(type, out var def) || !def.Buildable || def.Cost == null) return "Can't build that.";
        if (def.Requires != null && !s.Upgrades.Contains(def.Requires)) return $"Needs the {Upgrades.UpgradeLabel(def.Requires)}.";
        var (cx, cy) = s.Map.CampCentre();
        var tiles = State.FootprintOf(type, x, y);
        int n = s.Map.Size;
        if (tiles.Any(t => t.X < 0 || t.Y < 0 || t.X >= n || t.Y >= n)) return "Outside the map.";
        foreach (var (tx, ty) in tiles)
        {
            if (s.Map.Tiles[ty * n + tx] != d.PlacementTile) return "Needs open grass.";
            if (Math.Max(Math.Abs(tx - cx), Math.Abs(ty - cy)) > d.PlacementMaxDist) return "Too far from the fire.";
            if (s.Blocked[ty * n + tx]) return "Something is in the way.";
        }
        foreach (var (res, amount) in def.Cost)
            if (s.Store[res] < amount) return $"Not enough {res}.";
        return null;
    }

    /// <summary>
    /// The tiles of a line dragged from a to b: horizontal, vertical or diagonal on the tile grid, whichever is nearest the
    /// drag, starting at a.
    /// </summary>
    public static List<(int X, int Y)> LineTiles((int X, int Y) a, (int X, int Y) b)
    {
        int dx = b.X - a.X;
        int dy = b.Y - a.Y;
        int ax = Math.Abs(dx), ay = Math.Abs(dy);
        if (ax >= 2 * ay) dy = 0;
        else if (ay >= 2 * ax) dx = 0;
        else
        {
            int len = Math.Max(ax, ay);
            dx = Math.Sign(dx) * len;
            dy = Math.Sign(dy) * len;
        }
        int steps = Math.Max(Math.Abs(dx), Math.Abs(dy));
        var tiles = new List<(int X, int Y)>(steps + 1);
        for (int i = 0; i <= steps; i++) tiles.Add((a.X + Math.Sign(dx) * i, a.Y + Math.Sign(dy) * i));
        return tiles;
    }

    /// <summary>
    /// Which tiles of a dragged line can take a site: each must pass <see cref="PlacementError"/>, and the store pays for the
    /// segments in order until it runs short. <c>Error</c> is the first refusal, for a toast when nothing fits.
    /// </summary>
    public static LineSitesResult LineSites(GameState s, string type, (int X, int Y) a, (int X, int Y) b)
    {
        var tiles = LineTiles(a, b);
        var cost = Defs.Cur.Types.TryGetValue(type, out var def) && def.Cost != null ? def.Cost : new List<(string Res, double Amount)>();
        double afford = double.PositiveInfinity;
        foreach (var (res, amount) in cost)
            if (amount != 0) afford = Math.Min(afford, Math.Floor(s.Store[res] / amount));
        var result = new LineSitesResult { Tiles = tiles };
        int taken = 0;
        foreach (var (x, y) in tiles)
        {
            string? e = PlacementError(s, type, x, y);
            if (e == null && taken >= afford)
            {
                string? short_ = null;
                foreach (var (res, amount) in cost)
                    if (s.Store[res] < (taken + 1) * amount)
                    {
                        short_ = res;
                        break;
                    }
                e = $"Not enough {short_ ?? "undefined"}.";
            }
            if (e != null)
            {
                result.Error ??= e;
                result.Ok.Add(false);
                continue;
            }
            taken++;
            result.Ok.Add(true);
        }
        return result;
    }

    /// <summary>Places a construction site and takes its whole cost from the store at once.</summary>
    public static (Building? Building, string? Error) PlaceBuilding(GameState s, string type, int x, int y)
    {
        var error = PlacementError(s, type, x, y);
        if (error != null)
        {
            State.AddMessage(s, error);
            return (null, error);
        }
        foreach (var (res, amount) in Defs.Cur.Types[type].Cost!) s.Store[res] -= amount;
        return (State.AddBuilding(s, type, x, y, false), null);
    }

    /// <summary>
    /// The next site of a barricade line for one of its builders (DESIGN-hunting.md `## Villager panel and building`): the
    /// first unfinished segment of the same line, in placing order, that has room for another builder; null when none.
    /// </summary>
    public static Building? NextLineSite(GameState s, Building site, int selfId)
    {
        if (site.LineId == null) return null;
        return s.Buildings
            .Where(b => b.LineId == site.LineId && !b.Done && b.Id != site.Id)
            .OrderBy(b => b.Id)
            .FirstOrDefault(b => CountJobs(s, b.Id, "build", selfId) < Defs.Cur.BuildMaxPerSite);
    }

    /// <summary>Cancels a construction site: the full cost is refunded and the tiles are freed.</summary>
    public static bool CancelSite(GameState s, int id)
    {
        int i = s.Buildings.FindIndex(b => b.Id == id);
        if (i < 0 || s.Buildings[i].Done)
        {
            State.AddMessage(s, "Only a building site can be cancelled.");
            return false;
        }
        var b = s.Buildings[i];
        var cost = Defs.Cur.Types[b.Type].Cost;
        if (cost != null) foreach (var (res, amount) in cost) s.Store[res] += amount;
        RemoveBuilding(s, id);
        return true;
    }

    /// <summary>Takes a building out of the camp: its tiles are free again and anyone working on it is released.</summary>
    public static void RemoveBuilding(GameState s, int id)
    {
        int i = s.Buildings.FindIndex(b => b.Id == id);
        if (i < 0) return;
        var b = s.Buildings[i];
        foreach (var (tx, ty) in State.FootprintOf(b.Type, b.X, b.Y)) s.Blocked[ty * s.Map.Size + tx] = false;
        s.Buildings.RemoveAt(i);
        foreach (var p in s.People)
            if (p.Job?.Building == id)
            {
                People.ReleaseJob(p);
                p.Task = People.IdleTask();
            }
    }

    public static bool MaterialsComplete(Building b)
    {
        var cost = Defs.Cur.Types[b.Type].Cost;
        if (cost == null) return true;
        foreach (var (res, amount) in cost)
            if (!((b.Delivered.TryGetValue(res, out var got) ? got : 0) >= amount - 1e-9)) return false;
        return true;
    }

    /// <summary>The next load a hauler should fetch for a site, net of what other haulers already carry.</summary>
    public static HaulLoad? NextHaulLoad(GameState s, Building site, int selfId)
    {
        var d = Defs.Cur;
        var cost = d.Types[site.Type].Cost;
        if (cost == null) return null;
        foreach (var (res, amount) in cost)
        {
            double remaining = amount - (site.Delivered.TryGetValue(res, out var got) ? got : 0);
            foreach (var q in s.People)
                if (q.Id != selfId && q.Job?.Kind == "haul" && q.Job.Building == site.Id && q.Carry.Res == res)
                    remaining -= q.Carry.Amount;
            if (remaining > 1e-9) return new HaulLoad { Res = res, Amount = Math.Min(d.HaulCarry, remaining) };
        }
        return null;
    }

    /// <summary>True when a site still needs some of <paramref name="res"/> (loads on their way not counted).</summary>
    static bool Hauls(Building site, string res) =>
        Defs.Cur.Types[site.Type].CostOf(res) - (site.Delivered.TryGetValue(res, out var got) ? got : 0) > 1e-9;

    /// <summary>How many people hold a job of this kind on a building (not counting <paramref name="exceptId"/>).</summary>
    public static int CountJobs(GameState s, int buildingId, string kind, int exceptId = -1)
    {
        int n = 0;
        foreach (var p in s.People)
            if (p.Id != exceptId && p.Job?.Kind == kind && p.Job.Building == buildingId) n++;
        return n;
    }

    /// <summary>
    /// The walkable tile beside a building closest to <paramref name="from"/>. With a person's id, tiles held by anyone else
    /// are skipped (occupancy): <c>Full</c> when the ring has walkable tiles but all are held, no tile and not full when
    /// it has none.
    /// </summary>
    public static Ring RingState(GameState s, double fx, double fy, int? fromId, Building b)
    {
        (int X, int Y)? spot = null;
        double bestD = double.PositiveInfinity;
        bool any = false;
        var held = fromId == null ? null : Occupancy.HeldTiles(s, fromId.Value);
        var (w, h) = Defs.Cur.Types[b.Type].Size;
        int n = s.Map.Size;
        for (int y = b.Y - 1; y <= b.Y + h; y++)
            for (int x = b.X - 1; x <= b.X + w; x++)
            {
                if (x >= b.X && x < b.X + w && y >= b.Y && y < b.Y + h) continue;
                if (!People.Walkable(s, x, y)) continue;
                any = true;
                if (held != null && held.Contains(y * n + x)) continue;
                double d = Js.Hypot(x - fx, y - fy);
                if (d < bestD)
                {
                    bestD = d;
                    spot = (x, y);
                }
            }
        return new Ring(spot, spot == null && any);
    }

    /// <summary>The free walkable tile beside a building that is closest to <paramref name="from"/> (null when none is free).</summary>
    public static (int X, int Y)? RingSpot(GameState s, double fx, double fy, int? fromId, Building b) => RingState(s, fx, fy, fromId, b).Tile;

    public static (int X, int Y)? RingSpot(GameState s, Person p, Building b) => RingSpot(s, p.X, p.Y, p.Id, b);

    /// <summary>True when the person stands on the ring of tiles round a building (where a ring walk ends).</summary>
    public static bool StandsAt(double px, double py, Building b)
    {
        double x = Js.Round(px);
        double y = Js.Round(py);
        var (w, h) = Defs.Cur.Types[b.Type].Size;
        return x >= b.X - 1 && x <= b.X + w && y >= b.Y - 1 && y <= b.Y + h;
    }

    /// <summary>The council plaza (the fire), where idle people sit (DESIGN-hunting.md `## Council plaza`).</summary>
    public static Building? PlazaOf(List<Building> buildings) => buildings.Find(b => b.Type == "fire" && b.Done);

    /// <summary>True when an undrafted person with no job stands still on the ring of the plaza: they sit.</summary>
    public static bool IsSitting(Person p, List<Building> buildings)
    {
        if (p.Drafted || p.Job != null || p.Task.Step != "idle") return false;
        return buildings.Any(b => b.Type == "fire" && b.Done && StandsAt(p.X, p.Y, b));
    }

    /// <summary>The nearest completed building of a type.</summary>
    public static Building? NearestBuilding(GameState s, double fx, double fy, string type)
    {
        Building? best = null;
        double bestD = double.PositiveInfinity;
        foreach (var b in s.Buildings)
        {
            if (b.Type != type || !b.Done) continue;
            double d = Js.Hypot(b.X + 0.5 - fx, b.Y + 0.5 - fy);
            if (d < bestD)
            {
                bestD = d;
                best = b;
            }
        }
        return best;
    }

    /// <summary>
    /// Work an idle, undrafted adult takes by itself: haul to the nearest site that still needs material (max 2 haulers),
    /// else build the nearest site whose material is in (max 3 builders).
    /// </summary>
    public static Job? FindAutoWork(GameState s, Person p)
    {
        if (p.Drafted || !People.CanWork(p, "haul")) return null;
        var d = Defs.Cur;
        // A stable sort by distance, then id, as Array.prototype.sort with this comparator is.
        var sites = s.Buildings.Where(b => !b.Done).OrderBy(b => b, Comparer<Building>.Create((a, b) =>
        {
            double diff = Js.Hypot(a.X - p.X, a.Y - p.Y) - Js.Hypot(b.X - p.X, b.Y - p.Y);
            return diff != 0 ? Math.Sign(diff) : a.Id - b.Id;
        })).ToList();
        // Hands already full (a full store, DESIGN-hunting.md `## Full store`): haul only to a site that needs that load.
        string? holding = p.Carry.Amount > 1e-9 ? p.Carry.Res : (p.Carry.Hides ?? 0) > 1e-9 ? Res.Hides : null;
        foreach (var site in sites)
        {
            var load = NextHaulLoad(s, site, p.Id);
            if (CountJobs(s, site.Id, "haul") < d.HaulMaxPerSite && load != null && (holding == null || Hauls(site, holding)))
                return new Job { Kind = "haul", Building = site.Id, Tile = null };
        }
        foreach (var site in sites)
            if (MaterialsComplete(site) && CountJobs(s, site.Id, "build") < d.BuildMaxPerSite)
                return new Job { Kind = "build", Building = site.Id, Tile = null };
        return null;
    }

    /// <summary>
    /// Puts people to work in a finished gathering spot or hunting lodge, up to its worker limit. Returns how many were
    /// taken; the rest are refused with a message.
    /// </summary>
    public static int AssignWorkers(GameState s, IEnumerable<int> ids, int buildingId)
    {
        var b = s.Buildings.Find(q => q.Id == buildingId);
        var def = b == null ? null : Defs.Cur.Types[b.Type];
        if (b == null || def?.Job == null || def.Workers == 0)
        {
            State.AddMessage(s, "Nobody can work there.");
            return 0;
        }
        if (!b.Done)
        {
            State.AddMessage(s, $"The {BuildingName(b.Type)} is not finished.");
            return 0;
        }
        int taken = 0;
        bool refusedFull = false;
        foreach (int id in ids)
        {
            var p = s.People.Find(q => q.Id == id);
            if (p == null || p.Drafted) continue;
            if (!People.CanWork(p, def.Job))
            {
                State.AddMessage(s, $"{p.Name} can't work at the {BuildingName(b.Type)}.");
                continue;
            }
            if (p.Job?.Building == b.Id && p.Job.Kind == def.Job) continue;
            if (CountJobs(s, b.Id, def.Job) >= def.Workers)
            {
                refusedFull = true;
                continue;
            }
            People.ReleaseJob(p);
            p.Job = new Job { Kind = def.Job, Building = b.Id, Tile = null };
            p.Task = People.IdleTask();
            if (!string.IsNullOrEmpty(def.Society)) p.Society = def.Society;
            taken++;
        }
        if (refusedFull) State.AddMessage(s, $"The {BuildingName(b.Type)} is full.");
        SyncWorkers(s);
        return taken;
    }

    /// <summary>Rebuilds each working building's <c>Workers</c> list from the people's jobs.</summary>
    public static void SyncWorkers(GameState s)
    {
        foreach (var b in s.Buildings)
        {
            var def = Defs.Cur.Types[b.Type];
            if (def.Job == null) continue;
            b.Workers = s.People.Where(p => p.Job?.Building == b.Id && p.Job.Kind == def.Job).Select(p => p.Id).ToList();
        }
    }
}
