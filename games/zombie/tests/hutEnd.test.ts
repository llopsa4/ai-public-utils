// H15 (DESIGN §28 *Build order*): Milestone 1 play runs to night 23; the dawn after it ends play with the
// "To be continued" card, once, and no earlier.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { DAY_TICKS, LAST_NIGHT, playEnds } from '../src/sim/clock';
import { stepHut, createHut } from '../src/sim/hut';
import story from '../src/data/story.json';

// Day 16 starts at tick 0, so day 24 (the dawn after night 23) starts at 8 days in.
const DAWN_AFTER_LAST_NIGHT = (24 - 16) * DAY_TICKS;

test('the last night is 23 and its dawn is the first tick of day 24 only', () => {
  assert.equal(LAST_NIGHT, 23);
  assert.equal(playEnds(DAWN_AFTER_LAST_NIGHT), true);
  assert.equal(playEnds(DAWN_AFTER_LAST_NIGHT + 1), false);
  assert.equal(playEnds(DAWN_AFTER_LAST_NIGHT - 1), false); // night 23 itself
  assert.equal(playEnds(DAWN_AFTER_LAST_NIGHT - DAY_TICKS), false); // the dawn of day 23
});

test('no end event before the dawn after night 23', () => {
  const s = createHut({ quiet: true });
  s.tick = DAWN_AFTER_LAST_NIGHT - DAY_TICKS - 1; // the tick just before the dawn of day 23
  stepHut(s);
  assert.equal(s.status, 'playing');
  assert.equal(s.events.some((e) => e.kind === 'hutEnd'), false);
});

test('the dawn after night 23 emits one hutEnd event, and the game is still playing', () => {
  const s = createHut({ quiet: true });
  s.tick = DAWN_AFTER_LAST_NIGHT - 1;
  stepHut(s);
  assert.equal(s.tick, DAWN_AFTER_LAST_NIGHT);
  assert.equal(s.status, 'playing');
  const ends = s.events.filter((e) => e.kind === 'hutEnd');
  assert.deepEqual(ends, [{ tick: DAWN_AFTER_LAST_NIGHT, kind: 'hutEnd' }]);
  stepHut(s); // the next tick is ordinary day 24
  assert.equal(s.events.filter((e) => e.kind === 'hutEnd').length, 1);
});

test('the card for the end is in the story', () => {
  assert.equal(story.cards.ToBeContinued, 'To be continued');
});
