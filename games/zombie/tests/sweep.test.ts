import assert from 'node:assert/strict';
import { test } from 'node:test';
import { sweepPolygon } from '../src/render/sweep';

// The recovery sweep's geometry (DESIGN §29 *Cooldowns*): a wedge of the button, clockwise from 12 o'clock.

const area = (p: [number, number][]): number => {
  let a = 0;
  for (let i = 0; i < p.length; i++) {
    const [x1, y1] = p[i]!;
    const [x2, y2] = p[(i + 1) % p.length]!;
    a += x1 * y2 - x2 * y1;
  }
  return Math.abs(a) / 2;
};

test('a ready button has no sweep and a fresh wait covers the whole button', () => {
  assert.deepEqual(sweepPolygon(48, 48, 0), []);
  assert.ok(Math.abs(area(sweepPolygon(48, 48, 1)) - 48 * 48) < 1e-6);
});

test('the dark wedge shrinks in proportion: half and a quarter of a square button', () => {
  assert.ok(Math.abs(area(sweepPolygon(48, 48, 0.5)) - (48 * 48) / 2) < 1e-6);
  assert.ok(Math.abs(area(sweepPolygon(48, 48, 0.25)) - (48 * 48) / 4) < 1e-6);
  assert.ok(Math.abs(area(sweepPolygon(48, 48, 0.75)) - (48 * 48 * 3) / 4) < 1e-6);
});

test('half left is the left half: the lit side grows clockwise from the top', () => {
  const p = sweepPolygon(48, 48, 0.5);
  assert.ok(p.every(([x]) => x <= 24 + 1e-6));
});

test('the polygon stays inside a non-square button', () => {
  for (const left of [0.05, 0.3, 0.6, 0.95]) {
    for (const [x, y] of sweepPolygon(60, 40, left)) assert.ok(x >= -1e-6 && x <= 60 + 1e-6 && y >= -1e-6 && y <= 40 + 1e-6);
  }
});
