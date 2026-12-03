import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { createRequire } from 'node:module';
import manifest from '../art/manifest.json';
import { FIGURES, TOWN_TINTS, townPick, townTint } from '../src/render/figure';

const { PNG } = createRequire(import.meta.url)('pngjs') as { PNG: { sync: { read(b: Buffer): { width: number; height: number; data: Uint8Array } } } };

// H21: the townsfolk figure sheet (a figure layer and a tinted cloth layer) and the anim each task plays (no Phaser).

const counts = FIGURES.townsfolk!.anims;
const person = (o: Record<string, unknown> = {}) => ({ task: 'home', path: [] as unknown[], x: 5, y: 5, job: null as [number, number] | null, ...o });
const walking = [[6, 5]];

test('the figure and its cloth layer share one sheet and the same anims', () => {
  assert.deepEqual(counts, { idle: 1, walk: 4, run: 4, work: 2, death: 4 });
  assert.deepEqual(FIGURES.townsfolk_cloth!.anims, counts);
  assert.equal(FIGURES.townsfolk_cloth!.atlas, FIGURES.townsfolk!.atlas);
  assert.equal(manifest.atlases.townsfolk.scale, 2);
  assert.deepEqual(manifest.atlases.townsfolk.keys, ['townsfolk', 'townsfolk_cloth']);
});

test('the anim follows the task: walk to work or home, run to flee, work at the job spot, idle otherwise', () => {
  assert.equal(townPick(person({ task: 'toWork', path: walking }), counts, 0, 0, 0).anim, 'walk');
  assert.equal(townPick(person({ task: 'toHome', path: walking }), counts, 0, 0, 0).anim, 'walk');
  assert.equal(townPick(person({ task: 'flee', path: walking }), counts, 0, 0, 0).anim, 'run');
  assert.equal(townPick(person({ task: 'work', job: [5, 5] }), counts, 0, 0, 0).anim, 'work');
  assert.equal(townPick(person({ task: 'work', job: [9, 9] }), counts, 0, 0, 0).anim, 'idle'); // not at the spot yet
  assert.equal(townPick(person({ task: 'home' }), counts, 0, 0, 0).anim, 'idle');
  assert.equal(townPick(person({ task: 'shelter' }), counts, 0, 0, 0).anim, 'idle');
  assert.equal(townPick(person({ task: 'flee' }), counts, 0, 0, 0).anim, 'idle'); // fled and arrived (no path left)
});

test('walking and working loops advance with the clock; standing still holds frame 0', () => {
  const at = (task: string, tick: number, o: Record<string, unknown> = {}) => townPick(person({ task, ...o }), counts, tick, 0, 0).frame;
  assert.equal(at('toWork', 0, { path: walking }), 0);
  assert.equal(at('toWork', 2, { path: walking }), 1); // 8 fps at 10 ticks a second: 1.6 -> 1
  assert.equal(at('flee', 1, { path: walking }), 1); // 12 fps
  assert.equal(at('work', 3, { job: [5, 5] }), 1); // 4 fps: 1.2 -> 1
  assert.equal(at('home', 50), 0);
  for (let t = 0; t < 40; t++) assert.ok(at('toWork', t, { path: walking }) < counts.walk!);
});

test('only the cloth layer is tinted: the six tints are muted, distinct, and wrap by person', () => {
  assert.equal(FIGURES.townsfolk!.layer, undefined);
  assert.equal(FIGURES.townsfolk_cloth!.layer, 'cloth');
  assert.equal(new Set(TOWN_TINTS).size, TOWN_TINTS.length);
  for (const t of TOWN_TINTS) for (const c of [(t >> 16) & 255, (t >> 8) & 255, t & 255]) assert.ok(c >= 0xa0, 'a tint multiplies, so it stays light'); // never darkens a person into a silhouette
  assert.equal(townTint(0), TOWN_TINTS[0]);
  assert.equal(townTint(TOWN_TINTS.length + 2), TOWN_TINTS[2]);
  assert.equal(townTint(-1), TOWN_TINTS[TOWN_TINTS.length - 1]);
});

test('the installed jacket layer uses only light palette greys and leaves the body untinted', () => {
  const jacketColors = new Set([0x818d91, 0xa1adb0, 0xc0c8c4, 0xd9d9cb]);
  for (const [anim, count] of Object.entries(counts)) {
    for (const facing of manifest.figures.drawnFacings) {
      for (let index = 0; index < count; index++) {
        const frame = `${anim}_${facing}_${index}.png`;
        const cloth = PNG.sync.read(readFileSync(`art/frames/townsfolk_cloth/${frame}`));
        const body = PNG.sync.read(readFileSync(`art/frames/townsfolk/${frame}`));
        assert.deepEqual([cloth.width, cloth.height, body.width, body.height], [128, 128, 128, 128], frame);
        let bodyPixels = 0;
        let clothPixels = 0;
        for (let i = 0; i < cloth.data.length; i += 4) {
          if (body.data[i + 3] !== 0) bodyPixels++;
          if (cloth.data[i + 3] === 0) continue;
          clothPixels++;
          const color = (cloth.data[i]! << 16) | (cloth.data[i + 1]! << 8) | cloth.data[i + 2]!;
          assert.ok(jacketColors.has(color), `${frame} uses the jacket greys`);
          assert.equal(body.data[i + 3], 0, `${frame} jacket pixel is absent from the body layer`);
        }
        assert.ok(bodyPixels > 0 && clothPixels > 0, `${frame} includes both layers`);
      }
    }
  }
});
