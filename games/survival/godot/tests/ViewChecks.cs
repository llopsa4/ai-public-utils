using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using CampFire.Render;
using CampFire.Sim;
using CampFire.Tools;
using CampFire.Views;
using Godot;

namespace CampFire.Tests;

/// <summary>
/// GP10: the terrain, building and open-store views, headless (no renderer: it checks what the views decided, which is what
/// the captures then show). A scenario is built as <c>tools/WorldViewer</c> builds it, the views are made, and their counts,
/// frames and positions are compared with what the frozen picks and the Phaser build give.
/// </summary>
public static class ViewChecks
{
    public static int Run(string? only)
    {
        if (only != null && !"views/world".Contains(only)) return 0;
        var fails = new List<string>();
        int checks = 0;
        void Check(bool ok, string what) { checks++; if (!ok) fails.Add(what); }
        Atlas.Standins = false;
        Atlas.Reset();
        Atlas.Load();
        string scenarios = Path.GetFullPath(Path.Combine(ProjectSettings.GlobalizePath("res://"), "../scripts/parity/scenarios"));
        GameState Make(string name) => Scenario.Read(Path.Combine(scenarios, name + ".json")).Build();

        // ---- the start camp ----
        var s = Make("camp");
        var standing = new Node2D();
        var t = new TerrainView(s, standing);
        var g = Grid.Of(s.Map);
        int n = s.Map.Size;
        int forest = s.Map.Tiles.Count(x => x == "forest"), berry = s.Map.Tiles.Count(x => x == "berry");
        var c = t.Counts();
        Check(c.Ground == n * n && c.Chunks == 36, $"ground {c.Ground} chunks {c.Chunks}");
        Check(c.Trees == forest, $"trees {c.Trees} of {forest} forest tiles");
        bool bushArt = Art.FromAtlas("bush_plum", "bush_plum/spring/0");
        Check(c.Bushes == (bushArt ? berry : 0), $"bushes {c.Bushes} of {berry} berry tiles");
        Check(c.Stumps == 0, "no stumps yet");
        // Props stand on free grass only: none under a building, none on forest, berry, river or beside water.
        int props = 0;
        for (int y = 0; y < n; y++)
            for (int x = 0; x < n; x++)
                if (t.StandingAt("prop", x, y) is { } p)
                {
                    props++;
                    Check(Terrain.PropOf(g, s.Map.Seed, x, y) is { } want && want.Key == p.Key && want.Variant == p.Variant, $"prop at {x},{y}");
                    Check(!s.Buildings.Any(b => State.FootprintOf(b.Type, b.X, b.Y).Contains((x, y))), $"prop under a building at {x},{y}");
                }
        Check(props == c.Props && props > 0, $"props {props} counted {c.Props}");
        // A tree stands at its tile's foot: the tile centre plus a hashed jitter, and its key is the frozen pick.
        int checkedTrees = 0;
        for (int y = 0; y < n && checkedTrees < 400; y++)
            for (int x = 0; x < n && checkedTrees < 400; x++)
                if (t.StandingAt("tree", x, y) is { } tr)
                {
                    checkedTrees++;
                    var w = Iso.TileToWorld(x, y, n);
                    float ex = (float)(w.X + (Terrain.Hash01(x, y, 2) - 0.5) * 16), ey = (float)(w.Y + 8 + (Terrain.Hash01(x, y, 3) - 0.5) * 6);
                    Check(tr.Key == Terrain.TreeKey(g, s.Map.Seed, x, y) && tr.Variant == Terrain.TreeVariant(s.Map.Seed, x, y), $"tree key at {x},{y}");
                    Check(Math.Abs(tr.At.X - ex) < 1e-3 && Math.Abs(tr.At.Y - ey) < 1e-3, $"tree position at {x},{y}");
                }
        // Ground frames: the bank by its mask beside water, else the tile's variant.
        int banks = 0;
        for (int y = 0; y < n; y++)
            for (int x = 0; x < n; x++)
            {
                string? f = t.GroundFrame(x, y);
                var bank = Terrain.BankArt(g, x, y, "spring");
                bool wantBank = bank is { } b && Art.FromAtlas(b.Key, b.Frame);
                if (wantBank) banks++;
                if (wantBank ? f != bank!.Value.Frame : f != Terrain.GroundArt(g, s.Map.Seed, x, y, "spring").Frame) { Check(false, $"ground frame at {x},{y}: {f}"); y = n; break; }
            }
        Check(banks > 0 || !Art.FromAtlas("bank_river", "bank_river/spring/1"), $"banks {banks}");
        Check(t.GroundFrame(-1, 0) == null && t.GroundFrame(n, 0) == null, "no ground off the map");

        // ---- culling ----
        var view = new Rect2(s.Map.Size * 32 - 400, 1500, 800, 400);
        t.Cull(view);
        var cc = t.Counts();
        // The chunks that touch the view grown by the margin, from the chunk rectangles of the projection.
        int wantShown = 0;
        for (int y0 = 0; y0 < n; y0 += TerrainView.Chunk)
            for (int x0 = 0; x0 < n; x0 += TerrainView.Chunk)
            {
                int x1 = Math.Min(n, x0 + TerrainView.Chunk) - 1, y1 = Math.Min(n, y0 + TerrainView.Chunk) - 1;
                double l = (x0 - y1) * 32 + n * 32 - 32, tp = (x0 + y0) * 16 + 32 - 16, r = (x1 - y0) * 32 + n * 32 + 32, b = (x1 + y1) * 16 + 32 + 16;
                if (r >= view.Position.X - 256 && l <= view.End.X + 256 && b >= view.Position.Y - 256 && tp <= view.End.Y + 256) wantShown++;
            }
        Check(cc.ChunksShown == wantShown && wantShown > 0 && wantShown < 36, $"a small view shows {cc.ChunksShown} chunks, want {wantShown}");
        t.Cull(new Rect2(0, 0, 7000, 3500));
        Check(t.Counts().ChunksShown == 36, "the whole map shows every chunk");

        // ---- seasons: the picture of a tile follows the season ----
        s.Tick = 3 * Data.Load("seasons").GetProperty("ticksPerSeason").GetInt32();
        t.Update(s);
        Check(t.GroundFrame(10, 10)!.Contains("/winter/"), $"winter ground {t.GroundFrame(10, 10)}");
        var tw = Terrain.TreeKey(g, s.Map.Seed, 0, 0);
        _ = tw;

        // ---- a felled tree leaves a stump ----
        var sf = Make("fell");
        var tf = new TerrainView(sf, new Node2D());
        int before = tf.Counts().Trees;
        var fresh = Make("camp");
        int treesStart = new TerrainView(fresh, new Node2D()).Counts().Trees;
        // The scenario fells only after the views exist (Scenario.ApplyFell), so its Build still has every tree.
        Check(before == treesStart, $"fell scenario starts with {before} trees, the camp {treesStart}");
        var s2 = Make("camp");
        var t2 = new TerrainView(s2, new Node2D());
        var (cx, cy) = s2.Map.CampCentre();
        var nearest = Enumerable.Range(0, s2.Map.Tiles.Count).Where(i => s2.Map.Tiles[i] == "forest")
            .OrderBy(i => Math.Pow(i % n - cx, 2) + Math.Pow(i / n - cy, 2)).ThenBy(i => i).Take(12).ToList();
        foreach (int i in nearest) s2.Map.Tiles[i] = "grass";
        s2.MapVersion++;
        t2.Refresh(s2);
        var c2 = t2.Counts();
        bool stumpArt = Art.FromAtlas("stump_tree", "stump_tree/spring/0");
        Check(c2.Trees == treesStart - 12, $"after felling 12: {c2.Trees} trees");
        Check(c2.Stumps == (stumpArt ? 12 : 0), $"after felling 12: {c2.Stumps} stumps (art {stumpArt})");
        if (stumpArt)
        {
            int i0 = nearest[0];
            Check(t2.StandingAt("stump", i0 % n, i0 / n) is { Key: "stump_tree" } && t2.StandingAt("tree", i0 % n, i0 / n) == null, "the stump stands where the tree was");
            // The felled tile is now plain ground (a grass tile or bank), not forest floor.
            Check(t2.GroundFrame(i0 % n, i0 / n)!.StartsWith("tile_grass/") || t2.GroundFrame(i0 % n, i0 / n)!.StartsWith("bank_river/"), "the felled tile shows grass");
        }
        // A building placed on a prop clears it.
        var s3 = Make("camp");
        var t3 = new TerrainView(s3, new Node2D());
        (int X, int Y)? propTile = null;
        for (int y = 0; y < n && propTile == null; y++)
            for (int x = 0; x < n - 1 && propTile == null; x++)
                if (t3.StandingAt("prop", x, y) != null && s3.Buildings.All(b => !State.FootprintOf(b.Type, b.X, b.Y).Contains((x, y)))) propTile = (x, y);
        if (propTile is { } pt)
        {
            State.AddBuilding(s3, "tipi", pt.X, pt.Y, false);
            t3.Update(s3);
            Check(t3.StandingAt("prop", pt.X, pt.Y) == null, "a new building clears the prop under it");
        }

        // ---- buildings ----
        var sw = Make("winter");
        var stw = new Node2D();
        var bw = new BuildingsView(stw, n);
        bw.Sync(sw, 1234, null);
        var (frames, flames) = bw.Shown();
        Check(frames.Count == sw.Buildings.Count, $"{frames.Count} building views for {sw.Buildings.Count} buildings");
        foreach (var b in sw.Buildings)
        {
            string key = b.Type == "fire" ? "fire_central" : $"building_{b.Type}";
            double points = Defs.Cur.Types[b.Type].BuildPoints > 0 ? Defs.Cur.Types[b.Type].BuildPoints : 1;
            string want = BuildingArt.BuildingState(b.Built, points, b.Done, true);
            if (b.Type != "barricade") Check(frames[b.Id] == BuildingArt.BuildingFrame(key, want, 0, 1234, b.Id * 0.37), $"{b.Type} {b.Id} frame {frames[b.Id]}");
        }
        var sites = sw.Buildings.Where(b => !b.Done).ToList();
        Check(sites.Count == 4 && sites.Any(b => frames[b.Id].Contains("/stage1/")) && sites.Any(b => frames[b.Id].Contains("/stage2/")) && sites.Any(b => frames[b.Id].Contains("/stage3/")), "the sites show stages 1, 2 and 3");
        Check(sw.Buildings.Where(b => b.Done).All(b => b.Type == "barricade" ? frames[b.Id].Contains("/winter/") : frames[b.Id].Contains("/winter/") || !(Manifest.Entry($"building_{b.Type}").States?.Contains("winter") ?? false)), "finished buildings show winter");
        // A barricade picks its piece by its neighbours: a mask of the touching tiles.
        var bars = sw.Buildings.Where(b => b.Type == "barricade").ToList();
        var barSet = bars.Select(b => (b.X, b.Y)).ToHashSet();
        foreach (var b in bars)
        {
            int mask = BuildingArt.BarricadeMask((x, y) => barSet.Contains((x, y)), b.X, b.Y);
            Check(frames[b.Id].EndsWith("/" + mask), $"barricade {b.X},{b.Y} mask {mask}: {frames[b.Id]}");
        }
        bool flameArt = Art.FromAtlas("fx_flame", BuildingArt.FlameFrame(1234));
        var fire = sw.Buildings.First(b => b.Type == "fire");
        var pit = sw.Buildings.First(b => b.Type == "fire_pit");
        Check(flames.Contains(fire.Id) == flameArt && flames.Contains(pit.Id) == flameArt, "finished fire and fire pit carry a flame when fx_flame has art");
        Check(sw.Buildings.Where(b => b.Type != "fire" && b.Type != "fire_pit").All(b => !flames.Contains(b.Id)), "no other building carries a flame");
        // A building removed from the state loses its view.
        sw.Buildings.Remove(pit);
        bw.Sync(sw, 1234, null);
        Check(bw.Get(pit.Id) == null && bw.Get(fire.Id) != null, "a removed building loses its view");

        // ---- the open store ----
        foreach (var (name, share, perRes) in new[] { ("store", 1.0, 40), ("store-low", 0.3, 12) })
        {
            var ss = Make(name);
            var bv = new BuildingsView(new Node2D(), n);
            bv.Sync(ss, 0, null);
            var hover = new StoreHover();
            var at = Scenario.StorePoint(ss)!.Value;
            hover.Update(ss, bv, at);
            var shown = hover.Shown();
            var store = ss.Buildings.First(b => b.Type == "store");
            Check(shown is { } sh && sh.Id == store.Id, $"{name}: the store under the pointer opens");
            if (shown is { } sh2)
            {
                foreach (var res in Stores.Resources)
                    Check(sh2.Items[res] == Stores.ItemCount(ss.Store[res], State.StoreCap(ss, res)) && sh2.Items[res] == perRes, $"{name}: {res} shows {sh2.Items[res]} items, want {perRes}");
            }
            bv.Sync(ss, 0, hover.Shown()?.Id);
            Check(bv.Get(store.Id)!.Frame == null, $"{name}: the open store's frame is left to the hover");
            hover.Update(ss, bv, null);
            Check(hover.Shown() == null, $"{name}: the pointer leaving closes it");
            bv.Sync(ss, 0, null);
            Check(bv.Get(store.Id)!.Frame != null, $"{name}: the closed store gets its frame again");
            hover.Update(ss, bv, new Vector2(1, 1));
            Check(hover.Shown() == null, $"{name}: a point off every store opens nothing");
        }

        GD.Print($"{(fails.Count == 0 ? "ok  " : "FAIL")} {"views/world",-22} {checks} checks, {fails.Count} failed");
        foreach (var m in fails.Take(20)) GD.Print($"       {m}");
        return fails.Count > 0 ? 1 : 0;
    }
}
