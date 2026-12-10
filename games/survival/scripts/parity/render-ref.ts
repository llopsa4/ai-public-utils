// Wider reference calls for the pure render maths (GP8): the golden recorder only keeps what the unit tests happen to call
// (a handful per function), so a port could be wrong where no test looks. This calls the frozen TypeScript over many more
// inputs (every manifest key, every tile of a generated map, angle and zoom sweeps) and writes the answers in the golden
// line format, `godot/tests/fixtures/render-<module>.jsonl.gz`, which the same replay ports check (RunTests.cs).
//
// Run from games/survival:  node --import tsx scripts/parity/render-ref.ts
import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { gzipSync } from 'node:zlib';
import { encode, type Enc } from './codec';
import * as iso from '../../src/render/iso';
import * as camera from '../../src/render/camera';
import * as frames from '../../src/render/frames';
import * as manifestMod from '../../src/render/manifest';
import * as personArt from '../../src/render/personArt';
import * as creatureArt from '../../src/render/creatureArt';
import * as buildingArt from '../../src/render/buildingArt';
import * as terrain from '../../src/render/terrain';
import * as minimap from '../../src/render/minimap';
import * as cursorLogic from '../../src/render/cursorLogic';
import * as uiLogic from '../../src/render/uiLogic';
import { generateMap } from '../../src/sim/map';
// @ts-expect-error plain JS tooling, no types
import { expectedFrames } from '../art/lib.mjs';
import mapData from '../../src/data/map.json';

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
const OUT = join(ROOT, 'godot/tests/fixtures');
const lines = new Map<string, string[]>();

/** Records one call of a pure function: its arguments and result, as the recorder would. */
function call<A extends unknown[], R>(module: string, name: string, f: (...a: A) => R, ...args: A): R {
  const result = f(...args);
  const graph = encode([...args, result], true) as Enc[];
  const line = { fn: name, file: 'scripts/parity/render-ref.ts', args: encode(args, true), result: graph[args.length] };
  const list = lines.get(module) ?? [];
  list.push(JSON.stringify(line));
  lines.set(module, list);
  return result;
}

// ---- iso, camera, minimap: sweeps ----
for (const size of [48, 96]) {
  for (const [x, y] of [[0, 0], [1, 0], [0, 1], [5, 7], [size - 1, size - 1], [10.5, 3.25], [47.5, 20.75]]) {
    const w = call('iso', 'tileToWorld', iso.tileToWorld, x, y, size);
    call('iso', 'worldToTileF', iso.worldToTileF, w.x + 3.5, w.y - 2.25, size);
    call('iso', 'worldToTile', iso.worldToTile, w.x + 15.5, w.y + 7.5, size);
    call('iso', 'worldToTile', iso.worldToTile, w.x - 32, w.y, size);
    call('minimap', 'tileToMini', minimap.tileToMini, x, y, size);
    call('minimap', 'miniToTile', minimap.miniToTile, x * 2 + 0.5, y + 0.5, size);
  }
  call('iso', 'worldBounds', iso.worldBounds, size);
  call('minimap', 'miniSize', minimap.miniSize, size);
  for (const [vx, vy, vw, vh] of [[0, 0, 1280, 720], [3000, 1500, 1280, 720], [-200, -100, 800, 600], [5800, 2900, 1920, 1080], [900.5, 400.25, 2560, 1440]]) {
    call('minimap', 'viewRect', minimap.viewRect, { x: vx, y: vy, width: vw, height: vh }, size);
  }
}
call('iso', 'tileToWorld', iso.tileToWorld, 20, 30);
call('iso', 'worldToTile', iso.worldToTile, 1200, 700);
for (const [mx, my] of [[0, 0], [10, 5], [96.5, 48.5], [191.9, 95.9], [3.3, 90.1], [100, 0.2]]) call('minimap', 'miniToWorld', minimap.miniToWorld, mx, my);
for (const [wx, wy] of [[0, 0], [3072, 32], [6144, 3088], [1000.5, 777.25]]) call('minimap', 'worldToMini', minimap.worldToMini, wx, wy);
const colors = { grass: 0x6b8e4e, river: 0x3d6f9e, ford: 0x9dbdb2, forest: 0x2f4f2f, berry: 0x8e2a30 };
{
  const m = generateMap(1, mapData as never);
  call('minimap', 'terrainPixels', minimap.terrainPixels, m.tiles, m.size, colors);
}

