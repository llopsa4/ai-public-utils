import assert from 'node:assert/strict';
import { test } from 'node:test';
import rescue from '../src/data/rescue.json';
import { hasLineOfSight, previewAttack, resolveAttack } from '../src/sim/combat';
import { parseMap, type MapData } from '../src/sim/grid';
import { createRng } from '../src/sim/rng';
import { createMission, getUnit, TUNING } from '../src/sim/units';

const fresh = () => createMission(parseMap(rescue as MapData));

/** Puts a turtle on a tile for a test. */
function place(s: ReturnType<typeof fresh>, id: string, x: number, y: number) {
  const u = getUnit(s, id);
  u.x = x;
  u.y = y;
}

test('melee needs an adjacent target', () => {
  const s = fresh();
  assert.equal(previewAttack(s, 'tide', 'blade-a1', 'melee').allowed, false);
  place(s, 'tide', 4, 4);
  const p = previewAttack(s, 'tide', 'blade-a1', 'melee');
  assert.ok(p.allowed);
  assert.equal(p.chance, TUNING.melee.baseChance - TUNING.units.blade.defense);
  assert.equal(p.damage, TUNING.melee.damage);
});

test('a melee hit and a miss follow the roll against the previewed chance', () => {
  const hitState = fresh();
  place(hitState, 'tide', 4, 4);
  const chance = previewAttack(hitState, 'tide', 'blade-a1', 'melee').chance;
  const hit = resolveAttack(hitState, 'tide', 'blade-a1', 'melee', (chance - 1) / 100);
  assert.ok(hit.hit);
  assert.equal(getUnit(hitState, 'blade-a1').hp, TUNING.units.blade.hp - TUNING.melee.damage);

  const missState = fresh();
  place(missState, 'tide', 4, 4);
  const miss = resolveAttack(missState, 'tide', 'blade-a1', 'melee', chance / 100); // exactly on the chance misses
  assert.equal(miss.hit, false);
  assert.equal(getUnit(missState, 'blade-a1').hp, TUNING.units.blade.hp);
});

test('the displayed chance is the chance used to resolve', () => {
  const s = fresh();
  place(s, 'tide', 4, 4);
  const shown = previewAttack(s, 'tide', 'blade-a1', 'melee');
  const result = resolveAttack(s, 'tide', 'blade-a1', 'melee', 0);
  assert.deepEqual(result.preview, shown);
});

test('shuriken: spend ammunition, lower chance and damage than melee', () => {
  const s = fresh();
  place(s, 'tide', 2, 4); // 3 tiles from blade-a1 at (5,4), clear line
  const p = previewAttack(s, 'tide', 'blade-a1', 'shuriken');
  assert.ok(p.allowed);
  assert.ok(p.chance < TUNING.melee.baseChance - TUNING.units.blade.defense);
  assert.ok(p.damage < TUNING.melee.damage);
  const r = resolveAttack(s, 'tide', 'blade-a1', 'shuriken', 0);
  assert.ok(r.hit);
  assert.equal(getUnit(s, 'tide').shuriken, TUNING.shuriken.ammo - 1);
  assert.equal(getUnit(s, 'tide').actions, 0);
});

test('a turtle with no shuriken left cannot throw', () => {
  const s = fresh();
  place(s, 'tide', 2, 4);
  const u = getUnit(s, 'tide');
  u.shuriken = 1;
  resolveAttack(s, 'tide', 'blade-a1', 'shuriken', 0.99);
  assert.equal(u.shuriken, 0);
  u.actions = 2;
  const p = previewAttack(s, 'tide', 'blade-a1', 'shuriken');
  assert.equal(p.allowed, false);
  assert.equal(p.reason, 'Out of shuriken.');
  assert.throws(() => resolveAttack(s, 'tide', 'blade-a1', 'shuriken', 0));
});

test('shuriken are limited by range and blocked by cover', () => {
  const s = fresh();
  assert.equal(previewAttack(s, 'tide', 'blade-b2', 'shuriken').reason, 'Out of range.');
  // Cover at (3,5) and (4,6). A straight line through (3,5) is blocked.
  assert.equal(hasLineOfSight(s, { x: 1, y: 5 }, { x: 5, y: 5 }), false);
  assert.equal(hasLineOfSight(s, { x: 1, y: 4 }, { x: 5, y: 4 }), true);
  place(s, 'tide', 2, 5);
  place(s, 'blade-a1', 5, 5); // behind the cover tile
  assert.equal(previewAttack(s, 'tide', 'blade-a1', 'shuriken').reason, 'No line of sight.');
  place(s, 'tide', 2, 4); // a clear line along row 4
  assert.equal(previewAttack(s, 'tide', 'blade-a1', 'shuriken').allowed, true);
});

test('a guard at 0 hit points is downed and cannot be targeted again', () => {
  const s = fresh();
  place(s, 'brick', 10, 2); // the pump tile below lookout-n at (10,1); lookouts have 3 hp, one melee hit downs
  const r = resolveAttack(s, 'brick', 'lookout-n', 'melee', 0);
  assert.ok(r.hit && r.targetDowned);
  const n = getUnit(s, 'lookout-n');
  assert.equal(n.hp, 0);
  assert.ok(n.downed);
  getUnit(s, 'brick').actions = 2;
  assert.equal(previewAttack(s, 'brick', 'lookout-n', 'melee').allowed, false);
});

test('the seeded rng repeats and stays in [0, 1)', () => {
  const a = createRng(7);
  const b = createRng(7);
  for (let i = 0; i < 20; i++) {
    const v = a();
    assert.equal(v, b());
    assert.ok(v >= 0 && v < 1);
  }
});
