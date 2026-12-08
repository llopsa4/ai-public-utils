import Phaser from 'phaser';
import { artAnchor, artFrame } from './art';
import type { Grid } from '../sim/grid';
import { depthAtRow, figurePartOffset } from './depth';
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
  relativeTint,
} from './figure';

/**
 * Draws procedural figures (DESIGN §10) with pooled images, immediate-mode: each frame call `begin`,
 * then `draw` once per figure, then `end`. Images are reused in order and the unused ones hidden, so
 * a frame creates no objects once the pools have grown to the peak count.
 *
 * The parts are the walker art from `art/manifest.json` (C1), tinted per variant relative to the walker's tones.
 * The shadow blob is drawn in code, and the one-sprite far figure is baked from the part art at start.
 */

/** Pool kinds; also their order in `KIND_DEFS`. */
const K = { shadow: 0, footL: 1, footR: 2, armL: 3, armR: 4, torso: 5, head: 6, whole: 7 } as const;
const KINDS = 8;
const SHADOW_ALPHA = 0.3;
const SHADOW_TEXTURE = 'fig-shadow';
const WHOLE_TEXTURE = 'fig-whole';

/** Where each kind gets its image and how deep it draws (feet under arms under torso under head). */
const KIND_DEFS: { art?: string; depth: number }[] = [
  { depth: 0 },
  { art: 'zombie.walker.foot_l', depth: 1 },
  { art: 'zombie.walker.foot_r', depth: 1 },
  { art: 'zombie.walker.arm_l', depth: 2 },
  { art: 'zombie.walker.arm_r', depth: 2 },
  { art: 'zombie.walker.torso', depth: 3 },
  { art: 'zombie.walker.head', depth: 4 },
  { depth: 3 },
];

/** A drawable kind: its texture frame, the size of the drawn shape in texture px, and the origin. */
interface KindInfo {
  texture: string;
  frame: string | number;
  shapeW: number;
  shapeH: number;
  ox: number;
  oy: number;
}

const WHOLE_SIZE = 64;
/** Shape size of the baked far sprite, in texture px (it fills most of the 64 px canvas). */
const WHOLE_SHAPE = 56;
const SHADOW_W = 68;
const SHADOW_H = 44;

/** Draws the shadow blob once per game: a flat white ellipse, tinted black and faded when drawn. */
function makeShadow(scene: Phaser.Scene): void {
  if (scene.textures.exists(SHADOW_TEXTURE)) return;
  const g = scene.make.graphics({}, false);
  g.fillStyle(0xffffff, 1).fillEllipse(SHADOW_W / 2, SHADOW_H / 2, 64, 40);
  g.generateTexture(SHADOW_TEXTURE, SHADOW_W, SHADOW_H);
  g.destroy();
}

/**
 * Bakes the far-zoom figure from the part art: two arms reaching forward, shoulders, head, in a power-of-two
 * canvas so it mipmaps (it is drawn only a few pixels across).
 */
function makeWhole(scene: Phaser.Scene): void {
  if (scene.textures.exists(WHOLE_TEXTURE)) return;
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = WHOLE_SIZE;
  const ctx = canvas.getContext('2d')!;
  ctx.imageSmoothingQuality = 'high';
  const c = WHOLE_SIZE / 2;
  const stamp = (key: string, cx: number, cy: number, w: number, h: number): void => {
    const f = artFrame(scene, key);
    ctx.drawImage(f.source.image as CanvasImageSource, f.cutX, f.cutY, f.cutWidth, f.cutHeight, cx - w / 2, cy - h / 2, w, h);
  };
  stamp('zombie.walker.arm_l', c - 15, c - 10, 11, 34);
  stamp('zombie.walker.arm_r', c + 15, c - 10, 11, 34);
  stamp('zombie.walker.torso', c, c + 6, 56, 28);
  stamp('zombie.walker.head', c, c + 2, 24, 24);
  scene.textures.addCanvas(WHOLE_TEXTURE, canvas);
}