for (const z of [0.5, 0.75, 1, 1.05, 1.1, 1.25, 1.5, 1.995, 2, 3]) {
  for (const dy of [-120, -1, 0, 1, 53]) {
    for (const step of [0.1, 0.07, 0.125, 0.25]) call('camera', 'zoomStep', camera.zoomStep, z, dy, step, 0.5, 2);
  }
}
for (const [px, py] of [[0, 0], [10, 300], [16, 704], [1264, 360], [640, 360], [1279, 719], [17, 100]]) call('camera', 'edgeDirection', camera.edgeDirection, px, py, 1280, 720, 16);
for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [1, 1], [-1, 1], [1, -1], [-1, -1], [0, 0], [0.5, 0.25]]) {
  for (const zoom of [0.5, 1, 1.5, 2]) call('camera', 'panVector', camera.panVector, dx, dy, 16.7, zoom, 900);
}
for (const [cx, cy, z, px, py, nz] of [[1500, 800, 1, 900, 200, 1.1], [3072, 1536, 0.5, 1279, 719, 0.6], [100, 50, 2, 0, 0, 1.9], [4000, 2000, 1.25, 640, 360, 1.35], [10, 10, 1, 333, 111, 1]]) {
  call('camera', 'zoomAtCursor', camera.zoomAtCursor, cx, cy, z, px, py, 1280, 720, nz);
}
for (const [cx, cy] of [[-5, 9999], [3000, 700], [6200, -1], [0, 0], [6144, 3072]]) call('camera', 'clampCenter', camera.clampCenter, cx, cy, { w: 6144, h: 3072 });
for (const z of [0.2, 0.5, 1, 3]) call('camera', 'clampZoom', camera.clampZoom, z, 0.5, 2);

// ---- manifest, frames: every key ----
const keys = Object.keys(manifestMod.manifest);
for (const key of keys) {
  call('manifest', 'entry', manifestMod.entry, key);
  call('manifest', 'anchorOf', manifestMod.anchorOf, key);
  call('frames', 'defaultFrame', frames.defaultFrame, key);
  call('frames', 'expectedFrames', (k: string) => expectedFrames(k, manifestMod.manifest[k]), key);
}

