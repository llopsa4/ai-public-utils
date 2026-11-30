// H3 (DESIGN §28 *Map*, *Saves*): Ray's hut map, its stage and the ground baked in pieces.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import manifest from '../art/manifest.json';
import hut from '../src/data/hut.json';
import story from '../src/data/story.json';
import { helpTabs } from '../src/sim/help';
import { HUT, baseKindOf } from '../src/scenes/baseKind';
import { SCENES, newCampaign } from '../src/sim/campaign';
import { FLOOR, type Grid, WATER, getTile, isBlocked } from '../src/sim/grid';
import { HUT_SPEC, createHut } from '../src/sim/hut';
import { stepBase } from '../src/sim/base';
import { findPath } from '../src/sim/path';
import { lineOfSight } from '../src/sim/vision';
import { GROUND_PIECE, groundArea, groundPieces, overlaps } from '../src/render/pieces';
import { tileToWorld, worldBounds } from '../src/render/iso';
import { BORDER, pathTiles } from '../src/render/terrain';

const N = 128;
const map = hut.map as string[];

/** Every tile reachable on foot from the hut's door, 4-way (a diagonal step needs both sides open). */
function reach(g: Grid, from: [number, number]): Uint8Array {
  const seen = new Uint8Array(N * N);
  const stack = [from[1] * N + from[0]];
  seen[stack[0]!] = 1;
  while (stack.length) {
    const k = stack.pop()!;
    const x = k % N;
    const y = (k - x) / N;
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]] as const) {
      const nx = x + dx;
      const ny = y + dy;
      if (nx < 0 || ny < 0 || nx >= N || ny >= N || seen[ny * N + nx] || isBlocked(g, nx, ny)) continue;
      seen[ny * N + nx] = 1;
      stack.push(ny * N + nx);
    }
  }
  return seen;
}

