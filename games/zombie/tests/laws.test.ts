// H17 (DESIGN §28 *Laws*): signing (day 17, then one every 3 days), the two pairs, each law's effect, and saves.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import moraleData from '../src/data/morale.json';
import { addZombie } from '../src/sim/base';
import { addNewcomer } from '../src/sim/bitten';
import { type Building, complete, placeSite, setGuards, setWorkers } from '../src/sim/build';
import defenseData from '../src/data/defense.json';
import { DAY_TICKS, LIGHT_TICKS, WORK_TICKS } from '../src/sim/clock';
import { stepDefense, woundLeft } from '../src/sim/defense';
import { GUIDE_STEPS, guideLine } from '../src/sim/guide';
import { type HutState, createHut, restoreHut, stepHut } from '../src/sim/hut';
import { dawnLaws, duskLaws } from '../src/sim/lawDays';
import { LAW, LAWS, canSign, lawEarly, lawGuardHit, lawLoot, lawWork, nextSignDay, signLaw } from '../src/sim/laws';
import { atDawn, personKilled, stepCare } from '../src/sim/morale';
import { townRows } from '../src/sim/people';
import { wantsWork, workRate } from '../src/sim/town';
import { serveMeal } from '../src/sim/upkeep';

const SOUTH: [number, number] = [62, 67];
const EAST: [number, number] = [70, 64];

function hut(): HutState {
  const s = createHut({ quiet: true });
  s.stock.wood = 60;
  s.scrap = 20;
  s.food = 200;
  return s;
}

/** The first tick of `day` (the hut starts on day 16). */
const dayStart = (day: number): number => (day - 16) * DAY_TICKS;

function built(s: HutState, type: string, at: [number, number]): Building {
  const id = placeSite(s, type, ...at);
  assert.match(id, /^b\d+$/, `${type} at ${at}: ${id}`);
  const b = s.camp.buildings.find((x) => x.id === id)!;
  complete(s, b);
  return b;
}

/** A hut on `day` with `ids` signed that day. */
function signed(day: number, ...ids: (typeof LAWS)[number]['id'][]): HutState {
  const s = hut();
  s.tick = dayStart(day);
  for (const id of ids) s.laws.signed.push({ id, day });
  return s;
}

test('there are twelve laws in ten choices: two pairs that rule each other out', () => {
  assert.equal(LAWS.length, 12);
  assert.equal(new Set(LAWS.map((l) => l.id)).size, 12);
});

test('the first law on day 17, then one every 3 days; a missed day is not lost', () => {
  const s = hut();
  assert.equal(canSign(s, 'curfew'), 'wait');
  assert.equal(signLaw(s, 'curfew'), 'wait');
  s.tick = dayStart(17);
  assert.equal(signLaw(s, 'curfew'), 'ok');
  assert.equal(canSign(s, 'curfew'), 'signed');
  assert.equal(signLaw(s, 'triage'), 'wait', 'one a signing day');
  assert.equal(nextSignDay(s), 20);
  s.tick = dayStart(19) + DAY_TICKS - 1;
  assert.equal(canSign(s, 'triage'), 'wait');
  s.tick = dayStart(21);
  assert.equal(signLaw(s, 'triage'), 'ok', 'a day late is fine');
  assert.equal(nextSignDay(s), 24);
});

test('a pair\'s two laws exclude each other', () => {
  const s = signed(17);
  assert.equal(signLaw(s, 'long_shifts'), 'ok');
  s.tick = dayStart(20);
  assert.equal(canSign(s, 'rest_days'), 'locked');
  assert.equal(signLaw(s, 'burial_ground'), 'ok');
  s.tick = dayStart(23);
  assert.equal(canSign(s, 'burn_dead'), 'locked');
  assert.equal(canSign(s, 'rationing'), 'ok');
});

test('Rationing: everyone eats a quarter less; −1 morale each dawn', () => {
  const a = hut();
  const b = signed(17, 'rationing');
  const fa = a.food;
  serveMeal(a, 'dawn', a.tick);
  const fb = b.food;
  serveMeal(b, 'dawn', b.tick);
  assert.equal(fb - b.food, Math.ceil((fa - a.food) * 0.75 - 1e-9));
  const m = b.morale;
  dawnLaws(b);
  assert.equal(b.morale, m - 1);
});

