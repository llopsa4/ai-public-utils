import assert from 'node:assert/strict';
import { test } from 'node:test';
import buildingsJson from '../src/data/buildings.json';
import clockJson from '../src/data/clock.json';
import combatJson from '../src/data/combat.json';
import figuresJson from '../src/data/figures.json';
import map01 from '../src/data/map01.json';
import resourcesJson from '../src/data/resources.json';
import wavesJson from '../src/data/waves.json';
import { loadFigures } from '../src/render/figure';
import { BuildWorld, type BuildingsData, lineCells } from '../src/sim/build';
import type { ClockData } from '../src/sim/clock';
import { type CombatData, loadCombat } from '../src/sim/combat';
import { FlowField, UNREACHABLE } from '../src/sim/flow';
import { Grid } from '../src/sim/grid';
import { ZState } from '../src/sim/horde';
import type { ResourcesData } from '../src/sim/produce';
import { Sim, type SimData } from '../src/sim/sim';
import type { WavesData } from '../src/sim/waves';

const HZ = 20;
const combat = combatJson as CombatData;
const figs = loadFigures(figuresJson);
const speeds = figs.variants.map((v) => ({ walk: v.gait.walkSpeed, runs: v.name === 'runner', runRatio: v.gait.runRatio }));
const simData = (c: Partial<CombatData> = {}): SimData => ({
  buildings: buildingsJson as BuildingsData,
  resources: resourcesJson as unknown as ResourcesData,
  clock: clockJson as ClockData,
  waves: wavesJson as unknown as WavesData,
  combat: { ...combat, ...c },
  speeds,
});
/** These tests are about the plain wooden wall: with no unlock data every tier is open and `wall` would build the best one. */
const plainWalls = <T extends { isUnlocked: (id: string) => boolean }>(w: T): T => {
  w.isUnlocked = (id) => id !== 'palisade' && id !== 'scrap_wall';
  return w;
};
const makeSim = (c: Partial<CombatData> = {}) => {
  const sim = new Sim(Grid.fromData(map01), simData(c), 7);
  plainWalls(sim.world);
  return sim;
};
/**
 * By day the horde retreats to the map edges (waves.ts), so tests that put zombies against buildings run
 * at night: a one-second day, a long night with no wave and no wanderers, stepped to nightfall.
 */
const nightSim = (c: Partial<CombatData> = {}) => {
  const waves = wavesJson as unknown as WavesData;
  const data: SimData = {
    ...simData(c),
    clock: { ...(clockJson as ClockData), dayLength: 1, duskWarning: 0.5, nightLength: 600 },
    waves: { ...waves, nights: waves.nights.map((n) => ({ ...n, count: 0 })), wanderers: { ...waves.wanderers, perDay: [0] } },
  };
  const sim = new Sim(Grid.fromData(map01), data, 7);
  plainWalls(sim.world);
  while (sim.clock.phase !== 'night') sim.step();
  return sim;
};
const idx = (w: BuildWorld, x: number, y: number) => y * w.grid.width + x;

/** Walls on the square ring from (42,44) to (50,52) around the Headquarters (45..47, 47..49). */
function ring(w: BuildWorld): number {
  w.stock.wood = 400;
  w.stock.cap = 1000;
  let n = 0;
  n += w.placeLine('wall', lineCells(42, 44, 50, 44));
  n += w.placeLine('wall', lineCells(50, 45, 50, 52));
  n += w.placeLine('wall', lineCells(49, 52, 42, 52));
  n += w.placeLine('wall', lineCells(42, 51, 42, 45));
  return n;
}

/** Follows `next` from a cell; returns the first building cell the path enters. */
function firstBuildingOnPath(w: BuildWorld, x: number, y: number): number {
  let c = idx(w, x, y);
  for (let i = 0; i < 500 && w.flow.next[c] >= 0; i++) {
    c = w.flow.next[c];
    if (w.occupancy[c] >= 0) return c;
  }
  return -1;
}

