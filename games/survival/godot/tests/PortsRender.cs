using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json.Nodes;
using CampFire.Render;
using CampFire.Sim;

namespace CampFire.Tests;

/// <summary>GP8 golden-call ports: the pure render maths (src/render/*.ts that need no Phaser or DOM).</summary>
public static partial class Ports
{
    static void RenderMaths()
    {
        IsoPorts();
        CameraPorts();
        ManifestPorts();
        FramesPorts();
        PersonArtPorts();
        CreatureArtPorts();
        BuildingArtPorts();
        TerrainPorts();
        MinimapPorts();
        CursorPorts();
        UiLogicPorts();
    }

    // ---- helpers ----

    static double Num(JsonArray a, int i) => Codec.Num(Codec.Resolve(a, a[i]));
    static int IntArg(JsonArray a, int i) => Codec.Int(Codec.Resolve(a, a[i]));
    static double NumOr(JsonArray a, int i, double fallback) => Given(a, i) ? Num(a, i) : fallback;
    static string StrArg(JsonArray a, int i) => Str(Codec.Resolve(a, a[i]));

    /// <summary>A member of an object argument.</summary>
    static JsonNode? Member(JsonArray a, int i, string name) => Codec.Resolve(a, Codec.Resolve(a, a[i])![name]);

    static Grid GridArg(JsonArray a, int i)
    {
        var n = Codec.Resolve(a, a[i])!;
        var tiles = Codec.Resolve(a, n["tiles"])!.AsArray().Select(x => Str(x)).ToList();
        return new Grid(Codec.Int(n["size"]), tiles);
    }

    // ---- src/render/iso.ts ----

    static void IsoPorts()
    {
        const string m = "render/iso";
        Replay.Const(m, "TILE_W", () => Iso.TileW);
        Replay.Const(m, "TILE_H", () => Iso.TileH);
        int? Size(JsonArray a, int i) => Given(a, i) ? IntArg(a, i) : null;
        Replay.Fn(m, "tileToWorld", a => Out(Iso.TileToWorld(Num(a, 0), Num(a, 1), Size(a, 2))));
        Replay.Fn(m, "worldToTileF", a => Out(Iso.WorldToTileF(Num(a, 0), Num(a, 1), Size(a, 2))));
        Replay.Fn(m, "worldToTile", a => Out(Iso.WorldToTile(Num(a, 0), Num(a, 1), Size(a, 2))));
        Replay.Fn(m, "worldBounds", a => Out(Iso.WorldBounds(Size(a, 0))));
    }

    // ---- src/render/camera.ts ----

    static void CameraPorts()
    {
        const string m = "render/camera";
        Replay.Fn(m, "clampCenter", a => Out(CameraMath.ClampCenter(Num(a, 0), Num(a, 1), Codec.Num(Member(a, 2, "w")), Codec.Num(Member(a, 2, "h")))));
        Replay.Fn(m, "clampZoom", a => Out(CameraMath.ClampZoom(Num(a, 0), Num(a, 1), Num(a, 2))));
        Replay.Fn(m, "zoomStep", a => Out(CameraMath.ZoomStep(Num(a, 0), Num(a, 1), Num(a, 2), Num(a, 3), Num(a, 4))));
        Replay.Fn(m, "edgeDirection", a => Out(CameraMath.EdgeDirection(Num(a, 0), Num(a, 1), Num(a, 2), Num(a, 3), Num(a, 4))));
        Replay.Fn(m, "panVector", a => Out(CameraMath.PanVector(Num(a, 0), Num(a, 1), Num(a, 2), Num(a, 3), Num(a, 4))));
        Replay.Fn(m, "zoomAtCursor", a => Out(CameraMath.ZoomAtCursor(Num(a, 0), Num(a, 1), Num(a, 2), Num(a, 3), Num(a, 4), Num(a, 5), Num(a, 6), Num(a, 7))));
    }

    // ---- src/render/manifest.ts ----

    static void ManifestPorts()
    {
        const string m = "render/manifest";
        Replay.Const(m, "FACINGS", () => Codec.Encode(Manifest.Facings));
        Replay.Const(m, "SEASONS", () => Codec.Encode(Manifest.Seasons));
        Replay.Const(m, "BUILDING_STATES", () => Codec.Encode(Manifest.BuildingStates));
        Replay.Const(m, "manifest", () => Codec.Encode(Manifest.All));
        Replay.Fn(m, "entry", a => Out(Manifest.Entry(StrArg(a, 0))));
        Replay.Fn(m, "anchorOf", a => Out(Manifest.AnchorOf(StrArg(a, 0))));
    }

    // ---- src/render/frames.ts ----