// ---- personArt ----
for (let deg = 0; deg < 360; deg += 7.5) {
  const r = (deg * Math.PI) / 180;
  for (const len of [0.04, 0.0499, 0.05, 1, 40]) {
    call('personArt', 'facingFrom', personArt.facingFrom, -Math.sin(r) * len, Math.cos(r) * len, 'w');
  }
}
call('personArt', 'facingFrom', personArt.facingFrom, 0, 0);
call('personArt', 'facingFrom', personArt.facingFrom, 0, 0.01, 'ne');
for (let i = 0; i < 8; i++) {
  const r = (i * 45 * Math.PI) / 180;
  for (const e of [-0.5, 0, 0.5, -1e-9, 1e-9]) { // each sector's centre and its edges
    const a = r + ((22.5 + e) * Math.PI) / 180;
    call('personArt', 'facingFrom', personArt.facingFrom, -Math.sin(a) * 30, Math.cos(a) * 30, 's');
  }
}
for (const id of [1, 2, 3, 4, 9, 10]) {
  for (const age of ['adult', 'elder', 'child'] as const) {
    call('personArt', 'personKey', personArt.personKey, { id, age });
    call('personArt', 'personKey', personArt.personKey, { id, age, sex: id % 3 === 0 ? 'female' : 'male' });
  }
}
for (const key of ['person_man', 'person_woman', 'person_elder_man', 'person_elder_woman', 'person_child', 'animal_wolf', 'animal_deer', 'animal_bison', 'animal_horse', 'person_rider'].filter((k) => k in manifestMod.manifest)) {
  const anims = Object.keys(manifestMod.manifest[key].anims ?? {});
  for (const anim of [...anims, 'nonsense']) {
    call('personArt', 'playable', personArt.playable, key, anim);
    call('personArt', 'animLength', personArt.animLength, key, anim);
    for (const ms of [-10, 0, 33, 99.9, 100, 250, 499, 500, 1000, 5555.5, 123456]) {
      call('personArt', 'frameAt', personArt.frameAt, key, anim, ms);
      call('personArt', 'frameAt', personArt.frameAt, key, anim, ms, 1.5);
    }
  }
}
call('personArt', 'personFrame', personArt.personFrame, 'person_man', 'cloth', 'walk', 'se', 7);
call('personArt', 'personFrame', personArt.personFrame, 'person_woman', 'base', 'idle', 'n', 12);
for (const hex of ['#7fa8d8', '#000000', '#ffffff', '#c0392b', 'a1b2c3']) call('personArt', 'tintOf', personArt.tintOf, hex);
for (const society of [null, 'hunters', 'archers', 'lancers', 'healers', 'warriors']) call('personArt', 'weaponOf', personArt.weaponOf, { society });

// ---- creatureArt ----
for (const kind of ['wolf', 'pack_leader', 'guardian', 'other']) call('creatureArt', 'wolfLook', creatureArt.wolfLook, kind);
for (const fleeing of [false, true, undefined]) {
  for (const cooldown of [0, 3]) {
    for (const [moving, speed] of [[true, 0.2], [true, 0.12], [true, 0.119], [true, 0.05], [false, 0], [false, 0.5]] as const) {
      call('creatureArt', 'wolfAnim', creatureArt.wolfAnim, { fleeing, cooldown }, { moving, speed });
    }
  }
}
for (const id of [0, 1, 2, 3, 7, 11, 40]) {
  for (const ms of [0, 1000, 4999, 5000, 9000, 12345.6, 60000, ...Array.from({ length: 80 }, (_, i) => 613 * i + id * 41)]) {
    call('creatureArt', 'restAnim', creatureArt.restAnim, id, ms);
    call('creatureArt', 'gameAnim', creatureArt.gameAnim, { id, fleeing: id % 2 }, { moving: false, speed: 0 }, ms);
  }
  for (const fleeing of [0, 30]) call('creatureArt', 'gameAnim', creatureArt.gameAnim, { id, fleeing }, { moving: true, speed: 0.07 }, 0);
}
for (const anim of ['walk', 'carry_walk', 'shoot', 'thrust', 'strike', 'idle', 'sit', 'chop']) call('creatureArt', 'riderAnim', creatureArt.riderAnim, { anim, rate: 1 });
for (const [meat, max] of [[30, 30], [0, 30], [1e-10, 30], [15, 30], [29.9999999995, 30], [29.99, 30], [60, 60], [0.5, 80]]) call('creatureArt', 'carcassStage', creatureArt.carcassStage, meat, max);
for (const kind of ['deer', 'bison']) {
  call('creatureArt', 'carcassKey', creatureArt.carcassKey, kind);
  for (const stage of ['stage1', 'stage2', 'stage3']) call('creatureArt', 'carcassFrame', creatureArt.carcassFrame, kind, stage);
}
for (const key of keys.filter((k) => manifestMod.manifest[k].facings === 1 && manifestMod.manifest[k].anims)) {
  for (const anim of Object.keys(manifestMod.manifest[key].anims!)) {
    call('creatureArt', 'onceLength', creatureArt.onceLength, key, anim);
    for (const ms of [0, 50, 120, 999, 1234, 5000, 98765]) {
      call('creatureArt', 'onceFrame', creatureArt.onceFrame, key, anim, ms);
      call('creatureArt', 'onceFrame', creatureArt.onceFrame, key, anim, ms, 0.4);
    }
  }
}
call('creatureArt', 'onceFrame', creatureArt.onceFrame, 'fx_hit', 'nonsense', 10);
call('creatureArt', 'onceLength', creatureArt.onceLength, 'fx_hit', 'nonsense');
for (const [x, y] of [[0, 40], [40, 0], [95, 40], [40, 95], [94.9, 10], [50, 50], [-1, 3]]) call('creatureArt', 'offMap', creatureArt.offMap, x, y, 96);
{
  const corrals = [{ id: 9, cx: 10, cy: 10 }, { id: 3, cx: 20.5, cy: 20.5 }, { id: 5, cx: 30, cy: 12 }];
  for (const free of [0, 1, 5, 6, 8, 13, 17, 30, 2.7]) for (const cap of [2, 6, 9]) call('creatureArt', 'corralHorses', creatureArt.corralHorses, corrals, free, cap);
  call('creatureArt', 'corralHorses', creatureArt.corralHorses, [], 4, 6);
}
for (const f of [{ x: 10, y: 10, dx: 1, dy: 0 }, { x: 30.5, y: 12.25, dx: 0, dy: 1 }, { x: 5, y: 5, dx: 0.7071, dy: 0.7071 }]) {
  for (const hw of [1.5, 3]) call('creatureArt', 'herdSpots', creatureArt.herdSpots, f, hw);
}
for (const [dx, dy] of [[1, 0], [0, 1], [-1, 1], [0.3, -0.7]]) call('creatureArt', 'screenDir', creatureArt.screenDir, dx, dy);

