// Golden calls (GP2): records the calls the unit tests make into the frozen TypeScript, for the Godot port to replay.
//
// Run from games/survival:  npm run godot:golden   (= node --import tsx scripts/parity/record.ts)
// It runs `npm test`'s files (save tests excluded) with this file as an extra `--import`. In that mode a module hook
// rewrites the export list of every `src/sim/*` module but `save.ts`, every pure `src/render/*` module (no Phaser, no
// DOM) and `src/audio/theory.ts`, so each exported function goes through `recordCall`. A call is recorded with its
// arguments before, its result (or the error it threw) and the arguments it changed, encoded by `codec.ts`. Calls made
// inside a module to its own functions are not seen; calls from one module to another are.
//
// Sampling, per test file (one process each) and function: calls 1-3, then the 10th, 100th, 1 000th... The merge keeps
// at most MAX_PER_FN per function, taken round-robin over the test files (sorted; calls that changed an argument or
// threw first, then the rest), and writes
// godot/tests/golden/<area>-<module>.jsonl.gz (one call per line) plus index.json (coverage). Then it records the scene
// traces (trace.ts). The output is git-ignored and deterministic: the TypeScript is frozen.
//
// One line: {"fn", "file", "args", "data"?, "result" | "throws", "after"?}
//   args    the arguments before the call, encoded with refs from root [args...];
//   result  the result, encoded in one graph with the arguments after the call: root [after0, ..., result];
//   after   {"<i>": arg i after the call} for each argument the call changed;
//   data    [[file, path, value], ...] when a test had changed `src/data/*.json` in memory at the time (stepFed does).
// Module constants are lines {"const": name, "value"} at the head of the file.
import { registerHooks } from 'node:module';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join, relative, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { gunzipSync, gzipSync } from 'node:zlib';
import { diff, encode, type Enc } from './codec';

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
const SRC = join(ROOT, 'src');
const GOLDEN = join(ROOT, 'godot/tests/golden');
const RAW = join(ROOT, 'godot/tests/golden/.raw');
const MAX_PER_FN = 40;
/** Functions whose work is spread over many cases (the economy's meal, deaths, day start): their caps are multiplied. GP4. */
const WIDE: Record<string, number> = { 'sim/economy.stepEconomy': 8 };
const SKIP_TESTS = [/^tests[\\/]sim[\\/]save\.test\.ts$/, /^tests[\\/]save[\\/]/];