test('Long shifts: work +25 % and overwork sickness; Rest days: work −15 % and +1 morale each dawn', () => {
  const p = hut().town.people[0]!;
  assert.equal(lawWork(signed(17, 'long_shifts')), 1.25);
  assert.equal(lawWork(signed(17, 'rest_days')), 0.85);
  assert.equal(workRate(p, 100, lawWork(signed(17, 'long_shifts'))), 1.25);
  const rest = signed(17, 'rest_days');
  const m = rest.morale;
  dawnLaws(rest);
  assert.equal(rest.morale, m + 1);
  // overwork: none without the law, some with it over many dawns
  const calm = hut();
  const busy = signed(17, 'long_shifts');
  for (const s of [calm, busy]) for (const q of s.town.people) q.post = 'builder';
  let sick = 0;
  for (let i = 0; i < 200; i++) {
    dawnLaws(calm);
    dawnLaws(busy);
    sick += busy.town.people.filter((q) => q.sick?.cause === 'overwork').length;
    for (const q of busy.town.people) q.sick = null;
  }
  assert.equal(calm.town.people.filter((q) => q.sick).length, 0);
  const rate = sick / (200 * busy.town.people.length);
  assert.ok(Math.abs(rate - LAW.long_shifts.overworkSick!) < 0.03, `overwork rate ${rate}`);
});

test('Curfew: the walk home starts an hour early, and nobody is bitten outside the camp after dusk', () => {
  const s = signed(17, 'curfew');
  const early = lawEarly(s);
  assert.equal(early, Math.round(DAY_TICKS / 24));
  const p = s.town.people[0]!;
  p.job = [64, 64];
  p.stagger = 0;
  const lastWork = WORK_TICKS - 1; // the last working tick without the law
  assert.equal(wantsWork(p, s.tick + lastWork - early, 0), true);
  assert.equal(wantsWork(p, s.tick + lastWork, early), false);
  // a townsperson caught out past the camp's edge at night
  const bite = (law: boolean): number => {
    const h = law ? signed(17, 'curfew') : signed(17);
    h.tick = dayStart(17) + LIGHT_TICKS + 100;
    const q = h.town.people[0]!;
    [q.x, q.y] = [40, 64];
    q.task = 'toHome';
    q.path = [];
    addZombie(h, 41, 64, [-1, 0], 'zt');
    stepDefense(h);
    return q.hp;
  };
  assert.ok(bite(false) < defenseData.townHp, 'bitten without the law');
  assert.equal(bite(true), defenseData.townHp, 'not bitten under Curfew');
});

test('Triage: the badly wounded are up a dawn sooner with a staffed infirmary; the sick stay a dawn longer', () => {
  const days = (law: boolean): number | null => {
    const s = law ? signed(17, 'triage') : signed(17);
    const inf = built(s, 'infirmary', SOUTH);
    setWorkers(s, inf.id, 1);
    s.stock.medicine = 0;
    s.survivors[0]!.hp = 0;
    s.tick = dayStart(18) - 2;
    stepHut(s);
    stepHut(s); // dawn of day 18: carried in
    return woundLeft(s, s.survivors[0]!.id);
  };
  assert.equal(days(false), 1);
  assert.equal(days(true), null, 'already up');
  const stay = (law: boolean): number => {
    const s = law ? signed(17, 'triage') : signed(17);
    const inf = built(s, 'infirmary', SOUTH);
    setWorkers(s, inf.id, 1);
    const p = s.town.people.find((q) => !inf.workers.includes(q.id))!;
    s.stock.medicine = 0;
    p.sick = { since: s.tick - 1, cause: 'cold', bedDays: 0, untreated: 0, medicine: false };
    stepCare(s);
    let n = 0;
    while (p.sick && n < 10) {
      atDawn(s, s.tick + ++n);
    }
    return n;
  };
  assert.equal(stay(false), moraleData.sick.bedDays);
  assert.equal(stay(true), moraleData.sick.bedDays + 1);
});

test('Burn the dead: a death costs 2 more and the dead never rise; Burial ground: half the cost, the hidden Bitten rise', () => {
  const cost = (...ids: ('burn_dead' | 'burial_ground')[]): { lost: number; s: HutState } => {
    const s = signed(17, ...ids);
    const p = s.town.people[0]!;
    p.bitten = { since: s.tick, found: false };
    const m = s.morale;
    personKilled(s, p.id, s.tick);
    return { lost: m - s.morale, s };
  };
  assert.equal(cost().lost, -moraleData.death);
  assert.equal(cost('burn_dead').lost, -moraleData.death + 2);
  assert.equal(cost('burial_ground').lost, -moraleData.death / 2);
  assert.equal(cost('burn_dead').s.laws.graves.length, 0);
  const { s } = cost('burial_ground');
  assert.equal(s.laws.graves.length, 1);
  const n = s.enemies.length;
  duskLaws(s);
  assert.equal(s.enemies.length, n + 1, 'risen at nightfall');
  assert.ok(s.events.some((e) => e.kind === 'risen'));
  assert.equal(s.laws.graves.length, 0);
});