    static void FramesPorts()
    {
        Replay.Fn("render/frames", "defaultFrame", a => Out(Frames.DefaultFrame(StrArg(a, 0))));
        // Not in src/render/frames.ts: scripts/art/lib.mjs, the validator's list of the frames a key must have (GP9 fixture only).
        Replay.Fn("render/frames", "expectedFrames", a => Out(Frames.Expected(StrArg(a, 0))));
    }

    // ---- src/render/personArt.ts ----

    static void PersonArtPorts()
    {
        const string m = "render/personArt";
        Replay.Fn(m, "personKey", a =>
        {
            var p = Codec.Resolve(a, a[0])!;
            var sex = p["sex"];
            return Out(PersonArt.PersonKey(Codec.Int(p["id"]), Str(p["age"]), sex == null || Codec.IsTag(sex, "$u") ? null : Str(sex)));
        });
        Replay.Fn(m, "facingFrom", a => Out(PersonArt.FacingFrom(Num(a, 0), Num(a, 1), Given(a, 2) ? StrArg(a, 2) : "s")));
        Replay.Fn(m, "weaponOf", a =>
        {
            var soc = Member(a, 0, "society");
            return Out(PersonArt.WeaponOf(soc == null || Codec.IsTag(soc, "$u") ? null : Str(soc)));
        });
        Replay.Fn(m, "animFor", a =>
        {
            var d = new Codec.Decoder(a);
            return Out(PersonArt.AnimFor(d.Get<Person>(a[0]), d.Get<List<Building>>(a[1])));
        });
        Replay.Fn(m, "playable", a => Out(PersonArt.Playable(StrArg(a, 0), StrArg(a, 1))));
        Replay.Fn(m, "frameAt", a => Out(PersonArt.FrameAt(StrArg(a, 0), StrArg(a, 1), Num(a, 2), NumOr(a, 3, 1))));
        Replay.Fn(m, "animLength", a => Out(PersonArt.AnimLength(StrArg(a, 0), StrArg(a, 1))));
        Replay.Fn(m, "personFrame", a => Out(PersonArt.PersonFrame(StrArg(a, 0), StrArg(a, 1), StrArg(a, 2), StrArg(a, 3), IntArg(a, 4))));
        Replay.Fn(m, "tintOf", a => Out(PersonArt.TintOf(StrArg(a, 0))));
    }

    // ---- src/render/creatureArt.ts ----

    static Motion MotionArg(JsonArray a, int i) =>
        new(Codec.Resolve(a, Member(a, i, "moving"))!.GetValue<bool>(), Codec.Num(Member(a, i, "speed")));

    static void CreatureArtPorts()
    {
        const string m = "render/creatureArt";
        Replay.Const(m, "RUN_FROM", () => Codec.F(CreatureArt.RunFrom));
        Replay.Const(m, "CORRAL_SPOTS", () => Codec.Encode(CreatureArt.CorralSpots));
        Replay.Fn(m, "wolfLook", a => Out(CreatureArt.WolfLookOf(StrArg(a, 0))));
        Replay.Fn(m, "wolfAnim", a =>
        {
            var f = Member(a, 0, "fleeing");
            bool fleeing = f != null && !Codec.IsTag(f, "$u") && f.GetValue<bool>();
            return Out(CreatureArt.WolfAnim(fleeing, Codec.Num(Member(a, 0, "cooldown")), MotionArg(a, 1)));
        });
        Replay.Fn(m, "restAnim", a => Out(CreatureArt.RestAnim(IntArg(a, 0), Num(a, 1))));
        Replay.Fn(m, "gameAnim", a => Out(CreatureArt.GameAnim(Codec.Int(Member(a, 0, "id")), Codec.Num(Member(a, 0, "fleeing")), MotionArg(a, 1), Num(a, 2))));
        Replay.Fn(m, "riderAnim", a => Out(CreatureArt.RiderAnim(new AnimPick(Str(Member(a, 0, "anim")), Codec.Num(Member(a, 0, "rate"))))));
        Replay.Fn(m, "carcassStage", a => Out(CreatureArt.CarcassStage(Num(a, 0), Num(a, 1))));
        Replay.Fn(m, "carcassKey", a => Out(CreatureArt.CarcassKey(StrArg(a, 0))));
        Replay.Fn(m, "carcassFrame", a => Out(CreatureArt.CarcassFrame(StrArg(a, 0), StrArg(a, 1))));
        Replay.Fn(m, "onceFrame", a => Out(CreatureArt.OnceFrame(StrArg(a, 0), StrArg(a, 1), Num(a, 2), NumOr(a, 3, 0))));
        Replay.Fn(m, "onceLength", a => Out(CreatureArt.OnceLength(StrArg(a, 0), StrArg(a, 1))));
        Replay.Fn(m, "offMap", a => Out(CreatureArt.OffMap(Num(a, 0), Num(a, 1), IntArg(a, 2))));
        Replay.Fn(m, "corralHorses", a =>
        {
            var corrals = Codec.Resolve(a, a[0])!.AsArray()
                .Select(c => new CorralAt(Codec.Int(c!["id"]), Codec.Num(c["cx"]), Codec.Num(c["cy"]))).ToList();
            return Out(CreatureArt.CorralHorses(corrals, Num(a, 1), Num(a, 2)));
        });
        Replay.Fn(m, "herdSpots", a => Out(CreatureArt.HerdSpots(
            Codec.Num(Member(a, 0, "x")), Codec.Num(Member(a, 0, "y")), Codec.Num(Member(a, 0, "dx")), Codec.Num(Member(a, 0, "dy")), Num(a, 1))));
        Replay.Fn(m, "screenDir", a => Out(CreatureArt.ScreenDir(Num(a, 0), Num(a, 1))));
    }

