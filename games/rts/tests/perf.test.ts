import assert from 'node:assert/strict';
import { test } from 'node:test';
import map01 from '../src/data/map01.json';
import { makeBench, setBenchCount, stepBench } from '../src/sim/benchSetup';
import { Grid } from '../src/sim/grid';
import { Horde } from '../src/sim/horde';
import { Rng } from '../src/sim/rng';

/**
 * Sim cost per tick on the `?bench` scenario (TESTING.md). Wall-clock timings: if one fails, rerun
 * `node --import tsx --test tests/perf.test.ts` alone before suspecting the code. Budgets are mean ms
 * per 20 Hz tick, set well above what a desktop measures so a busy machine still passes; a tick of
 * 50 ms is the hard ceiling (the sim would fall behind real time).
 */
const BUDGET_MS: Record<number, number> = { 500: 2, 2500: 10 };
const WARMUP_TICKS = 100;
const TICKS = 200;
const SPEEDS = [
  { walk: 22, runs: false, runRatio: 2.2 },
  { walk: 13, runs: false, runRatio: 1.6 },
  { walk: 38, runs: true, runRatio: 1.8 },
];

for (const count of [500, 2500]) {
  test(`sim tick for ${count} zombies stays under ${BUDGET_MS[count]} ms`, () => {
    const setup = makeBench(Grid.fromData(map01));
    const h = new Horde(setup.world, count);
    const rng = new Rng(1);
    setBenchCount(h, setup, SPEEDS, rng, count);
    for (let t = 0; t < WARMUP_TICKS; t++) stepBench(h, setup, rng, 0.05);
    const t0 = performance.now();
    for (let t = 0; t < TICKS; t++) stepBench(h, setup, rng, 0.05);
    const mean = (performance.now() - t0) / TICKS;
    console.log(`perf: ${count} zombies, ${mean.toFixed(3)} ms per tick`);
    assert.ok(mean < BUDGET_MS[count], `${mean.toFixed(2)} ms per tick`);
  });
}
