// H11 (DESIGN §28 *Threats by day*, *Wave nights*, *Wounds and death*, *Losing*): roamers, the night-19 herd and its
// warning, guards firing the pooled arrows, bites on the townsfolk, walls and gates, the named badly wounded, the loss.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import data from '../src/data/defense.json';
import { addZombie } from '../src/sim/base';
import { complete, placeSite, setGuards, setWorkers } from '../src/sim/build';
import { DAY_TICKS, LIGHT_TICKS, WORK_TICKS } from '../src/sim/clock';
import { arrivalTick, guardSpots, herdComing, roamerCap, warningTick } from '../src/sim/defense';
import { EVENTS } from '../src/sim/events';
import { COVER, FLOOR, getTile } from '../src/sim/grid';
import { type HutState, createHut, stepHut } from '../src/sim/hut';
import { TICK_HZ } from '../src/sim/time';

const run = (s: HutState, n: number): void => {
  for (let i = 0; i < n; i++) stepHut(s);
};

/** The tick night `night` falls (day 16 starts at tick 0). */
const nightFalls = (night: number): number => (night - 16) * DAY_TICKS + LIGHT_TICKS;

/** A quiet hut (no roamers, no waves) with wood and scrap to build with. */
function hut(quiet = true): HutState {
  const s = createHut({ quiet });
  s.incidents.seen = EVENTS.filter((e) => e.pool).map((e) => e.id); // no event pauses these runs (tests/events.test.ts)
  s.stock.wood = 200;
  s.scrap = 40;
  return s;
}

/** Builds `type` at (x, y) at once. */
function built(s: HutState, type: string, x: number, y: number): string {
  const id = placeSite(s, type, x, y);
  assert.match(id, /^b/, `${type} at ${x},${y}: ${id}`);
  complete(s, s.camp.buildings.find((b) => b.id === id)!);
  return id;
}

/** Stands a guard at their post at once, at work. */
function atPost(s: HutState, id: string): void {
  const p = s.town.people.find((q) => q.id === id)!;
  [p.x, p.y] = p.job!;
  p.path = [];
  p.task = 'work';
  p.goal = p.job;
}

test('guards spend the pooled arrows on a zombie in range, and most come back at dawn', () => {
  const s = hut();
  s.arrows = 10;
  setGuards(s, 1);
  run(s, 200); // the post is set and the working day has begun for them
  const g = s.town.people.find((p) => p.post === 'guard')!;
  assert.ok(g.job, 'the guard has a post');
  atPost(s, g.id);
  addZombie(s, g.x + 4, g.y, [-1, 0], 'z-test');
  run(s, 1);
  assert.equal(s.arrows, 9, 'one arrow shot at once');
  run(s, 30 * TICK_HZ);
  assert.ok(s.arrows < 9, 'more shot while the zombie lives');
  assert.equal(s.enemies.find((e) => e.id === 'z-test')!.hp, 0, 'the zombie is down');
  const spent = 10 - s.arrows;
  assert.equal(s.defense.spent, spent);
  s.tick = DAY_TICKS - 1; // the next tick is dawn
  run(s, 1);
  assert.equal(s.defense.gathered, Math.floor(spent * data.guard.recover));
  assert.equal(s.arrows, 10 - spent + s.defense.gathered);
  assert.equal(s.defense.spent, 0);
});

test('a guard with no arrows strikes a zombie beside them instead', () => {
  const s = hut();
  setGuards(s, 1);
  run(s, 200);
  const g = s.town.people.find((p) => p.post === 'guard')!;
  atPost(s, g.id);
  addZombie(s, g.x + 6, g.y, [-1, 0], 'far');
  run(s, 5);
  assert.equal(s.enemies.find((e) => e.id === 'far')!.hp, 50, 'out of reach: untouched');
  const z = s.enemies.find((e) => e.id === 'far')!;
  [z.x, z.y] = [g.x + 1, g.y];
  z.path = [];
  run(s, 2);
  assert.ok(z.hp < 50, 'struck in melee');
  assert.equal(s.defense.spent, 0);
});