/** `sim/rng` for a recorded module path, or null when the module is not recorded. */
export function moduleKey(file: string): string | null {
  const rel = relative(SRC, file).replace(/\\/g, '/');
  const m = /^(sim|render|audio)\/([A-Za-z0-9_]+)\.ts$/.exec(rel);
  if (!m) return null;
  const [, area, name] = m;
  if (area === 'sim') return name === 'save' ? null : `sim/${name}`;
  if (area === 'audio') return name === 'theory' ? 'audio/theory' : null;
  const src = readFileSync(file, 'utf8');
  if (/from ['"]phaser['"]|import\.meta\.glob|\bdocument\.|\bwindow\.|\blocation\./.test(src)) return null;
  return `render/${name}`;
}

// ---------------------------------------------------------------------------------------------------------------
// Child mode: inside a test process.

interface Raw { m: string; fn: string; n: number; line: Record<string, Enc> }

function installRecorder(): void {
  const testFile = relative(ROOT, process.argv[1] ?? '').replace(/\\/g, '/');
  const counts = new Map<string, number>();
  const lines: Raw[] = [];
  const consts = new Map<string, Record<string, Enc>[]>();
  const pristine = new Map<string, Enc>();
  const live = new Map<string, unknown>();

  const sampled = (n: number) => n <= 3 || /^10+$/.test(String(n));

  const dataPatch = (): Enc[] | null => {
    const out: Enc[] = [];
    for (const [name, obj] of live) {
      for (const op of diff(pristine.get(name)!, encode(obj, false))) out.push([name, op[0], op.length === 2 ? op[1] : { $u: 1 }]);
    }
    return out.length ? out : null;
  };

  // Per function, the sample count restarts when the first argument is a new game state (in practice a new test), so each
  // test's own run gets its first calls sampled, not only the file's first test. GP3.
  const firstArg = new Map<string, unknown>();
  // Lines kept per function in this file: those that changed an argument or threw ("busy"), and the rest.
  const KEEP_BUSY = 8;
  const KEEP_IDLE = 3;
  const keptCounts = new Map<string, { busy: number; idle: number }>();
  const KEEP_FORCED = 40;
  const forcedSeen = new Set<string>();
  const keptOf = (key: string) => {
    let k = keptCounts.get(key);
    if (!k) keptCounts.set(key, (k = { busy: 0, idle: 0 }));
    return k;
  };
  const isState = (v: unknown) => v !== null && typeof v === 'object' && 'tick' in v && 'people' in v && 'map' in v;
  const call = (m: string, fn: string, f: (...a: unknown[]) => unknown, self: unknown, args: unknown[]): unknown => {
    const key = `${m}.${fn}`;
    const a0 = args[0];
    if (isState(a0) && firstArg.get(key) !== a0) {
      firstArg.set(key, a0);
      counts.set(key, 0);
    }
    const n = (counts.get(key) ?? 0) + 1;
    counts.set(key, n);
    // Calls a sampling of ticks 1-3, 10, 100... never reaches: the economy's meal (every 600 ticks), day start (1 200) and a death
    // (someone one starvation tick from 0 health). GP4.
    const forced = key === 'sim/economy.stepEconomy' && isState(a0)
      && ((a0 as { tick: number }).tick % 600 === 0 || (a0 as { people: { health: number }[] }).people.some((p) => p.health <= 0.06));
    const kept = keptOf(forced ? `${key}#meal` : key);
    if ((!forced && !sampled(n)) || (kept.busy >= (forced ? KEEP_FORCED : KEEP_BUSY) && kept.idle >= KEEP_IDLE)) return f.apply(self, args);
    const before = encode(args, true) as Enc[];
    const line: Record<string, Enc> = { fn, file: testFile, args: before };
    const data = dataPatch();
    if (data) line.data = data;
    let result: unknown;
    try {
      result = f.apply(self, args);
    } catch (e) {
      line.throws = String((e as Error)?.message ?? e);
      if (kept.busy < KEEP_BUSY) {
        kept.busy++;
        lines.push({ m, fn, n, line });
      }
      throw e;
    }
    const graph = encode([...args, result], true) as Enc[];
    line.result = graph[args.length];
    const after: Record<string, Enc> = {};
    for (let i = 0; i < args.length; i++) if (JSON.stringify(graph[i]) !== JSON.stringify(before[i])) after[i] = graph[i];
    if (Object.keys(after).length) line.after = after;
    const busy = Object.keys(after).length > 0;
    let keep = busy ? kept.busy < KEEP_BUSY : kept.idle < KEEP_IDLE;
    if (forced) {
      // A meal or day start: keep a call only when it does something the kept ones did not (people gained or lost, new
      // messages), so the shortage, death, leaving, newcomer and spoilage cases all make it, not just the first tests'.
      const b = before[0] as unknown as { people: unknown[]; messages: { text: string }[]; tick: number };
      const g = graph[0] as unknown as { people: unknown[]; messages: { text: string }[] };
      const fresh = g.messages.map((m) => m.text).filter((x) => !b.messages.some((y) => y.text === x));
      const sig = JSON.stringify([g.people.length - b.people.length, fresh, b.tick % 1200, Math.floor(b.tick / 3600) % 4]);
      keep = !forcedSeen.has(sig) && kept.busy < KEEP_FORCED;
      if (keep) forcedSeen.add(sig);
    }
    if (keep) {
      if (busy) kept.busy++;
      else kept.idle++;
      lines.push({ m, fn, n, line });
    }
    return result;
  };

  const declared = new Map<string, string[]>();
  const declare = (m: string, names: string[]) => declared.set(m, names);

  const constant = (m: string, name: string, value: unknown) => {
    if (typeof value === 'function') return;
    const list = consts.get(m) ?? [];
    list.push({ const: name, value: encode(value, false) });
    consts.set(m, list);
  };

  const data = (name: string, obj: unknown) => {
    if (live.has(name)) return;
    live.set(name, obj);
    pristine.set(name, encode(obj, false));
  };

  (globalThis as Record<string, unknown>).__parity = { call, constant, data, declare };

  registerHooks({
    load(url, context, nextLoad) {
      const r = nextLoad(url, context);
      if (!url.startsWith('file:')) return r;
      const file = fileURLToPath(url.split('?')[0]);
      if (file.startsWith(join(SRC, 'data')) && file.endsWith('.json')) {
        const name = file.slice(join(SRC, 'data').length + 1, -5);
        const src = String(r.source);
        return { ...r, source: `${src}\n;globalThis.__parity.data(${JSON.stringify(name)}, ${/export\s*\{(?:[^}]*,)?\s*([A-Za-z_$][\w$]*)\s+as\s+default/.exec(src)?.[1] ?? 'undefined'});` };
      }
      const m = moduleKey(file);
      if (!m) return r;
      return { ...r, source: rewrite(String(r.source), m) };
    },
  });

  process.on('exit', () => {
    mkdirSync(RAW, { recursive: true });
    const out = { file: testFile, consts: Object.fromEntries(consts), declared: Object.fromEntries(declared), lines };
    writeFileSync(join(RAW, `${testFile.replace(/[\\/]/g, '_')}.json.gz`), gzipSync(JSON.stringify(out)));
  });
}

/** Points each exported function of a compiled module at a hoisted recording wrapper. */
function rewrite(src: string, m: string): string {
  const all = [...src.matchAll(/export\s*\{([^}]*)\}\s*;?/g)].filter((x) => !/^\s*export\s*\{[^}]*\}\s*from/.test(src.slice(x.index)));
  if (all.length === 0) return src;
  const last = all[all.length - 1];
  const wrappers: string[] = [];
  const consts: string[] = [];
  const items = last[1].split(',').map((s) => s.trim()).filter(Boolean).map((item) => {
    const [local, exported = local] = item.split(/\s+as\s+/);
    const isFn = new RegExp(`(^|[^\\w$.])function\\*?\\s*${esc(local)}\\s*\\(`).test(src)
      || new RegExp(`(^|[^\\w$.])${esc(local)}\\s*=\\s*(__name\\()?(async\\s*)?(\\([^)]*\\)|[A-Za-z_$][\\w$]*)\\s*=>`).test(src)
      || new RegExp(`(^|[^\\w$.])${esc(local)}\\s*=\\s*(__name\\()?(async\\s+)?function\\b`).test(src);
    const imported = new RegExp(`import\\s*\\{[^}]*\\b${esc(local)}\\b[^}]*\\}\\s*from`).test(src);
    if (!isFn || imported) {
      if (!imported) consts.push(`globalThis.__parity.constant(${JSON.stringify(m)}, ${JSON.stringify(exported)}, ${local});`);
      return item;
    }
    const w = `__parity_${exported}`;
    wrappers.push(`function ${w}(...a) { return globalThis.__parity.call(${JSON.stringify(m)}, ${JSON.stringify(exported)}, ${local}, this, a); }`);
    return `${w} as ${exported}`;
  });
  const head = src.slice(0, last.index);
  const tail = src.slice(last.index! + last[0].length);
  const names = wrappers.map((w) => /function __parity_([\w$]+)/.exec(w)![1]);
  consts.push(`globalThis.__parity.declare(${JSON.stringify(m)}, ${JSON.stringify(names)});`);
  return `${head}\n${wrappers.join('\n')}\n${consts.join('\n')}\nexport { ${items.join(', ')} };\n${tail}`;
}

