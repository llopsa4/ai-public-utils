// H16 (DESIGN §28 *Sick and Bitten*, *People*): a survived bite may leave a townsperson Bitten; a Bitten turns into a
// zombie inside the camp a day later unless the infirmary finds the bite; newcomers join with a home or homeless, some
// with a hidden bite; the People panel shows only found bites; saves keep it all.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import data from '../src/data/bitten.json';
import moraleData from '../src/data/morale.json';
import { TURN_TICKS, addNewcomer, afterBite, foundBites, hiddenBite } from '../src/sim/bitten';
import { type Building, complete, placeSite, setWorkers } from '../src/sim/build';
import { type HutState, createHut, restoreHut, stepHut } from '../src/sim/hut';
import { townRows } from '../src/sim/people';

const SOUTH: [number, number] = [62, 67];
const EAST: [number, number] = [70, 64];

function hut(): HutState {
  const s = createHut({ quiet: true });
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

const run = (s: HutState, ticks: number): void => {
  for (let i = 0; i < ticks; i++) stepHut(s);
};

test('a survived bite makes a townsperson Bitten about `chance` of the time, a dead one never', () => {
  const s = hut();
  const p = s.town.people[0]!;
  let bitten = 0;
  for (let i = 0; i < 1000; i++) {
    p.bitten = null;
    afterBite(s, p);
    if (p.bitten) bitten++;
  }
  assert.ok(Math.abs(bitten / 1000 - data.chance) < 0.06, `${bitten} of 1000`);
  p.bitten = null;
  p.hp = 0;
  for (let i = 0; i < 50; i++) afterBite(s, p);
  assert.equal(p.bitten, null);
});

test('a hidden bite turns into a zombie where they stand a day later, costing morale as a death', () => {
  const s = hut();
  const p = s.town.people[1]!;
  p.bitten = { since: s.tick, found: false };
  const due = s.tick + TURN_TICKS;
  run(s, TURN_TICKS - 1);
  assert.ok(s.town.people.some((x) => x.id === p.id), 'still there just before the day is up');
  const morale = s.morale;
  run(s, 1);
  assert.equal(s.tick, due);
  assert.ok(!s.town.people.some((x) => x.id === p.id), 'gone');
  const z = s.enemies.find((e) => e.id === `x${p.id}`);
  assert.ok(z && z.side === 'zombie' && z.hp > 0, 'a zombie in their place');
  assert.ok(Math.hypot(z.x - p.x, z.y - p.y) < 2, 'where they stood');
  assert.ok(s.events.some((e) => e.kind === 'turned' && e.tick === due));
  assert.equal(s.care.last?.turned, 1);
  assert.ok(s.morale <= morale + moraleData.death + 2, `morale ${morale} -> ${s.morale}`);
});

test('a Bitten the infirmary beds has the bite found, and a found bite never turns', () => {
  const s = hut();
  const inf = built(s, 'infirmary', SOUTH);
  setWorkers(s, inf.id, 1);
  const p = s.town.people.find((x) => !inf.workers.includes(x.id))!;
  p.bitten = { since: s.tick, found: false };
  p.sick = { since: s.tick, cause: 'cold', bedDays: 0, untreated: 0, medicine: false };
  run(s, 2);
  assert.ok(p.bed, 'in a bed');
  assert.equal(p.bitten.found, true);
  assert.equal(hiddenBite(p), false);
  p.sick = null;
  run(s, TURN_TICKS + 10);
  assert.ok(s.town.people.some((x) => x.id === p.id), 'still a townsperson');
  assert.ok(!s.enemies.some((e) => e.id === `x${p.id}`));
});

test('a Bitten with no infirmary bed is not found (sick at home)', () => {
  const s = hut();
  const p = s.town.people[0]!;
  p.bitten = { since: s.tick, found: false };
  p.sick = { since: s.tick, cause: 'cold', bedDays: 0, untreated: 0, medicine: false };
  run(s, 5);
  assert.equal(p.bed, null);
  assert.equal(p.bitten.found, false);
});

test('a newcomer joins homeless (Ray\'s hut), or takes a free housing bed', () => {
  const s = hut();
  const n = s.town.people.length;
  const a = addNewcomer(s);
  assert.equal(s.town.people.length, n + 1);
  assert.equal(a.bitten, null);
  assert.equal(a.post, null);
  run(s, 2);
  assert.equal(a.housedIn, null, 'no housing yet: homeless');
  assert.deepEqual(a.home, a.hutHome);
  const tent = built(s, 'tent', EAST);
  run(s, 2);
  assert.ok(s.town.people.some((p) => p.housedIn === tent.id), 'the tent sleeps someone');
  const b = addNewcomer(s);
  assert.notEqual(a.id, b.id);
  run(s, 2);
  const housed = s.town.people.filter((p) => p.housedIn === tent.id).length;
  assert.equal(housed, 2, 'the tent is full');
});

test('a newcomer with a hidden bite turns a day after arriving; one checked at the gate is found at once', () => {
  const s = hut();
  const hidden = addNewcomer(s, { bitten: true });
  const checked = addNewcomer(s, { bitten: true, found: true });
  assert.equal(hiddenBite(hidden), true);
  assert.equal(hiddenBite(checked), false);
  run(s, TURN_TICKS);
  assert.ok(!s.town.people.some((p) => p.id === hidden.id), 'the hidden one turned');
  assert.ok(s.town.people.some((p) => p.id === checked.id), 'the checked one stays');
});

test('the People panel shows found bites only', () => {
  const s = hut();
  const [a, b] = s.town.people;
  a!.bitten = { since: 0, found: false };
  assert.ok(!townRows(s).some((r) => r.health.includes('bite')), 'a hidden bite is not shown');
  b!.bitten = { since: 0, found: true };
  assert.equal(foundBites(s), 1);
  const row = townRows(s).find((r) => r.health.includes('bite found'));
  assert.equal(row?.n, 1);
});

test('a save keeps bites (hidden and found) and newcomers; a save from before bites still loads', () => {
  const s = hut();
  s.town.people[0]!.bitten = { since: 0, found: false };
  addNewcomer(s, { bitten: true, found: true });
  const copy = restoreHut(JSON.parse(JSON.stringify(s)));
  assert.ok(copy);
  assert.equal(JSON.stringify(copy), JSON.stringify(s));
  const old = JSON.parse(JSON.stringify(createHut({ quiet: true })));
  for (const p of old.town.people) delete p.bitten;
  const loaded = restoreHut(old);
  assert.ok(loaded);
  assert.ok(loaded.town.people.every((p) => p.bitten === null));
});