test('wall guards stand inside the walls, on the side the herd comes from', () => {
  const s = hut();
  const c = s.camp.area;
  for (let x = Math.round(c.x) - 6; x <= Math.round(c.x) + 6; x++) built(s, 'wall', x, Math.round(c.y) - 12);
  for (let x = Math.round(c.x) - 6; x <= Math.round(c.x) + 6; x++) built(s, 'wall', x, Math.round(c.y) + 12);
  const north = guardSpots(s, 3, 'north');
  assert.equal(north.length, 3);
  for (const p of north) assert.equal(p[1], Math.round(c.y) - 11, 'just inside the north wall');
  for (const p of guardSpots(s, 3, 'south')) assert.equal(p[1], Math.round(c.y) + 11, 'just inside the south wall');
});

test('a named survivor at 0 HP is badly wounded, not dead, and gets up after a few dawns', () => {
  const s = hut();
  const ray = s.survivors.find((u) => u.kind === 'hunter')!;
  ray.hp = 0;
  run(s, 1);
  assert.equal(s.status, 'playing', 'the camp goes on');
  assert.deepEqual(s.defense.wounds[ray.id], { dawns: 0, need: null });
  s.stock.medicine = 0;
  s.tick = DAY_TICKS - 1;
  run(s, 1); // the first dawn: carried in, no infirmary and no medicine
  assert.equal(s.defense.wounds[ray.id]!.need, data.wound.noBedDays);
  for (let d = 1; d < data.wound.noBedDays; d++) {
    assert.equal(ray.hp, 0, `still down after ${d} dawns`);
    s.tick = (d + 1) * DAY_TICKS - 1;
    run(s, 1);
  }
  assert.equal(ray.hp, Math.round(ray.maxHp * data.wound.hp), 'up again');
  assert.equal(s.defense.wounds[ray.id], undefined);
});

test('a medicine shortens a wound by a day', () => {
  const s = hut();
  const cass = s.survivors.find((u) => u.kind === 'fighter')!;
  cass.hp = 0;
  s.stock.medicine = 1;
  run(s, 1);
  s.tick = DAY_TICKS - 1;
  run(s, 1);
  assert.equal(s.defense.wounds[cass.id]!.need, data.wound.noBedDays - data.wound.medicineDays);
  assert.equal(s.stock.medicine, 0);
});

test('everyone down at once loses the camp; the named down alone do not', () => {
  const s = hut();
  for (const u of s.survivors) u.hp = 0;
  run(s, 1);
  assert.equal(s.status, 'playing', 'the townsfolk still live');
  s.town.people = [];
  run(s, 1);
  assert.equal(s.status, 'failed');
  assert.ok(s.defense.fallen);
});

test('a zombie bites a townsperson outdoors to death; indoors they are not seen', () => {
  const s = hut();
  const p = s.town.people[0]!;
  // at home: unseen
  p.task = 'home';
  addZombie(s, p.x + 1, p.y, [-1, 0], 'z1');
  const z = s.enemies.find((e) => e.id === 'z1')!;
  run(s, 1);
  assert.equal(p.hp, data.townHp, 'indoors: untouched');
  // outdoors
  s.town.people = [p];
  const spot: [number, number] = [p.x, p.y];
  const morale = s.morale;
  [z.x, z.y] = [p.x + 1, p.y];
  z.cooldown = 0;
  for (let i = 0; i < 60 && s.town.people.length > 0; i++) {
    [p.x, p.y] = spot; // pinned outdoors: they would run
    p.path = [];
    p.task = 'work';
    z.facing = [-1, 0]; // it must look at them (Z142: a zombie sees only ahead)
    z.ai.mode = 'investigate'; // and not wander off before it looks
    z.ai.goal = [Math.round(p.x), Math.round(p.y)];
    z.path = [];
    stepHut(s);
  }
  assert.equal(s.town.people.length, 0, 'killed');
  assert.equal(s.care.last?.killed, 1);
  assert.ok(s.morale < morale - 9, 'a death costs morale');
});

