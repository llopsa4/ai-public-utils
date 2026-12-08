// Camp Fire work-cycle trial, Phaser side (studio plan W06). Same villagers, routes and phases as the Godot side:
// both read ../scenario.json. Uses the game's own atlas loader, art helpers, iso projection and facing function.
// URL options: w, h (canvas px), zoom, n (villagers), speed (game seconds per real second), freeze (a fixed game second),
// hud=1 (show a text line).
import Phaser from 'phaser';
import scenario from '../scenario.json';
import { loadAtlases } from '../../../src/render/atlases';
import { applyArt, spriteFor } from '../../../src/render/art';
import { tileToWorld } from '../../../src/render/iso';
import { facingFrom, personFrame, tintOf, type Facing } from '../../../src/render/personArt';

const q = new URLSearchParams(location.search);
const W = Number(q.get('w') ?? 1280);
const H = Number(q.get('h') ?? 720);
const ZOOM = Number(q.get('zoom') ?? 1);
const COUNT = Number(q.get('n') ?? 20);
const SPEED = Number(q.get('speed') ?? 1);
const FREEZE = q.has('freeze') ? Number(q.get('freeze')) : null;
const HUD = q.get('hud') === '1';

// The numbers the follow-up change edits (steps in REPORT.md).
const CHOP_FPS = 14;
const DELIVER_PAUSE = 0.4;

const P = scenario.params;
const SIZE = scenario.map.size;
const wp = (x: number, y: number) => tileToWorld(x, y, SIZE);
const TINTS = scenario.familyColors.map(tintOf);

interface Route {
  id: number;
  key: string;
  tint: number;
  phase: number;
  s: [number, number];
  f: [number, number];
  dist: number;
  out: Facing;
  back: Facing;
}
function facingOf(a: [number, number], b: [number, number]): Facing {
  const A = wp(a[0], a[1]);
  const B = wp(b[0], b[1]);
  return facingFrom(B.x - A.x, B.y - A.y);
}
const routes: Route[] = scenario.villagers.slice(0, COUNT).map((v) => {
  const s = v.store as [number, number];
  const f = v.forest as [number, number];
  return { id: v.id, key: v.model, tint: TINTS[v.family], phase: v.phase, s, f, dist: Math.hypot(f[0] - s[0], f[1] - s[1]), out: facingOf(s, f), back: facingOf(f, s) };
});

interface Pose { x: number; y: number; anim: string; n: number; facing: Facing }
/** Where a villager is, and which frame she shows, `t` game seconds in. One cycle: walk out, chop, carry back, deliver. */
function poseAt(r: Route, t: number): Pose {
  const leg = r.dist / P.speed;
  const cycle = 2 * leg + P.chopSec + P.deliverBeat + DELIVER_PAUSE;
  const tl = (((t + r.phase) % cycle) + cycle) % cycle;
  const at = (k: number) => ({ x: r.s[0] + (r.f[0] - r.s[0]) * k, y: r.s[1] + (r.f[1] - r.s[1]) * k });
  if (tl < leg) return { ...at(tl / leg), anim: 'walk', n: Math.floor(tl * P.walkFps) % P.walkFrames, facing: r.out };
  if (tl < leg + P.chopSec) return { ...at(1), anim: 'chop', n: Math.floor((tl - leg) * CHOP_FPS) % P.chopFrames, facing: r.out };
  const b = tl - leg - P.chopSec;
  if (b < leg) return { ...at(1 - b / leg), anim: 'carry_walk', n: Math.floor(b * P.carryFps) % P.carryFrames, facing: r.back };
  return { ...at(0), anim: 'idle', n: Math.floor((b - leg) * P.idleFps) % P.idleFrames, facing: r.back };
}

interface View { r: Route; base: Phaser.GameObjects.Image; cloth: Phaser.GameObjects.Image; frame: string }

