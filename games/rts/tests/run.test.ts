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
import type { BuildingsData } from '../src/sim/build';
import type { ClockData } from '../src/sim/clock';
import type { CombatData } from '../src/sim/combat';
import { Grid } from '../src/sim/grid';
import type { ResourcesData } from '../src/sim/produce';
import { endText } from '../src/sim/run';
import { Sim, type SimData } from '../src/sim/sim';
import type { WavesData } from '../src/sim/waves';

const HZ = 20;
const clock = clockJson as ClockData;
const CYCLE = (clock.dayLength + clock.nightLength) * HZ;
const figs = loadFigures(figuresJson);
const speeds = figs.variants.map((v) => ({ walk: v.gait.walkSpeed, runs: v.name === 'runner', runRatio: v.gait.runRatio }));
const waves = wavesJson as unknown as WavesData;
const data = (w: WavesData): SimData => ({
  buildings: buildingsJson as BuildingsData,
  resources: resourcesJson as unknown as ResourcesData,
  clock,
  waves: w,
  combat: combatJson as CombatData,
  speeds,
});
/** A quiet run: no night waves and no wanderers, so only the clock decides the ending. */
const quiet: WavesData = { ...waves, nights: waves.nights.map((n) => ({ ...n, count: 0 })), wanderers: { ...waves.wanderers, perDay: [0] } };
const fresh = (w: WavesData, seed = 7) => new Sim(Grid.fromData(map01), data(w), seed);

test('surviving the last night wins at its dawn, and then the sim stops', () => {
  const sim = fresh(quiet);
  sim.runTicks(clock.nights * CYCLE - 1);
  assert.equal(sim.run.outcome, 'playing');
  sim.runTicks(1);
  assert.equal(sim.run.outcome, 'won');
  assert.equal(sim.clock.tick, clock.nights * CYCLE);
  assert.equal(sim.run.endTick, clock.nights * CYCLE);
  const stats = sim.run.stats();
  assert.equal(stats.nightsSurvived, clock.nights);
  assert.equal(stats.day, clock.nights);
  assert.equal(stats.seconds, clock.nights * CYCLE / HZ);
  sim.runTicks(500);
  assert.equal(sim.clock.tick, clock.nights * CYCLE, 'a finished run no longer advances');
});

test('a destroyed Headquarters loses the run, even on the winning tick', () => {
  const sim = fresh(quiet);
  sim.runTicks(2 * CYCLE + 50 * HZ); // day 3
  sim.combat.hqDestroyed = true;
  sim.step();
  assert.equal(sim.run.outcome, 'lost');
  const stats = sim.run.stats();
  assert.equal(stats.nightsSurvived, 2);
  assert.equal(stats.day, 3);

  const late = fresh(quiet);
  late.runTicks(clock.nights * CYCLE - 1);
  late.combat.hqDestroyed = true;
  late.step();
  assert.equal(late.run.outcome, 'lost');
  assert.equal(late.run.stats().nightsSurvived, clock.nights - 1);
});

test('an undefended base falls to the real waves and the run ends there', () => {
  const noShots = new Sim(Grid.fromData(map01), { ...data(waves), combat: { ...(combatJson as CombatData), shooters: {} } }, 7);
  noShots.runTicks(clock.nights * CYCLE);
  assert.equal(noShots.run.outcome, 'lost');
  assert.ok(noShots.clock.tick < clock.nights * CYCLE, 'lost before night 10 ended');
  assert.ok(noShots.world.headquarters.hp <= 0);
  const tick = noShots.clock.tick;
  noShots.runTicks(300);
  assert.equal(noShots.clock.tick, tick);
});

test('a restart is a fresh Sim', () => {
  const a = fresh(quiet);
  a.runTicks(CYCLE);
  const b = fresh(quiet);
  assert.equal(b.clock.tick, 0);
  assert.equal(b.run.outcome, 'playing');
  assert.equal(b.world.buildings.length, 1);
});

test('the end text names the result', () => {
  const base = { nightsSurvived: 4, nights: 10, day: 5, seconds: 900, kills: 30 };
  assert.match(endText({ ...base, outcome: 'lost' }).line, /4 of 10 nights/);
  assert.match(endText({ ...base, outcome: 'won', nightsSurvived: 10 }).line, /all 10 nights/);
});
