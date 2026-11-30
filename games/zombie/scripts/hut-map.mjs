// `node scripts/hut-map.mjs`: writes the `map` (and the hut's own boxes) of src/data/hut.json, the 128 x 128 camp map
// (DESIGN §28 *Map*): Ray's hut in a central clearing, thick forest all round, a creek down the east side crossed at a
// ford, an old logging track in from the west. The 10-tile misty border is drawn by the game around the map.
// Deterministic: the same rules always give the same map. Every other key in hut.json is kept as it is.
// Map chars as in the missions: `.` ground, `,` path, `#` wall, `T` tree, `b` bush, `w` water.
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const OUT = join(dirname(fileURLToPath(import.meta.url)), '..', 'src', 'data', 'hut.json');
const N = 128;
/** The clearing's centre, a little south of the hut so the yard opens in front of its door. */
const CX = 64;
const CY = 65;
/** Clearing radius in tiles, roughened by `RAGGED`. */
const CLEARING = 20;
const RAGGED = 3;
/** Ray's hut: walls on the edge of this box, the door in the south wall. */
const HUT = { x: 60, y: 57, w: 9, h: 7 };
const DOOR = { x: 64, y: HUT.y + HUT.h - 1 };
/** The creek runs north to south around x = CREEK_X; the ford crosses it at FORD_Y. */
const CREEK_X = 104;
const FORD_Y = 63;

/** A 32-bit hash of a tile and a salt, as [0, 1). */
function hash01(x, y, salt) {
  let h = Math.imul(x | 0, 374761393) ^ Math.imul(y | 0, 668265263) ^ Math.imul(salt | 0, 1442695041);
  h = Math.imul(h ^ (h >>> 13), 1274126177);
  h ^= h >>> 16;
  return (h >>> 0) / 2 ** 32;
}

/** Smooth noise along one line: sums of sines with fixed phases. */
const wave = (t, a, b) => Math.sin(t / a + b) + 0.5 * Math.sin(t / (a * 0.43) + 2 * b);

const rows = Array.from({ length: N }, () => new Array(N).fill('.'));
const set = (x, y, c) => {
  if (x >= 0 && y >= 0 && x < N && y < N) rows[y][x] = c;
};

/** How far a tile is outside the clearing's ragged edge (negative inside). */
function outside(x, y) {
  const a = Math.atan2(y - CY, x - CX);
  const r = CLEARING + RAGGED * (0.6 * Math.sin(3 * a + 0.7) + 0.4 * Math.sin(5 * a + 2.1));
  return Math.hypot(x - CX, y - CY) - r;
}

// Forest everywhere but the clearing: thicker further out; bushes at its edge and under the trees.
for (let y = 0; y < N; y++) {
  for (let x = 0; x < N; x++) {
    const d = outside(x, y);
    const r = hash01(x, y, 1);
    if (d > 0) {
      const trees = Math.min(0.36, 0.2 + 0.012 * d);
      rows[y][x] = r < trees ? 'T' : r < trees + 0.07 ? 'b' : '.';
    } else if (d > -3 && r < 0.05) rows[y][x] = 'b';
  }
}

// The creek: 3 to 4 tiles of water, with a tile of open bank on each side.
const creekAt = (y) => CREEK_X + 3 * wave(y, 11, 0.4);
for (let y = 0; y < N; y++) {
  const c = creekAt(y);
  for (let x = Math.floor(c - 4); x <= Math.ceil(c + 4); x++) {
    const d = Math.abs(x + 0.5 - c);
    if (d <= 1.8) set(x, y, 'w');
    else if (d <= 2.8) set(x, y, '.');
  }
}

// The old logging track: 3 tiles wide from the west edge to the clearing, then on to the hut's door.
const trackAt = (x) => 72 + 4 * wave(x, 15, 1.3);
for (let x = 0; x < CX; x++) {
  const c = Math.round(trackAt(x));
  if (outside(x, c) > -4) for (let dy = -1; dy <= 1; dy++) set(x, c + dy, ',');
}
// From where the track enters the clearing, a worn path to the door.
{
  let x = 0;
  while (outside(x, Math.round(trackAt(x))) > -4) x++;
  let [px, py] = [x, Math.round(trackAt(x))];
  while (px !== DOOR.x || py !== DOOR.y + 1) {
    set(px, py, ',');
    if (px !== DOOR.x && (py === DOOR.y + 1 || hash01(px, py, 7) < 0.6)) px += Math.sign(DOOR.x - px);
    else py += Math.sign(DOOR.y + 1 - py);
  }
  set(px, py, ',');
}

