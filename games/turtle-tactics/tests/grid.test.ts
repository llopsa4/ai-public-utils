import assert from 'node:assert/strict';
import { test } from 'node:test';
import rescue from '../src/data/rescue.json';
import { countTiles, isWalkable, parseMap, tileAt, type MapData } from '../src/sim/grid';

const grid = parseMap(rescue as MapData);

test('the rescue map loads at 16 × 12', () => {
  assert.equal(grid.width, 16);
  assert.equal(grid.height, 12);
});

test('the map has 4 turtle starts and 6 guard starts', () => {
  assert.equal(grid.turtles.length, 4);
  assert.equal(grid.guards.length, 6);
  assert.equal(grid.guards.filter((g) => g.kind === 'blade').length, 4);
  assert.equal(grid.guards.filter((g) => g.kind === 'lookout').length, 2);
});

test('entry is 4 tiles, exit is 2 tiles, and there is one cell', () => {
  assert.equal(countTiles(grid, 'entry'), 4);
  assert.equal(countTiles(grid, 'exit'), 2);
  assert.equal(countTiles(grid, 'cell'), 1);
  assert.ok(countTiles(grid, 'cover') > 0);
  assert.ok(countTiles(grid, 'pump') > 0);
});

test('turtles start on entry tiles and guards start on standable tiles', () => {
  for (const t of grid.turtles) assert.equal(tileAt(grid, t.x, t.y), 'entry');
  for (const g of grid.guards) {
    const kind = tileAt(grid, g.x, g.y);
    if (g.kind === 'lookout') assert.equal(kind, 'walkway', g.id);
    else assert.ok(isWalkable(grid, g.x, g.y), g.id);
  }
});

test('the squad can walk from the entry to the cell and on to the exit', () => {
  const key = (x: number, y: number) => `${x},${y}`;
  const reach = (from: { x: number; y: number }): Set<string> => {
    const seen = new Set([key(from.x, from.y)]);
    const queue = [from];
    while (queue.length) {
      const { x, y } = queue.shift()!;
      for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
        const nx = x + dx;
        const ny = y + dy;
        if (isWalkable(grid, nx, ny) && !seen.has(key(nx, ny))) {
          seen.add(key(nx, ny));
          queue.push({ x: nx, y: ny });
        }
      }
    }
    return seen;
  };
  const seen = reach(grid.turtles[0]);
  for (let y = 0; y < grid.height; y++) {
    for (let x = 0; x < grid.width; x++) {
      const kind = tileAt(grid, x, y);
      if (kind === 'cell' || kind === 'exit') assert.ok(seen.has(key(x, y)), `${kind} at ${x},${y} is unreachable`);
    }
  }
});

test('a ragged row is rejected', () => {
  const bad: MapData = { ...(rescue as MapData), rows: ['###', '##'] };
  assert.throws(() => parseMap(bad));
});
