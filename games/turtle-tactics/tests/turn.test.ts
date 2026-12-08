import assert from 'node:assert/strict';
import { test } from 'node:test';
import rescue from '../src/data/rescue.json';
import { resolveAttack } from '../src/sim/combat';
import { parseMap, type MapData } from '../src/sim/grid';
import { key } from '../src/sim/path';
import { createRng } from '../src/sim/rng';
import { endSquadTurn, moveOptions, moveUnit } from '../src/sim/turn';
import { createMission, getUnit, TUNING } from '../src/sim/units';

// Exposed (after the alarm), so spotting never cuts a path short: these tests cover the movement rules.
const fresh = () => createMission(parseMap(rescue as MapData), { exposed: true });

test('a unit starts its turn with two actions; guards start with none', () => {
  const s = fresh();
  assert.equal(getUnit(s, 'tide').actions, 2);
  assert.equal(getUnit(s, 'blade-a1').actions, 0);
});

test('a standard move spends one action and a dash spends both', () => {
  const s = fresh();
  const opts = moveOptions(s, 'brick');
  assert.equal(opts.get(key(2, 5))?.cost, 1); // 2 steps from (0,5)
  assert.equal(opts.get(key(3, 4))?.cost, 1); // 4 steps round the cover: the edge of a standard move
  assert.equal(opts.get(key(4, 4))?.cost, 2); // 5 steps: a dash
  assert.equal(opts.get(key(6, 5))?.cost, 2); // 8 steps: the edge of a dash
  assert.equal(opts.has(key(7, 5)), false); // 9 steps: out of reach

  const move = moveUnit(s, 'brick', 2, 5);
  assert.ok(move.ok && move.cost === 1);
  assert.equal(getUnit(s, 'brick').actions, 1);

  const dash = moveUnit(s, 'tide', 4, 5);
  assert.ok(dash.ok && dash.cost === 2);
  assert.equal(getUnit(s, 'tide').actions, 0);
});

test('with one action left a unit can only make a standard move', () => {
  const s = fresh();
  moveUnit(s, 'brick', 2, 5);
  const opts = moveOptions(s, 'brick');
  assert.ok([...opts.values()].every((o) => o.cost === 1 && o.steps <= TUNING.moveRange));
  assert.equal(moveUnit(s, 'brick', 5, 5).ok, false); // 5 steps from (2,5) needs a dash
});

test('an attack spent as the first action ends the unit\'s turn', () => {
  const s = fresh();
  const cog = getUnit(s, 'cog');
  cog.x = 4; // next to blade-a1 at (5,4)
  cog.y = 4;
  resolveAttack(s, 'cog', 'blade-a1', 'melee', 0.99); // a miss still ends the turn
  assert.equal(cog.actions, 0);
  assert.equal(moveUnit(s, 'cog', 3, 4).ok, false);
  assert.equal(moveOptions(s, 'cog').size, 0);
});

test('units cannot walk through standing units or end on them', () => {
  const s = fresh();
  assert.equal(moveOptions(s, 'tide').has(key(0, 5)), false); // Brick's tile
  assert.equal(moveOptions(s, 'tide').has(key(5, 4)), false); // blade-a1's tile
  assert.equal(moveUnit(s, 'tide', 4, 4).ok, true); // an open tile
  assert.equal(moveUnit(s, 'brick', 4, 4).ok, false); // now occupied
});

test('ending the squad turn restores actions and advances the turn', () => {
  const s = fresh();
  moveUnit(s, 'tide', 4, 4);
  getUnit(s, 'flip').downed = true;
  endSquadTurn(s, createRng(1));
  assert.equal(s.turn, 2);
  assert.equal(getUnit(s, 'tide').actions, 2);
  assert.equal(getUnit(s, 'flip').actions, 0);
});