test('roamers start on day 16 and come more often as the days pass, up to the cap', () => {
  assert.equal(roamerCap(0), data.roamers.start);
  assert.equal(roamerCap(3 * DAY_TICKS), data.roamers.start + 3 * data.roamers.perDay);
  assert.equal(roamerCap(14 * DAY_TICKS), data.roamers.max);
  const s = hut(false);
  run(s, data.roamers.firstSec * TICK_HZ - 1);
  assert.equal(s.enemies.length, 0, 'none in the first minutes');
  run(s, 1);
  assert.equal(s.enemies.filter((e) => e.id.startsWith('r')).length, 1, 'the first roamer');
  const r = s.enemies[0]!;
  assert.equal(r.ai.mode, 'investigate', 'drifting toward the camp');
  assert.ok(r.path.length > 0);
});

test('night 19: the direction is told at dusk and the herd comes in after nightfall', () => {
  const s = hut(false);
  s.enemies = [];
  s.tick = 3 * DAY_TICKS + WORK_TICKS - 2; // day 19, just before dusk
  run(s, 1);
  const w = s.defense.wave!;
  assert.equal(w.night, 19);
  assert.equal(w.total, data.wave.sizes['19']);
  assert.equal(warningTick(s, w), 3 * DAY_TICKS + WORK_TICKS);
  assert.equal(herdComing(s), null, 'not told yet');
  run(s, 1);
  assert.ok(w.warned);
  assert.equal(herdComing(s), w.from);
  assert.ok(s.events.some((e) => e.kind === 'herdWarning'));
  assert.equal(arrivalTick(w), nightFalls(19) + data.wave.arriveSec * TICK_HZ);
  s.tick = arrivalTick(w) - 1;
  run(s, 1);
  assert.ok(w.arrived);
  assert.ok(s.events.some((e) => e.kind === 'herdArrives'));
  run(s, data.wave.overSec * TICK_HZ);
  assert.equal(w.spawned, w.total);
  assert.equal(s.enemies.filter((e) => e.id.startsWith('h19-')).length, w.total, 'the whole herd is in');
  for (const e of s.enemies) e.hp = 0;
  run(s, 1);
  assert.ok(w.beaten);
  assert.ok(s.events.some((e) => e.kind === 'waveBeaten'));
});

test('a manned watchtower tells the herd earlier, and Cass leading it earlier again', () => {
  const s = hut();
  const c = s.camp.area;
  const tower = built(s, 'watchtower', Math.round(c.x) + 8, Math.round(c.y) + 2);
  setWorkers(s, tower, 1);
  run(s, 5);
  const p = s.town.people.find((q) => q.post === tower)!;
  atPost(s, p.id);
  s.defense.wave = { night: 19, from: 'north', warned: false, arrived: false, spawned: 0, total: 30, beaten: false };
  const dusk = 3 * DAY_TICKS + WORK_TICKS;
  assert.equal(warningTick(s, s.defense.wave), dusk - data.wave.towerEarlySec * TICK_HZ);
  const cass = s.survivors.find((u) => u.kind === 'fighter')!;
  s.camp.leads[cass.id] = tower;
  [cass.x, cass.y] = [c.x, c.y];
  assert.equal(warningTick(s, s.defense.wave), dusk - (data.wave.towerEarlySec + data.wave.captainEarlySec) * TICK_HZ);
});

test('a chewed-down wall becomes a repair site; a gate shuts at dusk and opens at dawn', () => {
  const s = hut();
  const c = s.camp.area;
  const [x, y] = [Math.round(c.x) + 9, Math.round(c.y)];
  const wall = built(s, 'wall', x, y);
  const gate = built(s, 'gate', x, y + 1);
  assert.equal(getTile(s.grid, x, y + 1), FLOOR, 'the gate is open by day');
  s.barricades = s.barricades.filter((b) => b.x !== x || b.y !== y); // chewed down (base.ts `broken`)
  s.grid.tiles[y * s.grid.size + x] = FLOOR;
  run(s, 1);
  const w = s.camp.buildings.find((b) => b.id === wall)!;
  assert.equal(w.done, false, 'a site again');
  assert.deepEqual(w.paid, { wood: 0, scrap: 0 }, 'repaired at no cost');
  s.tick = WORK_TICKS;
  run(s, 1);
  assert.equal(getTile(s.grid, x, y + 1), COVER, 'shut for the night');
  assert.ok(s.camp.buildings.find((b) => b.id === gate)!.shut);
  s.tick = DAY_TICKS - 1;
  run(s, 1);
  assert.equal(getTile(s.grid, x, y + 1), FLOOR, 'open at dawn');
});
