using System.Collections.Generic;
using System.Linq;
using System.Text.Json.Nodes;
using System.Text.Json.Serialization;

namespace CampFire.Sim;

// Port of src/sim/state.ts: the game state as plain classes in the TypeScript JSON shape (camelCase field names; the
// parity codec reads and writes them by reflection). String unions stay strings, as in TypeScript. A field TypeScript
// marks optional is a nullable left out when null ([JsonIgnore(WhenWritingNull)]), or an Opt<T> when it may also hold
// null. Tiles are (X, Y) tuples, written as [x, y].

/// <summary>The four store resources (TypeScript `Res`).</summary>
public static class Res
{
    public const string Food = "food", Wood = "wood", Hides = "hides", Pemmican = "pemmican";
    public static readonly string[] All = { Food, Wood, Hides, Pemmican };
}

public sealed class Task
{
    /// <summary>idle, walk, work, deliver or flee.</summary>
    public string Step = "idle";
    public (int X, int Y)? Target;
    public List<(int X, int Y)> Path = new();
    /// <summary>Idle: ticks to wait before deciding again. Deliver: ticks until the next retry.</summary>
    public double Timer;
    /// <summary>What to do on arrival: work, deliver, idle, pickup, drop, take or null.</summary>
    public string? Goal;
}

public sealed class Job
{
    public string Kind = "";
    public int? Building;
    public (int X, int Y)? Tile;
    /// <summary>A hunter's chosen animal or carcass.</summary>
    public Opt<int?> Animal;
}

public sealed class Carry
{
    public string Res = Sim.Res.Food;
    public double Amount;
    /// <summary>Rides along with a hunter's load of meat.</summary>
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public double? Hides;
}

public sealed class Person
{
    public int Id;
    public string Name = "";
    public int Family;
    /// <summary>adult, elder or child.</summary>
    public string Age = "adult";
    /// <summary>female or male.</summary>
    public string Sex = "female";
    public double X, Y;
    public double Health, Hunger;
    public Job? Job;
    public Task Task = new();
    public Carry Carry = new();
    public string? Society;
    public bool Drafted;
    public bool Mounted;
    /// <summary>hold, defend or chase.</summary>
    public string Stance = "defend";
    public int? AttackTarget;
    public (int X, int Y)? Post;
    public int? Home;
    public double Cooldown;
}

public sealed class Enemy
{
    public int Id;
    public string Kind = "";
    public double X, Y;
    public double Hp;
    public double Cooldown;
    public bool Fleeing;
    public int Wave;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public List<(int X, int Y)>? Path;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public (int X, int Y)? Goal;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public string? Walls;
    public Opt<int?> Siege;
}

/// <summary>A called spirit warrior or guardian wolf (allies.ts).</summary>
public sealed class Ally
{
    public int Id;
    /// <summary>spirit or guardian.</summary>
    public string Kind = "";
    public double X, Y;
    public double Hp;
    public double Cooldown;
    public int Expires;
}

/// <summary>A running bison herd or storm (effects.ts).</summary>
public sealed class PowerEffect
{
    public int Id;
    /// <summary>bison or storm.</summary>
    public string Kind = "";
    public double X, Y;
    public double Dx, Dy;
    public int Expires;
    public List<int> Hit = new();
}

public sealed class WaveRun
{
    /// <summary>pending, warning, active or defeated.</summary>
    public string Phase = "pending";
    public string? Edge;
    public double Centre;
    public Opt<string?> Edge2;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public double? Centre2;
    public bool Scouted;
}

/// <summary>
/// An order (TypeScript `Order`, a union on `type`): one class holding every member any order uses; the others stay null and
/// are left out of the encoded shape. `building` is a number for `assign` and `cancel` but a building type for `place`, so
/// it is kept as the raw JSON value: read it with <see cref="BuildingId"/> or <see cref="BuildingType"/>.
/// </summary>
public sealed class Order
{
    /// <summary>move, attack, hunt, assign, draft, stance, place, cancel, speed, pause, buy or cast.</summary>
    public string Type = "";
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public List<int>? Ids;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public (int X, int Y)? To;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public int? Enemy;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public int? Animal;
    /// <summary>assign onto a tile: gather or chop.</summary>
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public string? Job;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public (int X, int Y)? Tile;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public JsonNode? Building;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public bool? On;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public string? Stance;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public (int X, int Y)? At;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public List<int>? Builders;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public List<(int X, int Y)>? Line;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public int? Value;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public string? Upgrade;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public string? Power;

