import assert from 'node:assert/strict';
import { test } from 'node:test';
import figuresJson from '../src/data/figures.json';
import clockJson from '../src/data/clock.json';
import map01 from '../src/data/map01.json';
import buildingsJson from '../src/data/buildings.json';
import resourcesJson from '../src/data/resources.json';
import wavesJson from '../src/data/waves.json';
import { loadFigures } from '../src/render/figure';
import type { BuildingsData } from '../src/sim/build';
import type { ClockData } from '../src/sim/clock';
import { Grid } from '../src/sim/grid';
import type { ResourcesData } from '../src/sim/produce';
import combatJson from '../src/data/combat.json';
import type { CombatData } from '../src/sim/combat';
import { Sim, type SimData } from '../src/sim/sim';
import { type WavesData, loadWaves } from '../src/sim/waves';

const waves = wavesJson as unknown as WavesData;
const figs = loadFigures(figuresJson);
const speeds = figs.variants.map((v) => ({ walk: v.gait.walkSpeed, runs: v.name === 'runner', runRatio: v.gait.runRatio }));
const simData: SimData = {
  buildings: buildingsJson as BuildingsData,
  resources: resourcesJson as unknown as ResourcesData,
  clock: clockJson as ClockData,
  waves,
  // No shooters here: these tests count zombies, and the defences would kill some (combat.test.ts covers them).
  combat: { ...(combatJson as CombatData), shooters: {} },
  speeds,
};
const fresh = (seed = 7) => new Sim(Grid.fromData(map01), simData, seed);
const HZ = 20;
const CYCLE = 180 * HZ;

test('data validates and rejects nonsense', () => {
  loadWaves(waves, 3);
  assert.throws(() => loadWaves({ ...waves, spawnWindow: 0 }, 3), /spawnWindow/);
  assert.throws(() => loadWaves({ ...waves, nights: [{ count: 5, edges: 3 as 1, mix: [1, 0, 0] }] }, 3), /1 or 2 edges/);
  assert.throws(() => loadWaves({ ...waves, nights: [{ count: 5, edges: 1, mix: [1, 0] }] }, 3), /mix/);
  assert.throws(() => loadWaves({ ...waves, wanderers: { ...waves.wanderers, perDay: [] } }, 3), /perDay/);
});

test('the waves grow and the planned edge counts are 1 or 2', () => {
  for (let i = 1; i < waves.nights.length; i++) assert.ok(waves.nights[i].count > waves.nights[i - 1].count, `night ${i + 1} is bigger`);
  assert.equal(waves.nights.length, (clockJson as ClockData).nights);
});

/** Steps until `done()` holds; throws after `budget` ticks (or if the run ends) instead of hanging the suite. */
function stepUntil(sim: Sim, done: () => boolean, budget: number, what: string): void {
  for (let i = 0; i < budget; i++) {
    if (done()) return;
    if (sim.run.over) throw new Error(`run ended while waiting for ${what}`);
    sim.step();
  }
  if (!done()) throw new Error(`gave up after ${budget} ticks waiting for ${what}`);
}

test('10 nights run in order with growing waves from the announced edges', () => {
  // Harmless zombies: the undefended Headquarters cannot fall, so the run lasts all 10 nights.
  const harmless: SimData = {
    ...simData,
    combat: { ...simData.combat, zombies: { ...simData.combat.zombies, damagePerSecond: simData.combat.zombies.damagePerSecond.map(() => 0) } },
  };
  const sim = new Sim(Grid.fromData(map01), harmless, 7);
  const { clock, waves: w } = sim;
  const cell = sim.world.grid.cell;
  const wW = sim.world.grid.worldWidth;
  const wH = sim.world.grid.worldHeight;
  const nearEdge = (x: number, y: number, edges: string[]) =>
    edges.some((e) => (e === 'north' && y < cell) || (e === 'south' && y > wH - cell) || (e === 'west' && x < cell) || (e === 'east' && x > wW - cell));

  for (let night = 1; night <= 10; night++) {
    // Run to the dusk warning: the edges are announced, none of this night's zombies exist yet.
    stepUntil(sim, () => clock.warning && w.announced?.night === night, 2 * CYCLE, `night ${night} warning`);
    const edges = [...w.announced!.edges];
    assert.equal(edges.length, waves.nights[night - 1].edges, `night ${night} edge count`);
    assert.equal(new Set(edges).size, edges.length);
    assert.equal(clock.phase, 'day');
    const before = w.horde.count;
    // Through the night: every new zombie appears at one of the announced edges.
    let checked = 0;
    let n0 = w.horde.count;
    stepUntil(
      sim,
      () => {
        // The wanderers join at nightfall without being at an edge; every later arrival is from this wave.
        for (let i = n0; i < w.horde.count; i++) if (w.horde.timer[i] <= 0.06 && nearEdge(w.horde.x[i], w.horde.y[i], edges)) checked++;
        n0 = w.horde.count;
        return clock.day !== night;
      },
      2 * CYCLE,
      `dawn after night ${night}`,
    );
    const rec = w.history[night - 1];
    assert.equal(rec.night, night);
    assert.equal(rec.planned, waves.nights[night - 1].count);
    assert.equal(rec.spawned, rec.planned, `night ${night} sent its whole wave`);
    assert.deepEqual(rec.edges, edges);
    assert.ok(checked >= rec.planned, `night ${night}: all ${rec.planned} appeared at the announced edge(s), saw ${checked}`);
    assert.ok(w.horde.count >= before + rec.planned);
    assert.equal(w.announced, null, 'announcement cleared once the wave has entered');
  }
  assert.equal(w.history.length, 10);
  assert.equal(clock.day, 11);
});

