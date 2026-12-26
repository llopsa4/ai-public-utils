import assert from 'node:assert/strict';
import { readFile, mkdir, rm } from 'node:fs/promises';
import { createServer } from 'node:http';
import { randomBytes } from 'node:crypto';
import { createRequire } from 'node:module';
import { execFileSync } from 'node:child_process';
import { homedir } from 'node:os';
import { resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { FAMILIES, prepare, encryptDocument, decryptDocument, scriptHashes } from '../scripts/preparar.mjs';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
await mkdir(resolve(root, 'tmp'), { recursive: true });
// Els arbres de prova es preparen a tmp/ amb contrasenyes inventades: no cal cap contrasenya real.
const output = resolve(root, 'tmp/prova');
// ARBRE_LOCAL permet provar els arbres d'un worktree abans d'aprovar-los.
const localTrees = resolve(process.env.ARBRE_LOCAL || resolve(root, 'local'));
const treeFile = family => resolve(localTrees, family, 'arbre-genealogic.html');
await rm(output, { recursive: true, force: true });
const families = Object.keys(FAMILIES);
const passwords = Object.fromEntries(families.map(family => [family, `prova-${randomBytes(9).toString('hex')}`]));
const trees = {};
const prepared = await Promise.all(families.map(family => prepare(family, passwords[family], { source: treeFile(family), output })));
for (const [position, family] of families.entries()) {
  const { html } = prepared[position];
  const bytes = await readFile(resolve(output, family, 'dades.xifrades.bin'));
  assert(bytes.length < 80e6, 'El fitxer web és massa gran.');
  assert.throws(() => decryptDocument(bytes, passwords[family] + '-incorrecta', family), 'Una contrasenya incorrecta ha de fallar.');
  for (const other of families.filter(value => value !== family)) {
    assert.throws(() => decryptDocument(bytes, passwords[other], family), 'La contrasenya d’una família no pot obrir l’altra.');
    assert.throws(() => decryptDocument(bytes, passwords[family], other), 'El fitxer ha d’estar lligat a la seva família.');
  }
  bytes[60] ^= 1;
  assert.throws(() => decryptDocument(bytes, passwords[family], family), 'Cal detectar modificacions del contingut xifrat.');
  const data = JSON.parse(html.match(/<script type="application\/json" id="tree-data">([\s\S]*?)<\/script>/)[1]);
  assert(!['applyEdit', 'personName', 'Desar còpia', 'contenteditable', 'a.download'].some(marker => html.includes(marker)), 'No hi pot haver edició a la versió de consulta.');
  // La versió web només pot canviar les imatges de l'arbre local.
  const withoutImages = text => text.replace(/\r\n?/g, '\n').replace(/data:image\/[a-z]+;base64,[A-Za-z0-9+/=]+/g, 'IMATGE');
  const local = await readFile(treeFile(family), 'utf8');
  const localData = withoutImages(local).match(/id="tree-data">([\s\S]*?)<\/script>/)[1];
  assert(localData === withoutImages(html).match(/id="tree-data">([\s\S]*?)<\/script>/)[1], 'La reducció només pot canviar imatges.');
  const index = await readFile(resolve(output, family, 'index.html'), 'utf8');
  for (const hash of scriptHashes(html)) assert(index.includes(hash), 'El hash CSP ha de correspondre al document desxifrat.');
  trees[family] = data;
}
const sample1 = encryptDocument('exemple', 'contrasenya de prova', 'llop');
const sample2 = encryptDocument('exemple', 'contrasenya de prova', 'llop');
assert(!sample1.subarray(0, 28).equals(sample2.subarray(0, 28)) && !sample1.subarray(28).equals(sample2.subarray(28)), 'Cada generació necessita sal i IV nous.');

const files = execFileSync('git', ['ls-files', '--cached', '--others', '--exclude-standard', '--', 'arbre'], { cwd: resolve(root, '..'), encoding: 'utf8' }).trim().split(/\r?\n/).filter(Boolean);
assert(!files.some(file => file.startsWith('arbre/local/')), 'Les fonts privades han d’estar excloses de Git.');
const names = Object.values(trees).flatMap(tree => tree.people.map(person => person.name)).filter(name => name.length >= 8);
for (const path of files) {
  const contents = await readFile(resolve(root, '..', path), 'utf8').catch(() => '');
  assert(!names.some(name => contents.includes(name)), `Hi ha dades personals en clar en un fitxer publicable: ${path}`);
}

const routes = new Map([
  ['/arbre/', [resolve(root, 'index.html'), 'text/html; charset=utf-8']],
  ['/arbre/acces.js', [resolve(root, 'acces.js'), 'text/javascript; charset=utf-8']],
  ['/arbre/acces.css', [resolve(root, 'acces.css'), 'text/css; charset=utf-8']],
  ['/arbre/icon.svg', [resolve(root, 'icon.svg'), 'image/svg+xml']],
  ...families.flatMap(family => [
    [`/arbre/${family}/`, [resolve(output, family, 'index.html'), 'text/html; charset=utf-8']],
    [`/arbre/${family}/dades.xifrades.bin`, [resolve(output, family, 'dades.xifrades.bin'), 'application/octet-stream']],
  ]),
]);
const server = createServer(async (request, response) => {
  const route = routes.get(new URL(request.url, 'http://localhost').pathname);
  if (!route) { response.writeHead(404); response.end(); return; }
  response.writeHead(200, { 'Content-Type': route[1], 'Cache-Control': 'no-store' });
  response.end(await readFile(route[0]));
});
await new Promise(done => server.listen(0, '127.0.0.1', done));
const url = `http://127.0.0.1:${server.address().port}/arbre/`;
const require = createRequire(import.meta.url);
let chromium;
try { ({ chromium } = require('playwright')); }
catch { ({ chromium } = require(resolve(homedir(), '.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules/playwright'))); }
const browser = await chromium.launch({ executablePath: process.env.BROWSER_EXECUTABLE || 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', headless: true });
try {
  const errors = [];
  const openPage = async () => {
    const page = await browser.newPage({ viewport: { width: 1440, height: 1000 } });
    page.on('pageerror', error => errors.push(error.message));
    page.on('console', message => { if (message.type() === 'error') errors.push(message.text()); });
    return page;
  };
  const page = await openPage();
  await page.goto(url);
  assert(await page.locator('.families a').count() === families.length);
  assert(!await page.locator('input,iframe').count(), 'El menú no ha de tenir cap contingut protegit.');
  await page.screenshot({ path: resolve(root, 'tmp/menu.png') });
  // Cada família es comprova alhora, a la seva pàgina.
  await Promise.all(families.map(async family => {
    const page = await openPage();
    const tree = trees[family];
    await page.setViewportSize({ width: 1440, height: 1000 });
    await page.goto(url);
    await page.locator(`.families a[href="./${family}/"]`).click();
    await page.waitForURL(url + family + '/');
    assert((await page.title()).includes(FAMILIES[family]));
    assert(await page.locator('#login').isVisible());
    assert(await page.locator('#tree').count() === 1 && !await page.locator('#tree').getAttribute('src'));
    for (const wrong of ['incorrecta', ...families.filter(other => other !== family).map(other => passwords[other])]) {
      await page.locator('#password').fill(wrong); await page.locator('#submit').click();
      await page.waitForFunction(() => document.getElementById('message').textContent.includes('incorrecta'));
    }
    assert(!await page.locator('#viewer').isVisible(), 'Una contrasenya incorrecta no pot obrir el visor.');
    await page.locator('#password').fill(passwords[family]); await page.locator('#submit').click();
    await page.locator('#viewer').waitFor({ state: 'visible' });
    const frame = page.frameLocator('#tree');
    await frame.locator('.person').first().waitFor();
    // Una sola capçalera estreta: la barra d'acces.js s'amaga i el botó de tancar és dins de l'arbre.
    await page.locator('.viewer-bar').waitFor({ state: 'hidden' });
    assert((await frame.locator('#topbar').boundingBox()).height <= 50, 'La capçalera ha de ser d’una sola fila.');
    assert(!await frame.locator('#legend').evaluate(legend => legend.open), 'La llegenda s’obre plegada.');
    const menu = async item => { await frame.locator('#menuButton').click(); await frame.locator(item).click(); };
    await frame.locator('#menuButton').click();
    assert(await frame.locator('#fullScreen').isVisible(), 'La pantalla completa ha d’estar permesa dins de l’iframe.');
    await frame.locator('#hideUi').click();
    assert(!await frame.locator('#topbar').isVisible() && !await frame.locator('#controls').isVisible());
    await page.keyboard.press('h');
    assert(await frame.locator('#topbar').isVisible());
    // «Arbre | Cronologia» és a la capçalera i canvia de vista en tots dos sentits.
    await frame.locator('#topbar #lifeView').click();
    assert(await frame.locator('#lifespans').isVisible() && !await frame.locator('#stage').isVisible());
    await frame.locator('#topbar #treeView').click();
    assert(await frame.locator('#stage').isVisible() && !await frame.locator('#lifespans').isVisible());
    assert(await frame.locator('.person').count() === (tree.branches?.length
      ? tree.branches[0].groups.flatMap(group => group.people).length : tree.people.length));
    if (tree.branches?.length) {
      await frame.locator('#branches button:visible').nth(1).click();
      assert(await frame.locator('.person').count() === tree.branches[1].groups.flatMap(group => group.people).length);
      await frame.locator('#branches button:visible').first().click();
    }
    const focus = (tree.branches?.length ? tree.branches[0] : tree).focus;
    if (focus) {
      const before = await frame.locator('.person').count();
      await frame.locator('#focus').click();
      assert(await frame.locator('.person').count() === focus.groups.flatMap(group => group.people).length, 'El botó ha de deixar només el cognom i les parelles.');
      await frame.locator('#focus').click();
      assert(await frame.locator('.person').count() === before);
    }
    const visible = new Set((tree.branches?.length ? tree.branches[0] : tree).groups.flatMap(group => group.people));
    const withTowns = tree.people.filter(person => person.towns && visible.has(person.id)).length;
    assert(await frame.locator('#towns').isVisible() === tree.people.some(person => person.towns), 'El botó «Pobles» només surt si hi ha pobles.');
    if (withTowns) {
      await frame.locator('#towns').click();
      assert(await frame.locator('.person .towns').count() === withTowns);
      await frame.locator('#towns').click();
      assert(await frame.locator('.person .towns').count() === 0);
    }
    assert(await frame.locator('#save,#applyEdit,textarea,[contenteditable="true"]').count() === 0);
    await frame.locator('#search').fill(tree.people[0].name);
    await frame.locator('#results button').first().click();
    await frame.locator('.person.highlight').click();
    assert(await frame.locator('#drawer').isVisible());
    assert(await frame.locator('#drawer input,#drawer textarea').count() === 0);
    // Les fonts de cada fet surten plegades.
    assert(await frame.locator('#drawer .note-sources details[open]').count() === 0);
    if (await frame.locator('#drawer .note-sources summary').count()) {
      const fold = frame.locator('#drawer .note-sources details').first();
      await fold.locator('summary').click();
      assert(await fold.locator('p').first().isVisible());
    }
    await frame.locator('#closeDrawer').click();
    // Tornar enrere: la fitxa anterior, al mateix punt; en tancar, s'oblida el camí.
    const linked = tree.people.find(person => visible.has(person.id) && tree.edges.some(edge => edge.person === person.id) && (person.note || '').length > 1500);
    if (linked) {
      const drawer = frame.locator('#drawer');
      await frame.locator(`.person[data-person="${linked.id}"]`).evaluate(card => card.click());
      assert(!await frame.locator('#cardBack').isVisible());
      await drawer.evaluate(element => { element.scrollTop = 150; });
      const scroll = await drawer.evaluate(element => element.scrollTop);
      await frame.locator('#drawer .relative').first().evaluate(button => button.click());
      assert(await frame.locator('#cardBack').textContent() === '← ' + linked.name);
      await frame.locator('#cardBack').click();
      assert(await frame.locator('#detailName').textContent() === linked.name);
      assert(await drawer.evaluate(element => element.scrollTop) === scroll, 'Ha de tornar al mateix punt de la fitxa.');
      assert(!await frame.locator('#cardBack').isVisible());
      await frame.locator('#closeDrawer').click();
    }
    // Família propera: cada fitxa té els mateixos pares, parelles i fills que l'arbre, i tots els germans.
    const wrongFamilies = await frame.locator('body').evaluate(() => {
      const data = JSON.parse(document.getElementById('tree-data').textContent);
      const name = new Map(data.people.map(person => [person.id, person.name]));
      const union = edge => data.groups.find(group => group.id === edge.from).unions[edge.union].people;
      const parents = id => data.edges.filter(edge => edge.person === id).flatMap(union);
      const failed = [];
      for (const { id } of data.people) {
        const card = document.querySelector(`.person[data-person="${id}"]`); if (!card) continue;
        card.click();
        const own = new Set(parents(id));
        const near = [...parents(id),
          ...new Set(data.edges.filter(edge => edge.person !== id && union(edge).some(parent => own.has(parent))).map(edge => edge.person)),
          ...data.groups.flatMap(group => group.unions).filter(pair => pair.people.includes(id)).map(pair => pair.people.find(other => other !== id)),
          ...data.edges.filter(edge => union(edge).includes(id)).map(edge => edge.person)].map(other => name.get(other)).sort();
        const shown = [...document.querySelectorAll('#family .relative')].map(button => button.firstChild.textContent).sort();
        if (JSON.stringify(near) !== JSON.stringify(shown)) failed.push(id);
        document.getElementById('drawer').close();
      }
      return failed;
    });
    assert.deepEqual(wrongFamilies, []);
    // La cerca també troba pobles i fets destacats, i en diu el motiu.
    for (const term of [tree.people.find(person => person.towns)?.towns[0], tree.people.find(person => person.highlights)?.highlights[0].title].filter(Boolean)) {
      await frame.locator('#search').fill(term);
      assert((await frame.locator('#results .reason').allTextContents()).some(reason => reason.includes(term)), 'La cerca ha de dir per què surt cada persona.');
    }
    await frame.locator('#search').fill('');
    // Parentiu i línia: un avi o àvia de l'arbre i el seu net o neta.
    const parents = id => tree.edges.filter(edge => edge.person === id)
      .flatMap(edge => tree.groups.find(group => group.id === edge.from).unions[edge.union].people);
    const unique = person => tree.people.filter(other => other.name === person.name).length === 1;
    const byId = new Map(tree.people.map(person => [person.id, person]));
    const pair = tree.people.filter(unique).flatMap(person => parents(person.id).flatMap(parents)
      .map(id => [person, byId.get(id)])).find(([, elder]) => unique(elder));
    await frame.locator('#kinButton').click();
    for (const [side, person] of [['A', pair[0]], ['B', pair[1]]]) {
      await frame.locator('#kin' + side).fill(person.name);
      await frame.locator(`#kin${side}Results button`).first().click();
    }
    assert((await frame.locator('#kinResult .answer').textContent()).startsWith(`${pair[1].name}: avi o àvia d`));
    assert(await frame.locator('.kin-path li').count() === 3);
    await frame.locator('#kinResult .primary').click();
    assert(await frame.locator('.person.on').count() === 3);
    await frame.locator('#traceClear').click();
    assert(await frame.locator('.person.on').count() === 0);
    const oldZoom = await frame.locator('#zoomLabel').textContent();
    await frame.locator('#plus').click();
    assert(await frame.locator('#zoomLabel').textContent() !== oldZoom);
    if (tree.photo) {
      await menu('#photoButton');
      assert(await frame.locator('#photoDialog').isVisible());
      await frame.locator('#closePhoto').click();
    }
    // Totes les imatges reduïdes s'han de poder obrir.
    const broken = await frame.locator('body').evaluate(async () => {
      const assets = Object.entries(JSON.parse(document.getElementById('tree-data').textContent).scanAssets || {});
      const failed = [];
      for (const [file, source] of assets) {
        const image = new Image(); image.src = source;
        await image.decode().catch(() => failed.push(file));
      }
      return failed;
    });
    assert.deepEqual(broken, []);
    await page.screenshot({ path: resolve(root, 'tmp/consulta-' + family + '.png') });
    assert(await page.locator('#password').inputValue() === '');
    assert(await page.evaluate(() => localStorage.length === 0 && sessionStorage.length === 0));
    await menu('#closeTree');
    await page.locator('#login').waitFor({ state: 'visible' });
    assert(await page.locator('#login').isVisible());
    assert(!await page.locator('#tree').getAttribute('src'));
    await page.setViewportSize({ width: 390, height: 844 });
    assert(!await page.evaluate(() => document.documentElement.scrollWidth > innerWidth));
    await page.screenshot({ path: resolve(root, 'tmp/acces-mobil-' + family + '.png') });
    await page.locator('.back').click();
    await page.waitForURL(url);
    assert(!await page.evaluate(() => document.documentElement.scrollWidth > innerWidth));
  }));
  await page.setViewportSize({ width: 390, height: 844 });
  await page.screenshot({ path: resolve(root, 'tmp/menu-mobil.png') });
  const privateResponse = await page.request.get(url + 'local/llop/arbre-genealogic.html');
  assert(privateResponse.status() === 404);
  assert.deepEqual(errors, [], 'El navegador no ha de registrar errors ni infraccions CSP.');
  console.log('PASS: menú, contrasenyes separades, xifrat autenticat, contrasenya incorrecta, integritat, exclusions Git, absència de dades en clar, CSP, accés correcte, consulta sense edició, zoom, fotografia, tancament i mòbil.');
} finally { await browser.close(); server.close(); }
