import assert from 'node:assert/strict';
import { test } from 'node:test';
import { runGuardTurn } from '../src/sim/ai';
import { previewAttack } from '../src/sim/combat';
import { isWalkable } from '../src/sim/grid';
import { endSquadTurn } from '../src/sim/turn';
import { getUnit, TUNING } from '../src/sim/units';
import { always, at, attacks, fresh, hideSquad, put } from './helpers';

test('every blade has a route and a walkable alarm post; lookouts hold their posts', () => {
  const s = fresh();
  for (const u of s.units.filter((u) => u.side === 'guard')) {
    if (u.kind === 'blade') {
      assert.ok(u.route.length >= 2, `${u.id} has a route`);
      assert.ok(isWalkable(s.grid, u.post.x, u.post.y), `${u.id} has a walkable post`);
    } else {
      assert.equal(u.route.length, 0, `${u.id} holds a post`);
      assert.deepEqual([u.post.x, u.post.y], [u.x, u.y]);
    }
  }
});

test('an unalerted blade patrol walks its route a few tiles a turn and loops back to the start', () => {
  const s = fresh();
  hideSquad(s);
  assert.equal(TUNING.patrolStep, 3);
  const seen: number[][] = [];
  for (let turn = 0; turn < 4; turn++) {
    endSquadTurn(s, always(0.99));
    seen.push(at(s, 'blade-a1'));
  }
  assert.deepEqual(seen, [
    [2, 4],
    [2, 7],
    [5, 7],
    [5, 4],
  ]);
  assert.deepEqual(at(s, 'blade-a2'), [5, 7]); // its partner, three tiles behind, is home too
  endSquadTurn(s, always(0.99));
  assert.deepEqual(at(s, 'blade-a1'), [2, 4]); // and the loop goes on
  assert.equal(s.alarm, false);
});

test('before the alarm, a patrolling blade who sees a turtle stops and is alerted, and does not attack', () => {
  const s = fresh();
  hideSquad(s);
  put(s, 'brick', 3, 3); // in the gap to the cell: unseen from (5,4), seen from (4,4), blade-a1's first step
  const events = endSquadTurn(s, always(0));
  assert.deepEqual(at(s, 'blade-a1'), [4, 4]); // stopped on the step that brought Brick into view
  assert.ok(events.some((e) => e.type === 'spot' && e.unitId === 'blade-a1' && e.seen.includes('brick')));
  assert.equal(attacks(events).length, 0);
  assert.equal(getUnit(s, 'blade-a1').alerted, true);
  assert.equal(s.alarm, false); // the alarm comes at the start of the next guards' turn
});

test('before the alarm, a lookout who sees a turtle is alerted and does not shoot', () => {
  const s = fresh();
  hideSquad(s);
  put(s, 'tide', 10, 4); // three tiles below lookout-n at (10,1)
  const events = runGuardTurn(s, always(0));
  assert.ok(events.some((e) => e.type === 'spot' && e.unitId === 'lookout-n'));
  assert.equal(attacks(events).length, 0);
  assert.equal(getUnit(s, 'tide').hp, getUnit(s, 'tide').maxHp);
});

test('after the alarm, a blade strikes a turtle beside it with the previewed chance', () => {
  const s = fresh(true);
  hideSquad(s);
  put(s, 'brick', 5, 5); // beside blade-a1 at (5,4)
  const strike = attacks(endSquadTurn(s, always(0))).find((r) => r.preview.attackerId === 'blade-a1');
  assert.ok(strike && strike.hit && strike.preview.kind === 'melee' && strike.preview.targetId === 'brick');
  assert.equal(strike.preview.chance, TUNING.bladeMelee.baseChance);
  assert.equal(strike.dealt, TUNING.bladeMelee.damage);
});

