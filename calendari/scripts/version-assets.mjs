// Refreshes every cache-busting version in dependency order, so a browser never mixes a new
// module with a cached old one: each relative `import ... from './x.mjs?v=…'` carries the first
// 12 SHA-256 characters of x.mjs, app.mjs carries the worker's as WORKER_VERSION, and index.html
// carries app.mjs, styles.css and theme.css. Run with `node scripts/version-assets.mjs`.
import { readFileSync, writeFileSync } from 'node:fs';
import { createHash } from 'node:crypto';

const root = new URL('../', import.meta.url);
const read = file => readFileSync(new URL(file, root), 'utf8');
const hash = file => createHash('sha256').update(readFileSync(new URL(file, root))).digest('hex').slice(0, 12);
// Leaves first: a file is rewritten only after everything it imports is final.
const ORDER = ['holiday-data.mjs', 'holiday-data-2027.mjs', 'holidays.mjs', 'core.mjs', 'scheduler.worker.mjs', 'app.mjs'];
export const IMPORT = /(from\s+'\.\/)([\w.-]+\.mjs)(?:\?v=[0-9a-f]*)?(')/g;

export function versionAll() {
  for (const file of ORDER) {
    let text = read(file).replace(IMPORT, (_, start, target, end) => `${start}${target}?v=${hash(target)}${end}`);
    if (file === 'app.mjs') text = text.replace(/const WORKER_VERSION = '[0-9a-f]*';/, `const WORKER_VERSION = '${hash('scheduler.worker.mjs')}';`);
    writeFileSync(new URL(file, root), text, 'utf8');
  }
  let html = read('index.html');
  for (const file of ['app.mjs', 'styles.css', 'theme.css'])
    html = html.replace(new RegExp(`${file.replace('.', '\\.')}\\?v=[0-9a-f]{12}`), `${file}?v=${hash(file)}`);
  writeFileSync(new URL('index.html', root), html, 'utf8');
}

if (import.meta.url === new URL(process.argv[1], 'file:').href || process.argv[1]?.endsWith('version-assets.mjs')) {
  versionAll();
  console.log('Asset versions refreshed.');
}
