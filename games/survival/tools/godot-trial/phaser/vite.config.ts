import { fileURLToPath } from 'node:url';
import { defineConfig } from 'vite';

// The Phaser side of the Camp Fire comparison (W06). It imports the game's own loader and art helpers from ../../../src.
// Run from games/survival:  npx vite --config tools/godot-trial/phaser/vite.config.ts          (dev, port 5180)
//   measured build:         npx vite build --config tools/godot-trial/phaser/vite.config.ts   then
//                           npx vite preview --config tools/godot-trial/phaser/vite.config.ts (port 5181)
export default defineConfig({
  root: fileURLToPath(new URL('.', import.meta.url)),
  base: './',
  publicDir: false,
  server: { port: 5180, strictPort: true, fs: { allow: [fileURLToPath(new URL('../../..', import.meta.url))] } },
  preview: { port: 5181, strictPort: true },
  build: { outDir: fileURLToPath(new URL('./dist', import.meta.url)), emptyOutDir: true, assetsInlineLimit: 0, chunkSizeWarningLimit: 2000 },
});