test('combat data validates', () => {
  loadCombat(combat, 3, ['watchtower', 'headquarters', 'spike_trap']);
  assert.throws(() => loadCombat({ ...combat, zombies: { ...combat.zombies, hp: [1, 1] } }, 3), /zombies.hp/);
  assert.throws(() => loadCombat(combat, 3, ['headquarters']), /watchtower/);
});

test('flow field: entry costs make the path pay for a building and still reach the target', () => {
  // 5x1 corridor: target at 0, a costly cell at 2.
  const f = new FlowField(5, 1);
  const blocked = new Uint8Array(5);
  const extra = new Uint16Array(5);
  extra[2] = 50;
  f.build(blocked, [0], extra);
  assert.equal(f.dist[1], 10);
  assert.equal(f.dist[2], 20);
  assert.equal(f.dist[3], 80, 'stepping into cell 2 costs 10 + 50');
  assert.equal(f.next[3], 2);
  // Without the costs the field is unchanged from R3.
  f.build(blocked, [0]);
  assert.equal(f.dist[3], 30);
});

test('a sealed base is still reachable: the path breaks through a wall', () => {
  const w = plainWalls(new BuildWorld(Grid.fromData(map01), buildingsJson as BuildingsData));
  assert.ok(ring(w) >= 30);
  const start = idx(w, 46, 57);
  assert.notEqual(w.flow.dist[start], UNREACHABLE);
  const hit = firstBuildingOnPath(w, 46, 57);
  assert.equal(w.buildings[w.occupancy[hit]].def.id, 'wall');
  assert.equal(Math.floor(hit / w.grid.width), 52, 'straight in through the south wall');
});

test('zombies favour the weak point: a damaged wall draws the path', () => {
  const w = plainWalls(new BuildWorld(Grid.fromData(map01), buildingsJson as BuildingsData));
  ring(w);
  const weak = w.buildingAt(48, 52)!;
  const strong = firstBuildingOnPath(w, 46, 57);
  assert.notEqual(strong, idx(w, 48, 52));
  w.setHp(weak, 5);
  w.rebuildFlow();
  assert.equal(firstBuildingOnPath(w, 46, 57), idx(w, 48, 52));
});

test('HP changes rebuild the flow field at most once per rebuild interval', () => {
  const w = plainWalls(new BuildWorld(Grid.fromData(map01), buildingsJson as BuildingsData));
  ring(w);
  const v = w.flow.version;
  const wall = w.buildingAt(46, 52)!;
  w.setHp(wall, wall.hp - 1); // same band: nothing stale
  for (let i = 0; i < 30; i++) w.refreshFlow();
  assert.equal(w.flow.version, v);
  w.setHp(wall, 20);
  w.refreshFlow();
  assert.equal(w.flow.version, v + 1, 'rebuilt once enough ticks have passed');
  w.setHp(wall, 5);
  w.refreshFlow();
  assert.equal(w.flow.version, v + 1, 'too soon after the last rebuild');
  for (let i = 0; i < 20; i++) w.refreshFlow();
  assert.equal(w.flow.version, v + 2);
});

test('zombies break walls, then hit the Headquarters', () => {
  const sim = nightSim({ shooters: {}, repair: { ...combat.repair, hpPerSecond: 0 } });
  const w = sim.world;
  const walls = ring(w);
  const h = sim.waves.horde;
  for (let k = 0; k < 20; k++) h.spawn((44 + (k % 5)) * 32 + 16, (56 + Math.floor(k / 5)) * 32 + 16, 0, 22, k / 20);
  let hqHit = false;
  for (let t = 0; t < 110 * HZ && !hqHit; t++) {
    sim.step();
    hqHit = w.headquarters.hp < w.headquarters.def.hp;
  }
  assert.ok(sim.combat.destroyed >= 1, 'a wall fell');
  assert.ok(w.buildings.filter((b) => b.def.id === 'wall' && b.hp >= 0).length < walls);
  assert.ok(hqHit, 'the Headquarters took damage');
});

