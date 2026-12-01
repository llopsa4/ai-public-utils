import test from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { createHash } from 'node:crypto';

// Audit A5: index.html must version each asset with its first 12 SHA-256 hex characters,
// so browsers never mix new markup with a cached old script or stylesheet.
test('index.html asset versions match the current file hashes', async () => {
  const html = await readFile(new URL('../index.html', import.meta.url), 'utf8');
  const versioned = [...html.matchAll(/(?:href|src)="\.\/([\w.-]+\.(?:mjs|css))\?v=([0-9a-f]+)"/g)];
  assert.deepEqual(versioned.map(m => m[1]).sort(), ['app.mjs', 'styles.css', 'theme.css']);
  for (const [, file, version] of versioned) {
    const hash = createHash('sha256').update(await readFile(new URL('../' + file, import.meta.url))).digest('hex').slice(0, 12);
    assert.equal(version, hash, `${file} needs ?v=${hash} in index.html`);
  }
});
// Every relative module import is versioned too, or a browser can pair a new module with a cached
// old dependency (for example a missing export). `node scripts/version-assets.mjs` refreshes them.
test('every relative module import carries its target file hash', async () => {
  for (const file of ['app.mjs', 'core.mjs', 'holidays.mjs', 'scheduler.worker.mjs']) {
    const text = await readFile(new URL('../' + file, import.meta.url), 'utf8');
    const imports = [...text.matchAll(/from\s+'\.\/([\w.-]+\.mjs)(?:\?v=([0-9a-f]*))?'/g)];
    assert.ok(imports.length, `${file} has relative imports`);
    for (const [, target, version] of imports) {
      const hash = createHash('sha256').update(await readFile(new URL('../' + target, import.meta.url))).digest('hex').slice(0, 12);
      assert.equal(version, hash, `${file} must import ./${target}?v=${hash} (run node scripts/version-assets.mjs)`);
    }
  }
});
// The worker is loaded by app.mjs, not index.html, and browsers may otherwise run a cached old copy.
test('app.mjs versions the scheduler worker with its current hash', async () => {
  const app = await readFile(new URL('../app.mjs', import.meta.url), 'utf8');
  const hash = createHash('sha256').update(await readFile(new URL('../scheduler.worker.mjs', import.meta.url))).digest('hex').slice(0, 12);
  assert.match(app, new RegExp(`const WORKER_VERSION = '${hash}';`), `app.mjs needs WORKER_VERSION = '${hash}'`);
  assert.match(app, /scheduler\.worker\.mjs\?v=\$\{WORKER_VERSION\}/);
});