// ---- buildingArt ----
for (const [built, points] of [[0, 50], [16, 50], [17, 50], [33.5, 100], [34, 100], [66.9, 100], [67, 100], [99, 100], [5, 0]]) {
  for (const done of [false, true]) for (const winter of [false, true]) call('buildingArt', 'buildingState', buildingArt.buildingState, built, points, done, winter);
}
for (const key of keys.filter((k) => manifestMod.manifest[k].states)) {
  const e = manifestMod.manifest[key];
  for (const state of [...manifestMod.BUILDING_STATES, 'nonsense']) {
    for (const mask of e.variants ? [0, 3, 15] : [0]) {
      for (const ms of [0, 130, 777, 5000]) call('buildingArt', 'buildingFrame', buildingArt.buildingFrame, key, state, mask, ms, 0.3);
    }
  }
}
for (const [frames_, fps, ms, phase] of [[4, 4, 0, 0], [4, 4, 1000, 0.5], [8, 10, 100, 0], [6, 12, 12345, 2.7], [3, 2.5, 999, 0]]) call('buildingArt', 'loopFrame', buildingArt.loopFrame, frames_, fps, ms, phase);
for (const ms of [0, 90, 500, 2345, 99999]) for (const phase of [0, 0.5, 3.3]) call('buildingArt', 'flameFrame', buildingArt.flameFrame, ms, phase);

