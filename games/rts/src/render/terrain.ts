import Phaser from 'phaser';
import { CELL_KINDS, type CellKind, type Grid } from '../sim/grid';

/** Flat grey stand-in tones per kind (Codex replaces them with real art later). */
const TONE: Record<CellKind, { base: number; mark: number }> = {
  grass: { base: 0x3b3e3f, mark: 0x353839 },
  forest: { base: 0x2b2e2f, mark: 0x222526 },
  field: { base: 0x4a4d4e, mark: 0x414445 },
  ruin: { base: 0x5a5d5e, mark: 0x4b4e4f },
  road: { base: 0x6e7172, mark: 0x636667 },
  water: { base: 0x1c1f21, mark: 0x26292b },
};

/** Chunk edge in world pixels: keeps each render texture well under common GPU texture limits. */
const CHUNK = 1024;

function hash(x: number, y: number): number {
  let h = (Math.imul(x, 374761393) + Math.imul(y, 668265263)) | 0;
  h = Math.imul(h ^ (h >>> 13), 1274126177);
  return ((h ^ (h >>> 16)) >>> 0) / 4294967295;
}

/** Draws one cell's flat fill plus a small kind-specific mark, at pixel offset (px, py). */
function drawCell(g: Phaser.GameObjects.Graphics, kind: CellKind, cx: number, cy: number, px: number, py: number, size: number): void {
  const tone = TONE[kind];
  const r = hash(cx, cy);
  g.fillStyle(tone.base, 1);
  g.fillRect(px, py, size, size);
  g.fillStyle(tone.mark, 1);
  switch (kind) {
    case 'grass':
      if (r > 0.55) g.fillRect(px + r * (size - 4), py + hash(cy, cx) * (size - 4), 3, 3);
      break;
    case 'forest':
      g.fillCircle(px + size * 0.3, py + size * 0.35, size * 0.26);
      g.fillCircle(px + size * 0.7, py + size * 0.65, size * 0.22);
      break;
    case 'field':
      for (let i = 4; i < size; i += 8) g.fillRect(px, py + i, size, 2);
      break;
    case 'ruin':
      g.fillRect(px + 3, py + 3, size * 0.45, size * 0.35);
      g.fillRect(px + size * 0.4, py + size * 0.55, size * 0.5, size * 0.35);
      break;
    case 'road':
      g.fillRect(px + size / 2 - 1, py + 6, 2, size - 12);
      break;
    case 'water':
      g.fillRect(px + 4 + r * 8, py + size * 0.3, size * 0.5, 2);
      g.fillRect(px + 10 - r * 6, py + size * 0.7, size * 0.4, 2);
      break;
  }
}

/**
 * Bakes the whole map into a few render textures once (PLAN: terrain is baked, never redrawn per
 * frame). Returns the images so the scene can destroy them.
 */
export function bakeTerrain(scene: Phaser.Scene, grid: Grid): Phaser.GameObjects.RenderTexture[] {
  const chunks: Phaser.GameObjects.RenderTexture[] = [];
  const g = scene.make.graphics({}, false);
  const size = grid.cell;
  for (let oy = 0; oy < grid.worldHeight; oy += CHUNK) {
    for (let ox = 0; ox < grid.worldWidth; ox += CHUNK) {
      const w = Math.min(CHUNK, grid.worldWidth - ox);
      const h = Math.min(CHUNK, grid.worldHeight - oy);
      const rt = scene.add.renderTexture(ox, oy, w, h).setOrigin(0, 0);
      g.clear();
      const c0 = Math.floor(ox / size);
      const r0 = Math.floor(oy / size);
      for (let cy = r0; cy < Math.min(grid.height, Math.ceil((oy + h) / size)); cy++) {
        for (let cx = c0; cx < Math.min(grid.width, Math.ceil((ox + w) / size)); cx++) {
          drawCell(g, CELL_KINDS[grid.kinds[cy * grid.width + cx]], cx, cy, cx * size - ox, cy * size - oy, size);
        }
      }
      rt.draw(g, 0, 0);
      chunks.push(rt);
    }
  }
  g.destroy();
  return chunks;
}
