import Phaser from 'phaser';
import { tileToWorld } from '../render/iso';
import { type Fadable, type Occlusion } from '../render/occlude';
import { type HousePiece } from '../render/dressing';
import { groundPieces, overlaps } from '../render/pieces';
import { addSprite, anchorOf, boxOf, drawScale } from '../render/placeholders';
import { BORDER, type Dressing, FOREST_FOG, GROUND_KEY, forestBorder, forestFog } from '../render/terrain';

/** Width, in tiles, of one step of the mist. */
const FOG_STEP = 0.5;

/** One image drawn into the ground: its key, its foot in world px, its alpha and its world box. */
interface Stamp {
  key: string;
  x: number;
  y: number;
  alpha: number;
  box: ReturnType<typeof boxOf>;
}

/**
 * Draws the whole ground once into textures behind everything (depth -1, where the per-tile ground images used to
 * sit): n * n display objects become a few. The ground is cut into square pieces (`groundPieces`, H3), so even the
 * hut's 128 x 128 map stays inside every GPU's texture limit, and the pieces lost in the mist are never made.
 * `pick` gives the texture key of the tile at (x, y); the ground never changes, so it is drawn once.
 * `dressing` (patches and scatter) is drawn into the same textures, over all the tiles.
 * The tile art is 2x (128 x 64 source, shown at half), so one scaled stamp image draws every tile.
 * `look` swaps a key for its season (`snowKey` once snow lies); the border trees keep theirs.
 * Around the map: moss fading into mist, with the border trees that stand behind the map (`addForestFront` adds the rest).
 */
export function bakeGround(scene: Phaser.Scene, n: number, pick: (x: number, y: number) => string, dressing: readonly Dressing[] = [], look: (key: string) => string = (k) => k): Phaser.GameObjects.RenderTexture[] {
  const stamps: Stamp[] = [];
  const at = (key: string, x: number, y: number, alpha = 1) => stamps.push({ key, x, y, alpha, box: boxOf(key, x, y) });
  for (let y = -BORDER; y < n + BORDER; y++) {
    for (let x = -BORDER; x < n + BORDER; x++) {
      if (x >= 0 && y >= 0 && x < n && y < n) continue;
      const p = tileToWorld(x, y, n);
      at(look(GROUND_KEY), p.x, p.y);
    }
  }
  for (let y = 0; y < n; y++) {
    for (let x = 0; x < n; x++) {
      const p = tileToWorld(x, y, n);
      at(look(pick(x, y)), p.x, p.y);
    }
  }
  for (const d of dressing) {
    const p = tileToWorld(d.x, d.y, n);
    at(look(d.key), p.x + d.dx, p.y + d.dy);
  }
  const under = stamps.length; // the mist goes over these and under the border trees
  for (const b of forestBorder(n)) {
    if (!b.back) continue;
    const p = tileToWorld(b.x, b.y, n);
    at(b.key, p.x, p.y, b.alpha);
  }
  const stamp = scene.make.image({}, false);
  const mist = mistGraphics(scene, n);
  const out: Phaser.GameObjects.RenderTexture[] = [];
  for (const r of groundPieces(n)) {
    const rt = scene.add.renderTexture(r.x0, r.y0, r.x1 - r.x0, r.y1 - r.y0).setOrigin(0, 0).setDepth(-1);
    rt.beginDraw();
    stamps.forEach((s, i) => {
      if (i === under) rt.batchDraw(mist, -r.x0, -r.y0);
      if (!overlaps(s.box, r)) return;
      stamp.setTexture(s.key).setOrigin(...anchorOf(s.key)).setScale(drawScale(s.key)).setAlpha(s.alpha);
      rt.batchDraw(stamp, s.x - r.x0, s.y - r.y0);
    });
    if (under === stamps.length) rt.batchDraw(mist, -r.x0, -r.y0);
    rt.endDraw();
    out.push(rt);
  }
  stamp.destroy();
  mist.destroy();
  return out;
}

/** The mist over the border ground: rings around the map, thicker the further out, solid at the end. */
function mistGraphics(scene: Phaser.Scene, n: number): Phaser.GameObjects.Graphics {
  const g = scene.make.graphics({}, false);
  const corners = (e: number) => {
    const [lo, hi] = [-0.5 - e, n - 0.5 + e];
    return [tileToWorld(lo, lo, n), tileToWorld(hi, lo, n), tileToWorld(hi, hi, n), tileToWorld(lo, hi, n)];
  };
  for (let e = 0; e < BORDER + 1; e += FOG_STEP) {
    const inner = corners(e);
    const outer = corners(e + FOG_STEP);
    g.fillStyle(FOREST_FOG, forestFog(e + FOG_STEP / 2));
    for (let i = 0; i < 4; i++) g.fillPoints([inner[i]!, inner[(i + 1) % 4]!, outer[(i + 1) % 4]!, outer[i]!], true);
  }
  return g;
}

/** The border trees on the two near sides: real sprites, so they overlap the map and fade in front of a figure. */
export function addForestFront(scene: Phaser.Scene, n: number, occlusion: Occlusion<Fadable>): void {
  for (const b of forestBorder(n)) {
    if (b.back) continue;
    const p = tileToWorld(b.x, b.y, n);
    const img = addSprite(scene, b.key, p.x, p.y, p.y).setAlpha(b.alpha);
    occlusion.add(b.x, b.y, { setAlpha: (a: number) => img.setAlpha(a * b.alpha) }, boxOf(b.key, p.x, p.y));
  }
}

/** The upright house pieces (furniture, porch steps): sorted by foot like walls; they block nothing but fade in front of a figure. */
export function addHousePieces(scene: Phaser.Scene, n: number, pieces: readonly HousePiece[], occlusion: Occlusion<Fadable>): void {
  for (const f of pieces) {
    const p = tileToWorld(f.x, f.y, n);
    const img = addSprite(scene, f.key, p.x, p.y, p.y);
    occlusion.add(Math.round(f.x), Math.round(f.y), img, boxOf(f.key, p.x, p.y));
  }
}
