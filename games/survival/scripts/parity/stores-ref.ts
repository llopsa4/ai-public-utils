// Reference values for the open-store maths (GP8): src/render/stores.ts imports Phaser's art helpers, so the golden recorder
// skips it; the unit tests (tests/stores.test.ts) are the only calls. This writes what the frozen TypeScript answers for a
// fixed list of inputs, and godot/tests/RenderChecks.cs reads it back.
//
// Run from games/survival:  node --import tsx scripts/parity/stores-ref.ts godot/tests/fixtures/render-stores.txt
import { writeFileSync, mkdirSync } from 'node:fs';
import { dirname } from 'node:path';
import { itemCount, itemSlot, storeAt } from '../../src/render/stores';
import { tileToWorld } from '../../src/render/iso';
import { newGame } from '../../src/sim/tick';
import { addBuilding } from '../../src/sim/state';

const hex = (x: number): string => {
  const b = Buffer.alloc(8);
  b.writeDoubleLE(x);
  return b.toString('hex');
};

const out: string[] = ['# count <amount> <cap> <items>', '# slot <res> <i> <dx hex> <dy hex> <depth hex>', '# store <tile x> <tile y> <world dy> <id or null>'];
for (const [a, c] of [[0, 800], [1, 800], [20, 800], [21, 800], [400, 800], [799, 800], [800, 800], [900, 800], [15, 600], [4, 160], [100, 1600], [5, 0], [0.5, 400]]) {
  out.push(`count ${a} ${c} ${itemCount(a, c)}`);
}
for (const res of ['food', 'wood', 'hides', 'pemmican'] as const) {
  for (const i of [0, 4, 5, 19, 20, 39]) {
    const s = itemSlot(res, i);
    out.push(`slot ${res} ${i} ${hex(s.dx)} ${hex(s.dy)} ${hex(s.depth)}`);
  }
}
// A fresh camp (seed 1) with a finished store at (10, 10), an unfinished one at (20, 20) and a tipi at (30, 30).
const s = newGame(1);
const store = addBuilding(s, 'store', 10, 10, true);
const site = addBuilding(s, 'store', 20, 20, false);
addBuilding(s, 'tipi', 30, 30, true);
const at = (x: number, y: number) => tileToWorld(x, y, s.map.size);
for (const [x, y, dy] of [[10.5, 10.5, 0], [10.5, 10.5, -14], [15, 15, 0], [20.5, 20.5, 0], [30.5, 30.5, 0], [10.5, 10.5, -28], [10.5, 10.5, -40], [12.9, 12.9, 0], [13.4, 13.4, 0]]) {
  const w = at(x, y);
  out.push(`store ${x} ${y} ${dy} ${storeAt(s, w.x, w.y + dy)}`);
}
out.push(`ids ${store.id} ${site.id}`);

const file = process.argv[2];
if (!file) throw new Error('usage: stores-ref.ts <output file>');
mkdirSync(dirname(file), { recursive: true });
writeFileSync(file, out.join('\n') + '\n');
console.log(`wrote ${out.length} lines to ${file}`);
