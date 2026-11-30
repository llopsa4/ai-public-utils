// H2 (DESIGN §28 *Map*, *People*): what a tick costs on the hut's 128 x 128 map with 40 walkers going between home and
// work and 60 zombies. The map is a synthetic stand-in (hut.json arrives with H3) and the walkers are plain route
// followers (townsfolk arrive with H6), but pathing, zombie AI, herd marching and chewing are the game's own code.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { reachableTiles, route, walkPath } from '../src/sim/ai';
import { type BaseState, addZombie, createBase, stepBase } from '../src/sim/base';
import { COVER, FLOOR, type Grid, TREE, isBlocked, makeGrid, setTile } from '../src/sim/grid';
import type { Pt } from '../src/sim/path';

const SIZE = 128;
const MID = 64;
const WALKERS = 40;
const ZOMBIES = 60;
const WALKER_SPEED = 2; // tiles per second
/** Half side of the square palisade in the walled scenario. */
const WALL_R = 20;

/**
 * Budgets per tick. The sim shares the main thread with drawing and runs up to 30 ticks a second at 3x speed (§28
 * *Time*): a mean of 5 ms leaves most of each second to drawing, and a 95th percentile under one 60 Hz frame means a
 * heavy tick drops at most one frame.
 */
const MEAN_MS = 5;
const P95_MS = 16;
/**
 * The assertions allow this much over the budget: timings are wall-clock and `npm test` runs files in parallel, which
 * measured 2 to 3 times slower. A run alone (TESTING.md) prints OVER BUDGET when the real budget is missed.
 */
const SLACK = 3;

function lcg(seed: number): () => number {
  let v = seed >>> 0;
  return () => {
    v = (Math.imul(v, 1664525) + 1013904223) >>> 0;
    return v / 2 ** 32;
  };
}

const fill = (g: Grid, x0: number, y0: number, x1: number, y1: number, kind: typeof FLOOR | typeof TREE | typeof COVER): void => {
  for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) setTile(g, x, y, kind);
};

/** Thick forest, a central clearing with buildings, a creek with a ford in the east, an old logging track from the west. */
function hutGrid(rand: () => number): Grid {
  const g = makeGrid(SIZE);
  for (let y = 0; y < SIZE; y++) {
    for (let x = 0; x < SIZE; x++) if (Math.hypot(x - MID, y - MID) > 24 && rand() < 0.3) setTile(g, x, y, TREE);
  }
  fill(g, 98, 0, 99, SIZE - 1, TREE); // the creek (no water kind yet)
  fill(g, 98, 62, 99, 66, FLOOR); // the ford
  fill(g, 0, 63, MID, 65, FLOOR); // the logging track
  for (let y = MID - 15; y <= MID + 13; y += 7) {
    for (let x = MID - 15; x <= MID + 13; x += 7) if (x !== MID - 1 || y !== MID - 1) fill(g, x, y, x + 2, y + 2, COVER);
  }
  return g;
}

interface Walker {
  x: number;
  y: number;
  path: Pt[];
  facing: [number, number];
  home: Pt;
  job: Pt;
  toJob: boolean;
}

interface Town {
  s: BaseState;
  walkers: Walker[];
}

const take = <T>(rand: () => number, list: T[]): T => list.splice(Math.floor(rand() * list.length), 1)[0]!;

/**
 * A Base state moved onto the hut-sized map. `walled` puts a palisade of barricades round the clearing, which keeps the
 * walkers' jobs inside it and the zombies out.
 */
function town(walled: boolean): Town {
  const rand = lcg(128);
  const s = createBase({ calm: true });
  s.grid = hutGrid(rand);
  s.openings = [];
  s.roof = null;
  s.roofOpen = true;
  s.crates = [];
  if (walled) {
    for (let y = MID - WALL_R; y <= MID + WALL_R; y++) {
      for (let x = MID - WALL_R; x <= MID + WALL_R; x++) {
        if (Math.max(Math.abs(x - MID), Math.abs(y - MID)) !== WALL_R) continue;
        s.barricades.push({ x, y, hp: 100_000 }); // never broken: the zombies stay shut out for the whole run
        setTile(s.grid, x, y, COVER);
      }
    }
  }
  s.survivors.forEach((u, i) => {
    [u.x, u.y] = [MID - 2 + i, MID - 1];
    u.hp = u.maxHp = 1_000_000; // the run measures planning, not the fight
    u.path = [];
  });

  const open = reachableTiles(s.grid, [MID, MID]).map((k): Pt => [k % SIZE, Math.floor(k / SIZE)]);
  const off = ([x, y]: Pt): number => Math.max(Math.abs(x - MID), Math.abs(y - MID));
  const homes = open.filter((p) => off(p) <= 18);
  const near = open.filter((p) => off(p) <= 18); // cookhouse, workshop, gardens
  const woods = open.filter((p) => off(p) > 24 && off(p) <= 34); // woodcutters at the forest edge
  const far = open.filter((p) => p[0] > 104); // hunters across the creek
  const walkers: Walker[] = [];
  for (let i = 0; i < WALKERS; i++) {
    const home = take(rand, homes);
    const job = take(rand, walled || i < 20 ? near : i < 34 ? woods : far);
    walkers.push({ x: home[0], y: home[1], path: [], facing: [0, 1], home, job, toJob: true });
  }
  return { s, walkers };
}

