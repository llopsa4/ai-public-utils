using System.Collections.Generic;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace CampFire.Sim;

/// <summary>
/// Typed views of the data files the sim reads, built once from <see cref="Data"/> and rebuilt when
/// <see cref="Data.Version"/> changes (a golden call's data patch). Each sim row adds what its modules read.
/// </summary>
public sealed class Defs
{
    static Defs? _cur;

    /// <summary>The definitions for the data as it stands now.</summary>
    public static Defs Cur => _cur != null && _cur.Version == Data.Version ? _cur : (_cur = new Defs());

    public readonly int Version;

    public sealed class TileDef
    {
        public double Cost;
        public bool Passable;
        /// <summary>A berry tile's full food and its regrowth per tick (map.json `tiles.berry`); 0 elsewhere.</summary>
        public double Food, Regrow;
    }

    public sealed class BuildingType
    {
        public (int X, int Y) Size;
        public double? Hp;
        public int Houses;
        public Dictionary<string, double>? Caps;
        /// <summary>The Dakota word for the label; empty until the user approves one in CULTURE.md.</summary>
        public string? Dakota;
        /// <summary>False only when the data says so (the fire).</summary>
        public bool Buildable = true;
        public string? Page;
        /// <summary>The cost in data order; null for a type with none (the fire).</summary>
        public List<(string Res, double Amount)>? Cost;
        public double BuildPoints;
        public int Workers;
        public string? Job;
        public string? Society;
        public bool Line;
        public string? Requires;

        public double CostOf(string res)
        {
            if (Cost != null) foreach (var (r, n) in Cost) if (r == res) return n;
            return 0;
        }
    }

    public sealed class UpgradeDef
    {
        public string Id = "", Label = "", Home = "";
        public string? Dakota;
        /// <summary>Gift value and goods, in data order.</summary>
        public List<(string Res, double Amount)> Cost = new();
        public string? Requires, Band;
        public double? BuildSpeed;
        public int? StartHorses;
        /// <summary>A Fantasy power (spirit lodge): it has a `power` entry.</summary>
        public bool IsPower;
        public bool PowerAims;
        public string Toast = "";
    }

    public sealed class BandDef
    {
        public string Name = "";
        public double From, Work;
        public string? DayEffect;
        [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
        public double? NewcomerMinFood;
    }

    public sealed class AgeDef
    {
        public double Speed, Meal, Rate;
        /// <summary>The job kinds this age may do; null means all.</summary>
        public string[]? Works;
        public bool Draft;
    }

    public sealed class AllyDef
    {
        public string Power = "";
        public int Count, Ticks;
        public double Hp, Range, Damage, Cooldown, Accuracy, Speed, Sight;
    }

