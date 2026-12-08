import assert from 'node:assert/strict';
import { test } from 'node:test';
import buildingsJson from '../src/data/buildings.json';
import map01 from '../src/data/map01.json';
import { BuildWorld, type BuildingsData, lineCells, loadBuildings } from '../src/sim/build';
import { UNREACHABLE } from '../src/sim/flow';
import { Grid } from '../src/sim/grid';
import { Stock } from '../src/sim/stock';
import { Territory } from '../src/sim/territory';

/** These tests are about the plain wooden wall: with no unlock data every tier is open and `wall` would build the best one. */
const plainWalls = <T extends { isUnlocked: (id: string) => boolean }>(w: T): T => {
  w.isUnlocked = (id) => id !== 'palisade' && id !== 'scrap_wall';
  return w;
};
const fresh = () => plainWalls(new BuildWorld(Grid.fromData(map01), buildingsJson as BuildingsData));
const idx = (w: BuildWorld, x: number, y: number) => y * w.grid.width + x;

test('stock: pay is all-or-nothing and add respects the cap', () => {
  const s = new Stock({ wood: 10, scrap: 5 }, 12);
  assert.equal(s.pay({ wood: 11 }), false);
  assert.equal(s.wood, 10);
  assert.equal(s.pay({ wood: 4, scrap: 5 }), true);
  assert.deepEqual([s.wood, s.scrap, s.food], [6, 0, 0]);
  assert.equal(s.add('wood', 100), 6);
  assert.equal(s.wood, 12);
});

test('territory: a circle of cells around the centre', () => {
  const t = new Territory(20, 20);
  t.stamp(10, 10, 3);
  assert.ok(t.contains(10, 10));
  assert.ok(t.contains(12, 10));
  assert.ok(!t.contains(14, 10));
  assert.ok(!t.contains(13, 13));
  assert.ok(!t.contains(-1, 10));
});

test('data validates', () => {
  loadBuildings(buildingsJson as BuildingsData);
  const bad = { ...(buildingsJson as BuildingsData), buildings: [] };
  assert.throws(() => loadBuildings(bad), /no headquarters/);
});

test('the Headquarters starts placed, claims territory and blocks its cells', () => {
  const w = fresh();
  const hq = w.headquarters;
  assert.equal(hq.def.id, 'headquarters');
  assert.equal(w.blocked[idx(w, hq.cx, hq.cy)], 1);
  assert.ok(w.territory.contains(hq.cx + 1, hq.cy + 1));
  assert.ok(!w.territory.contains(0, 0));
});

test('placement works only inside territory, on open ground, and is paid for', () => {
  const w = fresh();
  const hq = w.headquarters;
  assert.equal(w.check('headquarters', 40, 40), 'start-only');
  assert.equal(w.check('sawmill', 0, 0), 'territory');
  assert.equal(w.check('sawmill', hq.cx, hq.cy), 'occupied');
  assert.equal(w.check('sawmill', 200, 200), 'bounds');
  // Ruins at (33..36, 41) are open to look at but not buildable terrain.
  assert.equal(w.check('wall', 34, 42), 'terrain');
  const before = w.stock.wood;
  const b = w.place('sawmill', hq.cx + 4, hq.cy);
  assert.equal(typeof b, 'object');
  assert.equal(w.stock.wood, before - 30);
  assert.equal(w.place('sawmill', hq.cx + 4, hq.cy), 'occupied');
});

test('cost: placement fails without stock and changes nothing', () => {
  const w = fresh();
  w.stock.wood = 5;
  const v = w.version;
  assert.equal(w.place('sawmill', w.headquarters.cx + 4, w.headquarters.cy), 'cost');
  assert.equal(w.stock.wood, 5);
  assert.equal(w.version, v);
});

test('a placed building extends the territory so the next one can go further out', () => {
  const w = fresh();
  const hq = w.headquarters;
  const far = hq.cx - 11; // its lower cells lie beyond the Headquarters radius of 12
  assert.equal(w.check('foragers_hut', far, hq.cy + 1), 'territory');
  assert.equal(typeof w.place('foragers_hut', hq.cx - 9, hq.cy + 1), 'object');
  assert.equal(w.check('foragers_hut', far, hq.cy + 1), null);
});

