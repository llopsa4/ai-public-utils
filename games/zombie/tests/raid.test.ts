// H20 (DESIGN §28 *Events*): the Raider scouts' follow-up raid comes on its day, the raiders make for the stores, take a
// load and walk out with it (dropped back if killed), and the raid ends once none is left; Chase them off puts two
// scouts at the camp's edge, who run once hurt and, left alone, slip away with the raid to follow.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { DAY_TICKS } from '../src/sim/clock';
import { setGuards } from '../src/sim/build';
import { damage } from '../src/sim/combat';
import { chooseIncident, eventById, stepIncidents } from '../src/sim/events';
import { type HutState, createHut, restoreHut, stepHut } from '../src/sim/hut';
import { raidLine, raidOn, raidersLeft, startRaid, stepRaid } from '../src/sim/raid';
import { TICK_HZ } from '../src/sim/time';
import { dist } from '../src/sim/vision';

const dayStart = (day: number): number => (day - 16) * DAY_TICKS;

/** A quiet hut (no roamers or waves) on the morning of day 17, before any event can come, with full-ish stores. */
function hut(): HutState {
  const s = createHut({ quiet: true });
  s.tick = dayStart(17) + 30 * TICK_HZ;
  s.food = 60;
  s.scrap = 20;
  s.ammo = 20;
  return s;
}

const raiders = (s: HutState) => s.enemies.filter((e) => e.id.startsWith('x') && e.hp > 0);
const run = (s: HutState, sec: number, until: () => boolean = () => false): void => {
  for (let i = 0; i < sec * TICK_HZ && !until(); i++) stepHut(s);
};

test('the raid comes on its day: Drive them off lets the raiders in from one edge', () => {
  const s = createHut({ quiet: true });
  s.incidents.queue.push({ id: 'raider_raid', day: 20 });
  for (s.tick = dayStart(20); !s.incidents.open; s.tick++) stepIncidents(s);
  assert.equal(s.incidents.open, 'raider_raid');
  assert.equal(raidOn(s), null);
  assert.deepEqual(chooseIncident(s, 0), []);
  const raid = raidOn(s)!;
  assert.equal(raid.kind, 'raid');
  assert.equal(raiders(s).length, 5, 'five on Normal');
  assert.ok(s.events.some((e) => e.kind === 'raidArrives'));
  // they enter on the map's edge, far from the camp
  for (const e of raiders(s)) assert.ok(dist(e.x, e.y, s.camp.area.x, s.camp.area.y) > s.camp.area.r + 20);
});

test('a raid scales with the difficulty, like a wave', () => {
  const easy = createHut({ quiet: true, difficulty: 'easy' });
  const hard = createHut({ quiet: true, difficulty: 'hard' });
  for (const s of [easy, hard]) {
    s.incidents.open = 'raider_raid';
    chooseIncident(s, 0);
  }
  assert.ok(raiders(easy).length < 5 && raiders(hard).length > 5);
});

test('the other answers to the raid play no fight', () => {
  for (const i of [1, 2]) {
    const s = hut();
    s.incidents.open = 'raider_raid';
    chooseIncident(s, i);
    assert.equal(raidOn(s), null);
  }
  assert.equal(eventById('raider_raid')!.choices[0]!.label, 'Drive them off.');
});

test('raiders make for the stores, take a load and walk out with it', () => {
  const s = hut();
  for (const u of s.survivors) u.hp = 0; // nobody fights them
  for (const u of s.survivors) s.defense.wounds[u.id] = { dawns: 0, need: null };
  startRaid(s, 'raid', 2);
  const raid = raidOn(s)!;
  const stores = s.town.shelters[0]!;
  for (const e of raiders(s)) assert.ok(dist(e.ai.aim![0], e.ai.aim![1], stores[0], stores[1]) <= 3, 'aimed at Ray\'s hut');
  const food = s.food;
  run(s, 120, () => raid.raiders.some((r) => r.leaving));
  assert.ok(s.food < food, 'food taken');
  assert.ok((raid.took.food ?? 0) > 0);
  run(s, 180, () => raid.over);
  assert.ok(raid.over, 'every raider gone');
  assert.equal(raiders(s).length, 0);
  assert.ok(raid.raiders.every((r) => r.gone));
  assert.equal(s.bodies.filter((b) => b.id.startsWith('x')).length, 0, 'gone, not dead');
  assert.ok(s.events.some((e) => e.kind === 'raidOver'));
  assert.equal(raidLine(s), null);
});

