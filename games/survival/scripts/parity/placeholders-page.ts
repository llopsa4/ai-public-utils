// Bundled by export-placeholders.mjs (GP9) and run in Chromium: boots a Phaser scene, calls the unchanged `ensureTextures`
// and hands every code-drawn placeholder texture back as a PNG data URL. Nothing is redrawn: the drawing is
// src/render/placeholders.ts.
import Phaser from 'phaser';
import { manifest } from '../../src/render/manifest';
import { ensureTextures } from '../../src/render/placeholders';

type Result = Record<string, { w: number; h: number; png: string }>;

class Export extends Phaser.Scene {
  create(): void {
    // The game draws the fire without its static flame once the flame animation is installed (`fromAtlas(scene, 'fx_flame')`
    // in `ensureTextures`). The atlases are not loaded here, so a one-frame `fx` texture stands in when the key is final.
    if (manifest.fx_flame?.status === 'final') {
      const fx = this.textures.createCanvas('fx', 4, 4);
      fx?.add('fx_flame/loop/00', 0, 0, 0, 4, 4);
    }
    ensureTextures(this);
    const out: Result = {};
    for (const key of Object.keys(manifest)) {
      // People also have a second-family texture, `<key>__b` (placeholders.ts).
      for (const name of [key, `${key}__b`]) {
        if (!this.textures.exists(name)) continue;
        const img = this.textures.get(name).getSourceImage() as HTMLCanvasElement;
        out[name] = { w: img.width, h: img.height, png: img.toDataURL('image/png') };
      }
    }
    (window as unknown as { __placeholders: Result }).__placeholders = out;
  }
}

new Phaser.Game({ type: Phaser.CANVAS, width: 64, height: 64, parent: document.body, scene: Export });
