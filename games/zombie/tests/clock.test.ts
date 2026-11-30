// H4 (DESIGN §28 *Time*, *Winter*): the hut's day clock, its speeds, light and temperature.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { DAY_TICKS, LIGHT_TICKS, SPEEDS, darkness, dayOf, frameTicks, phaseOf, temperatureAt, turnAt } from '../src/sim/clock';
import { stepBase } from '../src/sim/base';
import { createHut } from '../src/sim/hut';
import { TICK_HZ } from '../src/sim/time';

test('a day is 10 minutes at 1x: 7 of daylight and 3 of night, from day 16 to day 30', () => {
  assert.equal(DAY_TICKS, 600 * TICK_HZ);
  assert.equal(LIGHT_TICKS, 420 * TICK_HZ);
  assert.deepEqual([dayOf(0), dayOf(DAY_TICKS - 1), dayOf(DAY_TICKS), dayOf(14 * DAY_TICKS), dayOf(20 * DAY_TICKS)], [16, 16, 17, 30, 30]);
});

test('dawn and dusk fire at the right ticks at every speed, sooner the faster the speed', () => {
  assert.deepEqual(SPEEDS, [1, 2, 3]);
  for (const speed of SPEEDS) {
    const turns: [string, number, number][] = []; // what, on which tick, after how many real seconds
    let tick = 0;
    let acc = 0;
    const dt = 1000 / 60;
    for (let frame = 1; tick < 2 * DAY_TICKS; frame++) {
      const f = frameTicks(acc, dt, speed);
      acc = f.acc;
      for (let i = 0; i < f.ticks; i++) {
        const turn = turnAt(++tick);
        if (turn) turns.push([turn, tick, (frame * dt) / 1000]);
      }
    }
    assert.deepEqual(turns.map(([what, at]) => [what, at]).slice(0, 4), [['dusk', 4200], ['dawn', 6000], ['dusk', 10200], ['dawn', 12000]], `${speed}x`);
    for (const [, at, seconds] of turns) assert.ok(Math.abs(seconds - at / TICK_HZ / speed) < 0.2, `${speed}x: tick ${at} after ${seconds} s`);
  }
  assert.equal(turnAt(0), null); // the morning the hut starts
});

test('a slow frame carries its time over and a stall never bursts the sim forward', () => {
  assert.deepEqual(frameTicks(0, 50, 1), { ticks: 0, acc: 50 });
  assert.deepEqual(frameTicks(50, 60, 1), { ticks: 1, acc: 10 });
  assert.equal(frameTicks(0, 5000, 1).ticks, 2);
  assert.equal(frameTicks(0, 5000, 3).ticks, 7);
});

test('light: full day, darkening through dusk, dark all night, brightening to the next morning', () => {
  assert.deepEqual([phaseOf(0), phaseOf(LIGHT_TICKS - 1), phaseOf(LIGHT_TICKS), phaseOf(DAY_TICKS - 1), phaseOf(DAY_TICKS)], ['day', 'dusk', 'night', 'dawn', 'day']);
  assert.equal(darkness(0), 0);
  assert.equal(darkness(LIGHT_TICKS), 1);
  assert.equal(darkness(DAY_TICKS), 0);
  let last = 0;
  for (let t = 0; t <= DAY_TICKS; t++) {
    const d = darkness(t);
    assert.ok(d >= 0 && d <= 1);
    assert.ok(Math.abs(d - last) < 0.01, `no jump in the light at tick ${t}`);
    last = d;
  }
});

test('nights are colder than their days, it cools into winter and night 30 is the coldest', () => {
  const nights: number[] = [];
  for (let d = 0; d < 15; d++) {
    const day = temperatureAt(d * DAY_TICKS);
    const night = temperatureAt(d * DAY_TICKS + LIGHT_TICKS);
    assert.ok(night < day, `day ${16 + d}`);
    if (d > 0) assert.ok(night <= nights[d - 1]!, `night ${16 + d} is no warmer than the one before`);
    nights.push(night);
  }
  assert.ok(nights.slice(0, -1).every((n) => nights[14]! < n), 'night 30 is the coldest');
});

test('the hut goes on through a night into the next day: nothing is won or lost', () => {
  const s = createHut();
  for (let i = 0; i < DAY_TICKS + 100; i++) stepBase(s);
  assert.deepEqual([s.status, s.enemies.length, dayOf(s.tick)], ['playing', 0, 17]);
});