class Trial extends Phaser.Scene {
  views: View[] = [];
  t0 = 0;
  fixed: number | null = FREEZE;
  hud?: Phaser.GameObjects.Text;
  bench: { upd: number[]; ren: number[]; on: boolean } = { upd: [], ren: [], on: false };
  preload() { loadAtlases(this); }
  create() {
    this.cameras.main.setBackgroundColor('#212a1f');
    this.buildGround();
    const c = wp(scenario.map.store[0], scenario.map.store[1]);
    this.cameras.main.setZoom(ZOOM).centerOn(c.x, c.y);
    for (const r of routes) {
      const p = poseAt(r, 0);
      const frame = (layer: string) => personFrame(r.key, layer, p.anim, p.facing, p.n);
      const base = spriteFor(this, r.key, 0, 0, frame('base'));
      const cloth = spriteFor(this, r.key, 0, 0, frame('cloth')).setTint(r.tint);
      this.views.push({ r, base, cloth, frame: '' });
    }
    if (HUD) this.hud = this.add.text(8, 8, '', { fontSize: '16px', color: '#fff' }).setScrollFactor(0).setDepth(1e9);
    this.t0 = performance.now();
    this.game.events.on(Phaser.Core.Events.PRE_RENDER, () => { this.renderStart = performance.now(); });
    this.game.events.on(Phaser.Core.Events.POST_RENDER, () => { if (this.bench.on) this.bench.ren.push(performance.now() - this.renderStart); });
    (window as any).__trial = { scene: this, ready: true, setTime: (t: number | null) => { this.fixed = t; }, bench: (sec: number) => this.runBench(sec), count: routes.length };
  }
  renderStart = 0;
  /** The ground is drawn once into a texture, like a static layer. */
  buildGround() {
    const w = SIZE * 64, h = SIZE * 32 + 32;
    const canvas = document.createElement('canvas');
    canvas.width = w; canvas.height = h;
    const ctx = canvas.getContext('2d')!;
    const hex = (n: number) => '#' + n.toString(16).padStart(6, '0');
    const diamond = (x: number, y: number, fill: number, line: number) => {
      const c = wp(x, y);
      ctx.beginPath();
      ctx.moveTo(c.x, c.y - 16); ctx.lineTo(c.x + 32, c.y); ctx.lineTo(c.x, c.y + 16); ctx.lineTo(c.x - 32, c.y); ctx.closePath();
      ctx.fillStyle = hex(fill); ctx.fill();
      ctx.globalAlpha = 0.16; ctx.strokeStyle = hex(line); ctx.lineWidth = 1; ctx.stroke(); ctx.globalAlpha = 1;
    };
    for (let x = 0; x < SIZE; x++) for (let y = 0; y < SIZE; y++) diamond(x, y, 0x495e37, 0x1f2a1b);
    for (const [x, y] of scenario.map.forest) diamond(x, y, 0x2e4a2c, 0x14200f);
    const [sx, sy] = scenario.map.store;
    for (let x = sx - scenario.map.storeHalf + 0.5; x < sx + scenario.map.storeHalf; x++) for (let y = sy - scenario.map.storeHalf + 0.5; y < sy + scenario.map.storeHalf; y++) diamond(x, y, 0x846143, 0x4b3623);
    this.textures.addCanvas('trial-ground', canvas);
    this.add.image(0, 0, 'trial-ground').setOrigin(0, 0).setDepth(-1e9);
  }
  now(): number { return this.fixed ?? ((performance.now() - this.t0) / 1000) * SPEED; }
  update() {
    const a = performance.now();
    const t = this.now();
    for (const v of this.views) {
      const p = poseAt(v.r, t);
      const w = wp(p.x, p.y);
      v.base.setPosition(w.x, w.y).setDepth(w.y);
      v.cloth.setPosition(w.x, w.y).setDepth(w.y + 0.01);
      const fb = personFrame(v.r.key, 'base', p.anim, p.facing, p.n);
      if (fb !== v.frame) {
        v.frame = fb;
        applyArt(v.base, v.r.key, fb);
        applyArt(v.cloth, v.r.key, personFrame(v.r.key, 'cloth', p.anim, p.facing, p.n));
      }
    }
    if (this.hud) this.hud.setText(`Phaser ${Phaser.VERSION} | ${W}x${H} | zoom ${ZOOM} | n ${COUNT} | t ${t.toFixed(1)} s`);
    if (this.bench.on) this.bench.upd.push(performance.now() - a);
  }
  runBench(sec: number): Promise<unknown> {
    return new Promise((resolve) => {
      const stamps: number[] = [];
      this.bench = { upd: [], ren: [], on: true };
      const start = performance.now();
      const tick = (ts: number) => {
        stamps.push(ts);
        if (ts - start < sec * 1000) requestAnimationFrame(tick);
        else {
          this.bench.on = false;
          const frames = stamps.slice(1).map((s, i) => s - stamps[i]);
          resolve({ frames, upd: this.bench.upd, ren: this.bench.ren });
        }
      };
      requestAnimationFrame(tick);
    });
  }
}

new Phaser.Game({
  type: Phaser.AUTO,
  parent: 'game',
  width: W,
  height: H,
  backgroundColor: '#212a1f',
  scale: { mode: Phaser.Scale.NONE },
  fps: { limit: 0 },
  scene: [Trial],
});