    /// <summary>The building id of an assign (to a building) or cancel order.</summary>
    [JsonIgnore]
    public int BuildingId => Building!.GetValue<int>();

    /// <summary>The building type of a place order.</summary>
    [JsonIgnore]
    public string BuildingType => Building!.GetValue<string>();

    public static Order Move(IEnumerable<int> ids, (int X, int Y) to) => new() { Type = "move", Ids = ids.ToList(), To = to };
    public static Order Attack(IEnumerable<int> ids, int enemy) => new() { Type = "attack", Ids = ids.ToList(), Enemy = enemy };
    public static Order Hunt(IEnumerable<int> ids, int animal) => new() { Type = "hunt", Ids = ids.ToList(), Animal = animal };
    public static Order AssignTile(IEnumerable<int> ids, string job, (int X, int Y) tile) => new() { Type = "assign", Ids = ids.ToList(), Job = job, Tile = tile };
    public static Order AssignBuilding(IEnumerable<int> ids, int building) => new() { Type = "assign", Ids = ids.ToList(), Building = JsonValue.Create(building) };
    public static Order Draft(IEnumerable<int> ids, bool on) => new() { Type = "draft", Ids = ids.ToList(), On = on };
    public static Order SetStance(IEnumerable<int> ids, string stance) => new() { Type = "stance", Ids = ids.ToList(), Stance = stance };
    public static Order Place(string building, (int X, int Y) at, IEnumerable<int>? builders = null, IEnumerable<(int X, int Y)>? line = null) =>
        new() { Type = "place", Building = JsonValue.Create(building), At = at, Builders = builders?.ToList(), Line = line?.ToList() };
    public static Order Cancel(int building) => new() { Type = "cancel", Building = JsonValue.Create(building) };
    public static Order SetSpeed(int value) => new() { Type = "speed", Value = value };
    public static Order SetPause(bool on) => new() { Type = "pause", On = on };
    public static Order Buy(string upgrade) => new() { Type = "buy", Upgrade = upgrade };
    public static Order Cast(string power, (int X, int Y)? at = null) => new() { Type = "cast", Power = power, At = at };
}

public sealed class Building
{
    public int Id;
    public string Type = "";
    public int X, Y;
    public bool Done;
    public double Built;
    public Dictionary<string, double> Delivered = new();
    public List<int> Workers = new();
    public List<int> Residents = new();
    public double? Hp;
    public double Tended;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public int? LineId;
}

/// <summary>Wild game or a carcass (animals.ts).</summary>
public sealed class Animal
{
    public int Id;
    /// <summary>deer or bison.</summary>
    public string Kind = "";
    public int Herd;
    public double X, Y;
    public double Hp;
    public bool Dead;
    public double Meat, Hides;
    public double Fleeing;
    public List<(int X, int Y)> Path = new();
}

/// <summary>The herds' random stream and ids (animals.ts).</summary>
public sealed class Wild
{
    public Rng Rng = new();
    public int NextId, NextHerd;
}

public sealed class Fallen
{
    public int Id;
    public int Tick;
}

public sealed class Message
{
    public int Tick;
    public string Text = "";
}

