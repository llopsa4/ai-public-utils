import assert from 'node:assert/strict';
import { test } from 'node:test';
import map01 from '../src/data/map01.json';
import { CELL_KINDS, Grid } from '../src/sim/grid';

const tiny = { cell: 10, legend: { '.': 'grass', '~': 'water' }, rows: ['.~.', '~..'] };

test('parses rows into kinds with the right size', () => {
  const g = Grid.fromData(tiny);
  assert.deepEqual([g.width, g.height, g.worldWidth, g.worldHeight], [3, 2, 30, 20]);
  assert.equal(g.kindAt(1, 0), 'water');
  assert.equal(g.kindAt(2, 1), 'grass');
  assert.equal(g.kindAt(3, 0), undefined);
  assert.equal(g.kindAt(0, -1), undefined);
});

test('cellAt maps world positions to cells', () => {
  const g = Grid.fromData(tiny);
  assert.deepEqual(g.cellAt(0, 0), { cx: 0, cy: 0 });
  assert.deepEqual(g.cellAt(29.9, 19.9), { cx: 2, cy: 1 });
  assert.deepEqual(g.cellAt(-1, 5), { cx: -1, cy: 0 });
});

test('rejects malformed maps', () => {
  assert.throws(() => Grid.fromData({ ...tiny, rows: ['.~.', '~.'] }), /row 1 has 2 cells/);
  assert.throws(() => Grid.fromData({ ...tiny, rows: ['.x.'] }), /"x" is not in the legend/);
  assert.throws(() => Grid.fromData({ ...tiny, legend: { '.': 'lava' } }), /unknown kind "lava"/);
  assert.throws(() => Grid.fromData({ ...tiny, rows: [] }), /no rows/);
  assert.throws(() => Grid.fromData({ ...tiny, cell: 0 }), /cell size/);
});

test('map01 is valid, square and uses every cell kind', () => {
  const g = Grid.fromData(map01);
  assert.equal(g.width, g.height);
  const seen = new Set(Array.from(g.kinds));
  assert.equal(seen.size, CELL_KINDS.length);
});

test('map01 has a river crossed by a road (a bridge) and a ruined hamlet', () => {
  const g = Grid.fromData(map01);
  const count = (kind: string) => Array.from(g.kinds).filter((k) => CELL_KINDS[k] === kind).length;
  assert.ok(count('water') > 200);
  assert.ok(count('ruin') > 40);
  // Some road cell has water directly north or south of it along a column: the bridge.
  let bridge = false;
  for (let x = 0; x < g.width && !bridge; x++)
    for (let y = 1; y < g.height - 1; y++)
      if (g.kindAt(x, y) === 'road' && (g.kindAt(x, y - 1) === 'water' || g.kindAt(x, y + 1) === 'water')) bridge = true;
  assert.ok(bridge);
});