test('the Headquarters at 0 HP stays on the map and marks the loss', () => {
  const sim = nightSim({ shooters: {} });
  const w = sim.world;
  const hq = w.headquarters;
  w.setHp(hq, 0.01);
  const h = sim.waves.horde;
  // Two walkers against the south face of the Headquarters.
  h.spawn(46 * 32 + 16, 50 * 32 + 10, 0, 22, 0.1);
  h.spawn(47 * 32 + 16, 50 * 32 + 10, 0, 22, 0.2);
  sim.runTicks(3 * HZ);
  assert.equal(sim.combat.hqDestroyed, true);
  assert.equal(hq.hp, 0);
  assert.equal(w.buildingAt(46, 48), hq);
});

test('watchtowers shoot and kill zombies in range, and hold fire without food', () => {
  const sim = makeSim({ shooters: { watchtower: combat.shooters.watchtower } });
  const w = sim.world;
  w.stock.scrap = 100;
  w.stock.wood = 100;
  const tower = w.place('watchtower', 52, 46);
  assert.notEqual(typeof tower, 'string');
  const h = sim.waves.horde;
  const before = h.count;
  for (let k = 0; k < 3; k++) h.spawn((57 + k) * 32, 44 * 32, 0, 0.001, k / 3);
  sim.runTicks(10 * HZ);
  const shots = sim.combat.drainShots();
  assert.ok(shots.length >= 3, `fired ${shots.length}`);
  assert.ok(shots.some((s) => s.kill));
  assert.ok(sim.combat.kills >= 1);
  assert.ok(h.count < before + 3);
  // No food: the tower stops.
  for (let k = 0; k < 3; k++) h.spawn((57 + k) * 32, 45 * 32, 0, 0.001, k / 3);
  w.stock.food = 0;
  sim.step();
  sim.combat.drainShots();
  sim.runTicks(5 * HZ);
  assert.equal(sim.combat.drainShots().length, 0);
});

test('the Headquarters shoots on its own (light defence)', () => {
  const sim = makeSim({ shooters: { headquarters: combat.shooters.headquarters } });
  const h = sim.waves.horde;
  h.spawn(46 * 32, 53 * 32, 0, 0.001, 0.5);
  sim.runTicks(5 * HZ);
  assert.ok(sim.combat.drainShots().length >= 1);
});

test('damaged buildings heal by day, paying from stock, and not at night', () => {
  const sim = makeSim({ shooters: {} });
  const w = sim.world;
  ring(w);
  const wall = w.buildingAt(46, 52)!;
  const hq = w.headquarters;
  w.setHp(wall, 10);
  w.setHp(hq, 300);
  const wood = w.stock.wood;
  const scrap = w.stock.scrap;
  sim.runTicks(10 * HZ);
  assert.ok(wall.hp > 30, `wall healed to ${wall.hp}`);
  assert.ok(hq.hp > 320, `HQ healed to ${hq.hp}`);
  assert.ok(w.stock.wood < wood, 'wood paid');
  assert.ok(w.stock.scrap < scrap, 'scrap paid');
  // Night: no healing.
  while (sim.clock.phase !== 'night') sim.step();
  w.setHp(wall, 10);
  sim.runTicks(5 * HZ);
  assert.equal(wall.hp, 10);
});

test('repair waits when the stock cannot pay', () => {
  const sim = makeSim({ shooters: {} });
  const w = sim.world;
  const hq = w.headquarters;
  w.setHp(hq, 200);
  w.stock.wood = 0;
  w.stock.scrap = 0;
  sim.runTicks(5 * HZ);
  // A full heal costs 100 wood (0.2 per HP), so it stops once one whole unit of wood is due.
  assert.ok(hq.hp <= 205.01, `stopped near 205: ${hq.hp}`);
  assert.ok(sim.repair.starved > 0);
});