test('the hut map is 128 x 128 in the mission map chars, with the hut, the creek and the five named', () => {
  assert.equal(map.length, N);
  for (const row of map) assert.equal(row.length, N);
  assert.match(map.join(''), /^[.,#Tbw]+$/);
  const s = createHut();
  assert.equal(s.grid.size, N);
  assert.deepEqual(s.survivors.map((u) => u.kind), ['fighter', 'scout', 'hunter', 'archer', 'tinkerer']);
  for (const u of s.survivors) assert.ok(!isBlocked(s.grid, u.x, u.y), `${u.id} stands on open ground`);
  const r = HUT_SPEC.roof;
  assert.equal(map[r.y]![r.x], '#'); // the hut's corner
  assert.equal(map[hut.frontDoor.y]![hut.frontDoor.x], '.'); // its door
  assert.ok(map.join('').split('w').length - 1 > 300, 'a creek of water');
});

test('every open tile is reachable from the door, and the ford is the only way over the creek', () => {
  const s = createHut();
  const door: [number, number] = [hut.frontDoor.x, hut.frontDoor.y];
  const seen = reach(s.grid, door);
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) if (!isBlocked(s.grid, x, y)) assert.equal(seen[y * N + x], 1, `${x},${y} is reachable`);
  // the creek runs the whole height of the map; take the ford away and the far bank is cut off
  for (let y = 0; y < N; y++) assert.ok(map[y]!.includes('w') || map[y]!.slice(90, 120).includes(','), `row ${y} has the creek or the ford`);
  const east: [number, number] = [N - 1, map.findIndex((row) => row[N - 1] === ',')];
  assert.ok(east[1] >= 0, 'the trail reaches the east edge');
  const ford = findPath(s.grid, door, east);
  assert.ok(ford && ford.length > 0);
  // the ford rows have no water: fill them with the creek's columns from the nearest row above that has it
  const g: Grid = { size: N, tiles: [...s.grid.tiles] };
  let cols: number[] = [];
  for (let y = 0; y < N; y++) {
    const here = [...map[y]!].flatMap((c, x) => (c === 'w' ? [x] : []));
    if (here.length > 0) cols = here;
    else for (const x of cols) g.tiles[y * N + x] = WATER;
  }
  assert.equal(reach(g, door)[east[1] * N + east[0]], 0, 'without the ford the east bank is out of reach');
});

test('the logging track comes in from the west edge to the door; water hides nothing', () => {
  const path = pathTiles(map);
  const west = map.findIndex((row) => row[0] === ',');
  assert.ok(west >= 0, 'the track reaches the west edge');
  assert.ok(path.has((hut.frontDoor.y + 1) * N + hut.frontDoor.x), 'the path ends at the door');
  const s = createHut();
  const w = map.findIndex((row) => row.includes('www'));
  const x = map[w]!.indexOf('www');
  assert.equal(getTile(s.grid, x + 1, w), WATER);
  // a survivor on one bank sees across: water blocks walking, not sight
  const g: Grid = { size: N, tiles: new Array(N * N).fill(FLOOR) };
  g.tiles[10 * N + 10] = WATER;
  assert.ok(isBlocked(g, 10, 10));
  assert.ok(lineOfSight(g, 8, 10, 12, 10, true));
});

test('the hut stage plays in the Base scene: its kind, its calm, its Help and its card', () => {
  assert.equal(baseKindOf(SCENES.hut.data), HUT);
  assert.equal(baseKindOf(HUT.again(false)), HUT);
  assert.equal(HUT.stage, 'hut');
  const s = createHut({ food: 3, scrap: 6, ammo: 9 });
  assert.deepEqual([s.food, s.scrap, s.ammo, s.foodOn, s.calm, s.enemies.length], [23, 6, 9, false, true, 0]);
  assert.ok(s.survivors.find((u) => u.id === 'fighter')!.weapons.includes('pistol'), 'Cass has her pistol');
  for (let i = 0; i < 600; i++) stepBase(s); // a minute: nothing comes, nothing is won or lost
  assert.deepEqual([s.status, s.enemies.length], ['playing', 0]);
  const c = { ...newCampaign(), stage: 'hut' as const };
  assert.equal(HUT.won(c, s), c); // the hut is not won yet
  const tabs = helpTabs('hut', s.survivors.map((u) => u.kind), HUT.hints(s));
  assert.deepEqual(tabs.map((t) => t.id).slice(0, 2), ['controls', 'survivors']);
  assert.ok(!tabs.flatMap((t) => t.entries).some((e) => /Raiders|Finish/.test(e.text)), 'no Base 2 raider lines');
  assert.match(story.cards.Hut, /day 16/);
});

test('the ground is baked in pieces no larger than 1024 px that cover all the map shows (H2 finding)', () => {
  const water = (manifest.keys as Record<string, { status: string; size: number[] }>).ground_water!;
  assert.deepEqual([water.status, ...water.size], ['placeholder', 128, 64]);
  for (const n of [32, 64, 128]) {
    const pieces = groundPieces(n);
    const area = groundArea(n);
    for (const p of pieces) {
      assert.ok(p.x1 - p.x0 <= GROUND_PIECE && p.y1 - p.y0 <= GROUND_PIECE);
      assert.ok(p.x0 >= area.x0 && p.y0 >= area.y0 && p.x1 <= area.x1 && p.y1 <= area.y1);
    }
    for (let i = 0; i < pieces.length; i++) for (let j = i + 1; j < pieces.length; j++) assert.ok(!overlaps(pieces[i]!, pieces[j]!), 'pieces do not overlap');
    // every tile of the map and of the border, and the top of a tall tree at the back corner, lies in some piece
    const covered = (x: number, y: number) => pieces.some((p) => x >= p.x0 && x < p.x1 && y >= p.y0 && y < p.y1);
    for (let y = -BORDER; y < n + BORDER; y += 3) for (let x = -BORDER; x < n + BORDER; x += 3) {
      const w = tileToWorld(x, y, n);
      assert.ok(covered(w.x, w.y), `n ${n}: tile ${x},${y}`);
    }
    const back = tileToWorld(-BORDER + 2, -BORDER + 2, n);
    assert.ok(covered(back.x, back.y - 190), `n ${n}: the tallest back tree`);
  }
  const big = groundPieces(128);
  const px = big.reduce((a, p) => a + (p.x1 - p.x0) * (p.y1 - p.y0), 0);
  const whole = (worldBounds(128).w + 2 * 704) * (worldBounds(128).h + 2 * 512);
  assert.ok(px < whole * 0.8, `the mist corners are left out: ${Math.round((px * 4) / 2 ** 20)} MB of ${Math.round((whole * 4) / 2 ** 20)} MB`);
});
