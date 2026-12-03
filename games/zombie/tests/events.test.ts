// H18 (DESIGN §28 *Events*): one event a day from day 18 at a random daylight time, each once per campaign, follow-ups
// on their day, sure costs shown and paid, the camp standing still while one waits, and saves keeping it all.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { DAY_TICKS, WORK_TICKS, dayOf } from '../src/sim/clock';
import { EVENTS, canChoose, chooseIncident, costLine, eventById, incidentView, stepIncidents } from '../src/sim/events';
import { type HutState, createHut, restoreHut, stepHut } from '../src/sim/hut';

const dayStart = (day: number): number => (day - 16) * DAY_TICKS;

function hut(): HutState {
  const s = createHut({ quiet: true });
  s.food = 50;
  s.scrap = 20;
  s.ammo = 20;
  return s;
}

/** Runs the event clock alone through `day`, answering each event with `answer`; returns the ids that opened. */
function runDay(s: HutState, day: number, answer: (id: string) => number = (id) => (id === 'raider_scouts' ? 0 : eventById(id)!.choices.length - 1)): string[] {
  const opened: string[] = [];
  for (s.tick = dayStart(day); s.tick < dayStart(day + 1); s.tick++) {
    stepIncidents(s);
    const id = s.incidents.open;
    if (!id) continue;
    opened.push(id);
    assert.ok(s.tick - dayStart(day) < WORK_TICKS, 'in the working daylight');
    assert.notEqual(chooseIncident(s, answer(id)), null);
  }
  return opened;
}

test('no event on the guided days 16 and 17', () => {
  const s = hut();
  assert.deepEqual([...runDay(s, 16), ...runDay(s, 17)], []);
});

test('one event a day from day 18, each once per campaign, none once the pool is spent', () => {
  const s = hut();
  const pool = EVENTS.filter((e) => e.pool).length;
  const met: string[] = [];
  for (let day = 18; day < 18 + pool; day++) {
    const today = runDay(s, day); // choices with no follow-up
    assert.equal(today.length, 1, `day ${day}`);
    met.push(...today);
  }
  assert.equal(new Set(met).size, met.length, 'never twice');
  assert.deepEqual(runDay(s, 18 + pool), []);
});

test('a follow-up comes on its day, before the pool', () => {
  const s = hut();
  let day = 18;
  // meet the scouts (whatever day the draw brings them) and ignore them
  for (; !s.incidents.seen.includes('raider_scouts'); day++) runDay(s, day, (id) => (id === 'raider_scouts' ? 2 : 0));
  const met = day - 1;
  assert.deepEqual(s.incidents.queue, [{ id: 'raider_raid', day: met + 2 }]);
  if (day === met + 1) runDay(s, day++);
  assert.deepEqual(runDay(s, met + 2), ['raider_raid']);
  assert.deepEqual(s.incidents.queue, []);
});

test('the event time is drawn from the seeded rng: two runs agree', () => {
  const a = hut();
  const b = hut();
  runDay(a, 18);
  runDay(b, 18);
  assert.equal(a.incidents.at, b.incidents.at);
  assert.deepEqual(a.incidents.seen, b.incidents.seen);
});

test('the camp stands still while an event waits; a choice lets it run on', () => {
  const s = hut();
  s.tick = dayStart(18);
  stepIncidents(s);
  s.tick = s.incidents.at - 1;
  stepHut(s);
  assert.ok(s.incidents.open, 'opened');
  assert.ok(s.events.some((e) => e.kind === 'incident'));
  const t = s.tick;
  for (let i = 0; i < 50; i++) stepHut(s);
  assert.equal(s.tick, t, 'no tick passes');
  chooseIncident(s, incidentView(s)!.choices.length - 1);
  stepHut(s);
  assert.equal(s.tick, t + 1);
});

test('a choice shows and pays its sure costs; one the stores cannot pay cannot be made', () => {
  const s = hut();
  const trade = eventById('trader')!;
  assert.equal(costLine(trade.choices[0]!), '+12 food · −4 scrap');
  assert.equal(costLine(eventById('at_gate')!.choices[0]!), '+1 person', 'the bite risk is not shown');
  s.incidents.open = 'trader';
  s.scrap = 3;
  assert.equal(canChoose(s, trade.choices[0]!), false);
  assert.equal(incidentView(s)!.choices[0]!.ok, false);
  assert.equal(chooseIncident(s, 0), null);
  assert.equal(s.incidents.open, 'trader', 'still waiting');
  s.scrap = 10;
  const food = s.food;
  assert.deepEqual(chooseIncident(s, 0), []);
  assert.equal(s.scrap, 6);
  assert.equal(s.food, food + 12);
  assert.equal(s.incidents.open, null);
});