test('a raider killed with its load drops it back into the stores', () => {
  const s = hut();
  for (const u of s.survivors) u.hp = 0;
  for (const u of s.survivors) s.defense.wounds[u.id] = { dawns: 0, need: null };
  startRaid(s, 'raid', 1);
  const raid = raidOn(s)!;
  const food = s.food;
  run(s, 120, () => raid.raiders[0]!.leaving);
  assert.ok(s.food < food);
  damage(s, raiders(s)[0]!, 999, 'guard');
  stepRaid(s);
  assert.equal(s.food, food, 'all back');
  assert.equal(raid.took.food ?? 0, 0);
  assert.ok(raid.over);
});

test('a beaten raid ends: every raider down, nothing taken', () => {
  const s = hut();
  startRaid(s, 'raid', 3);
  assert.match(raidLine(s)!, /3 left/);
  for (const e of raiders(s)) damage(s, e, 999, 'guard');
  assert.equal(raidersLeft(s), 0);
  stepRaid(s);
  assert.ok(s.defense.raid!.over);
  assert.ok(s.events.some((e) => e.kind === 'raidOver'));
});

test('guards shoot raiders with the pooled arrows', () => {
  const s = hut();
  s.arrows = 20;
  setGuards(s, 1);
  const g = s.town.people.find((p) => p.post === 'guard')!;
  run(s, 2);
  assert.ok(g.job, 'the guard has a post');
  [g.x, g.y] = g.job!;
  g.path = [];
  g.task = 'work';
  startRaid(s, 'raid', 1);
  const e = raiders(s)[0]!;
  [e.x, e.y] = [g.x + 3, g.y]; // the raider stands just beyond the guard's post
  e.path = [];
  run(s, 3);
  assert.ok(s.arrows < 20, 'arrows shot');
});

test('Chase them off puts two scouts at the camp\'s edge; hurt one and they run', () => {
  const s = hut();
  s.incidents.open = 'raider_scouts';
  chooseIncident(s, 0);
  const raid = raidOn(s)!;
  assert.equal(raid.kind, 'scouts');
  const scouts = raiders(s);
  assert.equal(scouts.length, 2);
  for (const e of scouts) {
    const d = dist(e.x, e.y, s.camp.area.x, s.camp.area.y);
    assert.ok(d > s.camp.area.r && d < s.camp.area.r + 12, `near the camp's edge (${d.toFixed(1)})`);
  }
  // they hold their spot
  for (const u of s.survivors) u.hp = 0;
  for (const u of s.survivors) s.defense.wounds[u.id] = { dawns: 0, need: null };
  const at = scouts.map((e) => [e.x, e.y]);
  run(s, 10);
  scouts.forEach((e, i) => assert.ok(dist(e.x, e.y, at[i]![0]!, at[i]![1]!) < 1));
  damage(s, scouts[0]!, 10, 'fighter');
  run(s, 1);
  assert.ok(raid.chased);
  run(s, 120, () => raid.over);
  assert.ok(raid.over, 'both gone');
  assert.deepEqual(s.incidents.queue, [], 'chased off: no raid follows');
});

test('scouts left alone slip away, and the raid follows in two days', () => {
  const s = hut();
  for (const u of s.survivors) u.hp = 0;
  for (const u of s.survivors) s.defense.wounds[u.id] = { dawns: 0, need: null };
  startRaid(s, 'scouts', 2);
  const raid = raidOn(s)!;
  run(s, 300, () => raid.over);
  assert.ok(raid.over);
  assert.equal(raid.chased, false);
  assert.deepEqual(s.incidents.queue, [{ id: 'raider_raid', day: 19 }]);
});

test('a save mid-raid keeps it; an old save loads with none', () => {
  const s = hut();
  startRaid(s, 'raid', 2);
  run(s, 5);
  const back = restoreHut(JSON.parse(JSON.stringify(s)))!;
  assert.ok(back);
  assert.equal(raidOn(back)!.raiders.length, 2);
  assert.deepEqual(raiders(back)[0]!.ai.aim, raiders(s)[0]!.ai.aim);
  const old = JSON.parse(JSON.stringify(createHut({ quiet: true })));
  delete old.defense.raid;
  delete old.defense.raids;
  const loaded = restoreHut(old)!;
  assert.ok(loaded);
  assert.equal(loaded.defense.raid, null);
  assert.equal(loaded.defense.raids, 0);
});