test('every building type can be placed', () => {
  const w = fresh();
  w.stock.wood = 400;
  w.stock.scrap = 400;
  const hq = w.headquarters;
  let x = hq.cx - 4;
  for (const id of ['sawmill', 'scavenging_post', 'foragers_hut', 'watchtower', 'wall']) {
    assert.equal(typeof w.place(id, x, hq.cy + 9), 'object', id);
    x += 3;
  }
  assert.equal(w.buildings.length, 6);
});

test('line of walls: skips invalid cells, stops when stock runs out, rebuilds flow once', () => {
  const w = fresh();
  const hq = w.headquarters;
  const v = w.flow.version;
  const cells = lineCells(hq.cx - 5, hq.cy + 8, hq.cx + 5, hq.cy + 8);
  assert.equal(cells.length, 11);
  assert.equal(w.placeLine('wall', cells), 11);
  assert.equal(w.flow.version, v + 1);
  assert.equal(w.stock.wood, 120 - 22);
  w.stock.wood = 5;
  const more = lineCells(hq.cx - 5, hq.cy + 9, hq.cx + 5, hq.cy + 9);
  assert.equal(w.placeLine('wall', more), 2);
  assert.equal(w.stock.wood, 1);
});

test('lineCells covers diagonals and single cells', () => {
  assert.deepEqual(lineCells(2, 2, 2, 2), [[2, 2]]);
  assert.deepEqual(lineCells(0, 0, 3, 3), [[0, 0], [1, 1], [2, 2], [3, 3]]);
  assert.deepEqual(lineCells(3, 0, 0, 0), [[3, 0], [2, 0], [1, 0], [0, 0]]);
});

test('zombies route around a new wall: the field changes and still reaches the edge', () => {
  const w = fresh();
  const hq = w.headquarters;
  // A start cell east of the Headquarters, and the wall straight between it and the Headquarters.
  const sx = hq.cx + 8;
  const sy = hq.cy + 1;
  const start = idx(w, sx, sy);
  const before = w.flow.dist[start];
  assert.notEqual(before, UNREACHABLE);
  w.stock.wood = 400;
  assert.equal(w.placeLine('wall', lineCells(hq.cx + 5, hq.cy - 3, hq.cx + 5, hq.cy + 5)), 9);
  const after = w.flow.dist[start];
  assert.ok(after > before, `route should be longer (${before} -> ${after})`);
  // Following `next` from the start goes round the short wall (breach cost) and ends in the Headquarters.
  let c = start;
  for (let i = 0; i < 500 && w.flow.next[c] >= 0; i++) {
    c = w.flow.next[c];
    if (w.occupancy[c] === hq.id) break;
    assert.equal(w.blocked[c], 0);
  }
  assert.equal(w.occupancy[c], hq.id);
  assert.equal(w.flow.dist[c], 0);
});

test('removing a building frees its cells, rebuilds territory and flow', () => {
  const w = fresh();
  const hq = w.headquarters;
  const b = w.place('foragers_hut', hq.cx + 6, hq.cy + 1) as { id: number };
  const v = w.flow.version;
  w.remove(b.id);
  assert.equal(w.occupancy[idx(w, hq.cx + 6, hq.cy + 1)], -1);
  assert.equal(w.blocked[idx(w, hq.cx + 6, hq.cy + 1)], 0);
  assert.ok(w.flow.version > v);
  assert.equal(w.buildingAt(hq.cx + 6, hq.cy + 1), undefined);
  w.remove(w.headquarters.id);
  assert.equal(w.blocked[idx(w, hq.cx, hq.cy)], 1);
});

test('storage shed: each standing shed adds 200 to the cap; losing one trims stock above it', () => {
  const w = fresh();
  const hq = w.headquarters;
  assert.equal(w.stock.cap, 400);
  w.stock.wood = 400;
  const a = w.place('storage_shed', hq.cx + 4, hq.cy);
  assert.equal(typeof a, 'object');
  assert.equal(w.stock.cap, 600);
  const b = w.place('storage_shed', hq.cx + 4, hq.cy + 3);
  assert.equal(typeof b, 'object');
  assert.equal(w.stock.cap, 800);
  w.stock.add('wood', 1000);
  w.stock.add('food', 1000);
  assert.equal(w.stock.wood, 800);
  assert.equal(w.stock.food, 800);
  w.remove((a as { id: number }).id);
  assert.equal(w.stock.cap, 600);
  assert.equal(w.stock.wood, 600);
  assert.equal(w.stock.food, 600);
  w.stock.scrap = 100; // below the cap: untouched by the next loss
  w.remove((b as { id: number }).id);
  assert.equal(w.stock.cap, 400);
  assert.equal(w.stock.scrap, 100);
  assert.equal(w.stock.wood, 400);
});