    // ---- src/render/buildingArt.ts ----

    static void BuildingArtPorts()
    {
        const string m = "render/buildingArt";
        Replay.Const(m, "FLAMES", () => Codec.Encode(BuildingArt.Flames));
        Replay.Fn(m, "buildingState", a => Out(BuildingArt.BuildingState(Num(a, 0), Num(a, 1), Codec.Resolve(a, a[2])!.GetValue<bool>(), Codec.Resolve(a, a[3])!.GetValue<bool>())));
        Replay.Fn(m, "barricadeMask", NotReplayable("barricadeMask takes a callback; every call is skipped"));
        Replay.Fn(m, "loopFrame", a => Out(BuildingArt.LoopFrame(IntArg(a, 0), Num(a, 1), Num(a, 2), NumOr(a, 3, 0))));
        Replay.Fn(m, "buildingFrame", a => Out(BuildingArt.BuildingFrame(StrArg(a, 0), StrArg(a, 1), Given(a, 2) ? IntArg(a, 2) : 0, NumOr(a, 3, 0), NumOr(a, 4, 0))));
        Replay.Fn(m, "flameFrame", a => Out(BuildingArt.FlameFrame(Num(a, 0), NumOr(a, 1, 0))));
    }

    // ---- src/render/terrain.ts ----

    static void TerrainPorts()
    {
        const string m = "render/terrain";
        Replay.Const(m, "EDGES", () => Codec.Encode(Terrain.Edges));
        Replay.Const(m, "EDGE_BIT", () => Codec.Encode(Terrain.EdgeBit));
        Replay.Const(m, "ROCK_SHARE", () => Codec.F(Terrain.RockShare));
        Replay.Const(m, "TUFT_SHARE", () => Codec.F(Terrain.TuftShare));
        Replay.Fn(m, "hash01", a => Out(Terrain.Hash01(Num(a, 0), Num(a, 1), Num(a, 2))));
        Replay.Fn(m, "pick", a => Out(Terrain.Pick(Codec.Long(a[0]), IntArg(a, 1), IntArg(a, 2), IntArg(a, 3), IntArg(a, 4))));
        Replay.Fn(m, "isWater", a => Out(Terrain.IsWater(a[0] == null ? null : StrArg(a, 0))));
        Replay.Fn(m, "tileAt", a => Out(Terrain.TileAt(GridArg(a, 0), IntArg(a, 1), IntArg(a, 2))));
        Replay.Fn(m, "across", a => Out(Terrain.Across(StrArg(a, 0), IntArg(a, 1), IntArg(a, 2))));
        Replay.Fn(m, "bankMask", a => Out(Terrain.BankMask(GridArg(a, 0), IntArg(a, 1), IntArg(a, 2))));
        Replay.Fn(m, "spillsOf", a => Out(Terrain.SpillsOf(GridArg(a, 0), IntArg(a, 1), IntArg(a, 2))));
        Replay.Fn(m, "seasonFrame", a =>
        {
            var index = Codec.Resolve(a, a[2])!;
            string key = StrArg(a, 0), season = StrArg(a, 1);
            return Out(index is JsonValue v && v.TryGetValue<string>(out var s) ? Terrain.SeasonFrame(key, season, s) : Terrain.SeasonFrame(key, season, Codec.Int(index)));
        });
        Replay.Fn(m, "groundArt", a => Out(Terrain.GroundArt(GridArg(a, 0), Codec.Long(a[1]), IntArg(a, 2), IntArg(a, 3), StrArg(a, 4))));
        Replay.Fn(m, "bankArt", a => Out(Terrain.BankArt(GridArg(a, 0), IntArg(a, 1), IntArg(a, 2), StrArg(a, 3))));
        Replay.Fn(m, "nearWater", a => Out(Terrain.NearWater(GridArg(a, 0), IntArg(a, 1), IntArg(a, 2), Given(a, 3) ? IntArg(a, 3) : 2)));
        Replay.Fn(m, "treeKey", a => Out(Terrain.TreeKey(GridArg(a, 0), Codec.Long(a[1]), IntArg(a, 2), IntArg(a, 3))));
        Replay.Fn(m, "treeVariant", a => Out(Terrain.TreeVariant(Codec.Long(a[0]), IntArg(a, 1), IntArg(a, 2))));
        Replay.Fn(m, "bushKey", a => Out(Terrain.BushKey(Codec.Long(a[0]), IntArg(a, 1), IntArg(a, 2))));
        Replay.Fn(m, "bushVariant", a => Out(Terrain.BushVariant(Codec.Long(a[0]), IntArg(a, 1), IntArg(a, 2))));
        Replay.Fn(m, "propOf", a => Out(Terrain.PropOf(GridArg(a, 0), Codec.Long(a[1]), IntArg(a, 2), IntArg(a, 3))));
    }

