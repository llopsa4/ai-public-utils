/**
 * The `?bench` scenario (DESIGN §9), shared by the Bench scene and `tests/perf.test.ts` so both time
 * the same work: map01 with water and ruins blocked, a 3×3 stand-in Headquarters near the centre
 * inside a square wall ring with a gap in each side, and zombies that walk from the map edges to the
 * Headquarters, wait there and are sent back to an edge. Pure TS, no Phaser.
 */

import { FlowField } from './flow';
import type { Grid } from './grid';
import { type Horde, type HordeWorld, ZState } from './horde';
import type { Rng } from './rng';

/** Terrain kinds zombies cannot enter (forest only slows later units, if ever). */
const BLOCKING_KINDS = ['water', 'ruin'];
/** Headquarters stand-in: top-left cell and size. */
const HQ = { cx: 45, cy: 47, size: 3 };
/** Half-width of the wall ring around the Headquarters centre, in cells. */
const RING = 7;
/** Seconds a zombie waits at the Headquarters before it is sent back to an edge. */
export const WAIT_S = 4;
/** Bench mix by variant index (walker, shambler, runner in figures.json). */
const MIX = [0.6, 0.3, 0.1];

export interface BenchSetup {
  world: HordeWorld;
  flow: FlowField;
  /** Cells the bench added (wall ring and Headquarters), for drawing. */
  walls: number[];
  hq: { cx: number; cy: number; size: number };
  /** Open, reachable edge cells where zombies enter. */
  spawns: number[];
  /** Open, reachable cells anywhere, for the first scatter. */
  open: number[];
}

/** Builds the scenario on `grid`. */
export function makeBench(grid: Grid): BenchSetup {
  const { width: w, height: h, cell } = grid;
  const blocked = new Uint8Array(w * h);
  for (let i = 0; i < w * h; i++) {
    if (BLOCKING_KINDS.includes(grid.kindAt(i % w, Math.floor(i / w))!)) blocked[i] = 1;
  }
  const walls: number[] = [];
  const wall = (x: number, y: number) => {
    if (x < 0 || y < 0 || x >= w || y >= h) return;
    const i = y * w + x;
    if (!walls.includes(i)) walls.push(i);
    blocked[i] = 1;
  };
  for (let y = HQ.cy; y < HQ.cy + HQ.size; y++) for (let x = HQ.cx; x < HQ.cx + HQ.size; x++) wall(x, y);
  const mx = HQ.cx + 1;
  const my = HQ.cy + 1;
  for (let d = -RING; d <= RING; d++) {
    if (Math.abs(d) <= 1) continue; // a 3-cell gap in the middle of each side
    wall(mx + d, my - RING);
    wall(mx + d, my + RING);
    wall(mx - RING, my + d);
    wall(mx + RING, my + d);
  }
  const targets: number[] = [];
  for (let y = HQ.cy - 1; y <= HQ.cy + HQ.size; y++) {
    for (let x = HQ.cx - 1; x <= HQ.cx + HQ.size; x++) {
      const i = y * w + x;
      if (!blocked[i]) targets.push(i);
    }
  }
  const flow = new FlowField(w, h);
  flow.build(blocked, targets);
  const spawns: number[] = [];
  const open: number[] = [];
  for (let i = 0; i < w * h; i++) {
    if (blocked[i] || flow.next[i] < 0) continue;
    open.push(i);
    const x = i % w;
    const y = (i - x) / w;
    if (x === 0 || y === 0 || x === w - 1 || y === h - 1) spawns.push(i);
  }
  return { world: { cell, width: w, height: h, blocked }, flow, walls, hq: HQ, spawns, open };
}

/** Top speed per variant from its gait: walkers and shamblers walk, runners run. */
export interface VariantSpeed {
  walk: number;
  runs: boolean;
  runRatio: number;
}

function pickVariant(r: number, variants: number): number {
  let acc = 0;
  for (let v = 0; v < Math.min(MIX.length, variants); v++) {
    acc += MIX[v];
    if (r < acc) return v;
  }
  return 0;
}

export function speedFor(s: VariantSpeed, rng: Rng): number {
  const base = s.runs ? s.walk * s.runRatio * 1.05 : s.walk;
  return base * rng.range(0.85, 1.15);
}

/** A random point inside cell `c`, kept away from its edges. */
function pointIn(setup: BenchSetup, c: number, rng: Rng): [number, number] {
  const { cell, width } = setup.world;
  const cx = c % width;
  const cy = (c - cx) / width;
  return [(cx + rng.range(0.3, 0.7)) * cell, (cy + rng.range(0.3, 0.7)) * cell];
}

/** Adds one zombie: anywhere open if `scatter`, else at a map edge. */
export function spawnBench(horde: Horde, setup: BenchSetup, speeds: VariantSpeed[], rng: Rng, scatter: boolean): void {
  const cells = scatter ? setup.open : setup.spawns;
  const [x, y] = pointIn(setup, cells[rng.int(cells.length)], rng);
  const v = pickVariant(rng.next(), speeds.length);
  horde.spawn(x, y, v, speedFor(speeds[v], rng), rng.next(), rng.range(-Math.PI, Math.PI));
}

/** Grows or shrinks the horde to `count` zombies. */
export function setBenchCount(horde: Horde, setup: BenchSetup, speeds: VariantSpeed[], rng: Rng, count: number): void {
  while (horde.count > count) horde.remove(horde.count - 1);
  while (horde.count < count) spawnBench(horde, setup, speeds, rng, true);
}

/** One bench tick: moves the horde and sends zombies that waited long enough back to an edge. */
export function stepBench(horde: Horde, setup: BenchSetup, rng: Rng, dt: number): void {
  horde.step(setup.flow, dt);
  for (let i = 0; i < horde.count; i++) {
    if (horde.state[i] === ZState.attack && horde.timer[i] > WAIT_S) {
      const [x, y] = pointIn(setup, setup.spawns[rng.int(setup.spawns.length)], rng);
      horde.teleport(i, x, y);
    }
  }
}

