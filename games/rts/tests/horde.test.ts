import assert from 'node:assert/strict';
import { test } from 'node:test';
import map01 from '../src/data/map01.json';
import { makeBench, setBenchCount, stepBench } from '../src/sim/benchSetup';
import { FlowField, UNREACHABLE } from '../src/sim/flow';
import { Grid } from '../src/sim/grid';
import { Horde, type HordeWorld, ZState } from '../src/sim/horde';
import { Rng } from '../src/sim/rng';
import { SpatialHash } from '../src/sim/spatial';

const DT = 1 / 20;

/** A world from rows of '.' (open) and '#' (blocked), 32 px cells. */
function world(rows: string[]): HordeWorld {
  const width = rows[0].length;
  const blocked = new Uint8Array(width * rows.length);
  rows.forEach((r, y) => {
    for (let x = 0; x < width; x++) blocked[y * width + x] = r[x] === '#' ? 1 : 0;
  });
  return { cell: 32, width, height: rows.length, blocked };
}

test('rng is repeatable per seed and stays in range', () => {
  const a = new Rng(7);
  const b = new Rng(7);
  for (let i = 0; i < 100; i++) {
    const v = a.next();
    assert.equal(v, b.next());
    assert.ok(v >= 0 && v < 1);
  }
  assert.notEqual(new Rng(1).next(), new Rng(2).next());
});

test('flow field: distances in tenths of a cell, 14 per diagonal, no corner cutting', () => {
  const w = world(['.....', '.....', '.....']);
  const f = new FlowField(w.width, w.height);
  f.build(w.blocked, [0]);
  assert.equal(f.dist[0], 0);
  assert.equal(f.dist[4], 40);
  assert.equal(f.dist[2 * 5 + 2], 28);
  assert.equal(f.next[0], -1);
  assert.equal(f.next[1 * 5 + 1], 0); // diagonal step straight to the target

  const c = world(['.#', '..']);
  const g = new FlowField(2, 2);
  g.build(c.blocked, [0]);
  assert.equal(g.dist[3], 20, 'must go round the wall corner, not cut it');
  assert.equal(g.next[3], 2);
});

test('flow field: walled-off cells are unreachable and blocked targets ignored', () => {
  const w = world(['..#..', '..#..', '..#..']);
  const f = new FlowField(5, 3);
  f.build(w.blocked, [0, 2]);
  assert.equal(f.dist[4], UNREACHABLE);
  assert.equal(f.next[4], -1);
  assert.equal(f.dist[2], UNREACHABLE);
  const v = f.version;
  f.build(w.blocked, [4]);
  assert.equal(f.version, v + 1);
  assert.equal(f.dist[4], 0);
  assert.equal(f.dist[0], UNREACHABLE);
});

test('spatial hash returns every entity near a point and sorts all of them', () => {
  const xs = new Float32Array([5, 15, 100, 31, 33, -50, 1e6]);
  const ys = new Float32Array([5, 5, 100, 31, 33, 5, 1e6]);
  const h = new SpatialHash(128, 128, 16, 2);
  h.build(xs, ys, xs.length); // grows past the starting capacity
  assert.equal(h.start[h.start.length - 1], xs.length);
  const seen: number[] = [];
  h.query(10, 10, 6, (j) => seen.push(j));
  for (const want of [0, 1, 5]) assert.ok(seen.includes(want), `missing ${want}`);
  assert.ok(!seen.includes(2));
  const all = Array.from(h.items.subarray(0, xs.length)).sort();
  assert.deepEqual(all, [0, 1, 2, 3, 4, 5, 6]);
});

test('a zombie follows the flow around a wall to the target', () => {
  const w = world([
    '..........',
    '..........',
    '########..',
    '..........',
    '..........',
  ]);
  const f = new FlowField(w.width, w.height);
  f.build(w.blocked, [4 * 10 + 1]);
  const h = new Horde(w, 4);
  h.spawn(1.5 * 32, 0.5 * 32, 0, 40, 0.5);
  let reached = -1;
  for (let t = 0; t < 400; t++) {
    h.step(f, DT);
    assert.ok(!h.blockedAt(h.x[0], h.y[0]), `inside a wall at tick ${t}`);
    if (h.state[0] === ZState.attack) {
      reached = t;
      break;
    }
  }
  assert.ok(reached > 0, 'never reached the target');
  // It had to walk east past the wall's end (column 8) before coming back west.
  assert.ok(reached * DT * 40 > 10 * 32, 'too fast: it must have gone through the wall');
});

