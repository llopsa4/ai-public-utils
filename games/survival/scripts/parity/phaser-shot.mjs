// Phaser capture of a scenario (GP10), to compare by eye with the Godot viewer's capture of the same file:
//
//   node scripts/parity/phaser-shot.mjs <scenario.json> <out.png> [--zoom=1] [--at=x,y] [--season=winter] [--standins]
//   node scripts/parity/phaser-shot.mjs --jobs=<jobs.json> [--standins]
//       jobs: [ { "scenario": "scripts/parity/scenarios/camp.json", "out": "camp.png", "zoom": 2, "at": [46, 46], "season": "winter" }, ... ]
//
// Starts a Vite dev server on a private port, then for each job opens the game with ?debug, starts a new camp, applies the scenario
// to the live state (the same edits as godot/tools/WorldViewer.cs `Scenario.Build`: season, extra buildings, store stock, felled
// trees), removes the people, herds and enemies (the Godot views of GP10 draw none), hides the HUD, sets the camera and saves the
// canvas. With `"hover": "store"` the mouse rests on the first finished store. 1280 x 720, like the Godot window. One browser
// serves every job.
import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
const PORT = 5185;
const args = process.argv.slice(2);
const flags = Object.fromEntries(args.filter((a) => a.startsWith('--')).map((a) => { const [k, ...v] = a.slice(2).split('='); return [k, v.join('=') || '1']; }));
const [scenarioPath, outPath] = args.filter((a) => !a.startsWith('--'));
let jobs;
if (flags.jobs) jobs = JSON.parse(readFileSync(resolve(flags.jobs), 'utf8'));
else if (scenarioPath && outPath) {
  jobs = [{ scenario: scenarioPath, out: outPath, zoom: flags.zoom && Number(flags.zoom), season: flags.season, at: flags.at && flags.at.split(',').map(Number) }];
} else throw new Error('usage: phaser-shot.mjs <scenario.json> <out.png> [--zoom=] [--at=x,y] [--season=] [--standins] | --jobs=<file>');

const seasons = JSON.parse(readFileSync(resolve(ROOT, 'src/data/seasons.json'), 'utf8'));
const buildings = JSON.parse(readFileSync(resolve(ROOT, 'src/data/buildings.json'), 'utf8')).types;

const { createServer } = await import('vite');
const { chromium } = await import('@playwright/test');
const server = await createServer({ root: ROOT, logLevel: 'error', server: { host: '127.0.0.1', port: PORT, strictPort: true } });
await server.listen();
const GPU = process.platform === 'win32' ? ['--use-angle=d3d11', '--enable-gpu', '--ignore-gpu-blocklist'] : [];
const browser = await chromium.launch({ args: GPU });

async function capture(job) {
  const sc = JSON.parse(readFileSync(resolve(job.scenario), 'utf8'));
  if (job.zoom) sc.zoom = job.zoom;
  if (job.season) sc.season = job.season;
  if (job.at) sc.at = job.at;
  const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
  try {
    const errors = [];
    page.on('pageerror', (e) => errors.push(String(e)));
    page.on('console', (m) => m.type() === 'error' && errors.push(m.text()));
    await page.goto(`http://127.0.0.1:${PORT}/?debug${flags.standins ? '&standins' : ''}`, { waitUntil: 'domcontentloaded', timeout: 120_000 });
    await page.waitForFunction(() => window.menu, null, { timeout: 120_000 });
    const box = await page.locator('#game canvas').boundingBox();
    const [mx, my] = await page.evaluate(() => window.menu.buttons()['slot1.new'] ?? window.menu.buttons().start);
    await page.mouse.click(box.x + (mx / 1280) * box.width, box.y + (my / 720) * box.height);
    await page.waitForFunction(() => window.camp, null, { timeout: 60_000 });

    const seasonTick = sc.tick ?? (sc.season ? seasons.order.indexOf(sc.season) * seasons.ticksPerSeason : 0);
    const info = await page.evaluate(({ sc, seasonTick, buildings }) => {
      const s = window.camp.state;
      const size = s.map.size;
      const [fx, fy] = s.map.fire;
      s.paused = true;
      s.tick = seasonTick;
      for (const a of sc.add ?? []) {
        const def = buildings[a.type];
        const points = def.buildPoints > 0 ? def.buildPoints : 1;
        s.buildings.push({
          id: s.nextBuildingId++, type: a.type, x: a.x, y: a.y, done: a.built === undefined, built: a.built === undefined ? 0 : a.built * points,
          delivered: {}, workers: [], residents: [], tended: 0, hp: def.hp ?? null,
        });
      }
      if (sc.store !== undefined) {
        // A new camp has one store and no upgrades, so the building's base caps are the caps.
        const caps = buildings.store.caps;
        for (const r of Object.keys(caps)) s.store[r] = sc.store * caps[r];
      }
      if (sc.fell) {
        const cx = fx + 2, cy = fy + 2;
        const forest = [];
        for (let i = 0; i < size * size; i++) if (s.map.tiles[i] === 'forest') forest.push(i);
        forest.sort((a, b) => ((a % size - cx) ** 2 + (Math.floor(a / size) - cy) ** 2) - ((b % size - cx) ** 2 + (Math.floor(b / size) - cy) ** 2) || a - b);
        for (const i of forest.slice(0, sc.fell)) s.map.tiles[i] = 'grass';
        s.mapVersion++;
      }
      s.people.length = 0;
      if (s.animals) s.animals.length = 0;
      s.enemies.length = 0;
      const store = s.buildings.find((b) => b.type === 'store' && b.done);
      return { seed: s.map.seed, size, fire: [fx, fy], store: store ? [store.x, store.y] : null };
    }, { sc, seasonTick, buildings });

    const world = (tx, ty) => ({ x: (tx - ty) * 32 + info.size * 32, y: (tx + ty) * 16 + 32 });
    const at = Array.isArray(sc.at) ? world(sc.at[0], sc.at[1]) : world(info.fire[0] + 1.5, info.fire[1] + 1.5);
    const zoom = sc.zoom ?? 1;
    await page.evaluate(({ at, zoom }) => {
      const game = window.camp.scene;
      for (const key of ['Hud', 'Select', 'Build']) game.scene.setVisible(false, key);
      const cam = game.cameras.main;
      cam.setZoom(zoom);
      cam.centerOn(at.x, at.y);
    }, { at, zoom });

    if (sc.hover === 'store' && info.store) {
      // The pointer rests on the middle of the store: the world point to the screen point at this zoom.
      const w = world(info.store[0] + 1.5, info.store[1] + 1.5);
      const sx = 640 + (w.x - at.x) * zoom;
      const sy = 360 + (w.y - at.y) * zoom;
      for (let i = 0; i < 3; i++) await page.mouse.move(box.x + sx * (box.width / 1280) + i, box.y + sy * (box.height / 720));
    }
    await page.waitForTimeout(1200);
    const open = await page.evaluate(() => window.camp.storeOpen());
    await page.locator('#game canvas').screenshot({ path: resolve(job.out) });
    console.log(`phaser-shot: ${job.out}: seed ${info.seed}, zoom ${zoom}${open ? `, store ${open.id} open ${JSON.stringify(open.items)}` : ''}${errors.length ? `; console errors: ${errors.join(' | ')}` : ''}`);
  } finally {
    await page.close();
  }
}

try {
  for (const job of jobs) await capture(job);
} finally {
  await browser.close();
  await server.close();
}
