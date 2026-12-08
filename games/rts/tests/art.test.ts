import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import manifest from '../art/manifest.json';
import buildings from '../src/data/buildings.json';
import map from '../src/data/map01.json';
import { relativeTint } from '../src/render/figure';

interface Entry {
  file: string;
  px: [number, number];
  world: [number, number];
  anchor: [number, number];
  tile?: boolean;
  status: string;
}
const images = manifest.images as unknown as Record<string, Entry>;
const root = new URL('../', import.meta.url);

test('every manifest image with a status beyond placeholder is a PNG of the delivered size', () => {
  for (const [key, e] of Object.entries(images)) {
    if (e.status === 'placeholder') continue;
    const bytes = readFileSync(new URL(e.file, root));
    assert.equal(bytes.subarray(1, 4).toString('latin1'), 'PNG', `${key} is a PNG`);
    assert.deepEqual([bytes.readUInt32BE(16), bytes.readUInt32BE(20)], e.px, `${key} size`);
    // Colour type 6 = RGBA; tiles are opaque RGB (2), everything else must carry alpha.
    assert.equal(bytes[25], e.tile ? 2 : 6, `${key} colour type`);
    assert.ok(e.anchor[0] >= 0 && e.anchor[0] <= 1 && e.anchor[1] >= 0 && e.anchor[1] <= 1, `${key} anchor`);
  }
});

test('the six terrain kinds and the walker parts the renderer needs are in the manifest', () => {
  const keys = ['grass', 'forest', 'field', 'ruin', 'road', 'water'].map((k) => `terrain.${k}`);
  for (const part of ['head', 'torso', 'arm_l', 'arm_r', 'foot_l', 'foot_r']) keys.push(`zombie.walker.${part}`);
  for (const k of keys) assert.ok(images[k] && images[k].status !== 'placeholder', `${k} has art`);
});

test('every building has art sized to its footprint and anchored at its south edge', () => {
  for (const building of buildings.buildings) {
    const key = `building.${building.id}.roof`;
    const image = images[key];
    assert.ok(image && image.status !== 'placeholder', `${key} has art`);
    assert.equal(image.world[0], building.size * map.cell, `${key} footprint width`);
    assert.deepEqual(image.world.map((size) => size * 2), image.px, `${key} scale`);
    assert.deepEqual(image.anchor, [0.5, 1], `${key} anchor`);
  }
});

test('relativeTint: the base tone gives no tint, darker tones scale down, brighter ones clamp at white', () => {
  assert.equal(relativeTint(0x9a9d98, 0x9a9d98), 0xffffff);
  assert.equal(relativeTint(0x4d4e4c, 0x9a9a98), 0x808180);
  assert.equal(relativeTint(0xaaaaaa, 0x808080), 0xffffff);
  assert.equal(relativeTint(0x123456, 0x000000), 0xffffff);
});