test('a newcomer from a choice joins the camp', () => {
  const s = hut();
  const n = s.town.people.length;
  s.incidents.open = 'at_gate';
  chooseIncident(s, 0);
  assert.equal(s.town.people.length, n + 1);
});

test('a save mid-day keeps the open event, the time and the follow-ups; an old save loads with none', () => {
  const s = hut();
  s.tick = dayStart(19) + 100;
  stepIncidents(s);
  s.incidents.open = 'trader';
  s.incidents.seen.push('trader');
  s.incidents.queue.push({ id: 'raider_raid', day: 21 });
  const back = restoreHut(JSON.parse(JSON.stringify(s)))!;
  assert.deepEqual(back.incidents, s.incidents);
  assert.equal(dayOf(back.tick), 19);
  const old = JSON.parse(JSON.stringify(hut()));
  delete old.incidents;
  assert.deepEqual(restoreHut(old)!.incidents.seen, []);
  const bad = JSON.parse(JSON.stringify(s));
  bad.incidents.open = 'nope';
  assert.equal(restoreHut(bad), null);
});

const STORES = ['food', 'wood', 'scrap', 'ammo', 'medicine'] as const;

test('the first ten are in the pool, and every event can be answered with empty stores', () => {
  assert.equal(EVENTS.filter((e) => e.pool).length, 10);
  for (const e of EVENTS) {
    const s = hut();
    s.food = s.scrap = s.ammo = s.arrows = s.stock.wood = s.stock.medicine = 0;
    assert.ok(e.choices.some((c) => canChoose(s, c)), e.id);
    for (const c of e.choices) if (c.followUp) assert.ok(eventById(c.followUp.event), c.followUp.event);
  }
});

test('every choice of every event applies its sure effects', () => {
  for (const e of EVENTS) {
    e.choices.forEach((c, i) => {
      const where = `${e.id} choice ${i + 1}`;
      const risks = c.risks;
      c.risks = []; // the sure effects alone; risks are rolled by chance
      const s = hut();
      s.food = 30;
      s.stock.wood = 30;
      s.scrap = 20;
      s.ammo = 20;
      s.stock.medicine = 3;
      const stores = () => ({ food: s.food, wood: s.stock.wood, scrap: s.scrap, ammo: s.ammo, medicine: s.stock.medicine });
      const before = stores();
      const people = s.town.people.length;
      const morale = s.morale;
      s.incidents.open = e.id;
      const notes = chooseIncident(s, i);
      c.risks = risks;
      assert.deepEqual(notes, [], where);
      const after = stores();
      for (const k of STORES) assert.equal(after[k] - before[k], c.effects[k] ?? 0, `${where}: ${k}`);
      assert.equal(s.morale - morale, c.effects.morale ?? 0, `${where}: morale`);
      assert.equal(s.town.people.length - people, (c.effects.newcomers ?? 0) - (c.effects.leave ?? 0), `${where}: people`);
      assert.equal(s.town.people.filter((p) => p.sick).length, c.effects.sick ?? 0, `${where}: sick`);
      assert.deepEqual(s.incidents.slows.map((w) => w.type), c.effects.slow ? [c.effects.slow.type] : [], `${where}: slow`);
      assert.deepEqual(s.incidents.queue.map((q) => q.id), c.followUp ? [c.followUp.event] : [], `${where}: follow-up`);
    });
  }
});

test('a risk that happens applies and shows its note: the hunter brings roamers back', () => {
  const risk = eventById('deer_ford')!.choices[0]!.risks![0]!;
  const chance = risk.chance;
  risk.chance = 1;
  const s = hut();
  const n = s.enemies.length;
  s.incidents.open = 'deer_ford';
  const notes = chooseIncident(s, 0);
  risk.chance = chance;
  assert.deepEqual(notes, ['Something followed the hunter back.']);
  assert.equal(s.enemies.length, n + 2);
});