/** Each walker goes to the other end of its day once it has arrived. */
function stepWalkers({ s, walkers }: Town): void {
  for (const w of walkers) {
    if (w.path.length === 0) {
      w.path = route(s.grid, w, w.toJob ? w.job : w.home);
      w.toJob = !w.toJob;
    }
    walkPath(s.grid, w, WALKER_SPEED);
  }
}

/** Zombies on open tiles with a way in (ignoring the palisade): spread through the forest, or at two edges. */
function addZombies(t: Town, where: 'forest' | 'edges', prefix: 'h' | 'z'): void {
  const rand = lcg(60);
  const spots: Pt[] = reachableTiles(hutGrid(lcg(128)), [MID, MID])
    .map((k): Pt => [k % SIZE, Math.floor(k / SIZE)])
    .filter(([x, y]) => (where === 'edges' ? x <= 3 || y <= 3 : Math.hypot(x - MID, y - MID) > 34) && !isBlocked(t.s.grid, x, y));
  for (let i = 0; i < ZOMBIES; i++) {
    const [x, y] = take(rand, spots);
    addZombie(t.s, x, y, [0, 1], `${prefix}${i + 1}`);
  }
}

interface Cost {
  mean: number;
  p95: number;
  max: number;
}

function measure(t: Town, ticks: number, before?: (t: Town) => void): Cost {
  const times: number[] = [];
  for (let i = 0; i < ticks; i++) {
    before?.(t);
    const t0 = performance.now();
    stepBase(t.s);
    stepWalkers(t);
    times.push(performance.now() - t0);
  }
  assert.equal(t.s.status, 'playing', 'the run must not end early');
  const sorted = [...times].sort((a, b) => a - b);
  return { mean: times.reduce((a, b) => a + b, 0) / ticks, p95: sorted[Math.floor(ticks * 0.95)]!, max: sorted[ticks - 1]! };
}

function check(name: string, cost: Cost): void {
  const line = `perf 128: ${name}: mean ${cost.mean.toFixed(2)} ms, p95 ${cost.p95.toFixed(2)} ms, max ${cost.max.toFixed(2)} ms per tick`;
  console.log(cost.mean <= MEAN_MS && cost.p95 <= P95_MS ? line : `${line} (OVER BUDGET: mean ${MEAN_MS} ms, p95 ${P95_MS} ms)`);
  assert.ok(cost.mean <= MEAN_MS * SLACK && cost.p95 <= P95_MS * SLACK, `far over the budget. ${line}`);
}

test('perf 128: an ordinary day, 40 walkers and 60 wandering zombies', () => {
  const t = town(false);
  addZombies(t, 'forest', 'z');
  measure(town(false), 100); // warm up the JIT
  check('ordinary day', measure(t, 900));
});

test('perf 128: a wave of 60 marching on an open town', () => {
  const t = town(false);
  addZombies(t, 'edges', 'h');
  check('open wave', measure(t, 900));
  assert.ok(t.s.enemies.some((e) => e.ai.mode === 'chase'), 'the wave reached the town');
});

test('perf 128: worst case, all 60 chasing from the map edges and re-planning on the same tick', () => {
  const t = town(false);
  addZombies(t, 'edges', 'h');
  const start = t.s.enemies.map((e) => [e.x, e.y] as const);
  const target = t.s.survivors[0]!;
  check(
    'all chasing, long routes',
    measure(t, 300, ({ s }) => {
      s.enemies.forEach((e, i) => {
        if (s.tick % 100 === 0) [e.x, e.y, e.path] = [start[i]![0], start[i]![1], []]; // keep the routes long
        e.ai.mode = 'chase';
        e.ai.target = target.id;
        e.ai.lastSeen = [target.x, target.y];
        e.ai.lastSeenTick = s.tick;
      });
    }),
  );
});

test('perf 128: a wave of 60 against a walled town (shut out, chewing the palisade)', () => {
  const t = town(true);
  addZombies(t, 'edges', 'h');
  const cost = measure(t, 900);
  const atWall = t.s.enemies.filter((e) => Math.max(Math.abs(e.x - MID), Math.abs(e.y - MID)) <= WALL_R + 2).length;
  console.log(`perf 128: walled wave: ${atWall} of ${ZOMBIES} zombies reached the wall; mean ${cost.mean.toFixed(2)} ms, p95 ${cost.p95.toFixed(2)} ms, max ${cost.max.toFixed(2)} ms`);
  assert.ok(t.s.barricades.some((b) => b.hp < 100_000), 'the wave reached the wall');
  check('walled wave', cost);
});

test('perf 128: dawn, all 40 walkers plan their way to work on one tick', () => {
  const t = town(false);
  const runs: number[] = [];
  for (let r = 0; r < 9; r++) {
    const t0 = performance.now();
    const routes = t.walkers.map((w) => route(t.s.grid, w, w.job));
    runs.push(performance.now() - t0);
    assert.ok(routes.every((p) => p.length > 0), 'every walker has a way to its job');
  }
  const ms = runs.sort((a, b) => a - b)[4]!;
  console.log(`perf 128: dawn burst, ${WALKERS} routes = ${ms.toFixed(2)} ms`);
  assert.ok(ms <= P95_MS * SLACK, `${ms.toFixed(2)} ms is far over one frame`);
});