test('zombies squeezing through a gap spread out instead of stacking', () => {
  const w = world([
    '..............',
    '..............',
    '..............',
    '######..######',
    '..............',
    '..............',
    '..............',
  ]);
  const f = new FlowField(w.width, w.height);
  f.build(w.blocked, [6 * 14 + 7]);
  const h = new Horde(w, 64);
  const rng = new Rng(3);
  for (let i = 0; i < 40; i++) h.spawn(rng.range(16, 14 * 32 - 16), rng.range(8, 2 * 32 - 8), 0, 30, rng.next());
  for (let t = 0; t < 600; t++) h.step(f, DT);
  let through = 0;
  for (let i = 0; i < h.count; i++) {
    assert.ok(!h.blockedAt(h.x[i], h.y[i]), `zombie ${i} inside a wall`);
    if (h.y[i] > 4 * 32) through++;
  }
  assert.ok(through >= 30, `only ${through} of 40 got through the gap`);
  // No two bodies may sit on top of each other (2 × radius apart is touching).
  let worst = Infinity;
  for (let i = 0; i < h.count; i++) {
    for (let j = i + 1; j < h.count; j++) worst = Math.min(worst, Math.hypot(h.x[i] - h.x[j], h.y[i] - h.y[j]));
  }
  assert.ok(worst > h.cfg.radius * 1.5, `two zombies only ${worst.toFixed(1)} px apart`);
});

test('staggering steers half the horde per tick but moves all of it', () => {
  const w = world(['..........', '..........']);
  const f = new FlowField(10, 2);
  f.build(w.blocked, [9]);
  const h = new Horde(w, 4, { stagger: 2 });
  h.spawn(16, 16, 0, 30, 0.1);
  h.spawn(16, 48, 0, 30, 0.2);
  h.step(f, DT);
  assert.ok(h.dvx[0] > 0 && h.dvx[1] === 0, 'tick 0 steers zombie 0 only');
  h.step(f, DT);
  assert.ok(h.dvx[1] > 0, 'tick 1 steers zombie 1');
  assert.ok(h.x[0] > 16 && h.x[1] > 16);
  assert.deepEqual([h.px[0] < h.x[0], h.py[0]], [true, h.y[0]]);
});

test('swap-remove keeps the other zombies intact', () => {
  const w = world(['....']);
  const h = new Horde(w, 2); // capacity grows past 2
  for (let i = 0; i < 20; i++) h.spawn(i, 16, i % 3, 10 + i, i / 20);
  h.remove(3);
  assert.equal(h.count, 19);
  assert.equal(h.x[3], 19);
  assert.equal(h.speed[3], 29);
  h.remove(18);
  assert.equal(h.count, 18);
});

test('bench scenario: same seed, same run; nobody ends up inside walls', () => {
  const grid = Grid.fromData(map01);
  const run = () => {
    const setup = makeBench(grid);
    const h = new Horde(setup.world, 300);
    const rng = new Rng(9);
    const speeds = [
      { walk: 22, runs: false, runRatio: 2.2 },
      { walk: 13, runs: false, runRatio: 1.6 },
      { walk: 38, runs: true, runRatio: 1.8 },
    ];
    setBenchCount(h, setup, speeds, rng, 300);
    for (let t = 0; t < 200; t++) stepBench(h, setup, rng, DT);
    return h;
  };
  const a = run();
  const b = run();
  assert.equal(a.count, 300);
  assert.deepEqual(Array.from(a.x.subarray(0, 300)), Array.from(b.x.subarray(0, 300)));
  for (let i = 0; i < a.count; i++) assert.ok(!a.blockedAt(a.x[i], a.y[i]), `zombie ${i} inside a wall`);
  const setup = makeBench(grid);
  assert.ok(setup.spawns.length > 50, 'edges must offer spawn cells');
  assert.ok(setup.walls.length > 40, 'the wall ring exists');
});