test('the same seed gives the same announced edges', () => {
  const run = (seed: number) => {
    const s = fresh(seed);
    s.runTicks(3 * CYCLE);
    return s.waves.history.map((r) => r.edges.join('+'));
  };
  assert.deepEqual(run(3), run(3));
  assert.notDeepEqual(run(3), run(4), 'another seed picks other edges somewhere');
});

test('wanderers roam by day, join the night attack at dusk and new ones appear at dawn', () => {
  const sim = fresh();
  const { waves: w } = sim;
  assert.equal(w.wanderers.count, waves.wanderers.perDay[0]);
  const x0 = Array.from(w.wanderers.x.subarray(0, w.wanderers.count));
  sim.runTicks(30 * HZ);
  const moved = Array.from(w.wanderers.x.subarray(0, w.wanderers.count)).some((x, i) => Math.abs(x - x0[i]) > 10);
  assert.ok(moved, 'a wanderer walked');
  assert.equal(w.horde.count, 0, 'no night zombies by day');
  sim.runTicks(90 * HZ); // to nightfall (120 s)
  assert.equal(sim.clock.phase, 'night');
  assert.equal(w.wanderers.count, 0);
  assert.ok(w.horde.count >= waves.wanderers.perDay[0], 'wanderers joined the attack');
  sim.runTicks(60 * HZ); // to dawn
  assert.equal(sim.clock.day, 2);
  assert.equal(w.wanderers.count, waves.wanderers.perDay[1]);
});

test('at dawn the night horde stops attacking and walks off the map', () => {
  const sim = fresh();
  const { waves: w, clock } = sim;
  stepUntil(sim, () => clock.day === 2, 2 * CYCLE, 'dawn after night 1');
  const atDawn = w.horde.count;
  assert.ok(atDawn > 0, 'zombies survive the undefended night');
  const kills = sim.combat.kills;
  sim.runTicks(5 * HZ);
  // Nobody presses into a building on the way out across an open map.
  for (let s = 5; s < 100; s++) {
    for (let i = 0; i < w.horde.count; i++) assert.equal(w.horde.target[i], -1, `zombie ${i} attacks a building ${s} s after dawn`);
    sim.runTicks(HZ);
  }
  assert.ok(w.horde.count <= atDawn / 4, `most have left by 100 s: ${w.horde.count} of ${atDawn} remain`);
  assert.equal(sim.combat.kills, kills, 'leaving the map is not a kill');
  stepUntil(sim, () => clock.phase === 'night', CYCLE, 'nightfall');
  // At night everyone on the map (wanderers included, at indices 0..n-1) heads for the Headquarters again.
  const n = w.horde.count;
  assert.ok(n > 0);
  const { cell, width } = sim.world.grid;
  const toHq = () => {
    let sum = 0;
    for (let i = 0; i < n; i++) sum += sim.world.flow.dist[Math.floor(w.horde.y[i] / cell) * width + Math.floor(w.horde.x[i] / cell)];
    return sum;
  };
  const d0 = toHq();
  sim.runTicks(10 * HZ);
  assert.ok(toHq() < d0, 'the horde closes in on the Headquarters at night');
});

test('the economy day is the clock cycle', () => {
  const sim = fresh();
  assert.equal(sim.clock.cycleSeconds, 180);
});
