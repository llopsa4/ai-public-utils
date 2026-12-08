import assert from 'node:assert/strict';
import { test } from 'node:test';
import { isConcealed } from '../src/sim/alarm';
import { key } from '../src/sim/path';
import { firstSeenStep, moveUnit } from '../src/sim/turn';
import { getUnit, TUNING } from '../src/sim/units';
import { canSee, riskyTiles, watchers } from '../src/sim/vision';
import { fresh, put } from './helpers';

test('a guard sees within its radius; walls and cover block the line', () => {
  const s = fresh();
  const a1 = getUnit(s, 'blade-a1'); // (5,4), sight 2
  assert.equal(TUNING.sight.blade, 2);
  assert.equal(canSee(s, a1, { x: 5, y: 6 }), true); // two tiles, open floor
  assert.equal(canSee(s, a1, { x: 5, y: 7 }), false); // three tiles: out of range
  assert.equal(canSee(s, a1, { x: 4, y: 5 }), true); // diagonal neighbour
  assert.equal(canSee(s, a1, { x: 3, y: 6 }), false); // 2,2 diagonal is outside the circle
  assert.equal(canSee(s, a1, { x: 7, y: 4 }), false); // the wall at (6,4) is between
  put(s, 'blade-b1', 8, 3);
  assert.equal(canSee(s, getUnit(s, 'blade-b1'), { x: 10, y: 3 }), false); // the cover at (9,3) is between
  assert.equal(canSee(s, getUnit(s, 'blade-b1'), { x: 8, y: 1 }), true); // the walkway, open
});

test('the squad starts concealed and unseen; the entry is a safe tile', () => {
  const s = fresh();
  assert.equal(isConcealed(s), true);
  const risky = riskyTiles(s);
  for (const t of s.units.filter((u) => u.side === 'squad')) assert.equal(risky.has(key(t.x, t.y)), false, `${t.id} starts unseen`);
  assert.ok(risky.has(key(5, 6)), 'tiles near a patrol are marked');
});

test('a safe move keeps the squad concealed', () => {
  const s = fresh();
  const move = moveUnit(s, 'brick', 2, 5); // (2,5) is out of every guard's sight
  assert.ok(move.ok);
  assert.deepEqual(move.spottedBy, []);
  assert.equal(move.path.length, 2);
  assert.deepEqual([getUnit(s, 'brick').x, getUnit(s, 'brick').y], [2, 5]);
  assert.equal(isConcealed(s), true);
});

test('a move that reveals the squad stops on the first seen tile and alerts the guards who see it', () => {
  const s = fresh();
  // (6,5) is the corridor's door to the pump floor; the shortest path passes blade-a1 at (5,4).
  const tide = getUnit(s, 'tide');
  const move = moveUnit(s, 'tide', 6, 5); // 7 steps: a dash
  assert.ok(move.ok);
  const end = move.path[move.path.length - 1];
  assert.notDeepEqual([end.x, end.y], [6, 5], 'the move stops short');
  assert.deepEqual([tide.x, tide.y], [end.x, end.y]);
  assert.ok(move.spottedBy.length > 0);
  for (const id of move.spottedBy) assert.equal(getUnit(s, id).alerted, true);
  assert.equal(isConcealed(s), false);
  // Every tile before the stop was unseen at the time.
  const before = fresh();
  assert.equal(firstSeenStep(before, move.path), move.path.length - 1);
  // A dash stopped within move range costs one action.
  assert.equal(move.cost, move.path.length <= TUNING.moveRange ? 1 : 2);
  assert.equal(tide.actions, TUNING.actionsPerTurn - move.cost);
});

test('only unalerted guards spot; nothing is risky after the alarm', () => {
  const s = fresh();
  const a1 = getUnit(s, 'blade-a1');
  assert.ok(watchers(s, { x: 5, y: 6 }).includes(a1));
  a1.alerted = true;
  assert.ok(!watchers(s, { x: 5, y: 6 }).includes(a1)); // already alerted: no new spotting
  const exposed = fresh(true);
  assert.equal(riskyTiles(exposed).size, 0);
  assert.equal(isConcealed(exposed), false);
  const move = moveUnit(exposed, 'tide', 4, 5);
  assert.ok(move.ok && move.spottedBy.length === 0 && move.path.length > 0);
});
