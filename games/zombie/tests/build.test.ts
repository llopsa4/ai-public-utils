// H7 (DESIGN §28 *Buildings*, *Builders*): sites reserve their cost, builders finish them, buildings take workers,
// upgrade and come down for part of their cost; housing gives the townsfolk homes.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import data from '../src/data/buildings.json';
import manifest from '../art/manifest.json';
import { CATEGORIES, TYPES, buildingAt, canPlace, currentJob, demolish, idleCount, jobProgress, menuOf, placeSite, setBuilders, setWorkers, startUpgrade, tilesOf } from '../src/sim/build';
import { DAY_TICKS } from '../src/sim/clock';
import { COVER, FLOOR, WALL, getTile, isBlocked } from '../src/sim/grid';
import { type HutState, createHut, stepHut } from '../src/sim/hut';
import { amount } from '../src/sim/stock';

/** A clear 2 x 2 spot east of Ray's hut, inside the buildable area. */
const SPOT: [number, number] = [70, 64];

function hut(): HutState {
  const s = createHut();
  s.stock.wood = 60;
  s.scrap = 20;
  return s;
}

const run = (s: HutState, n: number): void => {
  for (let i = 0; i < n; i++) stepHut(s);
};

test('every type is in a known category, and the menu lists the placeable ones', () => {
  for (const [id, t] of Object.entries(TYPES)) {
    assert.ok(CATEGORIES.includes(t.category), id);
    if (t.upgrade) assert.equal(TYPES[t.upgrade]!.size, t.size, `${id} upgrades on its own footprint`);
  }
  assert.deepEqual(menuOf('Housing'), ['tent']);
  for (const c of CATEGORIES) assert.ok(menuOf(c).length > 0, c);
});

test('a site reserves its cost at once; a cancelled site gives it all back', () => {
  const s = hut();
  const id = placeSite(s, 'tent', ...SPOT);
  assert.match(id, /^b\d+$/);
  assert.equal(amount(s, 'wood'), 60 - 8);
  assert.equal(canPlace(s, 'tent', SPOT[0] + 1, SPOT[1]), 'blocked', 'no overlap with a site');
  assert.ok(demolish(s, id));
  assert.equal(amount(s, 'wood'), 60);
  assert.equal(s.camp.buildings.length, 0);
});

test('placing is refused outside the area, on trees or water, in Ray\'s hut, and without the materials', () => {
  const s = hut();
  assert.equal(canPlace(s, 'tent', 10, 10), 'outside');
  const r = s.camp.keepOut[0]!;
  assert.equal(canPlace(s, 'tent', r.x + 2, r.y + 2), 'blocked');
  s.stock.wood = 3;
  assert.equal(canPlace(s, 'tent', ...SPOT), 'wood');
  s.scrap = 0;
  assert.equal(canPlace(s, 'spike_pit', ...SPOT), 'scrap');
});

test('builders walk to the site, build it by day, and more builders finish it sooner', () => {
  const finish = (builders: number): number => {
    const s = hut();
    const id = placeSite(s, 'tent', ...SPOT);
    setBuilders(s, builders);
    for (let t = 1; t < DAY_TICKS; t++) {
      stepHut(s);
      if (s.camp.buildings.find((b) => b.id === id)!.done) return t;
    }
    return Infinity;
  };
  const one = finish(1);
  const two = finish(2);
  assert.ok(one < DAY_TICKS, 'one builder finishes a tent on day 16');
  assert.ok(two < one, `two builders (${two}) beat one (${one})`);
});

test('a finished solid building blocks its tiles; a flat one does not', () => {
  const s = hut();
  const tent = placeSite(s, 'tent', ...SPOT) as string;
  const pit = placeSite(s, 'fire_pit', 66, 69) as string;
  setBuilders(s, 4);
  run(s, 1500);
  const t = s.camp.buildings.find((b) => b.id === tent)!;
  assert.ok(t.done && s.camp.buildings.find((b) => b.id === pit)!.done);
  for (const [x, y] of tilesOf(t)) assert.equal(getTile(s.grid, x, y), WALL);
  assert.ok(!isBlocked(s.grid, 66, 69));
  assert.equal(buildingAt(s.camp, SPOT[0] + 1, SPOT[1] + 1)?.id, tent);
});