test('Open gate: a newcomer every 2 days after signing', () => {
  const s = signed(17, 'open_gate');
  const n = s.town.people.length;
  for (const day of [18, 19, 20, 21]) {
    s.tick = dayStart(day);
    dawnLaws(s);
  }
  assert.equal(s.town.people.length, n + 2, 'on days 19 and 21');
  assert.equal(s.events.filter((e) => e.kind === 'newcomer').length, 2);
});

test('Bite check: newcomers wait a day without work or food, and every bite is found', () => {
  const s = signed(17, 'bite_check');
  const p = addNewcomer(s, { bitten: true });
  assert.equal(p.bitten?.found, true);
  assert.equal(p.waitUntil, s.tick + DAY_TICKS);
  p.job = [64, 64];
  assert.equal(wantsWork(p, s.tick + 100), false);
  assert.equal(wantsWork(p, s.tick + DAY_TICKS + DAY_TICKS / 4), true);
  const r = serveMeal(s, 'dawn', s.tick);
  assert.equal(r.fed + r.hungry, s.town.people.length - 1 + s.survivors.length, 'the newcomer is not fed');
  assert.ok(townRows(s).some((x) => x.job.includes('bite check')));
  const plain = signed(17);
  assert.equal(addNewcomer(plain, { bitten: true }).bitten?.found, false);
});

test('Armed watch: guards hit 15 % more and each eats 1 more food at dawn', () => {
  const s = signed(17, 'armed_watch');
  assert.equal(lawGuardHit(s), 0.15);
  assert.equal(lawGuardHit(signed(17)), 0);
  setGuards(s, 2);
  for (const p of s.town.people) if (s.camp.guards.includes(p.id)) p.guard = true;
  const f = s.food;
  dawnLaws(s);
  assert.equal(f - s.food, 2);
});

test("Scavenger's share is kept but changes nothing until missions", () => {
  const s = signed(17, 'scavengers_share');
  assert.equal(lawLoot(s), 1.25);
  const m = s.morale;
  dawnLaws(s);
  duskLaws(s);
  assert.equal(s.morale, m);
});

test('Fireside stories: +1 morale at dusk for each lit fire pit', () => {
  const s = signed(17, 'fireside');
  built(s, 'fire_pit', EAST).lit = true;
  const m = s.morale;
  duskLaws(s);
  assert.equal(s.morale, m + 1);
});

test('the guide asks for a first law on day 17, after the fire pit', () => {
  assert.deepEqual(GUIDE_STEPS.map((g) => g.id), ['builders', 'tent', 'woodcutters', 'fire', 'law']);
  const s = hut();
  s.guide = 4;
  assert.equal(guideLine(s), GUIDE_STEPS[4]!.alt);
  s.tick = dayStart(17);
  assert.equal(guideLine(s), GUIDE_STEPS[4]!.line);
  signLaw(s, 'curfew');
  assert.match(guideLine(s), /radio mast/);
});

test('a save keeps the laws and the graves; an old save loads with none; a broken one is refused', () => {
  const s = signed(17, 'burial_ground', 'curfew');
  s.laws.graves.push([60, 60]);
  const back = restoreHut(JSON.parse(JSON.stringify(s)))!;
  assert.deepEqual(back.laws, s.laws);
  const old = JSON.parse(JSON.stringify(hut()));
  delete old.laws;
  for (const p of old.town.people) delete p.waitUntil;
  const o = restoreHut(old)!;
  assert.deepEqual(o.laws, { signed: [], graves: [] });
  assert.equal(o.town.people[0]!.waitUntil, 0);
  const both = JSON.parse(JSON.stringify(signed(17, 'burn_dead', 'burial_ground')));
  assert.equal(restoreHut(both), null);
  const bad = JSON.parse(JSON.stringify(s));
  bad.laws.signed.push({ id: 'nope', day: 17 });
  assert.equal(restoreHut(bad), null);
});