/** Resolves every kind to its texture, frame, shape size and origin. */
function makeKinds(scene: Phaser.Scene): KindInfo[] {
  makeShadow(scene);
  makeWhole(scene);
  return KIND_DEFS.map((d, i): KindInfo => {
    if (d.art) {
      const f = artFrame(scene, d.art);
      const [ox, oy] = artAnchor(d.art);
      return { texture: d.art, frame: f.name, shapeW: f.width, shapeH: f.height, ox, oy };
    }
    if (i === K.shadow) return { texture: SHADOW_TEXTURE, frame: 0, shapeW: 64, shapeH: 40, ox: 0.5, oy: 0.5 };
    return { texture: WHOLE_TEXTURE, frame: 0, shapeW: WHOLE_SHAPE, shapeH: WHOLE_SHAPE, ox: 0.5, oy: 0.5 };
  });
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
  private readonly kinds: KindInfo[];
  /** Per variant: tints that turn the walker's art into the variant's skin, body and feet tones. */
  private readonly tints: { skin: number; body: number; feet: number }[];
  private view = { x: 0, y: 0, w: 0, h: 0 };

  private readonly grid: Pick<Grid, 'cell' | 'height'>;
  private readonly partOffsets: number[];
  private rowDepth = 0;

  constructor(scene: Phaser.Scene, data: FigureData, grid: Pick<Grid, 'cell' | 'height'>) {
    this.grid = grid;
    this.partOffsets = KIND_DEFS.map(({ depth }) => figurePartOffset(depth, grid.height));
    this.scene = scene;
    this.data = data;
    this.kinds = makeKinds(scene);
    const base = data.variants.find((v) => v.name === 'walker') ?? data.variants[0];
    this.tints = data.variants.map((v) => ({
      skin: relativeTint(v.tone.skin, base.tone.skin),
      body: relativeTint(v.tone.body, base.tone.body),
      feet: relativeTint(v.tone.feet, base.tone.feet),
    }));
    for (let k = 0; k < KINDS; k++) this.pools.push([]);
    this.scale = new Float32Array(data.variants.length * KINDS * 2);
    data.variants.forEach((v, i) => {
      const s = v.size;
      const sizes: [number, number][] = [
        [s.shoulderW + 4, s.shoulderD + 6],
        [s.footW, s.footLen],
        [s.footW, s.footLen],
        [s.armW, s.armLen],
        [s.armW, s.armLen],
        [s.shoulderW, s.shoulderD],
        [s.head * 2, s.head * 2],
        [s.shoulderW * 1.05, s.shoulderW * 1.05],
      ];
      sizes.forEach(([w, h], k) => {
        this.scale[(i * KINDS + k) * 2] = w / this.kinds[k].shapeW;
        this.scale[(i * KINDS + k) * 2 + 1] = h / this.kinds[k].shapeH;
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
    // Every part follows the same ground point, independent of the current stride or pose.
    this.rowDepth = depthAtRow(Math.floor(p.y / this.grid.cell), this.grid.height);
    const v = this.data.variants[variant];
    const alpha = figureAlpha(p.state, p.t);
    this.drawn[this.lod]++;
    if (this.lod === Lod.far) {
      const dying = p.state === FigState.die ? Math.min(1, p.t / 0.4) : 0;
      this.put(K.whole, variant, p.x, p.y, p.facing + Math.PI / 2, 1, 1 + dying, this.tints[variant].skin, alpha);
      return;
    }
    pose(v, p, this.buf);
    this.part(K.shadow, Part.shadow, variant, 0x000000, alpha * SHADOW_ALPHA);
    const t = this.tints[variant];
    this.part(K.footL, Part.footL, variant, t.feet, alpha);
    this.part(K.footR, Part.footR, variant, t.feet, alpha);
    if (this.lod === Lod.full) {
      this.part(K.armL, Part.armL, variant, t.skin, alpha);
      this.part(K.armR, Part.armR, variant, t.skin, alpha);
    }
    this.part(K.torso, Part.torso, variant, t.body, alpha);
    this.part(K.head, Part.head, variant, t.skin, alpha);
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
      const k = this.kinds[kind];
      img = this.scene.add.image(0, 0, k.texture, k.frame).setOrigin(k.ox, k.oy);
      pool.push(img);
    } else if (!img.visible) {
      img.setVisible(true);
    }
    const depth = this.rowDepth + this.partOffsets[kind];
    if (img.depth !== depth) img.setDepth(depth);
    const si = (variant * KINDS + kind) * 2;
    img.setPosition(x, y);
    img.setRotation(rot);
    img.setScale(this.scale[si] * sx, this.scale[si + 1] * sy);
    img.setTint(tint);
    img.setAlpha(alpha);
  }
}
