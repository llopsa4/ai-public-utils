import assert from 'node:assert/strict';
import { test } from 'node:test';
import { isConcealed } from '../src/sim/alarm';
import { resolveAttack } from '../src/sim/combat';
import { endSquadTurn } from '../src/sim/turn';
import { getUnit } from '../src/sim/units';
import { moveUnit } from '../src/sim/turn';
import { always, attacks, fresh, hideSquad, put } from './helpers';

/** Brick heads for (4,5) and is seen by blade-a1 (at 5,4) two tiles away, at (3,4), where the move stops. */
function spotted() {
  const s = fresh();
  const move = moveUnit(s, 'brick', 4, 5);
  assert.ok(move.ok && move.spottedBy.includes('blade-a1'));
  assert.deepEqual(move.path[move.path.length - 1], { x: 3, y: 4 });
  return s;
}

test('a spotting guard raises the alarm at the start of the next guards\' turn, which spends that turn', () => {
  const s = spotted();
  const a1 = getUnit(s, 'blade-a1');
  const [x, y] = [a1.x, a1.y];
  const events = endSquadTurn(s, always(0.99));
  assert.deepEqual(events[0], { type: 'alarm', unitId: 'blade-a1' });
  assert.equal(s.alarm, true);
  assert.ok(s.units.filter((u) => u.side === 'guard').every((g) => g.alerted), 'the alarm alerts every guard');
  assert.ok(!events.some((e) => (e.type === 'move' && e.unitId === 'blade-a1') || (e.type === 'attack' && e.result.preview.attackerId === 'blade-a1')));
  assert.deepEqual([a1.x, a1.y], [x, y]);
});

test('downing the witness before the guards\' turn silences them: no alarm', () => {
  const s = spotted();
  const a1 = getUnit(s, 'blade-a1');
  a1.hp = 1; // one shuriken hit
  resolveAttack(s, 'brick', 'blade-a1', 'shuriken', 0);
  assert.equal(a1.downed, true);
  assert.equal(isConcealed(s), true); // the only one who saw is down
  const events = endSquadTurn(s, always(0.99));
  assert.ok(!events.some((e) => e.type === 'alarm'));
  assert.equal(s.alarm, false);
});

test('an attacked guard who survives is alerted and raises the alarm, even unseen', () => {
  const s = fresh();
  hideSquad(s);
  put(s, 'flip', 4, 4); // beside blade-a1, and blade-a1 has not looked yet
  resolveAttack(s, 'flip', 'blade-a1', 'melee', 0.99); // a miss
  assert.equal(getUnit(s, 'blade-a1').alerted, true);
  assert.equal(isConcealed(s), false);
  endSquadTurn(s, always(0.99));
  assert.equal(s.alarm, true);
});

test('the alarm spawns no one; alerted blades go to hold the pump floor and the exit', () => {
  const s = fresh(true);
  hideSquad(s);
  const count = s.units.length;
  for (let turn = 0; turn < 4; turn++) assert.equal(attacks(endSquadTurn(s, always(0.99))).length, 0);
  assert.equal(s.units.length, count);
  for (const g of s.units.filter((u) => u.kind === 'blade')) assert.deepEqual([g.x, g.y], [g.post.x, g.post.y], `${g.id} holds its post`);
  // Patrol A holds the pump floor's west door, patrol B the exit approach.
  assert.deepEqual(
    s.units.filter((u) => u.kind === 'blade').map((g) => [g.id, g.post.x, g.post.y]),
    [
      ['blade-a1', 7, 5],
      ['blade-a2', 7, 6],
      ['blade-b1', 14, 5],
      ['blade-b2', 14, 6],
    ],
  );
});

test('a mission can start exposed: the alarm is already up', () => {
  const s = fresh(true);
  assert.equal(s.alarm, true);
  assert.equal(isConcealed(s), false);
  assert.ok(s.units.filter((u) => u.side === 'guard').every((g) => g.alerted));
});
