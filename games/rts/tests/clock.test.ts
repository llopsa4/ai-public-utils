import assert from 'node:assert/strict';
import { test } from 'node:test';
import clockJson from '../src/data/clock.json';
import { Clock, type ClockData, type ClockEvent, loadClock } from '../src/sim/clock';

const data = clockJson as ClockData;
const HZ = 20;

test('data validates and rejects nonsense', () => {
  loadClock(data);
  assert.throws(() => loadClock({ ...data, dayLength: 0 }), /positive/);
  assert.throws(() => loadClock({ ...data, duskWarning: data.dayLength }), /duskWarning/);
  assert.throws(() => loadClock({ ...data, dawnFade: data.nightLength + 1 }), /dawnFade/);
  assert.throws(() => loadClock({ ...data, speeds: [] }), /speeds/);
});

test('a day is 2 minutes and its night 1 minute at 1x', () => {
  const c = new Clock(data);
  assert.equal(c.cycleSeconds, 180);
  assert.equal(c.phase, 'day');
  assert.equal(c.day, 1);
  assert.equal(c.phaseSecondsLeft, 120);
  for (let i = 0; i < 120 * HZ; i++) c.step();
  assert.equal(c.phase, 'night');
  assert.equal(c.day, 1);
  assert.equal(c.phaseSecondsLeft, 60);
  for (let i = 0; i < 60 * HZ; i++) c.step();
  assert.equal(c.phase, 'day');
  assert.equal(c.day, 2);
});

test('events fire once each, in order: dusk warning, night, dawn', () => {
  const c = new Clock(data);
  const log: Array<[ClockEvent, number, number]> = [];
  c.on((e, n) => log.push([e, n, c.tick]));
  for (let i = 0; i < 2 * 180 * HZ; i++) c.step();
  assert.deepEqual(
    log.map(([e, n]) => `${e}:${n}`),
    ['dusk-warning:1', 'night:1', 'dawn:2', 'dusk-warning:2', 'night:2', 'dawn:3'],
  );
  assert.equal(log[0][2], (120 - 15) * HZ);
  assert.equal(log[1][2], 120 * HZ);
});

test('warning covers the last 15 seconds of the day; darkness ramps up, holds, then fades at dawn', () => {
  const c = new Clock(data);
  assert.equal(c.warning, false);
  assert.equal(c.darkness, 0);
  c.tick = (120 - 15) * HZ;
  assert.equal(c.warning, true);
  c.tick = (120 - 7.5) * HZ;
  assert.ok(Math.abs(c.darkness - 0.5) < 1e-9);
  c.tick = 120 * HZ;
  assert.equal(c.warning, false);
  assert.equal(c.darkness, 1);
  c.tick = (120 + 30) * HZ;
  assert.equal(c.darkness, 1);
  c.tick = (180 - 5) * HZ;
  assert.ok(Math.abs(c.darkness - 0.5) < 1e-9);
  c.tick = 180 * HZ;
  assert.equal(c.darkness, 0);
});

test('pause and speed are state the scene reads', () => {
  const c = new Clock(data);
  assert.equal(c.speed, 1);
  c.setSpeedLevel(3);
  assert.equal(c.speed, 3);
  c.setSpeedLevel(99);
  assert.equal(c.speedLevel, 3);
  c.togglePause();
  assert.equal(c.paused, true);
  assert.equal(c.speed, 0);
  c.togglePause();
  assert.equal(c.speed, 1);
  c.setSpeedLevel(-4);
  assert.equal(c.paused, true);
});
