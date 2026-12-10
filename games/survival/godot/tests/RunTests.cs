using System;
using System.IO;
using System.Linq;
using Godot;

namespace CampFire.Tests;

/// <summary>
/// The headless parity run (GP2): golden-call replay, then scene traces. Started by <c>npm run godot:test</c>:
///   godot_console --headless --path godot res://tests/RunTests.tscn -- [filter]
/// The optional filter keeps the modules and traces whose name contains it. Exit code 0 when nothing failed; modules
/// and traces whose code is not ported yet are listed as pending and do not fail the run.
/// </summary>
public partial class RunTests : Node
{
    public override void _Ready()
    {
        try
        {
            GetTree().Quit(Run());
        }
        catch (Exception e)
        {
            GD.PrintErr($"godot:test crashed: {e}");
            GetTree().Quit(3);
        }
    }

    static int Run()
    {
        string? only = OS.GetCmdlineUserArgs().FirstOrDefault();
        int failed = 0;
        Ports.RegisterAll();

        var golden = Replay.RunAll(Replay.Dir, only);
        if (golden.Count == 0 && only == null)
        {
            GD.PrintErr($"no golden files in {Replay.Dir}: run npm run godot:golden");
            failed++;
        }
        // Wider reference calls the recorder cannot make (GP8, scripts/parity/render-ref.ts): the same ports, more inputs.
        var extra = Directory.Exists(Replay.FixturesDir) ? Replay.RunAll(Replay.FixturesDir, only) : new();
        foreach (var r in extra) r.Module += " (extra)";
        int pendingModules = 0, pendingCalls = 0;
        foreach (var r in golden.Concat(extra))
        {
            if (!r.Ported)
            {
                pendingModules++;
                pendingCalls += r.Pending;
                continue;
            }
            string skipped = r.Skipped > 0 ? $", {r.Skipped} skipped (callback arguments)" : "";
            GD.Print($"{(r.Failed == 0 ? "ok  " : "FAIL")} {r.Module,-22} {r.Passed} passed, {r.Failed} failed{skipped}");
            foreach (var m in r.Mismatches) GD.Print($"       {m}");
            if (r.Failed > 0) failed++;
        }
        if (pendingModules > 0)
            GD.Print($"pend {pendingModules} modules not ported yet ({pendingCalls} lines): {string.Join(", ", golden.Where(r => !r.Ported).Select(r => r.Module))}");

        foreach (var t in Trace.RunAll(Trace.Dir, only))
        {
            string state = t.Error != null ? "FAIL" : t.Compared ? "ok  " : "read";
            string what = t.Compared ? $"{t.Ticks} ticks match" : $"{t.Ticks} ticks read back whole; the tick is not ported yet, so nothing is compared";
            GD.Print($"{state} trace {t.Name}: {t.Error ?? what}");
            if (t.Error != null) failed++;
        }

        failed += RenderChecks.Run(only);

        GD.Print(failed == 0 ? "godot:test passed" : $"godot:test FAILED ({failed})");
        return failed == 0 ? 0 : 1;
    }
}
