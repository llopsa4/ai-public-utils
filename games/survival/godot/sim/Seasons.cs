using System;

namespace CampFire.Sim;

/// <summary>Port of src/sim/seasons.ts: seasons derive from the tick, so nothing is stored.</summary>
public static class Seasons
{
    public static string[] Order => Defs.Cur.SeasonOrder;

    /// <summary>The season a tick falls in (a new camp starts in spring).</summary>
    public static string SeasonAt(int tick)
    {
        var d = Defs.Cur;
        return d.SeasonOrder[(int)Math.Floor((double)tick / d.TicksPerSeason) % d.SeasonOrder.Length];
    }

    public static string SeasonOf(GameState s) => SeasonAt(s.Tick);

    public static string SeasonLabel(string season) => Defs.Cur.Seasons.GetProperty("labels").GetProperty(season).GetString()!;

    /// <summary>1-based year; the HUD shows it from year 2.</summary>
    public static int YearOf(int tick)
    {
        var d = Defs.Cur;
        return (int)Math.Floor((double)tick / (d.TicksPerSeason * d.SeasonOrder.Length)) + 1;
    }

    /// <summary>1-based day inside the current season.</summary>
    public static int DayInSeason(int tick) => (int)Math.Floor((double)(tick % Defs.Cur.TicksPerSeason) / State.DayTicks) + 1;

    /// <summary>The per-season number from one of the tables in seasons.json (gatherRate, huntSuccess, mealNeed, ...).</summary>
    public static double Seasonal(int tick, string table) => Defs.Cur.Seasons.GetProperty(table).GetProperty(SeasonAt(tick)).GetDouble();

    public static double Seasonal(GameState s, string table) => Seasonal(s.Tick, table);

    /// <summary>True on the first tick of a season after the first.</summary>
    public static bool SeasonStarts(int tick) => tick > 0 && tick % Defs.Cur.TicksPerSeason == 0;

    /// <summary>At a day start: a toast when a new season has just begun.</summary>
    public static void AnnounceSeason(GameState s)
    {
        if (SeasonStarts(s.Tick)) State.AddMessage(s, Defs.Cur.Seasons.GetProperty("toasts").GetProperty(SeasonAt(s.Tick)).GetString()!);
    }
}
