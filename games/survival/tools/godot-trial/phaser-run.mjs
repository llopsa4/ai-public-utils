// Drives the Phaser scene in Chrome. Run from games/survival (the dev server must be up on :5180):
//   node tools/godot-trial/phaser-run.mjs shot  <w> <h> <zoom> <n> <t> <out.png>   (PORT=5181 for the built copy)
//   node tools/godot-trial/phaser-run.mjs bench <w> <h> <zoom> <n> <seconds> <out.json>
//   node tools/godot-trial/phaser-run.mjs strip <w> <h> <zoom> <n> <t0> <t1> <step> <cx> <cy> <cw> <ch> <outDir>   (crops for the GIF)
import { chromium } from 'playwright';
import { mkdirSync, writeFileSync } from 'node:fs';
const [mode, w, h, zoom, n, a, b, c, d, e, f, g] = process.argv.slice(2);
const bench = mode === 'bench';
const browser = await chromium.launch({
  channel: 'chrome',
  headless: false,
  args: bench && !process.env.CAPPED ? ['--disable-gpu-vsync', '--disable-frame-rate-limit', '--disable-background-timer-throttling', '--disable-renderer-backgrounding', '--disable-features=CalculateNativeWinOcclusion', '--disable-backgrounding-occluded-windows'] : [],
});
const page = await browser.newPage({ viewport: { width: +w, height: +h }, deviceScaleFactor: 1 });
const errors = [];
page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
page.on('pageerror', (m) => errors.push(String(m)));
const url = `http://localhost:${process.env.PORT ?? 5180}/?w=${w}&h=${h}&zoom=${zoom}&n=${n}` + (mode === 'shot' ? `&freeze=${a}` : mode === 'strip' ? `&freeze=${a}` : '');
await page.goto(url);
await page.waitForFunction(() => window.__trial?.ready, null, { timeout: 60000 });
const frames = (k) => page.evaluate((k) => new Promise((r) => { let i = 0; const s = () => (++i >= k ? r() : requestAnimationFrame(s)); requestAnimationFrame(s); }), k);
if (mode === 'shot') {
  await frames(4);
  await page.screenshot({ path: b, type: 'png' });
} else if (mode === 'bench') {
  await frames(60); // warm up: textures, first frames
  const version = await page.evaluate(() => navigator.userAgent);
  const r = await page.evaluate((s) => window.__trial.bench(s), +a);
  writeFileSync(b, JSON.stringify({ ...r, ua: version, chrome: browser.version(), w: +w, h: +h, zoom: +zoom, n: +n }));
} else if (mode === 'strip') {
  // positional args here: a=t0 b=t1 c=step d=cx e=cy f=cw g=ch, out dir is the 13th
  const out = process.argv[14];
  mkdirSync(out, { recursive: true });
  let i = 0;
  for (let t = +a; t <= +b + 1e-9; t += +c, i++) {
    await page.evaluate((t) => window.__trial.setTime(t), t);
    await frames(3);
    await page.screenshot({ path: `${out}/${String(i).padStart(4, '0')}.png`, clip: { x: +d, y: +e, width: +f, height: +g } });
  }
}
console.log(errors.length ? 'ERRORS:\n' + errors.join('\n') : 'no console errors');
await browser.close();
