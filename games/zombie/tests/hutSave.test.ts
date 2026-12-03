// H12 (DESIGN §28 *Saves*, *Difficulty*): the dawn save and save and quit round-trip exactly, and Easy / Normal / Hard
// scale the wave, the food and wood per person, the morale lost and the wound recovery, and nothing else.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import data from '../src/data/defense.json';
import { cloneBase } from '../src/sim/base';
import { complete, placeSite, setBuilders, setGuards, setWorkers } from '../src/sim/build';
import { type Campaign, type StorageLike, loadCampaign, newCampaign, saveCampaign, withCheckpoint, withResume } from '../src/sim/campaign';
import { DAY_TICKS, LIGHT_TICKS } from '../src/sim/clock';
import { waveSize } from '../src/sim/defense';
import { EVENTS } from '../src/sim/events';
import type { Difficulty } from '../src/sim/difficulty';
import { type HutState, createHut, restoreHut, stepHut } from '../src/sim/hut';
import { addMorale } from '../src/sim/morale';
import { homeBurn, mealCost, serveMeal } from '../src/sim/upkeep';

const LEVELS: readonly Difficulty[] = ['easy', 'normal', 'hard'];

const run = (s: HutState, n: number): void => {
  for (let i = 0; i < n; i++) stepHut(s);
};

function fakeStorage(): StorageLike {
  const data = new Map<string, string>();
  return { getItem: (k) => data.get(k) ?? null, setItem: (k, v) => void data.set(k, v), removeItem: (k) => void data.delete(k) };
}

/** A hut with something going on: a site, a woodcutter, a guard, roamers about, past the first dawn. */
function busyHut(): HutState {
  const s = createHut({ scrap: 20, ammo: 6 });
  s.stock.wood = 200;
  const id = placeSite(s, 'woodcutter', 52, 66);
  assert.match(id, /^b/);
  complete(s, s.camp.buildings[0]!);
  setWorkers(s, id, 1);
  assert.match(placeSite(s, 'tent', 72, 66), /^b/);
  setBuilders(s, 1);
  setGuards(s, 1);
  s.arrows = 12;
  run(s, DAY_TICKS + 1234);
  assert.equal(s.status, 'playing');
  return s;
}

const hutSlot = (): Campaign => ({ ...newCampaign(), stage: 'hut', scrap: 20, ammo: 6, cassGun: true });

test('the dawn save and save and quit round-trip through the slot and play on exactly as the original', () => {
  const s = busyHut();
  const storage = fakeStorage();
  saveCampaign(storage, withResume(withCheckpoint(hutSlot(), cloneBase(s)), cloneBase(s)));
  const back = loadCampaign(storage)!;
  for (const loaded of [back.checkpoint, back.resume]) {
    assert.ok(loaded, 'loaded');
    assert.equal(JSON.stringify(loaded), JSON.stringify(s));
  }
  const copy = back.resume as HutState;
  run(s, 2000);
  run(copy, 2000);
  assert.equal(JSON.stringify(copy), JSON.stringify(s));
});

/** No event pauses these long runs (tests/events.test.ts). */
const eventless = (s: HutState): HutState => {
  s.incidents.seen = EVENTS.filter((e) => e.pool).map((e) => e.id);
  return s;
};

test('a wave night saved mid-fight plays on the same', () => {
  const s = eventless(createHut());
  s.food = 500;
  s.stock.wood = 500;
  s.arrows = 100;
  setGuards(s, 4);
  run(s, 3 * DAY_TICKS + LIGHT_TICKS + 400);
  assert.ok(s.defense.wave && s.defense.wave.spawned > 0, 'the herd is entering');
  const copy = restoreHut(JSON.parse(JSON.stringify(s)));
  assert.ok(copy);
  run(s, 600);
  run(copy, 600);
  assert.equal(JSON.stringify(copy), JSON.stringify(s));
});

test('save and quit is spent once: without it Continue has the dawn save', () => {
  const s = createHut();
  const c = withResume(withCheckpoint(hutSlot(), cloneBase(s)), cloneBase(s));
  const spent = withResume(c, null);
  assert.equal(spent.resume, null);
  assert.ok(spent.checkpoint);
  assert.ok(c.resume, 'the old campaign is not changed');
});

test('a damaged hut save is dropped alone, and only the hut reads one', () => {
  const s = createHut();
  const storage = fakeStorage();
  const bad = { ...cloneBase(s), town: null } as unknown as HutState;
  saveCampaign(storage, withResume(withCheckpoint(hutSlot(), cloneBase(s)), bad));
  const back = loadCampaign(storage)!;
  assert.equal(back.stage, 'hut');
  assert.equal(back.resume, null);
  assert.ok(back.checkpoint);
  for (const raw of [null, 3, {}, { ...cloneBase(s), status: 'failed' }, { ...cloneBase(s), grid: { size: 64, tiles: [] } }]) assert.equal(restoreHut(raw), null);
  saveCampaign(storage, { ...hutSlot(), stage: 'base2', resume: cloneBase(s) });
  assert.equal(loadCampaign(storage)!.resume, null);
});

test('wave nights are ×0.7, ×1 and ×1.3, taken when the herd arrives', () => {
  assert.deepEqual(LEVELS.map((d) => waveSize(19, d)), [21, 30, 39]);
  assert.equal(waveSize(30, 'normal'), data.wave.sizes['30']);
  const s = eventless(createHut());
  s.food = 500;
  s.stock.wood = 500;
  run(s, 3 * DAY_TICKS + 100);
  assert.equal(s.defense.wave!.total, 30);
  s.difficulty = 'easy'; // Options can change any time
  run(s, LIGHT_TICKS + 400);
  assert.equal(s.defense.wave!.total, 21);
});

test('food and wood per person scale with the level; production does not', () => {
  assert.deepEqual([0.8, 1, 1.2].map((k) => mealCost(9, 0, k)), [8, 9, 11]);
  assert.deepEqual([0.7, 1, 1.3].map((k) => homeBurn(LIGHT_TICKS, k)), [1, 2, 3]);
  const ate = LEVELS.map((difficulty) => {
    const s = createHut({ difficulty, quiet: true });
    s.food = 50;
    serveMeal(s, 'dawn', DAY_TICKS);
    return 50 - s.food;
  });
  assert.deepEqual(ate, [8, 9, 11]);
});

test('morale losses scale and add up over small ones; gains do not scale', () => {
  const lost = LEVELS.map((difficulty) => {
    const s = createHut({ difficulty, quiet: true });
    for (let i = 0; i < 10; i++) addMorale(s, -1, i);
    return 70 - s.morale;
  });
  assert.deepEqual(lost, [7, 10, 13]);
  for (const difficulty of LEVELS) {
    const s = createHut({ difficulty, quiet: true });
    addMorale(s, 5, 0);
    assert.equal(s.morale, 75);
  }
});

test('a badly wounded survivor is up a day sooner on Easy and a day later on Hard', () => {
  const need = LEVELS.map((difficulty) => {
    const s = createHut({ difficulty, quiet: true });
    s.food = 500;
    s.stock.medicine = 0;
    s.survivors[0]!.hp = 0;
    run(s, DAY_TICKS);
    return s.defense.wounds[s.survivors[0]!.id]!.need;
  });
  assert.deepEqual(need, [data.wound.noBedDays - 1, data.wound.noBedDays, data.wound.noBedDays + 1]);
});
