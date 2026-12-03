import assert from 'node:assert/strict';
import { test } from 'node:test';
import { orderOpen, orderTakedown } from '../src/sim/abilities';
import { createBase, orderCook, orderFix, orderMove as baseMove, stepBase } from '../src/sim/base';
import { type MissionState, createMission, orderAttack, orderHold, orderMove, stepMission } from '../src/sim/mission';
import { orderTrap } from '../src/sim/traps';
import { moveMode } from '../src/sim/vision';
import { ACTIONS, BINDABLE, bindKey, keyLabel, keyNameOf, resolveKeys } from '../src/sim/keymap';

// Z144 (DESIGN §29 *Run*): a held run key makes any order run, not only a move; no run flag, no running.

const open = (n: number): string[] => Array.from({ length: n }, () => '.'.repeat(n));
const field = (): MissionState =>
  createMission({
    map: open(40),
    win: 'squatters',
    survivors: [{ id: 'cass', kind: 'fighter', x: 5, y: 5 }],
    enemies: [{ id: 'h1', kind: 'human', x: 30, y: 30 }],
    crates: [{ id: 'c1', x: 20, y: 5, food: 1, scrap: 1 }],
  });
const cass = (s: MissionState) => s.survivors[0]!;

test('an attack order given with run closes in at a run; without it, at a walk', () => {
  for (const run of [true, false]) {
    const s = field();
    orderAttack(s, ['cass'], 'h1', run);
    for (let i = 0; i < 5; i++) stepMission(s);
    assert.equal(cass(s).path.length > 0, true);
    assert.equal(moveMode(cass(s)), run ? 'run' : 'walk');
  }
});

test('a crate and a takedown order run too', () => {
  const s = field();
  assert.ok(orderOpen(s, 'cass', 'c1', true));
  for (let i = 0; i < 5; i++) stepMission(s);
  assert.equal(moveMode(cass(s)), 'run');
  const t = field();
  assert.ok(orderTakedown(t, 'cass', 'h1', true));
  for (let i = 0; i < 5; i++) stepMission(t);
  assert.equal(moveMode(cass(t)), 'run');
  const w = field();
  assert.ok(orderOpen(w, 'cass', 'c1'));
  for (let i = 0; i < 5; i++) stepMission(w);
  assert.equal(moveMode(cass(w)), 'walk');
});

test('a plain order after a running one walks: the run flag belongs to the order', () => {
  const s = field();
  orderAttack(s, ['cass'], 'h1', true);
  stepMission(s);
  orderMove(s, ['cass'], [10, 5]);
  assert.equal(cass(s).running, false);
  assert.equal(cass(s).run, false);
  orderAttack(s, ['cass'], 'h1', true);
  orderHold(s, 'cass', [10, 5]);
  assert.equal(cass(s).run, false);
});

test('a fix, a cook and a trap order run in the base', () => {
  const fix = createBase({ foodOn: true, calm: true });
  assert.equal(orderFix(fix, 'fighter', 'door', true), 'ok');
  for (let i = 0; i < 5; i++) stepBase(fix);
  assert.equal(moveMode(fix.survivors[0]!), 'run');

  const cook = createBase({ foodOn: true, calm: true });
  assert.equal(orderCook(cook, 'fighter', true), 'ok');
  for (let i = 0; i < 5; i++) stepBase(cook);
  assert.equal(moveMode(cook.survivors[0]!), 'run');

  const trap = createBase({ calm: true });
  const [ux, uy] = [trap.survivors[0]!.x, trap.survivors[0]!.y];
  assert.equal(orderTrap(trap, 'fighter', 'spike', Math.round(ux) + 6, Math.round(uy), true), 'ok');
  for (let i = 0; i < 5; i++) stepBase(trap);
  assert.equal(moveMode(trap.survivors[0]!), 'run');

  const walk = createBase({ calm: true });
  assert.equal(orderFix(walk, 'fighter', 'door'), 'ok');
  for (let i = 0; i < 5; i++) stepBase(walk);
  assert.equal(moveMode(walk.survivors[0]!), 'walk');
  void baseMove;
});

test('run is a rebindable action on Ctrl by default; Ctrl is a bindable key with a name and a label', () => {
  const run = ACTIONS.find((a) => a.id === 'run');
  assert.equal(run?.key, 'CTRL');
  assert.equal(keyNameOf(17), 'CTRL');
  assert.equal(keyLabel('CTRL'), 'Ctrl');
  assert.ok(BINDABLE.includes('CTRL'));
  assert.equal(resolveKeys(undefined).run, 'CTRL');
  const r = bindKey(undefined, 'run', 'P');
  assert.ok(r.ok);
  assert.equal(resolveKeys(r.ok ? r.overrides : undefined).run, 'P');
  const taken = bindKey(undefined, 'crouch', 'CTRL');
  assert.equal(taken.ok, false);
});
