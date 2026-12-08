// Runs the whole frame-time matrix, one run at a time (30 s each, vsync and frame cap off), Phaser then Godot per view.
// Run from games/survival with the built Phaser trial served on :5181 (see phaser/vite.config.ts):  node tools/godot-trial/bench-all.mjs
import { spawnSync } from 'node:child_process';
import { mkdirSync, existsSync } from 'node:fs';
import { resolve } from 'node:path';
const GODOT = process.env.GODOT ?? `${process.env.LOCALAPPDATA}\\Microsoft\\WinGet\\Packages\\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\\Godot_v4.6.3-stable_win64_console.exe`;
const SEC = Number(process.env.SEC ?? 30);
const out = resolve('tools/godot-trial/captures/bench');
mkdirSync(out, { recursive: true });
const views = [[1920, 1080, 1], [1920, 1080, 0.5], [1920, 1080, 2], [1280, 720, 1]];
for (const [w, h, z] of views) for (const n of [20, 60, 120]) {
  const tag = `${w}x${h}-z${z}-n${n}`;
  if (!existsSync(`${out}/phaser-${tag}.json`)) {
    const r = spawnSync('node', ['tools/godot-trial/phaser-run.mjs', 'bench', w, h, z, n, SEC, `${out}/phaser-${tag}.json`], { env: { ...process.env, PORT: '5181' }, encoding: 'utf8' });
    console.log('phaser', tag, r.status, (r.stdout || '').trim().split('\n').pop());
  }
  if (!existsSync(`${out}/godot-${tag}.json`)) {
    const r = spawnSync(GODOT, ['--path', 'tools/godot-trial', '--resolution', `${w}x${h}`, '--', `--zoom=${z}`, `--n=${n}`, `--bench=${SEC}`, `--out=${out}/godot-${tag}.json`], { encoding: 'utf8' });
    console.log('godot ', tag, r.status);
  }
}
console.log('done');
