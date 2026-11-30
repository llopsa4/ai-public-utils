import assert from 'node:assert/strict';
import { test } from 'node:test';
import { BASE1, BASE2, baseKindOf } from '../src/scenes/baseKind';
import { SCENES } from '../src/sim/campaign';
import { createBase } from '../src/sim/base';
import { createBase2 } from '../src/sim/base2';

test('the scene data picks the base: none is Base 1, the campaign\'s Base 2 data is Base 2 (Z114)', () => {
  assert.equal(baseKindOf(), BASE1);
  assert.equal(baseKindOf({}), BASE1);
  assert.equal(baseKindOf(SCENES.base2!.data), BASE2);
  assert.equal(baseKindOf(BASE2.again(true)), BASE2);
  assert.equal(baseKindOf(BASE1.again(true)), BASE1);
});

test('each kind keeps its stage, walls and restart data', () => {
  assert.equal(BASE1.stage, 'base1');
  assert.equal(BASE2.stage, 'base2');
  assert.equal(BASE1.walls, 'cabin');
  assert.equal(BASE2.walls, 'lodge');
  assert.deepEqual(BASE1.again(true), {});
  assert.deepEqual(BASE2.again(true), { base2: true, retry: true, restart: false });
  assert.deepEqual(BASE2.again(false), { base2: true, retry: false, restart: true });
  assert.ok(BASE2.breaches.length > 0 && BASE1.breaches.length === 0);
});

test('the texts match what the scene showed before the split', () => {
  assert.equal(BASE1.quitNote(true, 0), 'Continue resumes at the herd warning.');
  assert.equal(BASE1.quitNote(false, 0), 'Progress in this scene is lost; Continue starts it again from its beginning.');
  assert.equal(BASE2.quitNote(true, 1), 'Continue resumes before wave 2.');
  assert.equal(BASE1.resumeToast(0), 'Back at the herd warning');
  assert.equal(BASE2.resumeToast(2), 'Back before wave 3');
  assert.match(BASE2.failBanner(createBase2(), true, 0), /\nEnter: retry from wave 1\nR: restart Base 2$/);
  assert.match(BASE1.failBanner(createBase(), false, 0), /\nPress any key to try again\.$/);
  assert.equal(BASE1.comingFrom(createBase()), null); // before the herd warning
  assert.equal(BASE2.edgeText(createBase2(), 'x'), ''); // before the first wave's warning
  assert.equal(BASE1.edgeText(createBase(), 'Herd in 1:00'), 'Herd in 1:00');
});
