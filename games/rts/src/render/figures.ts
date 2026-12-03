import Phaser from 'phaser';
import {
  type FigureData,
  type PoseInput,
  FigState,
  Lod,
  Part,
  POSE_SIZE,
  POSE_STRIDE,
  chooseLod,
  figureAlpha,
  inView,
  pose,
} from './figure';

/**
 * Draws procedural figures (DESIGN §10) with pooled images, immediate-mode: each frame call `begin`,
 * then `draw` once per figure, then `end`. Images are reused in order and the unused ones hidden, so
 * a frame creates no objects once the pools have grown to the peak count.
 *
 * Grey stand-ins drawn in code (Codex replaces them with real part art later): every part is one
 * frame of a single atlas texture, white with a grey rim, tinted per variant.
 */

const TEXTURE = 'fig';
/** Pool kinds; also their draw order (depth offset). */
const K = { shadow: 0, foot: 1, arm: 2, torso: 3, head: 4, whole: 5 } as const;
const KINDS = 6;
const DEPTH_BASE = 100;
const DEPTH: number[] = [0, 1, 2, 3, 4, 3];
const SHADOW_ALPHA = 0.3;

/** Atlas frames in texture px: x, y, w, h, the drawn shape's size (w, h) and the origin. */
interface Frame {
  name: string;
  x: number;
  y: number;
  w: number;
  h: number;
  shapeW: number;
  shapeH: number;
  ox: number;
  oy: number;
}

const FRAMES: Frame[] = [
  { name: 'shadow', x: 0, y: 0, w: 68, h: 44, shapeW: 64, shapeH: 40, ox: 0.5, oy: 0.5 },
  { name: 'foot', x: 68, y: 0, w: 20, h: 36, shapeW: 16, shapeH: 32, ox: 0.5, oy: 0.5 },
  // Arms pivot at the shoulder: the centre of the round end at the bottom.
  { name: 'arm', x: 88, y: 0, w: 20, h: 52, shapeW: 16, shapeH: 48, ox: 0.5, oy: 42 / 52 },
  { name: 'torso', x: 108, y: 0, w: 68, h: 36, shapeW: 64, shapeH: 32, ox: 0.5, oy: 0.5 },
  { name: 'head', x: 176, y: 0, w: 36, h: 36, shapeW: 32, shapeH: 32, ox: 0.5, oy: 0.5 },
  { name: 'whole', x: 212, y: 0, w: 72, h: 72, shapeW: 56, shapeH: 56, ox: 0.5, oy: 0.5 },
];
const ATLAS_W = 284;
const ATLAS_H = 72;
const RIM = 0x8a8a8a;
const FILL = 0xffffff;

function capsule(g: Phaser.GameObjects.Graphics, cx: number, cy: number, w: number, h: number): void {
  g.fillRoundedRect(cx - w / 2, cy - h / 2, w, h, w / 2);
}

/**
 * One-sprite figure for far zoom: two short arms reaching forward, shoulders, head. Each shape gets
 * its own rim so the head stays readable on the shoulders at a few pixels across.
 */
function drawWhole(g: Phaser.GameObjects.Graphics, cx: number, cy: number): void {
  const shapes: ((inset: number) => void)[] = [
    (i) => capsule(g, cx - 15, cy - 10, 11 - i * 2, 26 - i * 2),
    (i) => capsule(g, cx + 15, cy - 10, 11 - i * 2, 26 - i * 2),
    (i) => g.fillEllipse(cx, cy + 6, 56 - i * 2, 28 - i * 2),
    (i) => g.fillCircle(cx, cy + 2, 12 - i),
  ];
  for (const shape of shapes) {
    g.fillStyle(RIM, 1);
    shape(0);
    g.fillStyle(FILL, 1);
    shape(3);
  }
}

/** Draws the atlas once per game; facing north (up), as art/STYLE.md asks of real part art. */
function makeAtlas(scene: Phaser.Scene): void {
  if (scene.textures.exists(TEXTURE)) return;
  const g = scene.make.graphics({}, false);
  for (const f of FRAMES) {
    const cx = f.x + f.w / 2;
    const cy = f.y + f.h / 2;
    for (const [color, inset] of [
      [RIM, 0],
      [FILL, 3],
    ] as const) {
      if (f.name === 'shadow' && inset > 0) continue; // the shadow is a flat blob
      g.fillStyle(f.name === 'shadow' ? FILL : color, 1);
      const w = f.shapeW - inset * 2;
      const h = f.shapeH - inset * 2;
      switch (f.name) {
        case 'shadow':
        case 'torso':
          g.fillEllipse(cx, cy, w, h);
          break;
        case 'head':
          g.fillCircle(cx, cy, w / 2);
          break;
        case 'foot':
        case 'arm':
          capsule(g, cx, cy, w, h);
          break;
        case 'whole':
          if (inset === 0) drawWhole(g, cx, cy);
          break;
      }
    }
  }
  g.generateTexture(TEXTURE, ATLAS_W, ATLAS_H);
  g.destroy();
  const tex = scene.textures.get(TEXTURE);
  for (const f of FRAMES) tex.add(f.name, 0, f.x, f.y, f.w, f.h);
}

