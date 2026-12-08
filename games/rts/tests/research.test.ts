import assert from 'node:assert/strict';
import { test } from 'node:test';
import buildingsJson from '../src/data/buildings.json';
import clockJson from '../src/data/clock.json';
import combatJson from '../src/data/combat.json';
import figuresJson from '../src/data/figures.json';
import map01 from '../src/data/map01.json';
import researchJson from '../src/data/research.json';
import resourcesJson from '../src/data/resources.json';
import unlocksJson from '../src/data/unlocks.json';
import wavesJson from '../src/data/waves.json';
import { loadFigures } from '../src/render/figure';
import type { BuildingsData } from '../src/sim/build';
import type { ClockData } from '../src/sim/clock';
import type { CombatData } from '../src/sim/combat';
import { Grid } from '../src/sim/grid';
import type { ResourcesData } from '../src/sim/produce';
import { type ResearchData, loadResearch } from '../src/sim/research';
import { Sim, type SimData } from '../src/sim/sim';
import type { UnlocksData } from '../src/sim/unlocks';
import type { WavesData } from '../src/sim/waves';

const research = researchJson as unknown as ResearchData;
const figs = loadFigures(figuresJson);
const speeds = figs.variants.map((v) => ({ walk: v.gait.walkSpeed, runs: v.name === 'runner', runRatio: v.gait.runRatio }));
const simData = (): SimData => ({
  buildings: buildingsJson as BuildingsData,
  resources: resourcesJson as unknown as ResourcesData,
  clock: clockJson as ClockData,
  waves: wavesJson as unknown as WavesData,
  // Harmless, shooter-free night: these tests are about research, not defence.
  combat: {
    ...(combatJson as CombatData),
    shooters: {},
    zombies: { ...(combatJson as CombatData).zombies, damagePerSecond: (combatJson as CombatData).zombies.damagePerSecond.map(() => 0) },
  },
  unlocks: unlocksJson as unknown as UnlocksData,
  research,
  speeds,
});

/** A game on the Workshop's dawn, with plenty of stock. */
function fresh() {
  const sim = new Sim(Grid.fromData(map01), simData(), 7);
  sim.unlocks.dawn(4);
  const s = sim.world.stock;
  s.wood = s.scrap = s.food = 300;
  return sim;
}
const spot = (sim: Sim, dx = 4) => ({ cx: sim.world.headquarters.cx + dx, cy: sim.world.headquarters.cy });
const secs = (n: number) => Math.round(n * 20);
const SPIKE = research.items.find((i) => i.id === 'spike_trap')!;

test('data validates and rejects nonsense', () => {
  loadResearch(research, (unlocksJson as unknown as UnlocksData).research);
  assert.throws(() => loadResearch({ items: [research.items[0], research.items[0]] }), /duplicate/);
  assert.throws(() => loadResearch({ items: [{ ...research.items[0], seconds: 0 }] }), /seconds/);
  assert.throws(() => loadResearch(research, ['palisade']), /not in unlocks/);
});

test('a second Workshop cannot be placed, and a lost one frees the slot', () => {
  const sim = fresh();
  const w = sim.world;
  const a = spot(sim);
  const first = w.place('workshop', a.cx, a.cy);
  assert.equal(typeof first, 'object');
  const b = spot(sim, -6);
  assert.equal(w.check('workshop', b.cx, b.cy), 'limit');
  assert.equal(w.count('workshop'), 1);
  if (typeof first === 'object') w.remove(first.id);
  assert.equal(w.count('workshop'), 0);
  assert.equal(w.check('workshop', b.cx, b.cy), null);
});

test('research cannot start without a Workshop', () => {
  const sim = fresh();
  assert.equal(sim.research.start('spike_trap'), 'no-workshop');
  assert.equal(sim.world.stock.wood, 300, 'nothing was paid');
});

test('research pays up front, runs its time, then unlocks the item', () => {
  const sim = fresh();
  const a = spot(sim);
  sim.world.place('workshop', a.cx, a.cy);
  const s = sim.world.stock;
  const before = { wood: s.wood, scrap: s.scrap };
  assert.equal(sim.research.start('spike_trap'), null);
  assert.equal(s.wood, before.wood - (SPIKE.cost.wood ?? 0));
  assert.equal(s.scrap, before.scrap - (SPIKE.cost.scrap ?? 0));
  assert.equal(sim.research.start('palisade'), 'busy', 'one at a time');
  assert.ok(!sim.unlocks.has('spike_trap'), 'still locked while it runs');
  sim.runTicks(secs(SPIKE.seconds) - 1);
  assert.ok(!sim.unlocks.has('spike_trap'));
  assert.ok(sim.research.progress > 0.99 && sim.research.progress < 1);
  sim.runTicks(1);
  assert.ok(sim.unlocks.has('spike_trap'));
  assert.equal(sim.research.active, null);
  assert.equal(sim.research.lastDone, 'spike_trap');
  assert.equal(sim.research.start('spike_trap'), 'done');
  assert.equal(sim.research.start('palisade'), null, 'the next one can start');
});

test('research waits for the cost', () => {
  const sim = fresh();
  const a = spot(sim);
  sim.world.place('workshop', a.cx, a.cy);
  sim.world.stock.scrap = 0;
  assert.equal(sim.research.start('spike_trap'), 'cost');
  assert.equal(sim.research.active, null);
  assert.equal(sim.research.start('nope'), 'unknown');
});

test('losing the Workshop pauses research and rebuilding resumes it with its progress', () => {
  const sim = fresh();
  const a = spot(sim);
  const shop = sim.world.place('workshop', a.cx, a.cy);
  assert.equal(typeof shop, 'object');
  sim.research.start('spike_trap');
  sim.runTicks(secs(20));
  const left = sim.research.active!.left;
  assert.equal(left, secs(SPIKE.seconds) - secs(20));
  if (typeof shop === 'object') sim.world.remove(shop.id);
  assert.ok(sim.research.paused);
  sim.runTicks(secs(30));
  assert.equal(sim.research.active!.left, left, 'no progress without a Workshop');
  sim.world.stock.wood = 300;
  sim.world.stock.scrap = 300;
  assert.equal(typeof sim.world.place('workshop', a.cx, a.cy), 'object');
  assert.ok(!sim.research.paused);
  sim.runTicks(left);
  assert.ok(sim.unlocks.has('spike_trap'));
});
