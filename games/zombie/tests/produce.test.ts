// H8 (DESIGN §28 *Resources*, *Food*, *Winter*): what the hut's buildings make, the meals at dawn and dusk, hunger,
// and the wood the homes and fire pits burn at night.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import buildings from '../src/data/buildings.json';
import upkeep from '../src/data/upkeep.json';
import { type Building, TYPES, complete, placeSite, setWorkers } from '../src/sim/build';
import { DAY_TICKS, LIGHT_TICKS, WORK_TICKS } from '../src/sim/clock';
import { FLOOR, TREE, getTile } from '../src/sim/grid';
import { HUT_SPEC, type HutState, createHut, stepHut } from '../src/sim/hut';
import { capsOf, nextTree } from '../src/sim/produce';
import { amount } from '../src/sim/stock';
import { workRate } from '../src/sim/town';
import { cookFor, homeBurn, hungryCount, mealCost, serveMeal, upkeepAt } from '../src/sim/upkeep';

/** Clear spots inside the buildable area round Ray's hut (2 x 2 and 3 x 3 fit). */
const EAST: [number, number] = [70, 64];
const SOUTH: [number, number] = [62, 67];

function hut(): HutState {
  const s = createHut();
  s.stock.wood = 60;
  s.scrap = 20;
  return s;
}

/** Places a building and finishes it at once. */
function built(s: HutState, type: string, at: [number, number]): Building {
  const id = placeSite(s, type, ...at);
  assert.match(id, /^b\d+$/, `${type} at ${at}: ${id}`);
  const b = s.camp.buildings.find((x) => x.id === id)!;
  complete(s, b);
  return b;
}

const run = (s: HutState, n: number): void => {
  for (let i = 0; i < n; i++) stepHut(s);
};

/** Everyone who eats: the townsfolk and the named. */
const eaters = (s: HutState): number => s.town.people.length + s.survivors.length;

test('one day for a fixed town: the lodge and woodcutters make their share, two meals and a night\'s wood go', () => {
  const s = hut();
  const lodge = built(s, 'hunting_lodge', SOUTH);
  const camp = built(s, 'woodcutter', EAST);
  setWorkers(s, lodge.id, 2);
  setWorkers(s, camp.id, 2);
  const food = amount(s, 'food');
  const wood = amount(s, 'wood');
  const trees = s.camp.felled.length;
  run(s, DAY_TICKS); // through dusk (supper, the night's wood) to the first tick of day 17 (breakfast)
  const people = eaters(s);
  assert.equal(people, 9, 'four townsfolk and the five named');
  const work = (WORK_TICKS / 10 - 20) * 2; // two workers from dawn to dusk, less the walk out
  const madeFood = amount(s, 'food') - food + 2 * people * upkeep.perMeal;
  const lodgeDay = Math.floor(work / TYPES.hunting_lodge!.everySec!);
  assert.ok(madeFood >= lodgeDay - 1 && madeFood <= lodgeDay + 1, `the lodge made ${madeFood} food (about ${lodgeDay})`);
  const burned = homeBurn(LIGHT_TICKS); // only Ray's hut is lived in
  const madeWood = amount(s, 'wood') - wood + burned;
  const cutDay = Math.floor(work / TYPES.woodcutter!.everySec!);
  assert.ok(madeWood >= cutDay - 1 && madeWood <= cutDay + 1, `the woodcutters cut ${madeWood} wood (about ${cutDay})`);
  assert.equal(s.camp.felled.length - trees, Math.floor(madeWood / TYPES.woodcutter!.fells!), 'a tree for every few wood');
  assert.equal(hungryCount(s), 0);
  assert.equal(s.upkeep.last?.kind, 'dawn');
});

test('short of food, the townsfolk eat first; the unfed are hungry, work at half speed, and eat again when there is food', () => {
  const s = hut();
  s.food = 5;
  serveMeal(s, 'dusk', LIGHT_TICKS);
  assert.equal(s.food, 0);
  assert.ok(s.town.people.every((p) => p.missed === 0), 'all four townsfolk ate');
  assert.equal(Object.values(s.upkeep.named).filter((u) => u.missed > 0).length, 4, 'one named ate, four did not');
  serveMeal(s, 'dawn', DAY_TICKS);
  assert.equal(hungryCount(s), 9);
  assert.ok(s.town.people.every((p) => p.missed === 1 && workRate(p) === upkeep.hungryWork));
  assert.equal(Object.values(s.upkeep.named).filter((u) => u.missed === 2).length, 4, 'two meals missed in a row');
  s.food = 30;
  serveMeal(s, 'dusk', DAY_TICKS + LIGHT_TICKS);
  assert.equal(hungryCount(s), 0);
  assert.ok(s.town.people.every((p) => workRate(p) === 1));
});

