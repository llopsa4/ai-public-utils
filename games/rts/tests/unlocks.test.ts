import assert from 'node:assert/strict';
import { test } from 'node:test';
import buildingsJson from '../src/data/buildings.json';
import clockJson from '../src/data/clock.json';
import combatJson from '../src/data/combat.json';
import figuresJson from '../src/data/figures.json';
import map01 from '../src/data/map01.json';
import resourcesJson from '../src/data/resources.json';
import unlocksJson from '../src/data/unlocks.json';
import wavesJson from '../src/data/waves.json';
import { loadFigures } from '../src/render/figure';
import type { BuildingsData } from '../src/sim/build';
import type { ClockData } from '../src/sim/clock';
import type { CombatData } from '../src/sim/combat';
import { Grid } from '../src/sim/grid';
import type { ResourcesData } from '../src/sim/produce';
import { Sim, type SimData } from '../src/sim/sim';
import { type UnlocksData, loadUnlocks } from '../src/sim/unlocks';
import type { WavesData } from '../src/sim/waves';

const unlocks = unlocksJson as unknown as UnlocksData;
const figs = loadFigures(figuresJson);
const speeds = figs.variants.map((v) => ({ walk: v.gait.walkSpeed, runs: v.name === 'runner', runRatio: v.gait.runRatio }));
const simData = (u: UnlocksData | undefined = unlocks): SimData => ({
  buildings: buildingsJson as BuildingsData,
  resources: resourcesJson as unknown as ResourcesData,
  clock: clockJson as ClockData,
  waves: wavesJson as unknown as WavesData,
  // Harmless, shooter-free night: these tests are about the build list, not defence.
  combat: {
    ...(combatJson as CombatData),
    shooters: {},
    zombies: { ...(combatJson as CombatData).zombies, damagePerSecond: (combatJson as CombatData).zombies.damagePerSecond.map(() => 0) },
  },
  unlocks: u,
  speeds,
});
const fresh = (u?: UnlocksData) => new Sim(Grid.fromData(map01), simData(u), 7);
const CYCLE = Math.round(((clockJson as ClockData).dayLength + (clockJson as ClockData).nightLength) * 20);

test('data validates and rejects nonsense', () => {
  loadUnlocks(unlocks);
  assert.throws(() => loadUnlocks({ ...unlocks, start: ['sawmill'] }), /headquarters/);
  assert.throws(() => loadUnlocks({ ...unlocks, research: ['wall'] }), /listed twice/);
  assert.throws(() => loadUnlocks({ ...unlocks, dawn: { ...unlocks.dawn, x: ['a'] } }), /dawn key/);
  assert.throws(() => loadUnlocks({ ...unlocks, dawn: { '0': ['a'] } }), /dawn key/);
});

test('every building in buildings.json is named exactly once in unlocks.json', () => {
  const named = [...unlocks.start, ...Object.values(unlocks.dawn).flat(), ...unlocks.research];
  for (const b of (buildingsJson as BuildingsData).buildings) {
    assert.equal(named.filter((id) => id === b.id).length, 1, `${b.id} is named once`);
  }
});

test('at the start only the Forager, Sawmill and Headquarters are open', () => {
  const sim = fresh();
  const w = sim.world;
  const hq = w.headquarters;
  assert.deepEqual([...sim.unlocks.unlocked].sort(), ['foragers_hut', 'headquarters', 'sawmill']);
  assert.equal(w.check('wall', hq.cx + 4, hq.cy), 'locked');
  assert.equal(w.check('watchtower', hq.cx + 4, hq.cy), 'locked');
  assert.equal(w.check('scavenging_post', hq.cx + 4, hq.cy), 'locked');
  assert.equal(w.check('storage_shed', hq.cx + 4, hq.cy), 'locked');
  assert.equal(w.check('sawmill', hq.cx + 4, hq.cy), null);
  assert.equal(w.check('foragers_hut', hq.cx + 4, hq.cy), null);
  assert.equal(w.placeLine('wall', [[hq.cx + 4, hq.cy]]), 0, 'a locked wall line places nothing');
  assert.equal(sim.unlocks.lockLabel('wall'), 'Dawn 1');
  assert.equal(sim.unlocks.lockLabel('watchtower'), 'Dawn 2');
  assert.equal(sim.unlocks.lockLabel('storage_shed'), 'Dawn 3');
  assert.equal(sim.unlocks.lockLabel('sawmill'), null);
});

test('each dawn unlocks its list, and the banner records it', () => {
  const sim = fresh();
  const hq = sim.world.headquarters;
  const open = (id: string) => sim.world.check(id, hq.cx + 4, hq.cy) !== 'locked';
  const notice = () => sim.unlocks.notice;
  assert.equal(notice(), null);
  sim.runTicks(CYCLE - 1);
  assert.ok(!open('wall'), 'still locked in the last tick of night 1');
  sim.runTicks(1); // dawn 1
  assert.ok(open('wall') && open('scavenging_post'));
  assert.ok(!open('watchtower'));
  assert.deepEqual(notice(), { dawn: 1, ids: ['wall', 'scavenging_post'], tick: CYCLE });
  assert.equal(sim.unlocks.lockLabel('wall'), null);
  sim.runTicks(CYCLE); // dawn 2
  assert.ok(open('watchtower'));
  assert.ok(!open('storage_shed'));
  assert.equal(notice()!.dawn, 2);
  sim.runTicks(CYCLE); // dawn 3
  assert.ok(open('storage_shed'));
  assert.equal(notice()!.dawn, 3);
  sim.runTicks(CYCLE); // dawn 4: the Workshop is not built yet (R14), the unlock is still recorded
  assert.ok(sim.unlocks.has('workshop'));
  assert.deepEqual(notice()!.ids, ['workshop']);
});

test('research unlocks arrive through unlock() and bump the version', () => {
  const sim = fresh();
  const v = sim.unlocks.version;
  assert.equal(sim.unlocks.lockLabel('spike_trap'), 'Research');
  assert.ok(!sim.unlocks.has('spike_trap'));
  sim.unlocks.unlock('spike_trap');
  assert.ok(sim.unlocks.has('spike_trap'));
  assert.equal(sim.unlocks.version, v + 1);
  sim.unlocks.unlock('spike_trap');
  assert.equal(sim.unlocks.version, v + 1, 'unlocking twice changes nothing');
});

test('without unlock data everything is open', () => {
  const sim = new Sim(Grid.fromData(map01), { ...simData(), unlocks: undefined }, 7);
  const hq = sim.world.headquarters;
  assert.notEqual(sim.world.check('watchtower', hq.cx + 4, hq.cy), 'locked');
  assert.ok(sim.unlocks.has('anything'));
});
