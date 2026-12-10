// Scene traces (GP2): a seed, timed orders and N ticks; the whole state is dumped every tick, in Node (the sim is pure).
//
//   node --import tsx scripts/parity/trace.ts record godot/tests/traces/<name>.json   writes <name>.trace.jsonl.gz
//   node --import tsx scripts/parity/trace.ts check  godot/tests/traces/<name>.json   replays the sim against that file
//
// Scenario file: {"seed": 1, "ticks": 3000, "orders": [{"tick": 120, "orders": [<Order>, ...]}, ...]}
// Orders listed for tick t are queued when `state.tick` is t, just before that tick is stepped (as the Game scene does).
//
// Trace file (gzip, one JSON per line):
//   line 1   {"scenario": <the scenario>, "tick": 0, "state": <state after newGame, encoded>}
//   then     {"t": <state.tick after the step>, "d": [<op>, ...]} for each of the N steps,
// where the state is encoded by codec.ts without refs and each op ([path, value] sets, [path] deletes) turns the previous
// tick's tree into this one. The Godot side (godot/tests/Trace.cs) rebuilds the expected tree the same way and compares.
import { readFileSync, writeFileSync } from 'node:fs';
import { gunzipSync, gzipSync } from 'node:zlib';
import { diff, encode, firstMismatch, patch, type Enc, type Op } from './codec';
import { newGame, queueOrders, step } from '../../src/sim/tick';
import type { GameState, Order } from '../../src/sim/state';
import { fightStep, newFightGame, type Setup } from './fight';

/** `mode` "fight" runs the fight-only loop of fight.ts (GP5) with the scenario's `setup`; "work" runs the real tick from a camp
 * with that `setup` (GP6: jobs and orders before the tick is ported); otherwise the real tick from a new camp. */
export interface Scenario { seed: number; ticks: number; mode?: 'fight' | 'work'; setup?: Setup; orders?: { tick: number; orders: Order[] }[] }

/** Runs a scenario, calling `each` with the encoded state after newGame (tick 0) and after every step. */
export function run(sc: Scenario, each: (state: Enc, s: GameState) => void): void {
  const fight = sc.mode === 'fight';
  const s = sc.mode ? newFightGame(sc.seed, sc.setup) : newGame(sc.seed);
  const due = new Map<number, Order[]>();
  for (const o of sc.orders ?? []) due.set(o.tick, [...(due.get(o.tick) ?? []), ...o.orders]);
  each(encode(s, false), s);
  for (let i = 0; i < sc.ticks; i++) {
    const list = due.get(s.tick);
    if (list) queueOrders(s, structuredClone(list));
    if (fight) fightStep(s);
    else step(s, 1);
    each(encode(s, false), s);
  }
}

const outPath = (scenarioPath: string) => scenarioPath.replace(/\.json$/, '.trace.jsonl.gz');

function record(path: string): void {
  const sc = JSON.parse(readFileSync(path, 'utf8')) as Scenario;
  const lines: string[] = [];
  let prev: Enc | null = null;
  let ops = 0;
  const t0 = performance.now();
  run(sc, (state, s) => {
    if (prev === null) lines.push(JSON.stringify({ scenario: sc, tick: s.tick, state }));
    else {
      const d = diff(prev, state);
      ops += d.length;
      lines.push(JSON.stringify({ t: s.tick, d }));
    }
    prev = state;
  });
  const gz = gzipSync(lines.join('\n') + '\n', { level: 9 });
  writeFileSync(outPath(path), gz);
  console.log(`trace ${path}: ${sc.ticks} ticks, ${ops} ops, ${(gz.length / 1024).toFixed(0)} KB, ${((performance.now() - t0) / 1000).toFixed(1)} s`);
}

function check(path: string): void {
  const sc = JSON.parse(readFileSync(path, 'utf8')) as Scenario;
  const lines = gunzipSync(readFileSync(outPath(path))).toString().trimEnd().split('\n');
  let expected: Enc = null;
  let i = 0;
  run(sc, (state) => {
    const line = JSON.parse(lines[i]) as { state?: Enc; t?: number; d?: Op[] };
    expected = i === 0 ? line.state! : patch(expected, line.d!);
    const where = firstMismatch(expected, state);
    if (where) throw new Error(`trace ${path}: mismatch at line ${i + 1} (tick ${line.t ?? 0}): ${where}`);
    i++;
  });
  if (i !== lines.length) throw new Error(`trace ${path}: ${lines.length} lines in the file, ${i} states replayed`);
  console.log(`trace ${path}: ${i - 1} ticks match`);
}

const [cmd, file] = process.argv.slice(2);
if (cmd === 'record' && file) record(file);
else if (cmd === 'check' && file) check(file);
else {
  console.error('usage: trace.ts record|check <scenario.json>');
  process.exit(2);
}