    // ---- src/render/minimap.ts ----

    static void MinimapPorts()
    {
        const string m = "render/minimap";
        Replay.Const(m, "MINI_SCALE", () => Minimap.MiniScale);
        Replay.Fn(m, "miniSize", a => Out(Minimap.MiniSize(IntArg(a, 0))));
        Replay.Fn(m, "worldToMini", a => Out(Minimap.WorldToMini(Num(a, 0), Num(a, 1))));
        Replay.Fn(m, "miniToWorld", a => Out(Minimap.MiniToWorld(Num(a, 0), Num(a, 1))));
        Replay.Fn(m, "tileToMini", a => Out(Minimap.TileToMini(Num(a, 0), Num(a, 1), IntArg(a, 2))));
        Replay.Fn(m, "miniToTile", a => Out(Minimap.MiniToTile(Num(a, 0), Num(a, 1), IntArg(a, 2))));
        Replay.Fn(m, "viewRect", a => Out(Minimap.ViewRect(
            Codec.Num(Member(a, 0, "x")), Codec.Num(Member(a, 0, "y")), Codec.Num(Member(a, 0, "width")), Codec.Num(Member(a, 0, "height")), IntArg(a, 1))));
        Replay.Fn(m, "terrainPixels", a =>
        {
            var tiles = Codec.Resolve(a, a[0])!.AsArray().Select(x => Str(x)).ToList();
            var colors = new Dictionary<string, int>();
            foreach (var (k, v) in Codec.Resolve(a, a[2])!.AsObject()) colors[k] = Codec.Int(v);
            var px = Minimap.TerrainPixels(tiles, IntArg(a, 1), colors);
            return new Outcome(new JsonObject { ["$ta"] = "Uint8ClampedArray", ["v"] = new JsonArray(px.Select(b => (JsonNode?)(int)b).ToArray()) }, Array.Empty<JsonNode?>());
        });
    }

    // ---- src/render/cursorLogic.ts ----

    static void CursorPorts()
    {
        const string m = "render/cursorLogic";
        Replay.Const(m, "CURSOR_KINDS", () => Codec.Encode(CursorLogic.CursorKinds));
        Replay.Fn(m, "pickCursor", a => Out(CursorLogic.PickCursor(new Codec.Decoder(a).Get<CursorContext>(a[0]))));
        Replay.Fn(m, "cursorHotspot", a => Out(CursorLogic.CursorHotspot(StrArg(a, 0))));
        Replay.Fn(m, "cursorCss", a =>
        {
            var hot = Codec.Resolve(a, a[2])!.AsArray();
            return Out(CursorLogic.CursorCss(StrArg(a, 0), Given(a, 1) ? StrArg(a, 1) : null, (Codec.Int(hot[0]), Codec.Int(hot[1])), Given(a, 3) ? StrArg(a, 3) : "default"));
        });
    }

    // ---- src/render/uiLogic.ts ----

    static void UiLogicPorts()
    {
        const string m = "render/uiLogic";
        Replay.Const(m, "KEY", () => Codec.Encode(UiLogic.Key));
        Replay.Fn(m, "surfaceFrame", a => Out(UiLogic.SurfaceFrame(StrArg(a, 0), StrArg(a, 1),
            Codec.Resolve(a, a[2])!.GetValue<bool>(), Codec.Resolve(a, a[3])!.GetValue<bool>())));
    }
}
