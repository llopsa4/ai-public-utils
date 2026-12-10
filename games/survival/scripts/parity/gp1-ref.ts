// GP1 reference: records rng draws, maps and path queries from the frozen TypeScript, and times them in Node.
// Usage (from games/survival): node --import tsx scripts/parity/gp1-ref.ts <out.json>
// Then: godot_console --headless --path godot res://tools/BenchSim.tscn -- <out.json> [rounds]   (after: dotnet build godot/CampFire.csproj)
// GP2's record.ts and trace.ts replace this spike recorder.
import { writeFileSync } from 'node:fs';
import { performance } from 'node:perf_hooks';
import mapConfig from '../../src/data/map.json';
import buildingsData from '../../src/data/buildings.json';
import { makeRng, rngNext } from '../../src/sim/rng';
import { generateMap, type MapConfig } from '../../src/sim/map';
import { findGridPath } from '../../src/sim/people';

const cfg = mapConfig as MapConfig;
const SEEDS = [1, 2, 3, 7, 99];
const out: Record<string, unknown> = {};

// 1. rng: 10 000 draws per seed, stored as the uint32 numerator (draw * 2^32, exact).
out.rng = SEEDS.map((seed) => {
  const r = makeRng(seed);
  const draws: number[] = [];
  for (let i = 0; i < 10000; i++) draws.push(rngNext(r) * 4294967296);
  return { seed, draws };
});

// 2. maps.
out.maps = SEEDS.map((seed) => generateMap(seed, cfg));

// 3. 200 path queries on the seed 1 map, building footprints blocked (as `walkable` does with s.blocked).
const m = generateMap(1, cfg);
const n = m.size;
const TILE = cfg.tiles;
const blocked = new Uint8Array(n * n);
for (const b of [{ type: 'fire', at: m.fire }, ...m.prebuilt]) {
  const [w, h] = (buildingsData.types as Record<string, { size: number[] }>)[b.type].size;
  for (let dy = 0; dy < h; dy++) for (let dx = 0; dx < w; dx++) blocked[(b.at[1] + dy) * n + b.at[0] + dx] = 1;
}
const open = (x: number, y: number) => TILE[m.tiles[y * n + x]].passable && !blocked[y * n + x];
const cost = (i: number) => TILE[m.tiles[i]].cost;
const qr = makeRng(4242);
const queries: { from: [number, number]; to: [number, number] }[] = [];
while (queries.length < 200) {
  const pick = (): [number, number] => [Math.floor(rngNext(qr) * n), Math.floor(rngNext(qr) * n)];
  const from = pick();
  // Most queries are camp-sized trips; every fourth crosses the map (some over the river via a ford).
  const to: [number, number] = queries.length % 4 === 0
    ? pick()
    : [Math.min(n - 1, Math.max(0, from[0] + Math.floor(rngNext(qr) * 31) - 15)),
       Math.min(n - 1, Math.max(0, from[1] + Math.floor(rngNext(qr) * 31) - 15))];
  if (!open(from[0], from[1])) continue;
  queries.push({ from, to });
}
out.paths = { seed: 1, queries: queries.map((q) => ({ ...q, path: findGridPath(n, open, cost, q.from, q.to, 16000) })) };

// 4. hypot sample (the map code's only float library call), for the Godot side to check its copy of V8's algorithm.
// Non-integer floats travel as little-endian IEEE-754 hex: Godot's JSON parser misreads some decimals by one bit.
const bits = (x: number) => { const b = Buffer.alloc(8); b.writeDoubleLE(x); return b.toString('hex'); };
const hyp: (number | string)[][] = [];
const hr = makeRng(7);
for (let i = 0; i < 2000; i++) {
  const a = Math.floor(rngNext(hr) * 200) - 100;
  const b = i % 2 ? Math.floor(rngNext(hr) * 200) - 100 : rngNext(hr) * 200 - 100;
  hyp.push([a, bits(b), bits(Math.hypot(a, b))]);
}
out.hypot = hyp;

// 5. timings (warm, mean of several rounds).
const time = (label: string, rounds: number, f: () => void) => {
  for (let i = 0; i < 3; i++) f();
  const t0 = performance.now();
  for (let i = 0; i < rounds; i++) f();
  return { label, ms: (performance.now() - t0) / rounds };
};
let sink = 0;
const timings = [
  time('rng 50 000 draws', 20, () => { for (const seed of SEEDS) { const r = makeRng(seed); for (let i = 0; i < 10000; i++) sink += rngNext(r); } }),
  time('generateMap x 5 seeds', 20, () => { for (const seed of SEEDS) generateMap(seed, cfg); }),
  time('200 path queries', 20, () => { for (const q of queries) findGridPath(n, open, cost, q.from, q.to, 16000); }),
];
out.node = { version: process.version, timings };
writeFileSync(process.argv[2], JSON.stringify(out));
console.log(JSON.stringify(out.node, null, 1));
console.log('sink', sink > 0);
console.log('null paths:', (out.paths as { queries: { path: unknown }[] }).queries.filter((q) => !q.path).length);
