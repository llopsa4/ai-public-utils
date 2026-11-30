// H6 (DESIGN §28 *People*): townsfolk walk home and work by the clock and run to shelter from zombies.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { newAi } from '../src/sim/ai';
import { DAY_TICKS, LIGHT_TICKS, phaseOf } from '../src/sim/clock';
import { isBlocked } from '../src/sim/grid';
import { HUT_SPEC, createHut, stepHut } from '../src/sim/hut';
import type { Enemy } from '../src/sim/mission';
import { findPath } from '../src/sim/path';
import { type Town, type Townsperson, createTown, stepTown } from '../src/sim/town';
import hut from '../src/data/hut.json';
import town from '../src/data/town.json';
import manifest from '../art/manifest.json';

const grid = () => createHut().grid;
/** Fixed work spots for these tests (in the game sim/build.ts sets them): north treeline, ford, logging track, yard. */
const JOBS: [number, number][] = [[58, 47], [98, 62], [46, 70], [71, 68]];
const SPECS = HUT_SPEC.townsfolk.map((p, i) => ({ ...p, job: JOBS[i]! }));
const DUSK = (() => {
  let t = 0;
  while (phaseOf(t) === 'day') t++;
  return t;
})();
const STAGGER = town.staggerSec * 10;

const at = (p: Townsperson, spot: readonly number[]): boolean => p.x === spot[0] && p.y === spot[1];

function run(g: ReturnType<typeof grid>, t: Town, from: number, to: number, enemies: Enemy[] = []): void {
  for (let tick = from; tick < to; tick++) stepTown(g, t, enemies, tick);
}

function zombie(x: number, y: number): Enemy {
  return { id: 'z1', side: 'zombie', kind: 'zombie', x, y, hp: 40, facing: [0, 1], path: [], ai: newAi('zombie') } as unknown as Enemy;
}

test('day 16 starts with four townsfolk at home in Ray\'s hut', () => {
  const s = createHut();
  assert.equal(s.town.people.length, 4);
  const r = HUT_SPEC.roof;
  for (const p of s.town.people) {
    assert.equal(p.task, 'home');
    assert.ok(p.x > r.x && p.x < r.x + r.w - 1 && p.y > r.y && p.y < r.y + r.h - 1, `${p.id} home inside the hut`);
  }
});

test('every home, job and shelter is open ground reachable from the hut door', () => {
  const g = grid();
  const door: [number, number] = [hut.frontDoor.x, hut.frontDoor.y];
  const spots = [...SPECS.flatMap((p) => [p.home, p.job]), ...HUT_SPEC.shelters];
  for (const [x, y] of spots) {
    assert.ok(!isBlocked(g, x, y), `${x},${y} open`);
    assert.ok(findPath(g, door, [x, y]), `${x},${y} reachable`);
  }
});

test('a worker walks to its job in the morning and home at dusk, then out again the next day', () => {
  const g = grid();
  const t = createTown(SPECS, HUT_SPEC.shelters);
  run(g, t, 0, 1);
  assert.ok(t.people.every((p) => p.task === 'home' || p.task === 'toWork'));
  run(g, t, 1, DUSK);
  for (const p of t.people) {
    assert.equal(p.task, 'work', p.id);
    assert.ok(at(p, p.job!), `${p.id} at its job`);
  }
  run(g, t, DUSK, DUSK + STAGGER);
  assert.ok(t.people.every((p) => p.task === 'toHome' || p.task === 'home'), 'dusk sends everyone home');
  run(g, t, DUSK + STAGGER, LIGHT_TICKS);
  for (const p of t.people) assert.ok(p.task === 'home' && at(p, p.home), `${p.id} home before night falls`);
  run(g, t, LIGHT_TICKS, DAY_TICKS + STAGGER);
  assert.ok(t.people.every((p) => p.task === 'toWork' || p.task === 'work'), 'day 17 starts: out to work');
});

test('the townsfolk keep the same hours at every speed (they read the tick only)', () => {
  const g = grid();
  const a = createTown(SPECS, HUT_SPEC.shelters);
  const b = createTown(SPECS, HUT_SPEC.shelters);
  run(g, a, 0, 2000);
  run(g, b, 0, 1000);
  run(g, b, 1000, 2000);
  assert.deepEqual(a.people, b.people);
});

test('a worker who sees a zombie runs to shelter, waits, and goes back to work once it is quiet', () => {
  const g = grid();
  const t = createTown(SPECS, HUT_SPEC.shelters);
  run(g, t, 0, 1000);
  const p = t.people.find((q) => q.id === 't3')!; // snares on the logging track, far west of the hut
  assert.equal(p.task, 'work');
  const z = [zombie(p.x - 4, p.y)];
  run(g, t, 1000, 1010, z);
  assert.equal(p.task, 'flee');
  let tick = 1010;
  for (; p.task === 'flee' && tick < 1400; tick++) stepTown(g, t, z, tick);
  assert.equal(p.task, 'shelter');
  assert.ok(HUT_SPEC.shelters.some((s) => at(p, s)), 'inside the hut');
  // the zombie is gone: the calm time runs from the last time one was near
  const calmEnds = p.lastFear + town.calmSec * 10;
  run(g, t, tick, calmEnds - 1);
  assert.equal(p.task, 'shelter', 'waits out the calm time');
  run(g, t, calmEnds - 1, calmEnds + 1);
  assert.equal(p.task, 'toWork');
  run(g, t, calmEnds + 1, calmEnds + 400);
  assert.equal(p.task, 'work');
  assert.ok(at(p, p.job!));
});

test('two who flee at once take different shelter tiles', () => {
  const g = grid();
  const t = createTown(SPECS, HUT_SPEC.shelters);
  run(g, t, 0, 1000);
  const z = t.people.map((p, i) => ({ ...zombie(p.x + 3, p.y), id: `z${i}` }));
  run(g, t, 1000, 1400, z);
  const hiding = t.people.filter((q) => q.task === 'shelter');
  assert.ok(hiding.length >= 2, `${hiding.length} sheltering`);
  assert.equal(new Set(hiding.map((q) => `${q.x},${q.y}`)).size, hiding.length);
});

test('the hut tick moves the townsfolk', () => {
  const s = createHut();
  s.town.people.forEach((p, i) => (p.post = 'test', p.job = JOBS[i]!));
  const start = s.town.people.map((p) => [p.x, p.y]);
  for (let i = 0; i < 200; i++) stepHut(s);
  assert.ok(s.town.people.some((p, i) => p.x !== start[i]![0] || p.y !== start[i]![1]));
});

test('the townsfolk figure has a stand-in key', () => {
  const k = (manifest.keys as Record<string, { status: string; placeholder?: { shape: string } }>).townsfolk;
  assert.equal(k?.status, 'placeholder');
  assert.equal(k?.placeholder?.shape, 'capsule');
});
