// H9 (DESIGN §28 *Morale*, *Sick and Bitten*, *Winter*): the morale meter and what moves it, cold and hunger making
// townsfolk sick, the infirmary's beds and medicine, deaths and leaving, and morale 0 losing the hut.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import data from '../src/data/morale.json';
import { type Building, complete, placeSite, setWorkers } from '../src/sim/build';
import { DAY_TICKS, LIGHT_TICKS } from '../src/sim/clock';
import { type HutState, createHut, stepHut } from '../src/sim/hut';
import { addMorale, lostToMorale, sickCount } from '../src/sim/morale';
import { workRate } from '../src/sim/town';

const SOUTH: [number, number] = [62, 67];
const EAST: [number, number] = [70, 64];

function hut(): HutState {
  const s = createHut();
  s.stock.wood = 60;
  s.scrap = 20;
  s.food = 200;
  return s;
}

function built(s: HutState, type: string, at: [number, number]): Building {
  const id = placeSite(s, type, ...at);
  assert.match(id, /^b\d+$/, `${type} at ${at}: ${id}`);
  const b = s.camp.buildings.find((x) => x.id === id)!;
  complete(s, b);
  return b;
}

/** Steps to the next dusk (supper and the night's wood) or the next dawn (the night settled, breakfast). */
function to(s: HutState, turn: 'dusk' | 'dawn'): void {
  const day = Math.floor(s.tick / DAY_TICKS) * DAY_TICKS;
  let at = turn === 'dusk' ? day + LIGHT_TICKS : day + DAY_TICKS;
  if (at <= s.tick) at += DAY_TICKS;
  s.tick = at - 1;
  stepHut(s);
  assert.equal(s.tick, at);
}

const night = (s: HutState): void => {
  to(s, 'dusk');
  to(s, 'dawn');
};

/** Makes townsperson `i` sick, as from a cold night, on the tick before now. */
function makeSick(s: HutState, i: number): void {
  s.town.people[i]!.sick = { since: s.tick - 1, cause: 'cold', bedDays: 0, untreated: 0, medicine: false };
}

test('no wood on a cold night: everyone sleeps cold, morale drops, and half the cold townsfolk fall sick', () => {
  const fresh = hut();
  const before = fresh.morale;
  fresh.stock.wood = 0;
  to(fresh, 'dusk');
  assert.ok(fresh.town.people.every((p) => p.cold), 'every townsperson slept cold');
  const atDusk = fresh.morale;
  to(fresh, 'dawn');
  const people = fresh.town.people.length + fresh.survivors.length;
  assert.equal(sickCount(fresh), Math.ceil(fresh.town.people.length * data.sick.coldShare));
  assert.equal(fresh.care.last!.fellSick, 2);
  // the night: each cold sleeper and each sick person; breakfast then lifts it back by one (everyone fed)
  const expected = atDusk + people * data.night.coldEach + 2 * data.sickEach + data.meal.fed;
  assert.equal(fresh.morale, expected, `morale ${fresh.morale}, expected ${expected}`);
  assert.ok(fresh.morale < before);
});

test('a warm night with a lit fire pit and everyone fed lifts morale', () => {
  const s = hut();
  built(s, 'fire_pit', EAST);
  const start = s.morale;
  night(s);
  assert.equal(sickCount(s), 0);
  assert.equal(s.morale, start + 2 * data.meal.fed + data.night.pitLit);
});

test('a staffed cookhouse lifts morale at each meal', () => {
  const s = hut();
  const cook = built(s, 'cookhouse', EAST);
  setWorkers(s, cook.id, 1);
  const start = s.morale;
  night(s);
  assert.equal(s.morale, start + 2 * (data.meal.fed + data.meal.cooked));
});

test('each hungry person lowers morale; two days without food makes a townsperson sick', () => {
  const s = hut();
  s.food = 0;
  const start = s.morale;
  to(s, 'dusk');
  const people = s.town.people.length + s.survivors.length;
  assert.equal(s.morale, start + people * data.meal.hungryEach);
  for (let i = 1; i < data.sick.hungerMeals; i++) to(s, i % 2 === 1 ? 'dawn' : 'dusk');
  assert.ok(s.town.people.every((p) => p.missed >= data.sick.hungerMeals));
  assert.ok(s.town.people.every((p) => p.sick?.cause === 'hunger' || p.sick?.cause === 'cold'), 'all four are sick');
});

