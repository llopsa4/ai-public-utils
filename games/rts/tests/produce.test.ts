import assert from 'node:assert/strict';
import { test } from 'node:test';
import buildingsJson from '../src/data/buildings.json';
import map01 from '../src/data/map01.json';
import resourcesJson from '../src/data/resources.json';
import { BuildWorld, type BuildingsData } from '../src/sim/build';
import { Grid } from '../src/sim/grid';
import clockJson from '../src/data/clock.json';
import { Clock, type ClockData } from '../src/sim/clock';
import { Economy, cellsInRange, loadResources, type ResourcesData } from '../src/sim/produce';

const data = resourcesJson as unknown as ResourcesData;
const fresh = () => new BuildWorld(Grid.fromData(map01), buildingsJson as BuildingsData);
const CYCLE_S = new Clock(clockJson as ClockData).cycleSeconds;
const DAY = CYCLE_S * 20; // ticks per day

/** The legal site for `defId` with the most cells of `kinds` in range; null if none. */
function bestSite(w: BuildWorld, defId: string, kinds: string[]): { cx: number; cy: number; n: number } | null {
  const def = w.defs.get(defId)!;
  let best: { cx: number; cy: number; n: number } | null = null;
  for (let cy = 0; cy < w.grid.height; cy++) {
    for (let cx = 0; cx < w.grid.width; cx++) {
      if (w.check(defId, cx, cy) !== null) continue;
      const probe = { id: -1, def, cx, cy, hp: def.hp };
      const n = cellsInRange(w, probe, kinds);
      if (!best || n > best.n) best = { cx, cy, n };
    }
  }
  return best;
}

test('data validates and rejects nonsense', () => {
  loadResources(data, fresh());
  assert.throws(() => new Economy(fresh(), data, 0), /cycleSeconds/);
  assert.throws(() => loadResources({ ...data, producers: { x: { resource: 'wood', kinds: ['lava'], perCellPerDay: 1 } } }), /unknown kind/);
  assert.throws(() => loadResources({ ...data, upkeep: { ghost: { food: 1 } } }, fresh()), /not a building/);
});

test('the stock cap comes from the Headquarters', () => {
  const w = fresh();
  assert.equal(w.stock.cap, w.headquarters.def.stockCap);
});

test('cellsInRange counts only the wanted kinds inside the circle', () => {
  const w = fresh();
  const site = bestSite(w, 'sawmill', ['forest'])!;
  assert.ok(site.n > 0, 'the map has forest within reach of the territory');
  const def = w.defs.get('sawmill')!;
  const b = { id: -1, def, cx: site.cx, cy: site.cy, hp: def.hp };
  const forest = cellsInRange(w, b, ['forest']);
  const all = cellsInRange(w, b, ['grass', 'forest', 'field', 'ruin', 'road', 'water']);
  assert.ok(forest <= all);
  assert.ok(all <= Math.PI * 36 + 12 && all >= Math.PI * 36 - 12, 'a circle of radius 6 holds about 113 cells');
  assert.equal(cellsInRange(w, w.headquarters, ['forest']), 0, 'range 0 gathers nothing');
});

test('stock rises from a placed sawmill, and only after it is placed', () => {
  const w = fresh();
  const e = new Economy(w, data, CYCLE_S);
  assert.equal(e.production.wood, 0);
  const site = bestSite(w, 'sawmill', ['forest'])!;
  assert.equal(typeof w.place('sawmill', site.cx, site.cy), 'object');
  const before = w.stock.wood;
  e.run(DAY);
  const rate = site.n * data.producers.sawmill.perCellPerDay;
  assert.ok(Math.abs(e.production.wood - rate) < 1e-9);
  assert.ok(w.stock.wood > before, 'wood rose');
  assert.ok(Math.abs(w.stock.wood - before - rate) <= 1, `about one day of wood (${rate}) arrived, got ${w.stock.wood - before}`);
});

test('scrap and food come from their own cells', () => {
  const w = fresh();
  const e = new Economy(w, data, CYCLE_S);
  w.stock.wood = 400;
  const post = bestSite(w, 'scavenging_post', ['ruin']);
  const hut = bestSite(w, 'foragers_hut', ['forest', 'field'])!;
  assert.ok(hut.n > 0);
  w.place('foragers_hut', hut.cx, hut.cy);
  if (post && post.n > 0) w.place('scavenging_post', post.cx, post.cy);
  e.step();
  assert.ok(e.production.food > 0);
  if (post && post.n > 0) assert.ok(e.production.scrap > 0);
  assert.equal(e.production.wood, 0);
});

test('the Headquarters eats food each day, and a Watchtower adds to it', () => {
  const w = fresh();
  const e = new Economy(w, data, CYCLE_S);
  assert.equal(e.upkeep.food, data.upkeep.headquarters.food!);
  const start = w.stock.food;
  e.run(DAY);
  assert.ok(Math.abs(start - w.stock.food - data.upkeep.headquarters.food!) <= 1);
  w.stock.scrap = 400;
  w.stock.wood = 400;
  const site = bestSite(w, 'watchtower', [])!;
  assert.equal(typeof w.place('watchtower', site.cx, site.cy), 'object');
  e.step();
  assert.equal(e.upkeep.food, data.upkeep.headquarters.food! + data.upkeep.watchtower.food!);
});

test('with 0 food towers are idle, and they wake when food returns', () => {
  const w = fresh();
  const e = new Economy(w, data, CYCLE_S);
  assert.equal(e.towersIdle, false);
  w.stock.food = 2;
  e.run(DAY * 2); // the Headquarters alone eats it all
  assert.equal(w.stock.food, 0);
  assert.equal(e.towersIdle, true);
  const v = e.idleVersion;
  w.stock.food = 30; // food returns
  e.step();
  assert.equal(e.towersIdle, false);
  assert.ok(e.idleVersion > v);
  assert.ok(w.stock.food >= 0, 'stock never goes negative');
});

test('a full stock does not overflow the cap and keeps no hidden bonus', () => {
  const w = fresh();
  const e = new Economy(w, data, CYCLE_S);
  const site = bestSite(w, 'sawmill', ['forest'])!;
  w.place('sawmill', site.cx, site.cy);
  w.stock.wood = w.stock.cap;
  e.run(DAY * 3);
  assert.equal(w.stock.wood, w.stock.cap);
});

test('a destroyed gatherer stops producing', () => {
  const w = fresh();
  const e = new Economy(w, data, CYCLE_S);
  const site = bestSite(w, 'sawmill', ['forest'])!;
  const b = w.place('sawmill', site.cx, site.cy);
  assert.equal(typeof b, 'object');
  e.step();
  assert.ok(e.production.wood > 0);
  w.remove((b as { id: number }).id);
  e.step();
  assert.equal(e.production.wood, 0);
});
