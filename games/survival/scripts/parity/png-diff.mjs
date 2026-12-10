// node scripts/parity/png-diff.mjs <a.png> <b.png> [<diff.png>] [--threshold=16]
// Compares two captures of the same size (a Phaser shot and a Godot shot): how many pixels differ by more than the threshold in a
// channel, the largest difference, and where most of them are (a 4 x 3 grid). Writes a diff image (the difference, brightened) when
// a third path is given. The two builds filter the 2:1 downscale differently, so a few percent at the edges of small detail is normal.
import { readFileSync, writeFileSync } from 'node:fs';
import { PNG } from 'pngjs';

const args = process.argv.slice(2);
const threshold = Number((args.find((a) => a.startsWith('--threshold=')) ?? '--threshold=16').split('=')[1]);
const [pa, pb, out] = args.filter((a) => !a.startsWith('--'));
const a = PNG.sync.read(readFileSync(pa));
const b = PNG.sync.read(readFileSync(pb));
if (a.width !== b.width || a.height !== b.height) throw new Error(`sizes differ: ${a.width}x${a.height} against ${b.width}x${b.height}`);
const diff = new PNG({ width: a.width, height: a.height });
let over = 0, largest = 0, sum = 0;
const grid = Array.from({ length: 12 }, () => 0);
for (let y = 0; y < a.height; y++) {
  for (let x = 0; x < a.width; x++) {
    const i = (y * a.width + x) * 4;
    let d = 0;
    for (let c = 0; c < 3; c++) d = Math.max(d, Math.abs(a.data[i + c] - b.data[i + c]));
    sum += d;
    if (d > largest) largest = d;
    if (d > threshold) {
      over++;
      grid[Math.floor((y * 3) / a.height) * 4 + Math.floor((x * 4) / a.width)]++;
    }
    diff.data[i] = diff.data[i + 1] = diff.data[i + 2] = Math.min(255, d * 4);
    diff.data[i + 3] = 255;
  }
}
const total = a.width * a.height;
console.log(`${((over / total) * 100).toFixed(2)}% of ${total} pixels differ by more than ${threshold} (${over}), largest ${largest}, mean ${(sum / total).toFixed(2)}`);
console.log(`by region (3 rows x 4 columns, % of the region): ${grid.map((g) => ((g / (total / 12)) * 100).toFixed(1)).join(' ')}`);
if (out) writeFileSync(out, PNG.sync.write(diff));
