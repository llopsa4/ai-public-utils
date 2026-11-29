// Z134: raiders on one spot are drawn apart (DESIGN §25 *Drawn apart*). Drawing and picking only.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { type Offset, SPREAD_MAX, easeOffsets, spreadOffsets } from '../src/render/spread';

const pile = (n: number, x = 40, y = 55) => Array.from({ length: n }, (_, i) => ({ id: `r${i}`, x, y }));
const length = (o: Offset): number => Math.hypot(o.dx, o.dy);

/** The smallest distance between any two drawn places. */
function closest(units: { id: string; x: number; y: number }[]): number {
  const offs = spreadOffsets(units);
  const at = units.map((u) => [u.x + (offs.get(u.id)?.dx ?? 0), u.y + (offs.get(u.id)?.dy ?? 0)] as const);
  let best = Infinity;
  for (let i = 0; i < at.length; i++) for (let j = i + 1; j < at.length; j++) best = Math.min(best, Math.hypot(at[i]![0] - at[j]![0], at[i]![1] - at[j]![1]));
  return best;
}

test('ten raiders on one tile get distinct places within the limit', () => {
  const offs = spreadOffsets(pile(10));
  assert.equal(offs.size, 10);
  for (const o of offs.values()) assert.ok(length(o) <= SPREAD_MAX + 1e-9);
  assert.ok(closest(pile(10)) > 0.4);
});

test('two raiders part left and right on screen', () => {
  const [a, b] = [...spreadOffsets(pile(2)).values()];
  // screen x follows dx - dy, screen y follows dx + dy
  assert.ok(Math.abs(a!.dx - a!.dy - (b!.dx - b!.dy)) > 1);
  assert.ok(Math.abs(a!.dx + a!.dy - (b!.dx + b!.dy)) < 1e-9);
});

test('raiders a part of a tile from each other still end up apart', () => {
  const units = [
    { id: 'a', x: 10, y: 10 },
    { id: 'b', x: 10.3, y: 10.1 },
    { id: 'c', x: 9.8, y: 10.2 },
  ];
  for (const o of spreadOffsets(units).values()) assert.ok(length(o) <= SPREAD_MAX + 1e-9);
  assert.ok(closest(units) > 0.4);
});

test('a lone raider gets none', () => {
  assert.equal(spreadOffsets(pile(1)).size, 0);
  assert.equal(spreadOffsets([{ id: 'a', x: 1, y: 1 }, { id: 'b', x: 2, y: 1 }]).size, 0);
});

test('the order of the list does not matter', () => {
  const units = [...pile(6), { id: 'far', x: 20, y: 20 }];
  const a = spreadOffsets(units);
  const b = spreadOffsets([...units].reverse());
  assert.deepEqual([...a].sort(), [...b].sort());
});

test('offsets ease in and ease home without a jump, then are dropped', () => {
  const target = spreadOffsets(pile(2));
  let now = easeOffsets(new Map(), target, 16);
  const full = length(target.get('r0')!);
  assert.ok(length(now.get('r0')!) > 0 && length(now.get('r0')!) < full / 3);
  for (let i = 0; i < 100; i++) now = easeOffsets(now, target, 16);
  assert.ok(Math.abs(length(now.get('r0')!) - full) < 0.001);
  now = easeOffsets(now, new Map(), 16);
  assert.ok(length(now.get('r0')!) > full / 2);
  for (let i = 0; i < 100; i++) now = easeOffsets(now, new Map(), 16);
  assert.equal(now.size, 0);
});
