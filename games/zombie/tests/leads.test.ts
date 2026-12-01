// H10 (DESIGN §28 *Leads*, *Screen*): the named survivors' camp leads and the People panel's rows.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { type Building, TYPES, complete, costOf, demolish, placeSite, refundOf, setBuilders, setWorkers, stepBuild } from '../src/sim/build';
import { type HutState, createHut } from '../src/sim/hut';
import { assignLead, candidateFor, leadBonus, removeLead } from '../src/sim/leads';
import { namedRows, townRows } from '../src/sim/people';
import { stepProduce } from '../src/sim/produce';
import { amount } from '../src/sim/stock';

const CAPS = { food: 500, wood: 500, scrap: 500, ammo: 500, medicine: 50 };
const EAST: [number, number] = [70, 64];
const SOUTH: [number, number] = [62, 67];

function hut(): HutState {
  const s = createHut();
  s.stock.wood = 60;
  s.scrap = 20;
  return s;
}

function built(s: HutState, type: string, at: [number, number]): Building {
  const id = placeSite(s, type, ...at);
  assert.match(id, /^b\d+$/, `${type} at ${at}: ${id}`);
  const b = s.camp.buildings.find((x) => x.id === id)!;
  complete(s, b);
  return b;
}

/** Puts a building's workers at their work spots without walking them there. */
function atPost(s: HutState): void {
  stepBuild(s);
  for (const p of s.town.people) {
    if (!p.job) continue;
    [p.x, p.y] = p.job;
    p.task = 'work';
  }
}

/** The food (or arrows) a staffed building makes in `ticks` ticks. */
function made(type: string, what: 'food' | 'arrows', lead: boolean, away = false): number {
  const s = hut();
  const b = built(s, type, SOUTH);
  setWorkers(s, b.id, 2);
  atPost(s);
  if (lead) assert.ok(assignLead(s, b.id));
  if (away) s.survivors.find((u) => s.camp.leads[u.id] === b.id)!.x = 2;
  s.food = 0;
  s.stock.wood = 100;
  s.stock.caps = { ...CAPS };
  for (let i = 0; i < 12000; i++) stepProduce(s, CAPS);
  return what === 'food' ? amount(s, 'food') : s.arrows;
}

test('Ray leading the lodge raises its food; a lead away gives none', () => {
  const plain = made('hunting_lodge', 'food', false);
  const led = made('hunting_lodge', 'food', true);
  assert.ok(Math.abs(led - plain * 1.5) <= 1, `${led} led, ${plain} plain`);
  assert.equal(made('hunting_lodge', 'food', true, true), plain);
});

test('June leading the workshop gets more arrows from each wood', () => {
  const plain = made('workshop', 'arrows', false);
  const led = made('workshop', 'arrows', true);
  assert.equal(led * 4, plain * 6);
});

test('only the fitting survivor leads a finished post, and a badly wounded one gives nothing', () => {
  const s = hut();
  const site = placeSite(s, 'hunting_lodge', ...SOUTH);
  assert.equal(candidateFor(s, site), undefined, 'not a site');
  complete(s, s.camp.buildings[0]!);
  assert.equal(candidateFor(s, site)?.kind, 'hunter');
  assert.equal(candidateFor(s, built(s, 'garden', EAST).id), undefined);
  const ray = assignLead(s, site)!;
  assert.ok(leadBonus(s, site));
  ray.hp = 0;
  assert.equal(leadBonus(s, site), null);
  assert.equal(namedRows(s).find((r) => r.name === 'Ray')!.health, 'Badly wounded, carried in at dawn');
});

test('a second lodge takes Ray over; removing and demolishing clear the post', () => {
  const s = hut();
  const a = built(s, 'hunting_lodge', SOUTH);
  const b = built(s, 'hunting_lodge', EAST);
  assignLead(s, a.id);
  assignLead(s, b.id);
  assert.equal(leadBonus(s, a.id), null);
  assert.ok(leadBonus(s, b.id));
  removeLead(s, b.id);
  assert.deepEqual(s.camp.leads, {});
  assignLead(s, b.id);
  demolish(s, b.id);
  assert.deepEqual(s.camp.leads, {});
});

test('Theo leading the builders: cheaper sites, refunds of what was paid, faster work', () => {
  const s = hut();
  assignLead(s, 'builders');
  assert.deepEqual(costOf(s, 'hunting_lodge'), { wood: Math.ceil(TYPES.hunting_lodge!.cost.wood! * 0.8), scrap: 0 });
  const wood = amount(s, 'wood');
  const id = placeSite(s, 'hunting_lodge', ...SOUTH);
  const paid = wood - amount(s, 'wood');
  assert.equal(paid, 12);
  const site = s.camp.buildings.find((x) => x.id === id)!;
  removeLead(s, 'builders');
  assert.equal(refundOf(site).wood, paid, 'cancelling gives back no more than was paid');
  setBuilders(s, 1);
  atPost(s);
  const before = site.progress;
  stepBuild(s);
  const plain = site.progress - before;
  assignLead(s, 'builders');
  const mid = site.progress;
  stepBuild(s);
  assert.equal(site.progress - mid, plain * 1.25);
});

test('the People rows: each named with their job, the townsfolk counted by job and health', () => {
  const s = hut();
  const lodge = built(s, 'hunting_lodge', SOUTH);
  setWorkers(s, lodge.id, 2);
  setBuilders(s, 1);
  assignLead(s, lodge.id);
  assert.deepEqual(
    namedRows(s).map((r) => r.name),
    ['Cass', 'Eli', 'Ray', 'June', 'Theo'],
  );
  assert.equal(namedRows(s)[2]!.job, 'Head hunter, hunting lodge');
  assert.equal(namedRows(s)[1]!.job, 'Scout (waits for the map board)');
  assert.deepEqual(
    townRows(s).map((r) => `${r.n} ${r.job} ${r.health}`),
    ['1 Builder Well', '2 Hunting lodge Well', '1 Idle Well'],
  );
  s.town.people[0]!.missed = 1;
  s.town.people[0]!.cold = true;
  assert.ok(townRows(s).some((r) => r.health === 'Well, hungry, cold'));
});
