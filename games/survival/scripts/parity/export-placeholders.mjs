// Placeholder export (GP9): runs the unchanged src/render/placeholders.ts in Chromium (bundled by esbuild) and writes every key's
// code-drawn placeholder as godot/art/placeholders/<key>.png (people also <key>__b.png, the second family's shirt), plus
// stamp.txt, the hash of the inputs, which `godot:sync` and `godot:check` compare to know whether they are current.
// A key with no code placeholder is not written (the Godot side shows the grey stand-in, art/standins, or nothing).
//
//   node scripts/parity/export-placeholders.mjs          export now (godot:sync calls this when the stamp is stale)
//   node scripts/parity/export-placeholders.mjs --stamp  print the current input hash
import { createHash } from 'node:crypto';
import { mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
const OUT = join(ROOT, 'godot/art/placeholders');
/** What the drawing depends on: the code, the manifest (sizes, anchors, status) and the flame atlas (`animatedFlame`). */
const INPUTS = ['src/render/placeholders.ts', 'art/manifest.json', 'art/atlas/fx.json', 'scripts/parity/placeholders-page.ts'];

export function stamp() {
  const h = createHash('sha256');
  for (const f of INPUTS) h.update(f).update(readFileSync(join(ROOT, f)));
  return h.digest('hex');
}

async function exportAll() {
  const { build } = await import('esbuild');
  const { chromium } = await import('@playwright/test');
  // One browser script: the page file and everything it imports (Phaser, the manifest, placeholders.ts), no server.
  const bundle = await build({
    entryPoints: [join(ROOT, 'scripts/parity/placeholders-page.ts')],
    bundle: true, write: false, format: 'iife', platform: 'browser', logLevel: 'error',
    loader: { '.json': 'json' }, define: { 'import.meta.env.DEV': 'false' },
  });
  const browser = await chromium.launch();
  try {
    const page = await browser.newPage();
    const errors = [];
    page.on('pageerror', (e) => errors.push(String(e)));
    page.on('console', (m) => m.type() === 'error' && errors.push(m.text()));
    await page.setContent('<!doctype html><body></body>');
    await page.addScriptTag({ content: bundle.outputFiles[0].text });
    try {
      await page.waitForFunction(() => window.__placeholders !== undefined, null, { timeout: 30_000 });
    } catch (e) {
      throw new Error(`the export page did not finish: ${errors.join('; ') || e.message}`);
    }
    const all = await page.evaluate(() => window.__placeholders);
    rmSync(OUT, { recursive: true, force: true });
    mkdirSync(OUT, { recursive: true });
    for (const [name, v] of Object.entries(all)) {
      writeFileSync(join(OUT, `${name}.png`), Buffer.from(v.png.slice(v.png.indexOf(',') + 1), 'base64'));
    }
    writeFileSync(join(OUT, 'stamp.txt'), stamp() + '\n');
    console.log(`export-placeholders: ${Object.keys(all).length} placeholders in godot/art/placeholders`);
  } finally {
    await browser.close();
  }
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  if (process.argv.includes('--stamp')) console.log(stamp());
  else await exportAll();
}