/** A world where only the listed tiers beyond the wooden wall are researched. */
function withTiers(...open: string[]) {
  const w = fresh();
  w.isUnlocked = (id) => id !== 'palisade' && id !== 'scrap_wall' ? true : open.includes(id);
  w.stock.wood = 400;
  w.stock.scrap = 400;
  const hq = w.headquarters;
  const row = (n: number): Array<[number, number]> => Array.from({ length: n }, (_, i) => [hq.cx + 4 + i, hq.cy] as [number, number]);
  return { w, row };
}

test('wall tiers: new segments are built at the best tier researched', () => {
  const { w, row } = withTiers();
  assert.equal(w.placeLine('wall', row(1)), 1);
  assert.equal(w.buildingAt(...row(1)[0])!.def.id, 'wall');
  const p = withTiers('palisade');
  const wood = p.w.stock.wood;
  assert.equal(p.w.placeLine('wall', p.row(2)), 2);
  const b = p.w.buildingAt(...p.row(2)[0])!;
  assert.equal(b.def.id, 'palisade');
  assert.equal(b.hp, 140);
  assert.equal(p.w.stock.wood, wood - 10);
  const s = withTiers('palisade', 'scrap_wall');
  assert.equal(s.w.check('wall', ...s.row(1)[0]), null);
  assert.equal(s.w.placeLine('wall', s.row(1)), 1);
  assert.equal(s.w.buildingAt(...s.row(1)[0])!.def.id, 'scrap_wall');
  assert.equal(s.w.stock.scrap, 396);
});

test('upgrade in place: pays the difference, raises max and current HP, breach cost follows', () => {
  const { w, row } = withTiers();
  w.placeLine('wall', row(1));
  const [cx, cy] = row(1)[0];
  const b = w.buildingAt(cx, cy)!;
  w.setHp(b, 30);
  const before = w.breach[idx(w, cx, cy)];
  assert.equal(w.checkUpgrade(cx, cy), 'best', 'nothing better is researched yet');
  w.isUnlocked = () => true; // palisade and scrap wall researched
  const wood = w.stock.wood;
  const scrap = w.stock.scrap;
  assert.equal(w.upgrade(cx, cy), null);
  assert.equal(b.def.id, 'scrap_wall');
  assert.equal(b.hp, 30 + (300 - 60), 'current HP rises by the gain in max HP');
  assert.equal(w.stock.wood, wood - 2, 'wood 4 - 2');
  assert.equal(w.stock.scrap, scrap - 4);
  assert.ok(w.breach[idx(w, cx, cy)] > before, 'a stronger wall costs more to breach');
  assert.equal(w.breach[idx(w, cx, cy)], w.breachCost(b));
  assert.equal(w.checkUpgrade(cx, cy), 'best');
});

test('upgrade refuses what cannot be upgraded', () => {
  const { w } = withTiers('palisade', 'scrap_wall');
  const hq = w.headquarters;
  assert.equal(w.upgrade(hq.cx + 8, hq.cy + 8), 'none');
  assert.equal(w.checkUpgrade(hq.cx, hq.cy), 'fixed', 'the Headquarters has no tiers');
  const lock = withTiers();
  lock.w.placeLine('wall', lock.row(1));
  lock.w.isUnlocked = () => true;
  lock.w.stock.wood = 0;
  lock.w.stock.scrap = 0;
  assert.equal(lock.w.upgrade(...lock.row(1)[0]), 'cost');
  assert.equal(lock.w.buildingAt(...lock.row(1)[0])!.def.id, 'wall', 'nothing changed');
});

test('upgrade line: upgrades each wall in order and stops when the stock runs out', () => {
  const { w, row } = withTiers();
  w.placeLine('wall', row(4));
  w.isUnlocked = () => true;
  w.stock.wood = 100;
  w.stock.scrap = 9; // two scrap walls at 4 scrap each
  const r = w.upgradeLine(row(4));
  assert.equal(r.done, 2);
  assert.equal(r.fail, 'cost');
  const ids = row(4).map(([x, y]) => w.buildingAt(x, y)!.def.id);
  assert.deepEqual(ids, ['scrap_wall', 'scrap_wall', 'wall', 'wall']);
  assert.equal(w.upgradeLine([]).done, 0);
});