    /// <summary>A bow, club or lance (enemies.json `fighters`); `fighterOf` returns a copy, so its fields are written.</summary>
    public sealed class Fighter
    {
        public double Range, Damage, Cooldown, Accuracy, Sight;
        [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
        public string? Society;
        [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
        public double? Speed;

        public Fighter Copy() => (Fighter)MemberwiseClone();
    }

    public sealed class EnemyDef
    {
        public double Hp, Range, Damage, Cooldown, Accuracy, Speed, Sight, FleeBelow;
        public double? FleeSpeed;
    }

    public sealed class AnimalDef
    {
        public double Hp, Meat, Hides, WanderSpeed, FleeSpeed;
        public int Herd;
    }

    public sealed class WaveGroup
    {
        public string Enemy = "";
        public int Count;
    }

    public sealed class WaveDef
    {
        public int At, Spread, Edges = 1;
        public List<WaveGroup> Groups = new();
    }

    // map.json
    public readonly JsonElement MapConfig;
    public readonly Dictionary<string, TileDef> Tiles = new();
    public readonly string[] Names;
    public readonly int Families, SpawnRadius;
    public readonly (int Adult, int Elder, int Child) PerFamily;

    // buildings.json
    public readonly Dictionary<string, BuildingType> Types = new();

    public readonly List<string> TypeOrder = new();
    public readonly string PlacementTile = "";
    public readonly double PlacementMaxDist;

    // jobs.json
    public readonly Dictionary<string, AgeDef> Ages = new();
    public readonly int CapPerCorral;
    public readonly int BuildMaxPerSite, HaulMaxPerSite, StoreRetryTicks;
    public readonly double HaulCarry, HealColdEase;
    public readonly double HealthMax, HealthRegen, HealthRegenBelowHunger, HealthStarveDamage;
    // jobs.json `jobs` and `wander` (GP6)
    public readonly double GatherRate, GatherCarry, GatherSpotBonus, GatherSpotRadius, ChopRate, ChopCarry, ChopSearchRadius, BuildRate;
    public readonly double DryTake, DryGive, HealBelow, HealAmount, HealReach, TendTicksPerHorse;
    public readonly int DryTicks, HealTicks, WanderIdleMin, WanderIdleSpan;
    public readonly double WanderTileRadius;
    /// <summary>animals.json `lookTicks`: how often a hunter with nothing to hunt looks again.</summary>
    public readonly int LookTicks;

    // upgrades.json
    public readonly Dictionary<string, UpgradeDef> UpgradeDefs = new();
    /// <summary>Upgrade ids in data order.</summary>
    public readonly List<string> UpgradeIds = new();
    public readonly Dictionary<string, double> GiftPerDay = new();
    public readonly string CastBand = "";

    // resources.json
    public readonly double WotakuyeStart, WotakuyeMin, WotakuyeMax;
    public readonly List<BandDef> Bands = new();
    public readonly double EvMealFull, EvMealShortBase, EvMealShortScale, EvDeath, EvWaveCleanNoDeaths, EvWaveCleanWithDeaths;
    public readonly double HungryAt, HungryWork, HungerPerTick, MealRelief, PemmicanValue;
    public readonly int MealEvery;
    /// <summary>START_STORE: food, wood, hides, pemmican.</summary>
    public readonly Dictionary<string, double> StartStore = new();

    // waves.json
    public readonly int WaveCount;
    public readonly List<WaveDef> Waves = new();
    public readonly int WarningTicks, ScoutedWarningTicks, WinAfterWave;
    public readonly double EdgeJitter;
    public readonly string[] WaveEdges;

    // animals.json
    public readonly Dictionary<string, AnimalDef> Animals = new();
    public readonly string[] StartHerds, OuterHerds;
    public readonly (double Lo, double Hi) StartDist, OuterDist;
    public readonly int RespawnDays, WinterRespawnDays, AnimalCap, WanderEvery;
    public readonly double BisonChance, FleeTicks, FleeDist, WanderRadius, AnimalLoad, Spotting;

    // enemies.json: fighters and enemies
    public readonly Dictionary<string, Fighter> Fighters = new();
    public readonly Dictionary<string, EnemyDef> Enemies = new();
    public readonly double DefendRadius, ChaseSight;
    // jobs.json `flee`
    public readonly double FleeTrigger, FleeSafe;
    public readonly int FleeResume;
    // buildings.json `defence`
    public readonly double TrapRadius, TrapDamage, PitSlowRadius, PitSlow;
    // upgrades.json: bows and dogs
    public readonly double BowRange, BowDamage, DogsBowAccuracy, DogsSpotting;

    // enemies.json
    public readonly double RiderSpeed;
    public readonly double BisonSpeed, BisonStartBefore, BisonRun, BisonHalfWidth, BisonDepth, BisonDamage;
    public readonly double StormRadius, StormTicks, StormSpeedFactor, StormDamagePerTick;
    /// <summary>Ally kinds in data order (allyKindOf picks the first whose power matches).</summary>
    public readonly List<(string Kind, AllyDef Def)> Allies = new();

    // seasons.json
    public readonly int TicksPerSeason, SpoilToastMin;
    public readonly double NewcomerMinWotakuyeSpring;
    public readonly string[] SeasonOrder;
    public readonly JsonElement Seasons;

    Defs()
    {
        Version = Data.Version;

        MapConfig = Data.Load("map");
        foreach (var t in MapConfig.GetProperty("tiles").EnumerateObject())
            Tiles[t.Name] = new TileDef
            {
                Cost = t.Value.GetProperty("cost").GetDouble(), Passable = t.Value.GetProperty("passable").GetBoolean(),
                Food = t.Value.TryGetProperty("food", out var food) ? food.GetDouble() : 0,
                Regrow = t.Value.TryGetProperty("regrow", out var regrow) ? regrow.GetDouble() : 0,
            };
        var start = MapConfig.GetProperty("start");
        Names = start.GetProperty("names").EnumerateArray().Select(n => n.GetString()!).ToArray();
        Families = start.GetProperty("families").GetArrayLength();
        SpawnRadius = start.GetProperty("spawnRadius").GetInt32();
        var pf = start.GetProperty("perFamily");
        PerFamily = (pf.GetProperty("adult").GetInt32(), pf.GetProperty("elder").GetInt32(), pf.GetProperty("child").GetInt32());

        foreach (var t in Data.Load("buildings").GetProperty("types").EnumerateObject())
        {
            var v = t.Value;
            var bt = new BuildingType { Size = (2, 2) };
            if (v.TryGetProperty("size", out var size)) bt.Size = (size[0].GetInt32(), size[1].GetInt32());
            if (v.TryGetProperty("hp", out var hp)) bt.Hp = hp.GetDouble();
            if (v.TryGetProperty("houses", out var houses)) bt.Houses = houses.GetInt32();
            if (v.TryGetProperty("caps", out var caps))
                bt.Caps = caps.EnumerateObject().ToDictionary(c => c.Name, c => c.Value.GetDouble());
            if (v.TryGetProperty("dakota", out var dk)) bt.Dakota = dk.GetString();
            if (v.TryGetProperty("buildable", out var bd)) bt.Buildable = bd.GetBoolean();
            if (v.TryGetProperty("page", out var pg)) bt.Page = pg.GetString();
            if (v.TryGetProperty("cost", out var cost))
                bt.Cost = cost.EnumerateObject().Select(c => (c.Name, c.Value.GetDouble())).ToList();
            if (v.TryGetProperty("buildPoints", out var bp)) bt.BuildPoints = bp.GetDouble();
            if (v.TryGetProperty("workers", out var wk)) bt.Workers = wk.GetInt32();
            if (v.TryGetProperty("job", out var jb)) bt.Job = jb.GetString();
            if (v.TryGetProperty("society", out var so)) bt.Society = so.GetString();
            if (v.TryGetProperty("line", out var ln)) bt.Line = ln.GetBoolean();
            if (v.TryGetProperty("requires", out var rq)) bt.Requires = rq.GetString();
            Types[t.Name] = bt;
            TypeOrder.Add(t.Name);
        }
        var placement = Data.Load("buildings").GetProperty("placement");
        PlacementTile = placement.GetProperty("tile").GetString()!;
        PlacementMaxDist = placement.GetProperty("maxDistFromFire").GetDouble();

        var jobs = Data.Load("jobs");
        foreach (var a in jobs.GetProperty("ages").EnumerateObject())
        {
            var v = a.Value;
            var works = v.GetProperty("works");
            Ages[a.Name] = new AgeDef
            {
                Speed = v.GetProperty("speed").GetDouble(),
                Meal = v.GetProperty("meal").GetDouble(),
                Rate = v.GetProperty("rate").GetDouble(),
                Draft = v.GetProperty("draft").GetBoolean(),
                Works = works.ValueKind == JsonValueKind.Array ? works.EnumerateArray().Select(w => w.GetString()!).ToArray() : null,
            };
        }
        var jobDefs = jobs.GetProperty("jobs");
        CapPerCorral = jobDefs.GetProperty("tend").GetProperty("capPerCorral").GetInt32();
        BuildMaxPerSite = jobDefs.GetProperty("build").GetProperty("maxPerSite").GetInt32();
        HaulMaxPerSite = jobDefs.GetProperty("haul").GetProperty("maxPerSite").GetInt32();
        StoreRetryTicks = jobs.GetProperty("storeRetryTicks").GetInt32();
        HaulCarry = jobDefs.GetProperty("haul").GetProperty("carry").GetDouble();
        HealColdEase = jobDefs.GetProperty("heal").GetProperty("coldEase").GetDouble();
        var jg = jobDefs.GetProperty("gather");
        GatherRate = jg.GetProperty("rate").GetDouble();
        GatherCarry = jg.GetProperty("carry").GetDouble();
        GatherSpotBonus = jg.GetProperty("spotBonus").GetDouble();
        GatherSpotRadius = jg.GetProperty("spotRadius").GetDouble();
        var jc = jobDefs.GetProperty("chop");
        ChopRate = jc.GetProperty("rate").GetDouble();
        ChopCarry = jc.GetProperty("carry").GetDouble();
        ChopSearchRadius = jc.GetProperty("searchRadius").GetDouble();
        BuildRate = jobDefs.GetProperty("build").GetProperty("rate").GetDouble();
        var jd = jobDefs.GetProperty("dry");
        DryTake = jd.GetProperty("take").GetDouble();
        DryGive = jd.GetProperty("give").GetDouble();
        DryTicks = jd.GetProperty("ticks").GetInt32();
        var jh = jobDefs.GetProperty("heal");
        HealBelow = jh.GetProperty("below").GetDouble();
        HealTicks = jh.GetProperty("ticks").GetInt32();
        HealAmount = jh.GetProperty("amount").GetDouble();
        HealReach = jh.GetProperty("reach").GetDouble();
        TendTicksPerHorse = jobDefs.GetProperty("tend").GetProperty("ticksPerHorse").GetDouble();
        var wander = jobs.GetProperty("wander");
        WanderTileRadius = wander.GetProperty("radius").GetDouble();
        WanderIdleMin = wander.GetProperty("idleMin").GetInt32();
        WanderIdleSpan = wander.GetProperty("idleSpan").GetInt32();
        LookTicks = Data.Load("animals").GetProperty("lookTicks").GetInt32();
        var health = jobs.GetProperty("health");
        HealthMax = health.GetProperty("max").GetDouble();
        HealthRegen = health.GetProperty("regen").GetDouble();
        HealthRegenBelowHunger = health.GetProperty("regenBelowHunger").GetDouble();
        HealthStarveDamage = health.GetProperty("starveDamage").GetDouble();

        var resources = Data.Load("resources");
        var wot = resources.GetProperty("wotakuye");
        WotakuyeStart = wot.GetProperty("start").GetDouble();
        WotakuyeMin = wot.GetProperty("min").GetDouble();
        WotakuyeMax = wot.GetProperty("max").GetDouble();
        foreach (var b in wot.GetProperty("bands").EnumerateArray())
            Bands.Add(new BandDef
            {
                Name = b.GetProperty("name").GetString()!,
                From = b.GetProperty("from").GetDouble(),
                Work = b.GetProperty("work").GetDouble(),
                DayEffect = b.GetProperty("dayEffect").GetString(),
                NewcomerMinFood = b.TryGetProperty("newcomerMinFood", out var nf) ? nf.GetDouble() : null,
            });
        var ev = wot.GetProperty("events");
        EvMealFull = ev.GetProperty("mealFull").GetDouble();
        EvMealShortBase = ev.GetProperty("mealShortBase").GetDouble();
        EvMealShortScale = ev.GetProperty("mealShortScale").GetDouble();
        EvDeath = ev.GetProperty("death").GetDouble();
        EvWaveCleanNoDeaths = ev.GetProperty("waveCleanNoDeaths").GetDouble();
        EvWaveCleanWithDeaths = ev.GetProperty("waveCleanWithDeaths").GetDouble();
        var econ = resources.GetProperty("economy");
        HungryAt = econ.GetProperty("hungryAt").GetDouble();
        HungryWork = econ.GetProperty("hungryWork").GetDouble();
        HungerPerTick = econ.GetProperty("hungerPerTick").GetDouble();
        MealRelief = econ.GetProperty("mealRelief").GetDouble();
        MealEvery = econ.GetProperty("mealEvery").GetInt32();
        PemmicanValue = resources.GetProperty("resources").GetProperty("pemmican").GetProperty("foodValue").GetDouble();
        foreach (var r in Res.All) StartStore[r] = resources.GetProperty("resources").GetProperty(r).GetProperty("start").GetDouble();
        var waves = Data.Load("waves");
        foreach (var w in waves.GetProperty("waves").EnumerateArray())
        {
            var def = new WaveDef { At = w.GetProperty("at").GetInt32(), Spread = w.GetProperty("spread").GetInt32() };
            if (w.TryGetProperty("edges", out var we)) def.Edges = we.GetInt32();
            foreach (var g in w.GetProperty("groups").EnumerateArray())
                def.Groups.Add(new WaveGroup { Enemy = g.GetProperty("enemy").GetString()!, Count = g.GetProperty("count").GetInt32() });
            Waves.Add(def);
        }
        WaveCount = Waves.Count;
        WarningTicks = waves.GetProperty("warningTicks").GetInt32();
        ScoutedWarningTicks = waves.GetProperty("scoutedWarningTicks").GetInt32();
        WinAfterWave = waves.GetProperty("winAfterWave").GetInt32();
        EdgeJitter = waves.GetProperty("edgeJitter").GetDouble();
        WaveEdges = waves.GetProperty("edges").EnumerateArray().Select(e => e.GetString()!).ToArray();

        var animals = Data.Load("animals");
        foreach (var k in animals.GetProperty("kinds").EnumerateObject())
        {
            var v = k.Value;
            Animals[k.Name] = new AnimalDef
            {
                Hp = v.GetProperty("hp").GetDouble(), Meat = v.GetProperty("meat").GetDouble(), Hides = v.GetProperty("hides").GetDouble(),
                WanderSpeed = v.GetProperty("wanderSpeed").GetDouble(), FleeSpeed = v.GetProperty("fleeSpeed").GetDouble(),
                Herd = v.GetProperty("herd").GetInt32(),
            };
        }
        StartHerds = animals.GetProperty("startHerds").EnumerateArray().Select(e => e.GetString()!).ToArray();
        OuterHerds = animals.GetProperty("outerHerds").EnumerateArray().Select(e => e.GetString()!).ToArray();
        StartDist = (animals.GetProperty("startDist")[0].GetDouble(), animals.GetProperty("startDist")[1].GetDouble());
        OuterDist = (animals.GetProperty("outerDist")[0].GetDouble(), animals.GetProperty("outerDist")[1].GetDouble());
        RespawnDays = animals.GetProperty("respawnDays").GetInt32();
        WinterRespawnDays = animals.GetProperty("winterRespawnDays").GetInt32();
        AnimalCap = animals.GetProperty("cap").GetInt32();
        WanderEvery = animals.GetProperty("wanderEvery").GetInt32();
        BisonChance = animals.GetProperty("bisonChance").GetDouble();
        FleeTicks = animals.GetProperty("fleeTicks").GetDouble();
        FleeDist = animals.GetProperty("fleeDist").GetDouble();
        WanderRadius = animals.GetProperty("wanderRadius").GetDouble();
        AnimalLoad = animals.GetProperty("load").GetDouble();
        Spotting = animals.GetProperty("spotting").GetDouble();

        var enemies = Data.Load("enemies");
        RiderSpeed = enemies.GetProperty("fighters").GetProperty("rider").GetProperty("speed").GetDouble();
        foreach (var f in enemies.GetProperty("fighters").EnumerateObject())
        {
            var v = f.Value;
            var fighter = new Fighter
            {
                Range = v.GetProperty("range").GetDouble(), Damage = v.GetProperty("damage").GetDouble(),
                Cooldown = v.GetProperty("cooldown").GetDouble(), Accuracy = v.GetProperty("accuracy").GetDouble(),
                Sight = v.GetProperty("sight").GetDouble(),
            };
            if (v.TryGetProperty("society", out var so)) fighter.Society = so.GetString();
            if (v.TryGetProperty("speed", out var sp)) fighter.Speed = sp.GetDouble();
            Fighters[f.Name] = fighter;
        }
        foreach (var e in enemies.GetProperty("enemies").EnumerateObject())
        {
            var v = e.Value;
            Enemies[e.Name] = new EnemyDef
            {
                Hp = v.GetProperty("hp").GetDouble(), Range = v.GetProperty("range").GetDouble(), Damage = v.GetProperty("damage").GetDouble(),
                Cooldown = v.GetProperty("cooldown").GetDouble(), Accuracy = v.GetProperty("accuracy").GetDouble(),
                Speed = v.GetProperty("speed").GetDouble(), Sight = v.GetProperty("sight").GetDouble(),
                FleeBelow = v.GetProperty("fleeBelow").GetDouble(),
                FleeSpeed = v.TryGetProperty("fleeSpeed", out var fs) ? fs.GetDouble() : null,
            };
        }
        DefendRadius = enemies.GetProperty("stances").GetProperty("defendRadius").GetDouble();
        ChaseSight = enemies.GetProperty("stances").GetProperty("chaseSight").GetDouble();
        var flee = jobs.GetProperty("flee");
        FleeTrigger = flee.GetProperty("triggerDist").GetDouble();
        FleeSafe = flee.GetProperty("safeDist").GetDouble();
        FleeResume = flee.GetProperty("resumeTicks").GetInt32();
        var buildingTypes = Data.Load("buildings").GetProperty("types");
        var trap = buildingTypes.GetProperty("trap").GetProperty("defence");
        TrapRadius = trap.GetProperty("trapRadius").GetDouble();
        TrapDamage = trap.GetProperty("trapDamage").GetDouble();
        var pit = buildingTypes.GetProperty("fire_pit").GetProperty("defence");
        PitSlowRadius = pit.GetProperty("slowRadius").GetDouble();
        PitSlow = pit.GetProperty("slow").GetDouble();
        var bison = enemies.GetProperty("powers").GetProperty("bison_charge");
        BisonSpeed = bison.GetProperty("speed").GetDouble();
        BisonStartBefore = bison.GetProperty("startBefore").GetDouble();
        BisonRun = bison.GetProperty("run").GetDouble();
        BisonHalfWidth = bison.GetProperty("halfWidth").GetDouble();
        BisonDepth = bison.GetProperty("depth").GetDouble();
        BisonDamage = bison.GetProperty("damage").GetDouble();
        var storm = enemies.GetProperty("powers").GetProperty("storm_caller");
        StormRadius = storm.GetProperty("radius").GetDouble();
        StormTicks = storm.GetProperty("ticks").GetDouble();
        StormSpeedFactor = storm.GetProperty("speedFactor").GetDouble();
        StormDamagePerTick = storm.GetProperty("damagePerTick").GetDouble();
        foreach (var a in enemies.GetProperty("allies").EnumerateObject())
        {
            var v = a.Value;
            Allies.Add((a.Name, new AllyDef
            {
                Power = v.GetProperty("power").GetString()!,
                Count = v.GetProperty("count").GetInt32(),
                Ticks = v.GetProperty("ticks").GetInt32(),
                Hp = v.GetProperty("hp").GetDouble(),
                Range = v.GetProperty("range").GetDouble(),
                Damage = v.GetProperty("damage").GetDouble(),
                Cooldown = v.GetProperty("cooldown").GetDouble(),
                Accuracy = v.GetProperty("accuracy").GetDouble(),
                Speed = v.GetProperty("speed").GetDouble(),
                Sight = v.GetProperty("sight").GetDouble(),
            }));
        }

        Seasons = Data.Load("seasons");
        TicksPerSeason = Seasons.GetProperty("ticksPerSeason").GetInt32();
        SeasonOrder = Seasons.GetProperty("order").EnumerateArray().Select(s => s.GetString()!).ToArray();
        SpoilToastMin = Seasons.GetProperty("spoilToastMin").GetInt32();
        NewcomerMinWotakuyeSpring = Seasons.GetProperty("newcomerMinWotakuye").GetProperty("spring").GetDouble();

        var upgrades = Data.Load("upgrades");
        var bows = upgrades.GetProperty("upgrades").GetProperty("bows");
        BowRange = bows.GetProperty("bowRange").GetDouble();
        BowDamage = bows.GetProperty("bowDamage").GetDouble();
        var dogs = upgrades.GetProperty("upgrades").GetProperty("dogs");
        DogsBowAccuracy = dogs.GetProperty("bowAccuracy").GetDouble();
        DogsSpotting = dogs.GetProperty("spotting").GetDouble();
        foreach (var g in upgrades.GetProperty("giftPerDay").EnumerateObject()) GiftPerDay[g.Name] = g.Value.GetDouble();
        CastBand = upgrades.GetProperty("castBand").GetString()!;
        var toasts = upgrades.GetProperty("toasts");
        foreach (var u in upgrades.GetProperty("upgrades").EnumerateObject())
        {
            var v = u.Value;
            var def = new UpgradeDef
            {
                Id = u.Name,
                Label = v.GetProperty("label").GetString()!,
                Home = v.GetProperty("home").GetString()!,
                Cost = v.GetProperty("cost").EnumerateObject().Select(c => (c.Name, c.Value.GetDouble())).ToList(),
                IsPower = v.TryGetProperty("power", out var power),
                Toast = toasts.TryGetProperty(u.Name, out var toast) ? toast.GetString()! : "",
            };
            if (v.TryGetProperty("dakota", out var dk)) def.Dakota = dk.GetString();
            if (v.TryGetProperty("requires", out var rq)) def.Requires = rq.GetString();
            if (v.TryGetProperty("band", out var band)) def.Band = band.GetString();
            if (v.TryGetProperty("buildSpeed", out var bs)) def.BuildSpeed = bs.GetDouble();
            if (v.TryGetProperty("startHorses", out var sh)) def.StartHorses = sh.GetInt32();
            if (def.IsPower) def.PowerAims = power.TryGetProperty("aim", out var aim) && aim.GetBoolean();
            UpgradeDefs[u.Name] = def;
            UpgradeIds.Add(u.Name);
        }
    }

    public AllyDef Ally(string kind) => Allies.First(a => a.Kind == kind).Def;
}