test('spike traps: placed as a line, walkable, no path cost, no flow rebuild', () => {
  const w = plainWalls(new BuildWorld(Grid.fromData(map01), buildingsJson as BuildingsData));
  w.stock.wood = 200;
  w.stock.scrap = 100;
  const dist = Float64Array.from(w.flow.dist);
  const v = w.flow.version;
  const placed = w.placeLine('spike_trap', lineCells(43, 52, 49, 52));
  assert.equal(placed, 7);
  assert.equal(w.flow.version, v, 'no rebuild');
  for (let x = 43; x <= 49; x++) {
    const i = idx(w, x, 52);
    assert.equal(w.buildingAt(x, 52)?.def.id, 'spike_trap');
    assert.equal(w.blocked[i], 0);
    assert.equal(w.solid[i], -1);
    assert.equal(w.breach[i], 0);
  }
  w.rebuildFlow();
  assert.deepEqual(Float64Array.from(w.flow.dist), dist, 'the path map ignores traps');
  assert.equal(w.check('wall', 45, 52), 'occupied', 'a trap still takes its cell');
});

test('zombies walk over spike traps without stopping, take hits and wear them', () => {
  const sim = nightSim({ shooters: {}, repair: { ...combat.repair, hpPerSecond: 0 } });
  const w = sim.world;
  w.stock.wood = 200;
  w.stock.scrap = 100;
  w.placeLine('spike_trap', lineCells(43, 52, 49, 52));
  const traps = w.buildings.filter((b) => b.def.id === 'spike_trap');
  const h = sim.waves.horde;
  for (let k = 0; k < 10; k++) h.spawn((44 + (k % 5)) * 32 + 16, (56 + Math.floor(k / 5)) * 32 + 16, k < 5 ? 1 : 0, 22, k / 10); // a row of shamblers (4 HP) ahead of walkers (2 HP)
  let crossed = false;
  for (let t = 0; t < 30 * HZ; t++) {
    sim.step();
    for (let i = 0; i < h.count; i++) {
      if (h.state[i] === ZState.attack && h.target[i] >= 0) assert.ok(w.solid[h.target[i]] >= 0, 'never attacks a trap');
      if (h.y[i] < 52 * 32) crossed = true;
    }
  }
  assert.ok(crossed, 'zombies walked past the trap line');
  assert.ok(sim.combat.trapKills >= 1, `trap kills ${sim.combat.trapKills}`);
  assert.ok(traps.some((b) => b.hp >= 0 && b.hp < b.def.hp), 'traps wore down');
});

test('a worn-out spike trap is removed; a damaged one heals by day', () => {
  const sim = makeSim({ shooters: {}, repair: { ...combat.repair, hpPerSecond: 0 } });
  const w = sim.world;
  w.stock.wood = 200;
  w.stock.scrap = 100;
  const trap = w.place('spike_trap', 46, 53);
  assert.ok(typeof trap !== 'string');
  w.setHp(trap, 1);
  sim.waves.horde.spawn(46 * 32 + 16, 53 * 32 + 16, 0, 0.001, 0.5);
  sim.step();
  assert.equal(trap.hp, -1, 'removed');
  assert.equal(w.buildingAt(46, 53), undefined);
  assert.equal(sim.combat.trapsWorn, 1);
  assert.equal(sim.combat.destroyed, 0);

  const sim2 = makeSim({ shooters: {} });
  const w2 = sim2.world;
  w2.stock.wood = 200;
  w2.stock.scrap = 100;
  const t2 = w2.place('spike_trap', 46, 53);
  assert.ok(typeof t2 !== 'string');
  w2.setHp(t2, 10);
  sim2.runTicks(5 * HZ);
  assert.ok(t2.hp > 20, `healed to ${t2.hp}`);
});
