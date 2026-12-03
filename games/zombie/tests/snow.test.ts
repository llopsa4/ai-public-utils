// W1 (DESIGN §28 *Winter*): the first snow on day 23 turns the hut's ground keys white; looks only.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import manifest from '../art/manifest.json';
import { DAY_TICKS, FIRST_SNOW_DAY, snowLies } from '../src/sim/clock';
import { GROUND_KEY, PATCH_KEYS, PATH_KEY, SNOW_PATCH_KEYS, snowKey } from '../src/render/terrain';

const keys = manifest.keys as unknown as Record<string, { size: number[] }>;

test('snow lies from the dawn of day 23, not a tick before', () => {
  assert.equal(FIRST_SNOW_DAY, 23);
  const dawn = (23 - 16) * DAY_TICKS;
  assert.deepEqual([snowLies(0), snowLies(dawn - 1), snowLies(dawn), snowLies(dawn + 3 * DAY_TICKS)], [false, false, true, true]);
});

test('moss, path and every patch have a snowy key of the same size; other keys stay', () => {
  assert.equal(snowKey(GROUND_KEY), 'ground_snow');
  assert.equal(snowKey(PATH_KEY), 'ground_path_snow');
  for (const k of PATCH_KEYS) {
    const w = snowKey(k);
    assert.ok((SNOW_PATCH_KEYS as readonly string[]).includes(w), k);
    assert.deepEqual(keys[w]!.size, keys[k]!.size, `${k} -> ${w}`); // a drift lies where the patch fitted
  }
  for (const k of ['ground_water', 'floor_wood', 'floor_concrete', 'scatter_fern_a', 'tree_pine_a']) assert.equal(snowKey(k), k);
  for (const k of ['ground_snow', 'ground_path_snow', ...SNOW_PATCH_KEYS]) assert.ok(keys[k], k);
});
