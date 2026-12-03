import assert from 'node:assert/strict';
import { test } from 'node:test';
import { CURSORS, cursorFor, resolveClick } from '../src/render/click';

// Z45: what a left click does, and the cursor it earns (no Phaser). Running is the held run key, Z144, tested in run.test.ts.

test('a survivor is always selected, even when orders are not accepted', () => {
  assert.equal(resolveClick('survivor', true), 'select');
  assert.equal(resolveClick('survivor', false), 'select');
});

test('with a selection: enemy attacks, object uses, ground walks', () => {
  assert.equal(resolveClick('enemy', true), 'attack');
  assert.equal(resolveClick('object', true), 'use');
  assert.equal(resolveClick('ground', true), 'walk');
});

test('without a selection or while paused, orders do nothing; off the map does nothing', () => {
  for (const t of ['enemy', 'object', 'ground'] as const) assert.equal(resolveClick(t, false), 'nothing');
  assert.equal(resolveClick('none', true), 'nothing');
});

test('each action has its own cursor and a pending order shows the targeting one', () => {
  assert.equal(cursorFor('select', false), CURSORS.select);
  assert.equal(cursorFor('attack', false), CURSORS.attack);
  assert.equal(cursorFor('use', false), CURSORS.use);
  assert.equal(cursorFor('walk', false), CURSORS.walk);
  assert.equal(cursorFor('nothing', false), 'default');
  assert.equal(cursorFor('walk', true), CURSORS.target);
  assert.equal(new Set([CURSORS.select, CURSORS.attack, CURSORS.use, CURSORS.walk]).size, 4);
});