export class FigureRenderer {
  /** Figures drawn last frame, per level of detail (index = Lod), for diagnostics. */
  readonly drawn = [0, 0, 0, 0];
  lod: Lod = Lod.full;

  private readonly scene: Phaser.Scene;
  private readonly data: FigureData;
  private readonly pools: Phaser.GameObjects.Image[][] = [];
  private readonly used = new Int32Array(KINDS);
  private readonly buf = new Float32Array(POSE_SIZE);
  /** Per variant, per kind: base scale across and along, from the variant's sizes to the frame. */
  private readonly scale: Float32Array;
  private view = { x: 0, y: 0, w: 0, h: 0 };

  constructor(scene: Phaser.Scene, data: FigureData) {
    this.scene = scene;
    this.data = data;
    makeAtlas(scene);
    for (let k = 0; k < KINDS; k++) this.pools.push([]);
    this.scale = new Float32Array(data.variants.length * KINDS * 2);
    data.variants.forEach((v, i) => {
      const s = v.size;
      const sizes: [number, number][] = [
        [s.shoulderW + 4, s.shoulderD + 6],
        [s.footW, s.footLen],
        [s.armW, s.armLen],
        [s.shoulderW, s.shoulderD],
        [s.head * 2, s.head * 2],
        [s.shoulderW * 1.05, s.shoulderW * 1.05],
      ];
      sizes.forEach(([w, h], k) => {
        this.scale[(i * KINDS + k) * 2] = w / FRAMES[k].shapeW;
        this.scale[(i * KINDS + k) * 2 + 1] = h / FRAMES[k].shapeH;
      });
    });
  }

  /** Starts a frame: picks the level of detail and the visible rectangle from the camera. */
  begin(cam: Phaser.Cameras.Scene2D.Camera): void {
    this.used.fill(0);
    this.drawn.fill(0);
    this.lod = chooseLod(cam.zoom, this.data.lod);
    const wv = cam.worldView;
    this.view.x = wv.x;
    this.view.y = wv.y;
    this.view.w = wv.width;
    this.view.h = wv.height;
  }

  /** Draws one figure of variant index `variant`; off-screen figures cost only the bounds check. */
  draw(p: PoseInput, variant: number): void {
    const vw = this.view;
    if (!inView(p.x, p.y, vw.x, vw.y, vw.w, vw.h, this.data.lod.cullMargin)) {
      this.drawn[Lod.off]++;
      return;
    }
    const v = this.data.variants[variant];
    const alpha = figureAlpha(p.state, p.t);
    this.drawn[this.lod]++;
    if (this.lod === Lod.far) {
      const dying = p.state === FigState.die ? Math.min(1, p.t / 0.4) : 0;
      this.put(K.whole, variant, p.x, p.y, p.facing + Math.PI / 2, 1, 1 + dying, v.tone.skin, alpha);
      return;
    }
    pose(v, p, this.buf);
    this.part(K.shadow, Part.shadow, variant, 0x000000, alpha * SHADOW_ALPHA);
    this.part(K.foot, Part.footL, variant, v.tone.feet, alpha);
    this.part(K.foot, Part.footR, variant, v.tone.feet, alpha);
    if (this.lod === Lod.full) {
      this.part(K.arm, Part.armL, variant, v.tone.skin, alpha);
      this.part(K.arm, Part.armR, variant, v.tone.skin, alpha);
    }
    this.part(K.torso, Part.torso, variant, v.tone.body, alpha);
    this.part(K.head, Part.head, variant, v.tone.skin, alpha);
  }

  /** Ends a frame: hides pooled images this frame did not use. */
  end(): void {
    for (let k = 0; k < KINDS; k++) {
      const pool = this.pools[k];
      for (let i = this.used[k]; i < pool.length; i++) {
        if (!pool[i].visible) break; // images past the first hidden one are hidden too
        pool[i].setVisible(false);
      }
    }
  }

  destroy(): void {
    for (const pool of this.pools) for (const img of pool) img.destroy();
    this.pools.length = 0;
  }

  private part(kind: number, part: Part, variant: number, tint: number, alpha: number): void {
    const o = part * POSE_STRIDE;
    const b = this.buf;
    this.put(kind, variant, b[o], b[o + 1], b[o + 2], b[o + 3], b[o + 4], tint, alpha);
  }

  private put(kind: number, variant: number, x: number, y: number, rot: number, sx: number, sy: number, tint: number, alpha: number): void {
    const pool = this.pools[kind];
    const i = this.used[kind]++;
    let img = pool[i];
    if (!img) {
      const f = FRAMES[kind];
      img = this.scene.add.image(0, 0, TEXTURE, f.name).setOrigin(f.ox, f.oy).setDepth(DEPTH_BASE + DEPTH[kind]);
      pool.push(img);
    } else if (!img.visible) {
      img.setVisible(true);
    }
    const si = (variant * KINDS + kind) * 2;
    img.setPosition(x, y);
    img.setRotation(rot);
    img.setScale(this.scale[si] * sx, this.scale[si + 1] * sy);
    img.setTint(tint);
    img.setAlpha(alpha);
  }
}
