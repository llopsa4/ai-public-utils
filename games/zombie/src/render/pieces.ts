// How the baked ground is cut into pieces (H3, from the H2 check): one texture for a 128 x 128 map would be
// 9600 x 5184 px, wider than a GPU limited to 8192 and about 200 MB. Square pieces stay well inside any limit, and the
// pieces wholly in the solid mist past the border are not made at all (the camera's background is the same mist).
// Pure: no Phaser.
import { TILE_H, TILE_W, worldBounds } from './iso';
import type { Rect } from './occlude';
import { BORDER } from './terrain';

/** Room kept around the map for the forest border: its tiles, and the height of the tall trees at the back. */
export const MARGIN_X = BORDER * TILE_W + 64;
export const MARGIN_Y = BORDER * TILE_H + 192;
/** The side of one ground piece in px. */
export const GROUND_PIECE = 1024;
/** How far past the border's diamond a border tree can still reach: half a tall tree's width, a tall tree's height. */
const REACH_X = 96;
const REACH_Y = 224;

/** The whole baked area in world px: the map and its border margin. */
export function groundArea(n: number): Rect {
  const { w, h } = worldBounds(n);
  return { x0: -MARGIN_X, y0: -MARGIN_Y, x1: w + MARGIN_X, y1: h + MARGIN_Y };
}

/**
 * The pieces of the baked ground, in rows from the top left; together they cover every point of `groundArea` that
 * shows anything but the solid mist: the map, the border diamond one tile past the mist's end, and the border trees.
 */
export function groundPieces(n: number, side = GROUND_PIECE): Rect[] {
  const area = groundArea(n);
  // The border diamond: tiles from -BORDER - 1.5 to n + BORDER + 0.5, its centre, half width and half height.
  const span = n + 2 * BORDER + 2;
  const cx = n * (TILE_W / 2);
  const cy = (n - 1) * (TILE_H / 2) + TILE_H;
  const a = span * (TILE_W / 2) + REACH_X;
  const b = span * (TILE_H / 2) + REACH_Y;
  const out: Rect[] = [];
  for (let y0 = area.y0; y0 < area.y1; y0 += side) {
    for (let x0 = area.x0; x0 < area.x1; x0 += side) {
      const r = { x0, y0, x1: Math.min(x0 + side, area.x1), y1: Math.min(y0 + side, area.y1) };
      // the piece's point nearest the centre is inside the diamond exactly when any of the piece is
      const dx = Math.max(r.x0 - cx, 0, cx - r.x1);
      const dy = Math.max(r.y0 - cy, 0, cy - r.y1);
      if (dx / a + dy / b <= 1) out.push(r);
    }
  }
  return out;
}

/** True when two boxes overlap. */
export const overlaps = (p: Rect, q: Rect): boolean => p.x0 < q.x1 && q.x0 < p.x1 && p.y0 < q.y1 && q.y0 < p.y1;
