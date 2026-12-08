import assert from 'node:assert/strict';
import { test } from 'node:test';
import { depthAtRow, figurePartOffset, GROUND_FIXTURE_DEPTH } from '../src/render/depth';

test('a building hides all parts of an actor behind its south edge and reveals them in front', () => {
  const rows = 96;
  const south = 50;
  const building = depthAtRow(south, rows);
  const frontRow = depthAtRow(south, rows);
  const rearRow = depthAtRow(south - 1, rows);
  let previousOffset = 0;
  for (let part = 0; part <= 4; part++) {
    const offset = figurePartOffset(part, rows);
    assert.ok(offset > previousOffset);
    assert.ok(rearRow + offset < building);
    assert.ok(frontRow + offset > building);
    previousOffset = offset;
  }
  assert.ok(GROUND_FIXTURE_DEPTH < depthAtRow(0, rows));
  assert.ok(frontRow + previousOffset < depthAtRow(south + 1, rows));
});
