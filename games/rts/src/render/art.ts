import Phaser from 'phaser';
import manifestJson from '../../art/manifest.json';

/** One `art/manifest.json` entry; the fields the renderer reads. */
export interface ArtImage {
  file: string;
  px: [number, number];
  anchor: [number, number];
  status: 'placeholder' | 'sample' | 'final';
  tile?: boolean;
}

const IMAGES = manifestJson.images as unknown as Record<string, ArtImage>;
/** Every installed PNG under art/ (not the git-ignored inbox) as a built URL (Vite hashes them into `build/`), keyed by path from this file. */
const URLS = import.meta.glob(['../../art/**/*.png', '!../../art/inbox/**'], { query: '?url', import: 'default', eager: true }) as Record<string, string>;

/** Frame name of the real image inside a texture that was padded to a power of two. */
const ART_FRAME = 'art';

function nextPow2(n: number): number {
  let p = 1;
  while (p < n) p *= 2;
  return p;
}

/** Manifest keys that have an image (everything not still a `placeholder`). */
export function artKeys(): string[] {
  return Object.keys(IMAGES).filter((k) => IMAGES[k].status !== 'placeholder');
}

/** Anchor (origin as fractions of the image) from the manifest. */
export function artAnchor(key: string): [number, number] {
  const img = IMAGES[key];
  if (!img) throw new Error(`art: no manifest entry for ${key}`);
  return img.anchor;
}

/** Use the same installed image for a DOM thumbnail and the Phaser texture. */
export function artUrl(key: string): string | undefined {
  const image = IMAGES[key];
  if (!image || image.status === 'placeholder') return undefined;
  return URLS[`../../${image.file}`];
}

/** Queues every manifest image for loading; call from a scene's `preload`. */
export function loadArt(scene: Phaser.Scene): void {
  for (const key of artKeys()) {
    const url = artUrl(key);
    if (!url) throw new Error(`art: ${IMAGES[key].file} is in the manifest (${key}) but was not bundled`);
    scene.load.image(key, url);
  }
}

/**
 * Buildings and figure parts may have non-power-of-two dimensions. Pad these cutouts so
 * WebGL 1 can use mipmaps at minimum zoom.
 * The padded texture keeps the real image as frame `art`, so sizes and anchors stay those of the manifest.
 */
export function prepareArt(scene: Phaser.Scene): void {
  for (const key of artKeys()) {
    if (IMAGES[key].tile || !scene.textures.exists(key)) continue;
    const img = scene.textures.get(key).getSourceImage() as HTMLImageElement;
    const pw = nextPow2(img.width);
    const ph = nextPow2(img.height);
    if (pw === img.width && ph === img.height) continue;
    const canvas = document.createElement('canvas');
    canvas.width = pw;
    canvas.height = ph;
    canvas.getContext('2d')!.drawImage(img, 0, 0);
    scene.textures.remove(key);
    scene.textures.addCanvas(key, canvas)!.add(ART_FRAME, 0, 0, 0, img.width, img.height);
  }
}

/** The frame that holds the real image of `key` (the whole texture unless `prepareArt` padded it). */
export function artFrame(scene: Phaser.Scene, key: string): Phaser.Textures.Frame {
  const tex = scene.textures.get(key);
  return tex.has(ART_FRAME) ? tex.get(ART_FRAME) : tex.get();
}

/** True once `key` is loaded. */
export function hasArt(scene: Phaser.Scene, key: string): boolean {
  return scene.textures.exists(key);
}