const esc = (s: string) => s.replace(/[$]/g, '\\$');

// ---------------------------------------------------------------------------------------------------------------
// Main mode: run the tests, merge, record the traces.

function listTests(dir: string, out: string[] = []): string[] {
  for (const e of readdirSync(dir, { withFileTypes: true })) {
    const p = join(dir, e.name);
    if (e.isDirectory()) listTests(p, out);
    else if (e.name.endsWith('.test.ts')) out.push(relative(ROOT, p));
  }
  return out;
}

function main(): void {
  rmSync(GOLDEN, { recursive: true, force: true });
  mkdirSync(RAW, { recursive: true });
  const tests = listTests(join(ROOT, 'tests')).filter((t) => !SKIP_TESTS.some((r) => r.test(t))).sort();
  const self = pathToFileURL(fileURLToPath(import.meta.url)).href;
  console.log(`golden: running ${tests.length} test files with the recorder`);
  const run = spawnSync(process.execPath, ['--import', 'tsx', '--import', self, '--test', ...tests], {
    cwd: ROOT, stdio: ['ignore', 'pipe', 'inherit'], env: { ...process.env, PARITY_RECORD: '1' }, encoding: 'utf8',
  });
  const summary = run.stdout.split('\n').filter((l) => /^(# |â„¹ )(tests|pass|fail) /.test(l));
  console.log(summary.join('\n'));
  if (run.status !== 0) {
    console.log(run.stdout.split('\n').filter((l) => /not ok|Error|error/.test(l)).slice(0, 20).join('\n'));
    throw new Error('the unit tests failed under the recorder');
  }

  // Merge: per module, per function, round-robin over the test files in order.
  const raws = readdirSync(RAW).sort().map((f) => JSON.parse(gunzipSync(readFileSync(join(RAW, f))).toString()) as
    { file: string; consts: Record<string, Record<string, Enc>[]>; declared: Record<string, string[]>; lines: Raw[] });
  raws.sort((a, b) => (a.file < b.file ? -1 : 1));
  const modules = new Map<string, { consts: Map<string, Record<string, Enc>>; fns: Map<string, Raw[][]> }>();
  const mod = (m: string) => {
    let x = modules.get(m);
    if (!x) modules.set(m, (x = { consts: new Map(), fns: new Map() }));
    return x;
  };
  const declared = new Map<string, Set<string>>();
  for (const raw of raws) {
    for (const [m, names] of Object.entries(raw.declared)) for (const n of names) declared.set(m, (declared.get(m) ?? new Set()).add(n));
    for (const [m, list] of Object.entries(raw.consts)) for (const c of list) {
      const x = mod(m);
      if (!x.consts.has(c.const as string)) x.consts.set(c.const as string, c);
    }
    const byFn = new Map<string, Raw[]>();
    for (const r of raw.lines) {
      const k = `${r.m}\u0000${r.fn}`;
      byFn.set(k, [...(byFn.get(k) ?? []), r]);
    }
    for (const [k, list] of byFn) {
      const [m, fn] = k.split('\u0000');
      const fns = mod(m).fns;
      fns.set(fn, [...(fns.get(fn) ?? []), list.sort((a, b) => a.n - b.n)]);
    }
  }
  const index: Record<string, { calls: Record<string, number>; unrecorded: string[]; consts: string[]; bytes: number }> = {};
  for (const m of [...allModules(), ...modules.keys()].filter((v, i, a) => a.indexOf(v) === i).sort()) {
    const x = modules.get(m) ?? { consts: new Map<string, Record<string, Enc>>(), fns: new Map<string, Raw[][]>() };
    const out: string[] = [...[...x.consts.values()].sort((a, b) => (a.const! < b.const! ? -1 : 1)).map((c) => JSON.stringify(c))];
    const calls: Record<string, number> = {};
    for (const fn of [...x.fns.keys()].sort()) {
      // Two round-robin passes (GP3): first the calls that changed an argument or threw, then the rest. Otherwise a
      // stepper's early idle calls in every file fill the cap and the later samples, where the work happens, are dropped.
      const busy = (r: Raw) => 'after' in r.line || 'throws' in r.line;
      const picked: Raw[] = [];
      const cap = MAX_PER_FN * (WIDE[`${m}.${fn}`] ?? 1);
      for (const pass of [busy, (r: Raw) => !busy(r)]) {
        const perFile = x.fns.get(fn)!.map((l) => l.filter(pass));
        for (let i = 0; picked.length < cap && perFile.some((l) => l.length > i); i++) {
          for (const l of perFile) if (l[i] && picked.length < cap) picked.push(l[i]);
        }
      }
      calls[fn] = picked.length;
      for (const r of picked) out.push(JSON.stringify(r.line));
    }
    const bytes = gzipSync(out.join('\n') + '\n', { level: 9 });
    writeFileSync(join(GOLDEN, `${m.replace('/', '-')}.jsonl.gz`), bytes);
    const unrecorded = [...(declared.get(m) ?? [])].filter((f) => !(f in calls)).sort();
    index[m] = { calls, unrecorded, consts: [...x.consts.keys()].sort(), bytes: bytes.length };
  }
  rmSync(RAW, { recursive: true, force: true });
  writeFileSync(join(GOLDEN, 'index.json'), JSON.stringify(index, null, 1) + '\n');
  let total = 0;
  for (const [m, v] of Object.entries(index)) {
    const n = Object.values(v.calls).reduce((a, b) => a + b, 0);
    total += v.bytes;
    console.log(`${m.padEnd(22)} ${String(Object.keys(v.calls).length).padStart(3)} fns ${String(n).padStart(5)} calls ${(v.bytes / 1024).toFixed(0).padStart(6)} KB${v.unrecorded.length ? `  not called: ${v.unrecorded.join(', ')}` : ''}`);
  }
  console.log(`golden: ${Object.keys(index).length} modules, ${(total / 1048576).toFixed(1)} MB in ${relative(ROOT, GOLDEN)}`);

  // Scene traces.
  const traces = join(ROOT, 'godot/tests/traces');
  if (existsSync(traces)) {
    for (const f of readdirSync(traces).filter((f) => f.endsWith('.json')).sort()) {
      const t = spawnSync(process.execPath, ['--import', 'tsx', join(ROOT, 'scripts/parity/trace.ts'), 'record', join(traces, f)], { cwd: ROOT, stdio: 'inherit' });
      if (t.status !== 0) throw new Error(`trace ${f} failed`);
    }
  }
}

/** Every recorded module, so a module no test reaches still gets an (empty) golden file and shows in the index. */
function allModules(): string[] {
  const out: string[] = [];
  for (const area of ['sim', 'render', 'audio']) {
    for (const f of readdirSync(join(SRC, area)).filter((f) => f.endsWith('.ts'))) {
      const m = moduleKey(join(SRC, area, f));
      if (m) out.push(m);
    }
  }
  return out;
}

if (process.env.PARITY_RECORD === '1') installRecorder();
else if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) main();
