using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using CampFire.Render;
using CampFire.Sim;
using System.Globalization;
using Godot;

namespace CampFire.Tests;

/// <summary>
/// Checks the golden calls cannot make (GP8). <c>src/render/stores.ts</c> imports Phaser's art helpers, so the recorder skips
/// it: its answers come from <c>tests/fixtures/render-stores.txt</c> (written by <c>scripts/parity/stores-ref.ts</c> from the
/// frozen TypeScript), and the rules of <c>tests/stores.test.ts</c> are asserted directly.
/// </summary>
public static class RenderChecks
{
    /// <summary>Runs every check; returns the number that failed and prints one line for the group.</summary>
    static double D(string s) => double.Parse(s, CultureInfo.InvariantCulture);

    public static int Run(string? only) => RunStores(only) + RunArt(only) + ViewChecks.Run(only);

    /// <summary>GP9: every manifest key resolves to art, a stand-in or an exported placeholder, and Art.Pick gives the origin and scale the manifest promises.</summary>
    static int RunArt(string? only)
    {
        if (only != null && !"render/art".Contains(only)) return 0;
        int bad = 0;
        var fails = new List<string>();
        void Check(bool ok, string what) { if (!ok) fails.Add(what); }
        Atlas.Standins = false;
        Atlas.Reset();
        Atlas.Load();
        bad += Tools.Viewer.Check(false);
        // Art.Pick: final art at 0.5 with the anchor on the cell, a placeholder at 1 with its own anchor.
        var man = Art.Pick("person_man");
        Check(man.FromAtlas && man.Scale == 0.5f && man.Origin == new Vector2(96, 128) && man.Texture!.GetSize() == new Vector2(192, 160), "person_man from art");
        var store = Art.Pick("building_store");
        Check(store.FromAtlas && store.Origin == new Vector2(320, 576), "building_store origin");
        var kid = Art.Pick("person_child");
        Check(!kid.FromAtlas && kid.Scale == 1 && kid.Texture != null, "person_child placeholder");
        Check(Art.Pick("person_child", null, true).Texture != null && Art.Pick("person_child", null, true).Texture != kid.Texture, "person_child second family");
        Check(Art.Pick("animal_wolf").Texture == null, "animal_wolf has no picture without stand-ins");
        string standins = System.IO.Path.GetFullPath(System.IO.Path.Combine(ProjectSettings.GlobalizePath("res://"), "../art/standins/atlas"));
        if (System.IO.Directory.Exists(standins))
        {
            Atlas.Standins = true;
            Atlas.Reset();
            Atlas.Load();
            bad += Tools.Viewer.Check(false);
            Check(Art.Pick("animal_wolf").Texture != null && Art.Pick("animal_wolf").FromAtlas, "animal_wolf stand-in");
            Atlas.Standins = false;
            Atlas.Reset();
        }
        GD.Print($"{(fails.Count == 0 && bad == 0 ? "ok  " : "FAIL")} {"render/art",-22} viewer checks above; {fails.Count} Art.Pick checks failed");
        foreach (var m in fails) GD.Print($"       {m}");
        return fails.Count > 0 || bad > 0 ? 1 : 0;
    }

    static int RunStores(string? only)
    {
        if (only != null && !"render/stores".Contains(only)) return 0;
        var fails = new List<string>();
        int checks = 0;
        void Check(bool ok, string what)
        {
            checks++;
            if (!ok) fails.Add(what);
        }

        string file = ProjectSettings.GlobalizePath("res://tests/fixtures/render-stores.txt");
        var s = Tick.NewGame(1);
        var store = State.AddBuilding(s, "store", 10, 10, true);
        var site = State.AddBuilding(s, "store", 20, 20, false);
        State.AddBuilding(s, "tipi", 30, 30, true);
        foreach (var line in File.ReadAllLines(file))
        {
            if (line.Length == 0 || line[0] == '#') continue;
            var f = line.Split(' ');
            switch (f[0])
            {
                case "count":
                    Check(Stores.ItemCount(D(f[1]), D(f[2])) == int.Parse(f[3]), line);
                    break;
                case "slot":
                {
                    var got = Stores.ItemSlot(f[1], int.Parse(f[2]));
                    Check(got.Dx == Js.F64(f[3]) && got.Dy == Js.F64(f[4]) && got.Depth == Js.F64(f[5]), line);
                    break;
                }
                case "store":
                {
                    var w = Iso.TileToWorld(D(f[1]), D(f[2]), s.Map.Size);
                    int? id = Stores.StoreAt(s, w.X, w.Y + D(f[3]));
                    Check((id?.ToString() ?? "null") == f[4], line);
                    break;
                }
                case "ids":
                    Check(store.Id == int.Parse(f[1]) && site.Id == int.Parse(f[2]), line);
                    break;
            }
        }

        // The rules of tests/stores.test.ts.
        foreach (var res in Stores.Resources)
        {
            for (int i = 0; i < Stores.MaxItems; i++)
            {
                var p = Stores.ItemSlot(res, i);
                Check(Math.Abs(p.Dx) / 100 + Math.Abs(p.Dy + (i >= 20 ? 6 : 0)) / 50 <= 1, $"{res} {i} is on the floor");
                if (i < 20) continue;
                var below = Stores.ItemSlot(res, i - 20);
                Check(p.Dx == below.Dx && p.Dy == below.Dy - 6 && p.Depth > below.Depth, $"{res} {i} sits on {i - 20}");
            }
        }
        var spots = new HashSet<string>();
        foreach (var res in Stores.Resources)
            for (int i = 0; i < 20; i++)
            {
                var p = Stores.ItemSlot(res, i);
                Check(spots.Add($"{Math.Round(p.Dx * 10)}:{Math.Round(p.Dy * 10)}"), $"{res} {i} has its own spot");
            }
        Check(Stores.ItemSlot("pemmican", 19).Depth > Stores.ItemSlot("food", 0).Depth, "nearer the viewer draws later");

        GD.Print($"{(fails.Count == 0 ? "ok  " : "FAIL")} {"render/stores",-22} {checks - fails.Count} passed, {fails.Count} failed (fixture, not golden)");
        foreach (var m in fails.Take(8)) GD.Print($"       {m}");
        return fails.Count == 0 ? 0 : 1;
    }
}