// A narrower trail east from the clearing over the ford to the east edge; the ford is 4 tiles of shallows.
for (let x = CX; x < N; x++) {
  const c = Math.round(FORD_Y + 1.5 * wave(x, 9, 0.2));
  if (outside(x, c) > -3) for (let dy = 0; dy <= 1; dy++) set(x, c + dy, ',');
}
for (let y = FORD_Y - 2; y <= FORD_Y + 3; y++) {
  for (let x = Math.floor(creekAt(y) - 3); x <= Math.ceil(creekAt(y) + 3); x++) if (rows[y][x] === 'w') set(x, y, ',');
}

// Ray's hut: one room, its door in the south wall.
for (let y = HUT.y; y < HUT.y + HUT.h; y++) {
  for (let x = HUT.x; x < HUT.x + HUT.w; x++) {
    const edge = x === HUT.x || y === HUT.y || x === HUT.x + HUT.w - 1 || y === HUT.y + HUT.h - 1;
    set(x, y, edge ? '#' : '.');
  }
}
set(DOOR.x, DOOR.y, '.');

// Ground nobody can walk to (pockets sealed by trees) becomes forest, so every open tile is reachable from the hut.
{
  const open = (c) => c === '.' || c === ',' || c === 'b';
  const seen = new Uint8Array(N * N);
  const stack = [DOOR.y * N + DOOR.x];
  seen[stack[0]] = 1;
  while (stack.length) {
    const k = stack.pop();
    const x = k % N;
    const y = (k - x) / N;
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const nx = x + dx;
      const ny = y + dy;
      if (nx < 0 || ny < 0 || nx >= N || ny >= N || seen[ny * N + nx] || !open(rows[ny][nx])) continue;
      seen[ny * N + nx] = 1;
      stack.push(ny * N + nx);
    }
  }
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) if (open(rows[y][x]) && !seen[y * N + x]) rows[y][x] = 'T';
}

const old = existsSync(OUT) ? JSON.parse(readFileSync(OUT, 'utf8')) : {};
const r = CLEARING + RAGGED;
const out = {
  id: 'hut',
  seed: 28,
  walls: 'cabin',
  // day 16's own stock, added to what the survivors carry; the caps and where the morale meter starts (DESIGN §28)
  stock: { food: 20, wood: 30, medicine: 1 },
  caps: { food: 80, wood: 100, scrap: 60, ammo: 60, medicine: 10 },
  morale: 70,
  furniture: [
    { key: 'furn_bed', x: 61, y: 58 },
    { key: 'furn_shelves', x: 63, y: 58 },
    { key: 'furn_table', x: 65, y: 60 },
    { key: 'furn_woodpile', x: 67, y: 58 },
  ],
  survivors: [
    { id: 'fighter', kind: 'fighter', x: 62, y: 66 },
    { id: 'scout', kind: 'scout', x: 66, y: 66 },
    { id: 'hunter', kind: 'hunter', x: 63, y: 65 },
    { id: 'archer', kind: 'archer', x: 65, y: 65 },
    { id: 'tinkerer', kind: 'tinkerer', x: 64, y: 67 },
  ],
  // day 16's four townsfolk (DESIGN §28 *People*): beds in Ray's hut, no post until the player gives them one
  townsfolk: [
    { id: 't1', home: [62, 61], tint: 0 },
    { id: 't2', home: [63, 61], tint: 1 },
    { id: 't3', home: [65, 62], tint: 2 },
    { id: 't4', home: [66, 61], tint: 3 },
  ],
  // where townsfolk run from zombies: floor tiles inside Ray's hut
  shelters: [
    [62, 60],
    [63, 60],
    [64, 61],
    [66, 60],
    [63, 62],
    [66, 62],
  ],
  ...old,
  // the script owns these: they follow the map
  roof: HUT,
  frontDoor: { x: DOOR.x, y: DOOR.y },
  clearing: { x: CX - r, y: CY - r, w: 2 * r + 1, h: 2 * r + 1 },
  map: rows.map((row) => row.join('')),
};
writeFileSync(OUT, `${JSON.stringify(out, null, 2)}\n`);
console.log(`Wrote ${OUT}`);
