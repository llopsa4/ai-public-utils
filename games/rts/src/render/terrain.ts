import Phaser from 'phaser';
import { CELL_KINDS, type Grid } from '../sim/grid';

/** Chunk edge in world pixels: keeps each render texture well under common GPU texture limits. */
const CHUNK = 1024;
/** Texture pixels per world pixel: the tiles are 64 px for a 32 px cell, so baking at 2x keeps them sharp when zoomed in. */
const RES = 2;

function isPowerOfTwo(n: number): boolean {
  return (n & (n - 1)) === 0;
}

/**
 * Phaser creates power-of-two render textures with a mipmapped minification filter (see `mipmapFilter` in main.ts) but
 * their mip levels are blank until generated, so the chunk would vanish when zoomed out. Generating them after the
 * bake also keeps the terrain from shimmering at low zoom.
 */
function buildMipmaps(scene: Phaser.Scene, rt: Phaser.GameObjects.RenderTexture): void {
  const renderer = scene.renderer;
  if (!(renderer instanceof Phaser.Renderer.WebGL.WebGLRenderer) || !isPowerOfTwo(rt.width) || !isPowerOfTwo(rt.height)) return;
  const glTexture = rt.texture?.source[0]?.glTexture;
  if (!glTexture) return;
  const gl = renderer.gl;
  gl.activeTexture(gl.TEXTURE0);
  const bound = gl.getParameter(gl.TEXTURE_BINDING_2D);
  gl.bindTexture(gl.TEXTURE_2D, glTexture.webGLTexture);
  gl.generateMipmap(gl.TEXTURE_2D);
  gl.bindTexture(gl.TEXTURE_2D, bound);
}

/**
 * Bakes the whole map into a few render textures once (PLAN: terrain is baked, never redrawn per frame), one
 * stamped `terrain.<kind>` tile per cell from the art manifest. Each chunk is drawn at `RES` times its world
 * size and shown scaled back down. Returns the images so the scene can destroy them.
 */
export function bakeTerrain(scene: Phaser.Scene, grid: Grid): Phaser.GameObjects.RenderTexture[] {
  const chunks: Phaser.GameObjects.RenderTexture[] = [];
  const size = grid.cell;
  const tile = size * RES;
  for (let oy = 0; oy < grid.worldHeight; oy += CHUNK) {
    for (let ox = 0; ox < grid.worldWidth; ox += CHUNK) {
      const w = Math.min(CHUNK, grid.worldWidth - ox);
      const h = Math.min(CHUNK, grid.worldHeight - oy);
      const rt = scene.add.renderTexture(ox, oy, w * RES, h * RES).setOrigin(0, 0).setScale(1 / RES);
      const c0 = Math.floor(ox / size);
      const r0 = Math.floor(oy / size);
      rt.beginDraw();
      for (let cy = r0; cy < Math.min(grid.height, Math.ceil((oy + h) / size)); cy++) {
        for (let cx = c0; cx < Math.min(grid.width, Math.ceil((ox + w) / size)); cx++) {
          rt.batchDraw(`terrain.${CELL_KINDS[grid.kinds[cy * grid.width + cx]]}`, (cx - c0) * tile, (cy - r0) * tile);
        }
      }
      rt.endDraw();
      buildMipmaps(scene, rt);
      chunks.push(rt);
    }
  }
  return chunks;
}
