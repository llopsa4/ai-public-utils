// GP7 tick bench, TypeScript side. Times `step(s, 1)` per tick in two cases and writes the AC9 start and end states for the
// Godot side (godot/tools/BenchTick.cs), which times the same ticks and checks it ends in the same state.
//
//   node --import tsx scripts/parity/bench-tick.ts [rounds]
//
// wave8: the full run (godot/tests/traces/run.json) replayed to tick 28 800 (wave 8 arrives), then every tick to the result.
// ac9:   newGame(1) with 180 clones of the start people (200 in all), every other one sent walking, then 600 ticks
//        (the AC9 performance case, handoff *Performance notes (AC9)*: 5.4 ms a tick in TypeScript then).
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { gzipSync } from 'node:zlib';
import { encode } from './codec';
import { newFightGame } from './fight';
import type { Scenario } from './trace';
import { campCentre } from '../../src/sim/map';
import { spreadTargets } from '../../src/sim/orders';
import { newGame, queueOrders, step } from '../../src/sim/tick';
import type { GameState, Order, Person } from '../../src/sim/state';

export const WAVE8_FROM = 28800;
export const AC9_TICKS = 600;
const OUT = 'godot/tests/bench';

function stats(ms: number[]): string {
  const sorted = [...ms].sort((a, b) => a - b);
  const mean = ms.reduce((a, b) => a + b, 0) / ms.length;
  const p99 = sorted[Math.min(sorted.length - 1, Math.floor(sorted.length * 0.99))];
  return `mean ${mean.toFixed(3)} ms, p99 ${p99.toFixed(3)} ms, max ${sorted[sorted.length - 1].toFixed(3)} ms over ${ms.length} ticks`;
}

function wave8(): number[] {
  const sc = JSON.parse(readFileSync('godot/tests/traces/run.json', 'utf8')) as Scenario;
  const s = newFightGame(sc.seed, sc.setup);
  const due = new Map<number, Order[]>();
  for (const o of sc.orders ?? []) due.set(o.tick, [...(due.get(o.tick) ?? []), ...o.orders]);
  const ms: number[] = [];
  while (s.result === null) {
    const list = due.get(s.tick);
    if (list) queueOrders(s, structuredClone(list));
    const timed = s.tick >= WAVE8_FROM;
    const t0 = performance.now();
    step(s, 1);
    if (timed) ms.push(performance.now() - t0);
  }
  return ms;
}

/** The AC9 camp: 200 people, every other one walking 12 tiles out. */
export function ac9State(): GameState {
  const s = newGame(1);
  const start = [...s.people];
  const [cx, cy] = campCentre(s.map);
  const spots = spreadTargets(s, [cx, cy + 6], 180);
  for (let k = 0; k < 180; k++) {
    const p = structuredClone(start[k % start.length]) as Person;
    p.id = s.nextPersonId++;
    p.home = null;
    [p.x, p.y] = spots[k];
    s.people.push(p);
  }
  const dirs: [number, number][] = [[12, 0], [-12, 0], [0, 12], [0, -12]];
  const walkers = s.people.filter((_, i) => i % 2 === 0);
  dirs.forEach(([dx, dy], d) => {
    const ids = walkers.filter((_, i) => i % 4 === d).map((p) => p.id);
    queueOrders(s, [{ type: 'move', ids, to: [cx + dx, cy + dy] }]);
  });
  return s;
}

function ac9(): { ms: number[]; s: GameState; start: unknown } {
  const s = ac9State();
  const start = encode(s, false);
  const ms: number[] = [];
  for (let i = 0; i < AC9_TICKS; i++) {
    const t0 = performance.now();
    step(s, 1);
    ms.push(performance.now() - t0);
  }
  return { ms, s, start };
}

const rounds = Number(process.argv[2] ?? 3);
mkdirSync(OUT, { recursive: true });
for (let r = 1; r <= rounds; r++) {
  const w = wave8();
  const a = ac9();
  console.log(`round ${r}: wave8 ${stats(w)}`);
  console.log(`round ${r}: ac9   ${stats(a.ms)} (people ${a.s.people.length})`);
  if (r === 1) {
    writeFileSync(`${OUT}/ac9.start.json.gz`, gzipSync(JSON.stringify(a.start)));
    writeFileSync(`${OUT}/ac9.end.json.gz`, gzipSync(JSON.stringify(encode(a.s, false))));
  }
}