test('the sick do not work and stay home; low morale slows everyone else', () => {
  const s = hut();
  const p = s.town.people[0]!;
  assert.equal(workRate(p, 100), 1);
  assert.equal(workRate(p, data.low.below - 1), data.low.work);
  p.missed = 1;
  assert.equal(workRate(p, data.low.below - 1), 0.5 * data.low.work);
  p.missed = 0;
  makeSick(s, 0);
  assert.equal(workRate(p, 100), 0);
  const lodge = built(s, 'hunting_lodge', SOUTH);
  setWorkers(s, lodge.id, 2);
  assert.ok(!lodge.workers.includes(p.id), 'the sick are not given a post');
  p.post = lodge.id; // one who was working when they fell sick keeps the post
  lodge.workers.push(p.id);
  for (let i = 0; i < 400; i++) stepHut(s); // well into the working day
  assert.equal(p.task, 'home');
  assert.deepEqual([p.x, p.y], p.home);
  assert.ok(lodge.workers.slice(0, 2).every((id) => s.town.people.find((q) => q.id === id)!.task === 'work'), 'the two well workers are at the lodge');
});

test('in a staffed infirmary bed the sick are well after two dawns, or one with a medicine', () => {
  const s = hut();
  s.stock.medicine = 0;
  const inf = built(s, 'infirmary', SOUTH);
  setWorkers(s, inf.id, 1);
  makeSick(s, 3);
  stepHut(s);
  const p = s.town.people[3]!;
  assert.ok(p.bed, 'a bed in the infirmary');
  for (let i = 0; i < 300; i++) stepHut(s);
  assert.deepEqual([p.x, p.y], p.bed, 'resting at the infirmary');
  night(s);
  assert.ok(p.sick, 'still sick after one dawn without medicine');
  night(s);
  assert.equal(p.sick, null, 'well after two');
  assert.equal(p.bed, null);

  const m = hut();
  m.stock.medicine = 1;
  setWorkers(m, built(m, 'infirmary', SOUTH).id, 1);
  makeSick(m, 3);
  stepHut(m);
  to(m, 'dawn');
  assert.equal(m.town.people[3]!.sick, null, 'well after one dawn');
  assert.equal(m.stock.medicine, 0, 'the medicine was used');
  assert.equal(m.care.last!.medicine, 1);
});

test('an infirmary with no worker takes no one', () => {
  const s = hut();
  built(s, 'infirmary', SOUTH);
  makeSick(s, 0);
  stepHut(s);
  assert.equal(s.town.people[0]!.bed, null);
});

test('untreated, a sick townsperson dies on the third dawn: gone from the town and the work, morale falls', () => {
  const s = hut();
  const lodge = built(s, 'hunting_lodge', SOUTH);
  setWorkers(s, lodge.id, 2);
  const id = lodge.workers[0]!;
  const i = s.town.people.findIndex((p) => p.id === id);
  makeSick(s, i);
  to(s, 'dawn');
  to(s, 'dawn');
  assert.ok(s.town.people.some((p) => p.id === id));
  const before = s.morale;
  to(s, 'dawn');
  assert.ok(!s.town.people.some((p) => p.id === id), 'died');
  assert.equal(s.town.people.length, 3);
  assert.ok(!lodge.workers.includes(id));
  assert.equal(s.care.last!.died, 1);
  assert.ok(s.morale <= before + data.death + 2, `morale ${before} -> ${s.morale}`);
});

test('with morale low, a well townsperson leaves in the night', () => {
  const s = hut();
  s.morale = data.leave.below - 5; // supper lifts it by one first
  const last = s.town.people.at(-1)!.id;
  night(s);
  assert.equal(s.town.people.length, 3);
  assert.ok(!s.town.people.some((p) => p.id === last), 'the last to arrive left');
  assert.equal(s.care.last!.left, 1);
});

test('morale 0 loses the hut', () => {
  const s = hut();
  addMorale(s, -1000, s.tick);
  assert.equal(s.morale, 0);
  assert.equal(s.status, 'failed');
  assert.ok(lostToMorale(s));
  const t = s.tick;
  stepHut(s);
  assert.equal(s.tick, t, 'frozen');

  const h = hut();
  h.food = 0;
  h.morale = 5;
  to(h, 'dusk'); // nine go hungry
  assert.equal(h.morale, 0);
  assert.equal(h.status, 'failed');
});

test('morale stays within 0 and the max', () => {
  const s = hut();
  addMorale(s, 1000, 0);
  assert.equal(s.morale, data.max);
});
