import { execFileSync } from 'node:child_process';
import { cp, mkdir, readFile, writeFile } from 'node:fs/promises';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = fileURLToPath(new URL('.', import.meta.url));
const root = resolve(here, '../..');
const catalog = JSON.parse(await readFile(join(here, 'catalog.json'), 'utf8'));
const retired = new Set(JSON.parse(await readFile(join(here, 'pages-retired.json'), 'utf8')));
if ([...retired].some(id => !catalog.some(game => game.id === id)))
  throw new Error('Unknown retired game');
const output = resolve(process.argv[2] ?? join(here, 'out/pages'));
await mkdir(dirname(output), { recursive: true });
await mkdir(output); // Build into an empty destination on every deployment.
const allowed = [
  /^(?:index\.html|\.nojekyll|games\/index\.html)$/,
  /^(?:arbre|calendari)\/[^/]+\.(?:html|css|m?js|svg|json)$/,
  /^arbre\/(?:llop|agramunt)\/(?:index\.html|dades\.xifrades\.bin)$/,
  /^tracker\/(?:README\.md|requirements\.txt|Setup\.bat|setup\.ps1|app\/.+\.py)$/
];
const folders = new Set(catalog.filter(game => retired.has(game.id)).map(game => game.folder));
if (retired.has('the-rift')) folders.add('FFCardGame');
const active = [...catalog.map(game => game.folder), 'FFCardGame'].filter(folder => !folders.has(folder));
const tracked = execFileSync('git', ['ls-files', '-z'], { cwd: root, encoding: 'utf8' }).split('\0');
for (const file of tracked) {
  const [group, folder, entry] = file.split('/');
  const runtime = group === 'games' && active.includes(folder) &&
    (/^games\/[^/]+\/index\.html$/.test(file) ||
      entry === 'build' ||
      (folder === 'kota' && entry === 'game'));
  if (!runtime && !allowed.some(pattern => pattern.test(file))) continue;
  const target = join(output, file);
  await mkdir(dirname(target), { recursive: true });
  await cp(join(root, file), target);
}
const download = 'https://github.com/llopsa4/ai-public-utils/releases?q=launcher-v';
const landing = (title, body) => `<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1"><title>${title}</title>
<main><h1>${title}</h1>${body}</main></html>\n`;
for (const folder of folders) {
  const title = catalog.find(game => game.folder === folder)?.title ?? 'Kiln Courier combat in The Rift';
  const destination = join(output, 'games', folder);
  await mkdir(destination, { recursive: true });
  await writeFile(join(destination, 'index.html'), landing(title,
    `<p><a href="${download}">Download the Windows Game Library</a></p>`));
  if (folder === 'kota') {
    await mkdir(join(destination, 'game'));
    await cp(join(destination, 'index.html'), join(destination, 'game/index.html'));
  }
}
if (retired.size > 0) {
  const links = catalog.map(game => `<li><a href="./${game.folder}/">${game.title}</a></li>`).join('\n');
  await writeFile(join(output, 'games/index.html'), landing('Games',
    `<p><a href="${download}">Download the Windows Game Library</a></p><ul>${links}</ul>`));
  const home = join(output, 'index.html');
  await writeFile(home, (await readFile(home, 'utf8')).replace('Play games</a> — a collection of free browser games.',
    'Games</a> — desktop downloads and available browser editions.'));
}