// ---- terrain: 16 x 16 windows of generated maps (a whole map as the argument of every call would be far too big) ----
function window(seed: number, x0: number, y0: number, n = 16): { size: number; tiles: string[] } {
  const m = generateMap(seed, mapData as never);
  const tiles: string[] = [];
  for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) tiles.push(m.tiles[(y0 + y) * m.size + x0 + x]);
  return { size: n, tiles };
}
const SEASONS = ['spring', 'summer', 'autumn', 'winter'] as const;
for (const [seed, x0, y0] of [[1, 30, 20], [1, 0, 0], [1, 44, 70], [7, 38, 28], [7, 60, 40], [99, 20, 60], [12345, 30, 30], [2, 76, 14]]) {
  const grid = window(seed, x0, y0);
  const kinds = new Set(grid.tiles);
  for (let y = 0; y < grid.size; y++) {
    for (let x = 0; x < grid.size; x++) {
      call('terrain', 'groundArt', terrain.groundArt, grid, seed, x, y, SEASONS[(x + y) % 4]);
      call('terrain', 'bankArt', terrain.bankArt, grid, x, y, SEASONS[(x * 3 + y) % 4]);
      call('terrain', 'propOf', terrain.propOf, grid, seed, x, y);
      if ((x + y) % 2 === 0) {
        call('terrain', 'bankMask', terrain.bankMask, grid, x, y);
        call('terrain', 'spillsOf', terrain.spillsOf, grid, x, y);
        call('terrain', 'treeKey', terrain.treeKey, grid, seed, x, y);
      }
      if ((x + y) % 5 === 0) call('terrain', 'nearWater', terrain.nearWater, grid, x, y, 1 + ((x + y) % 3));
    }
  }
  console.log(`terrain window seed ${seed} at ${x0},${y0}: ${[...kinds].join(' ')}`);
}
for (let i = 0; i < 3000; i++) {
  const seed = (i * 7919) % 200000 - 50;
  const x = (i * 31) % 96;
  const y = (i * 17) % 96;
  call('terrain', 'pick', terrain.pick, seed, x, y, [11, 21, 22, 31, 32, 42, 43][i % 7], 2 + (i % 3));
  call('terrain', 'hash01', terrain.hash01, x, y, i % 11 === 0 ? 41 + (Math.abs(seed) % 100003) * 31 : seed + i);
  call('terrain', 'treeVariant', terrain.treeVariant, seed, x, y);
  call('terrain', 'bushKey', terrain.bushKey, seed, x, y);
  call('terrain', 'bushVariant', terrain.bushVariant, seed, x, y);
}
for (const [seed, x, y, salt, n] of [[0, 0, 0, 1, 2], [-5, 3, 4, 22, 2], [100003, 9, 9, 42, 3], [99999, 95, 95, 43, 3], [123456789, 17, 60, 11, 4], [3, -1, -1, 11, 4]]) {
  call('terrain', 'pick', terrain.pick, seed, x, y, salt, n);
}
for (const [k, e] of [['bank_river', 3], ['tile_grass', 'x']] as const) call('terrain', 'seasonFrame', terrain.seasonFrame, k, 'winter', e);

// ---- cursorLogic, uiLogic ----
for (let bits = 0; bits < 128; bits++) {
  call('cursorLogic', 'pickCursor', cursorLogic.pickCursor, {
    overUi: !!(bits & 1), placing: !!(bits & 2), placeOk: !!(bits & 4), aiming: !!(bits & 8),
    hasSelection: !!(bits & 16), hasDrafted: !!(bits & 32), overEnemy: !!(bits & 64),
  });
}
for (const kind of cursorLogic.CURSOR_KINDS) call('cursorLogic', 'cursorHotspot', cursorLogic.cursorHotspot, kind);
call('cursorLogic', 'cursorCss', cursorLogic.cursorCss, 'a.png', null, [3, 4]);
call('cursorLogic', 'cursorCss', cursorLogic.cursorCss, 'a.png', 'a@2x.png', [0, 0], 'crosshair');
for (const kind of ['panel', 'button', 'bar'] as const) {
  for (const look of ['normal', 'active', 'disabled'] as const) {
    for (const over of [false, true]) for (const down of [false, true]) call('uiLogic', 'surfaceFrame', uiLogic.surfaceFrame, kind, look, over, down);
  }
}

mkdirSync(OUT, { recursive: true });
let total = 0;
for (const [module, list] of [...lines].sort((p, q) => (p[0] < q[0] ? -1 : 1))) {
  writeFileSync(join(OUT, `render-${module}.jsonl.gz`), gzipSync(list.join('\n') + '\n', { level: 9 }));
  total += list.length;
  console.log(`render/${module.padEnd(14)} ${String(list.length).padStart(5)} calls`);
}
console.log(`render-ref: ${total} calls in ${OUT}`);