test('a tent houses two townsfolk; the rest stay in Ray\'s hut', () => {
  const s = hut();
  placeSite(s, 'tent', ...SPOT);
  setBuilders(s, 2);
  run(s, 1500);
  const housed = s.town.people.filter((p) => p.housedIn);
  assert.equal(housed.length, 2);
  for (const p of s.town.people.filter((q) => !q.housedIn)) assert.deepEqual(p.home, p.hutHome);
  for (const p of housed) assert.notDeepEqual(p.home, p.hutHome);
});

test('workers: only idle townsfolk, capped by the building; demolish refunds part and frees them and the tiles', () => {
  const s = hut();
  const id = placeSite(s, 'woodcutter', ...SPOT) as string;
  setWorkers(s, id, 2);
  assert.equal(s.camp.buildings[0]!.workers.length, 0, 'a site takes no workers');
  setBuilders(s, 4);
  run(s, 1500);
  setBuilders(s, 0);
  setWorkers(s, id, 9);
  assert.equal(s.camp.buildings[0]!.workers.length, TYPES.woodcutter!.workers);
  assert.equal(idleCount(s.town), 4 - 3);
  setWorkers(s, id, 1);
  assert.equal(idleCount(s.town), 3);
  const wood = amount(s, 'wood');
  assert.ok(demolish(s, id));
  assert.equal(amount(s, 'wood'), wood + Math.floor(10 * data.refund));
  assert.equal(idleCount(s.town), 4);
  assert.equal(getTile(s.grid, ...SPOT), FLOOR);
});

test('a worker walks to its building by day', () => {
  const s = hut();
  const id = placeSite(s, 'woodcutter', ...SPOT) as string;
  setBuilders(s, 4);
  run(s, 1500);
  setBuilders(s, 0);
  setWorkers(s, id, 1);
  run(s, 600);
  const p = s.town.people.find((q) => q.post === id)!;
  assert.equal(p.task, 'work');
  assert.ok(Math.abs(p.x - SPOT[0]) <= 2 && Math.abs(p.y - SPOT[1]) <= 2, `${p.x},${p.y} next to the camp`);
});

test('Upgrade reserves the new cost, keeps the building, and builders turn a tent into a cabin', () => {
  const s = hut();
  const id = placeSite(s, 'tent', ...SPOT) as string;
  setBuilders(s, 4);
  run(s, 1500);
  const wood = amount(s, 'wood');
  assert.equal(startUpgrade(s, id), 'ok');
  assert.equal(amount(s, 'wood'), wood - 20);
  assert.equal(currentJob(s.camp)?.id, id);
  assert.equal(jobProgress(currentJob(s.camp)!).type, 'cabin');
  run(s, 2000);
  const b = s.camp.buildings.find((x) => x.id === id)!;
  assert.equal(b.type, 'cabin');
  assert.equal(b.upgrading, null);
  assert.equal(startUpgrade(s, id), 'none', 'a cabin has no upgrade');
});

test('walls are laid tile by tile as palisades zombies chew; a spike pit site becomes a trap', () => {
  const s = hut();
  for (let x = 70; x < 74; x++) assert.match(placeSite(s, 'wall', x, 70), /^b/);
  placeSite(s, 'spike_pit', 68, 72);
  setBuilders(s, 4);
  run(s, 1500);
  for (let x = 70; x < 74; x++) assert.equal(getTile(s.grid, x, 70), COVER, 'blocks walking, not sight');
  for (let x = 70; x < 74; x++) assert.ok(s.barricades.some((w) => w.x === x && w.y === 70 && w.hp === 100), 'a barricade zombies chew');
  assert.ok(s.traps.some((t) => t.x === 68 && t.y === 72 && t.kind === 'spike' && t.armed));
});

test('every building type has a stand-in key', () => {
  const keys = manifest.keys as Record<string, { status: string; placeholder?: { shape: string } }>;
  for (const [id, t] of Object.entries(TYPES)) {
    if (t.trap) continue; // drawn with the §12 trap keys
    assert.equal(keys[`bld_${id}`]?.placeholder?.shape, 'cube', id);
  }
});