public sealed class GameState
{
    public long Seed;
    public int Tick;
    public Rng Rng = new();
    public GameMap Map = new();
    public int MapVersion;
    public List<Person> People = new();
    public List<Building> Buildings = new();
    public List<Enemy> Enemies = new();
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public List<Ally>? Allies;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public List<PowerEffect>? Effects;
    public List<WaveRun> Waves = new();
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public List<Animal>? Animals;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public Wild? Wild;
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public List<Fallen>? Fallen;
    /// <summary>won, lost or null.</summary>
    public string? Result;
    public bool[] Blocked = System.Array.Empty<bool>();
    public Dictionary<string, double> Store = new();
    public double Wotakuye;
    public double Gift;
    public List<string> Upgrades = new();
    public int Horses;
    public List<string> PowersUsed = new();
    public List<Order> Orders = new();
    public int Speed = 1;
    public bool Paused;
    public List<Message> Messages = new();
    public int NextPersonId, NextBuildingId, NextEnemyId;
}

/// <summary>The functions and constants of src/sim/state.ts.</summary>
public static class State
{
    public const int TicksPerSecond = 10;
    /// <summary>How long a death stays in GameState.Fallen.</summary>
    public const int FallenTicks = 100;
    /// <summary>One in-game day.</summary>
    public const int DayTicks = 1200;

    public static Dictionary<string, double> StartStore => new(Defs.Cur.StartStore);
    public static int TipiBeds => Defs.Cur.Types["tipi"].Houses;

    /// <summary>Tiles of a footprint placed by its top-left tile: 2x2 unless size says otherwise.</summary>
    public static List<(int X, int Y)> Footprint(int x, int y, (int X, int Y)? size = null)
    {
        var (w, h) = size ?? (2, 2);
        var out_ = new List<(int X, int Y)>(w * h);
        for (int dy = 0; dy < h; dy++)
            for (int dx = 0; dx < w; dx++) out_.Add((x + dx, y + dy));
        return out_;
    }

    public static List<(int X, int Y)> FootprintOf(string type, int x, int y) =>
        Footprint(x, y, Defs.Cur.Types.TryGetValue(type, out var t) ? t.Size : null);

    public static Building AddBuilding(GameState s, string type, int x, int y, bool done)
    {
        Defs.Cur.Types.TryGetValue(type, out var t);
        var b = new Building { Id = s.NextBuildingId++, Type = type, X = x, Y = y, Done = done, Hp = t?.Hp };
        s.Buildings.Add(b);
        foreach (var (tx, ty) in FootprintOf(type, x, y)) s.Blocked[ty * s.Map.Size + tx] = true;
        return b;
    }

    /// <summary>A state with the map, the fire and the prebuilt buildings but nobody in it yet.</summary>
    public static GameState CreateState(long seed)
    {
        var d = Defs.Cur;
        var map = GameMap.Generate(seed, d.MapConfig);
        var s = new GameState
        {
            Seed = seed,
            Rng = new Rng(unchecked((uint)seed ^ 0x9e3779b9u)),
            Map = map,
            Allies = new(),
            Effects = new(),
            Blocked = new bool[map.Size * map.Size],
            Store = StartStore,
            Wotakuye = d.WotakuyeStart,
            NextPersonId = 1,
            NextBuildingId = 1,
            NextEnemyId = 1,
        };
        for (int i = 0; i < d.WaveCount; i++) s.Waves.Add(new WaveRun());
        AddBuilding(s, "fire", map.Fire[0], map.Fire[1], true);
        foreach (var b in map.Prebuilt) AddBuilding(s, b.Type, b.At.X, b.At.Y, true);
        return s;
    }

    public static void AddMessage(GameState s, string text)
    {
        s.Messages.Add(new Message { Tick = s.Tick, Text = text });
        if (s.Messages.Count > 5) s.Messages.RemoveAt(0);
    }

    /// <summary>Total store capacity of a resource: the sum over completed stores.</summary>
    public static double StoreCap(GameState s, string res) =>
        s.Buildings.Count(b => b.Type == "store" && b.Done) * Defs.Cur.Types["store"].Caps![res];

    /// <summary>Horses nobody is riding: the herd minus the mounted lancers.</summary>
    public static int FreeHorses(GameState s) => s.Horses - s.People.Count(p => p.Mounted);

    /// <summary>How many horses the corrals hold at most.</summary>
    public static int HorseCap(GameState s) => s.Buildings.Count(b => b.Type == "horse_corral" && b.Done) * Defs.Cur.CapPerCorral;
}