test('after the alarm, a blade leaves its post to reach a turtle within its hold range, then strikes', () => {
  const s = fresh(true);
  hideSquad(s);
  put(s, 'tide', 8, 5);
  put(s, 'blade-b1', 12, 2); // out of the way
  const events = endSquadTurn(s, always(0.99));
  assert.deepEqual(at(s, 'blade-a1'), [7, 5]); // three steps to its post, beside Tide
  assert.ok(attacks(events).some((r) => r.preview.attackerId === 'blade-a1' && r.preview.targetId === 'tide'));
});

test('after the alarm, a blade does not chase a turtle beyond its hold range', () => {
  const s = fresh(true);
  hideSquad(s);
  put(s, 'blade-a2', 4, 7); // away from its post at (7,6)
  put(s, 'tide', 2, 6); // (2,7) beside Tide is two steps away, but six from the post
  const before = Math.abs(4 - 7) + Math.abs(7 - 6);
  const events = endSquadTurn(s, always(0.99));
  assert.ok(!attacks(events).some((r) => r.preview.attackerId === 'blade-a2'));
  const a2 = getUnit(s, 'blade-a2');
  assert.ok(Math.abs(a2.x - 7) + Math.abs(a2.y - 6) < before, 'it walks back toward its post');
});

test('a lookout shoots a turtle in an open lane after the alarm, with the previewed chance', () => {
  const s = fresh(true);
  hideSquad(s);
  put(s, 'tide', 10, 4); // three tiles below lookout-n at (10,1), open pumps between
  getUnit(s, 'lookout-n').actions = 2;
  const expected = TUNING.lookoutShot.baseChance - TUNING.lookoutShot.falloffPerTile * 2;
  assert.equal(previewAttack(s, 'lookout-n', 'tide', 'shot').chance, expected);
  getUnit(s, 'lookout-n').actions = 0;

  const hit = attacks(runGuardTurn(s, always(0))).find((r) => r.preview.attackerId === 'lookout-n');
  assert.ok(hit && hit.hit && hit.preview.chance === expected);
  assert.equal(getUnit(s, 'tide').hp, getUnit(s, 'tide').maxHp - TUNING.lookoutShot.damage);
  assert.deepEqual(at(s, 'lookout-n'), [10, 1]); // a lookout does not move
});

test("cover blocks a lookout's shot", () => {
  const s = fresh(true);
  hideSquad(s);
  put(s, 'tide', 9, 5); // behind the cover at (9,4) from lookout-n, and (9,7) from lookout-s
  const shots = attacks(runGuardTurn(s, always(0))).filter((r) => r.preview.kind === 'shot');
  assert.equal(shots.length, 0); // both lookouts are in range, so the cover is what stops them
});

test('a turtle at 0 hit points is downed and stays down', () => {
  const s = fresh(true);
  hideSquad(s);
  const tide = getUnit(s, 'tide');
  put(s, 'tide', 4, 4); // beside blade-a1 at (5,4)
  tide.hp = TUNING.bladeMelee.damage;
  const first = attacks(endSquadTurn(s, always(0)));
  assert.ok(first.some((r) => r.preview.targetId === 'tide' && r.targetDowned));
  assert.equal(tide.hp, 0);
  assert.equal(tide.downed, true);
  assert.equal(tide.actions, 0); // no actions on the new squad turn

  const later = attacks([...endSquadTurn(s, always(0)), ...endSquadTurn(s, always(0))]);
  assert.equal(later.filter((r) => r.preview.targetId === 'tide').length, 0); // guards ignore the body
  assert.equal(tide.downed, true);
  assert.equal(tide.actions, 0);
});

test('a patrolling blade does not stop on a body', () => {
  const s = fresh();
  hideSquad(s);
  put(s, 'flip', 2, 4); // blade-a1's third step and waypoint
  getUnit(s, 'flip').downed = true;
  endSquadTurn(s, always(0.99));
  assert.deepEqual(at(s, 'blade-a1'), [3, 4]);
  endSquadTurn(s, always(0.99));
  assert.deepEqual(at(s, 'blade-a1'), [2, 6]); // steps over the body and walks on
  assert.equal(s.alarm, false); // a body is not a turtle in view
});
