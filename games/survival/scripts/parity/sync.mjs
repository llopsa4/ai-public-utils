// Godot data sync (GP2): until the swap (GP23) the data and art stay single-source in src/ and art/; this copies them
// into the Godot project as git-ignored copies.
//
//   node scripts/parity/sync.mjs           mirror the sources into godot/ (npm run godot:sync)
//   node scripts/parity/sync.mjs --check   exit 1 listing every stale, missing or extra copy (npm run godot:check)
//
// It also exports the code-drawn placeholders to godot/art/placeholders/ (GP9, export-placeholders.mjs, about 15 s) when the
// hash of their inputs (stamp.txt there) is stale.
//
// Each entry mirrors a whole folder (files only, no subfolders) or one file; extra files in a mirrored folder are stale.
import { createHash } from 'node:crypto';
import { copyFileSync, existsSync, mkdirSync, readdirSync, readFileSync, rmSync, statSync } from 'node:fs';
import { dirname, join, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { spawnSync } from 'node:child_process';
import { stamp } from './export-placeholders.mjs';

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
const FONTS = 'node_modules/@fontsource/alegreya';

/** [source, target, filter] for folders; [source, target] for single files. Paths from games/survival. */
const DIRS = [
  ['src/data', 'godot/data', (f) => f.endsWith('.json')],
  ['art/atlas', 'godot/art/atlas', () => true],
];
const FILES = [
  ['art/manifest.json', 'godot/art/manifest.json'],
  ['art/title.jpg', 'godot/art/title.jpg'],
  // The four faces src/render/fonts.ts loads, and the font's licence (SIL OFL), which ships with it.
  ...['latin-400', 'latin-700', 'latin-ext-400', 'latin-ext-700'].map((v) => [
    `${FONTS}/files/alegreya-${v}-normal.woff2`, `godot/fonts/alegreya-${v}-normal.woff2`,
  ]),
  [`${FONTS}/LICENSE`, 'godot/fonts/LICENSE'],
];

const hash = (p) => createHash('sha256').update(readFileSync(p)).digest('hex');
const filesIn = (dir, keep = () => true) =>
  existsSync(dir) ? readdirSync(dir).filter((f) => statSync(join(dir, f)).isFile() && keep(f)).sort() : [];

/** Every [source, target] pair, and the extra files sitting in mirrored folders. */
function plan() {
  const pairs = FILES.map(([s, t]) => [join(ROOT, s), join(ROOT, t)]);
  const extra = [];
  for (const [s, t, keep] of DIRS) {
    const src = filesIn(join(ROOT, s), keep);
    if (src.length === 0) throw new Error(`nothing to copy in ${s}`);
    for (const f of src) pairs.push([join(ROOT, s, f), join(ROOT, t, f)]);
    for (const f of filesIn(join(ROOT, t))) if (!src.includes(f)) extra.push(join(ROOT, t, f));
  }
  for (const [s] of pairs) if (!existsSync(s)) throw new Error(`missing source ${relative(ROOT, s)}`);
  return { pairs, extra };
}

const { pairs, extra } = plan();
const stale = pairs.filter(([s, t]) => !existsSync(t) || statSync(s).size !== statSync(t).size || hash(s) !== hash(t));
const STAMP = join(ROOT, 'godot/art/placeholders/stamp.txt');
const placeholdersCurrent = existsSync(STAMP) && readFileSync(STAMP, 'utf8').trim() === stamp();
const rel = (p) => relative(ROOT, p).replace(/\\/g, '/');

if (process.argv.includes('--check')) {
  if (stale.length === 0 && extra.length === 0 && placeholdersCurrent) {
    console.log(`godot:check: ${pairs.length} copies and the placeholder export up to date`);
  } else {
    for (const [, t] of stale) console.error(`stale or missing: ${rel(t)}`);
    for (const t of extra) console.error(`extra: ${rel(t)}`);
    if (!placeholdersCurrent) console.error('stale or missing: godot/art/placeholders (the placeholder export)');
    console.error('godot:check failed: run npm run godot:sync');
    process.exit(1);
  }
} else {
  for (const [s, t] of stale) {
    mkdirSync(dirname(t), { recursive: true });
    copyFileSync(s, t);
  }
  for (const t of extra) rmSync(t);
  console.log(`godot:sync: ${stale.length} copied, ${extra.length} removed, ${pairs.length - stale.length} already current`);
  if (!placeholdersCurrent) {
    const r = spawnSync(process.execPath, [join(ROOT, 'scripts/parity/export-placeholders.mjs')], { cwd: ROOT, stdio: 'inherit' });
    if (r.status !== 0) process.exit(r.status ?? 1);
  }
}