test('hungry builders build at half speed', () => {
  const ticksFor = (hungry: boolean): number => {
    const s = hut();
    const id = placeSite(s, 'tent', ...EAST) as string;
    s.camp.builders.push(s.town.people[0]!.id);
    s.town.people[0]!.post = 'builder';
    if (hungry) s.town.people[0]!.missed = 1;
    for (let t = 1; t < LIGHT_TICKS; t++) {
      stepHut(s);
      if (s.camp.buildings.find((b) => b.id === id)!.done) return t;
    }
    return Infinity;
  };
  const fed = ticksFor(false);
  const hungry = ticksFor(true);
  const work = TYPES.tent!.work * 10;
  assert.ok(hungry - fed >= work * 0.9, `hungry ${hungry} vs fed ${fed}`);
});

test('a staffed cookhouse makes the food go further', () => {
  assert.equal(mealCost(9, 0), 9);
  assert.equal(mealCost(9, 8), Math.ceil(8 * upkeep.cookedCost) + 1);
  const s = hut();
  const c = built(s, 'cookhouse', EAST);
  assert.equal(cookFor(s), 0, 'no cook, no cooked meals');
  setWorkers(s, c.id, 1);
  assert.equal(cookFor(s), TYPES.cookhouse!.serves);
  const food = s.food;
  const r = serveMeal(s, 'dawn', DAY_TICKS);
  assert.equal(r.fed, 9);
  assert.equal(r.cooked, 8);
  assert.equal(food - s.food, mealCost(9, 8));
});

test('storehouses raise the caps; a full store stops the work until there is room', () => {
  const s = hut();
  const base = HUT_SPEC.caps;
  built(s, 'storehouse', SOUTH);
  const caps = capsOf(s.camp, base);
  assert.equal(caps.food, base.food + buildings.types.storehouse.caps.food);
  assert.equal(caps.medicine, base.medicine + buildings.types.storehouse.caps.medicine);
  const t = createHut();
  const lodge = built(t, 'hunting_lodge', SOUTH);
  setWorkers(t, lodge.id, 2);
  t.food = base.food;
  run(t, LIGHT_TICKS - 1); // a whole day's work, stopping before supper
  assert.equal(t.food, base.food, 'nothing past the cap');
  assert.ok(lodge.output >= TYPES.hunting_lodge!.everySec! * 10, 'the work is done and waits');
});

test('woodcutters fell the tree nearest the camp\'s middle and the buildable area grows', () => {
  const s = hut();
  const tree = nextTree(s)!;
  assert.equal(getTile(s.grid, ...tree), TREE);
  const camp = built(s, 'woodcutter', EAST);
  setWorkers(s, camp.id, 3);
  const r = s.camp.area.r;
  run(s, LIGHT_TICKS - 1);
  assert.ok(s.camp.felled.length >= 3, `${s.camp.felled.length} felled`);
  assert.deepEqual(s.camp.felled[0], tree);
  for (const [x, y] of s.camp.felled) assert.equal(getTile(s.grid, x, y), FLOOR);
  assert.equal(s.camp.area.r, Math.min(buildings.area.max, r + s.camp.felled.length * buildings.area.growPerTree));
});

test('the workshop turns wood into the pooled arrows, and stops without wood', () => {
  const s = hut();
  const w = built(s, 'workshop', EAST);
  setWorkers(s, w.id, 2);
  const wood = amount(s, 'wood');
  run(s, LIGHT_TICKS - 1);
  const t = TYPES.workshop!;
  assert.ok(s.arrows > 0);
  assert.equal(s.arrows / t.makes!.arrows!, wood - amount(s, 'wood'), 'one wood for each batch');
  const arrows = s.arrows;
  s.stock.wood = 0;
  run(s, 200);
  assert.equal(s.arrows, arrows);
});

test('at dusk each lived-in home burns wood, more on colder nights; without wood its sleepers are cold and the fire pit goes out', () => {
  assert.equal(homeBurn(LIGHT_TICKS), upkeep.heat.perHome, 'day 16: 1 °C');
  const night30 = 14 * DAY_TICKS + LIGHT_TICKS;
  assert.equal(homeBurn(night30), upkeep.heat.perHome + Math.floor(14 / upkeep.heat.colderEvery), 'night 30: -14 °C');
  const s = hut();
  built(s, 'tent', EAST);
  const pit = built(s, 'fire_pit', [66, 69]);
  run(s, 1); // the tent takes two of the townsfolk
  assert.equal(s.town.people.filter((p) => p.housedIn).length, 2);
  s.stock.wood = 3;
  s.food = 50;
  const r = upkeepAt(s, 'dusk', LIGHT_TICKS);
  assert.equal(r.wood, 3, "Ray's hut is heated first, then the fire pit");
  assert.equal(r.coldHomes, 1);
  assert.equal(r.pitsOut, 0, 'the last wood lights the fire pit');
  assert.equal(pit.lit, true);
  for (const p of s.town.people) assert.equal(p.cold, p.housedIn !== null);
  assert.ok(Object.values(s.upkeep.named).every((u) => !u.cold));
  s.stock.wood = 0;
  const r2 = upkeepAt(s, 'dusk', DAY_TICKS + LIGHT_TICKS);
  assert.equal(r2.coldHomes, 2);
  assert.equal(r2.pitsOut, 1);
  assert.ok(Object.values(s.upkeep.named).every((u) => u.cold));
});
