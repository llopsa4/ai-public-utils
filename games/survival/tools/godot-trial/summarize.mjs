// Turns captures/bench/*.json into the REPORT.md table (markdown on stdout). Run from games/survival.
import { readdirSync, readFileSync } from 'node:fs';
const dir = 'tools/godot-trial/captures/bench';
const pct = (a, p) => a[Math.min(a.length - 1, Math.floor(a.length * p))];
const stat = (xs) => { const s = [...xs].sort((a, b) => a - b); return { avg: xs.reduce((a, b) => a + b, 0) / xs.length, p95: pct(s, 0.95), p99: pct(s, 0.99), max: s[s.length - 1], n: xs.length }; };
const f = (x) => x.toFixed(1);
const rows = [];
for (const file of readdirSync(dir).filter((n) => n.endsWith('.json')).sort()) {
  const [engine, tag] = file.replace('.json', '').split(/-(.+)/);
  const r = JSON.parse(readFileSync(`${dir}/${file}`, 'utf8'));
  const fr = stat(r.frames), up = stat(r.upd), rn = r.ren ? stat(r.ren) : null;
  rows.push({ tag, engine, fr, up, rn, fps: 1000 / fr.avg, meta: r });
}
const order = (t) => { const m = t.match(/(\d+)x(\d+)-z([\d.]+)-n(\d+)/); return [+m[1] * -1, +m[3] === 1 ? 0 : +m[3] === 0.5 ? 1 : 2, +m[4]]; };
rows.sort((a, b) => { const x = order(a.tag), y = order(b.tag); return x[0] - y[0] || x[1] - y[1] || x[2] - y[2] || a.engine.localeCompare(b.engine); });
console.log('| View | Villagers | Engine | Avg frame ms (fps) | p95 | p99 | Worst | Script/sim ms avg | Render submit ms avg | Frames |');
console.log('| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |');
for (const r of rows) {
  const m = r.tag.match(/(\d+)x(\d+)-z([\d.]+)-n(\d+)/);
  console.log(`| ${m[1]}x${m[2]}, zoom ${m[3]} | ${m[4]} | ${r.engine} | ${f(r.fr.avg)} (${r.fps.toFixed(0)}) | ${f(r.fr.p95)} | ${f(r.fr.p99)} | ${f(r.fr.max)} | ${r.up.avg.toFixed(2)} | ${r.rn ? r.rn.avg.toFixed(2) : 'n/a'} | ${r.fr.n} |`);
}
const ph = rows.find((r) => r.engine === 'phaser'), go = rows.find((r) => r.engine === 'godot');
console.log('\nPhaser: Chrome', ph?.meta.chrome, '|', 'Godot:', go?.meta.version, go?.meta.renderer, '|', go?.meta.adapter);
