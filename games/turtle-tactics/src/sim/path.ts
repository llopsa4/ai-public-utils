/** Movement ranges and paths on the grid. Pure TypeScript: no Phaser import. */
import { isWalkable, type Point } from './grid';
import { standingAt, type MissionState, type Unit } from './units';

export const key = (x: number, y: number): string => `${x},${y}`;

const DIRS: Point[] = [
  { x: 1, y: 0 },
  { x: -1, y: 0 },
  { x: 0, y: 1 },
  { x: 0, y: -1 },
];

interface Search {
  steps: Map<string, number>;
  parent: Map<string, string>;
}

/** Breadth-first search over walkable tiles. Standing units block; downed bodies do not. */
function search(state: MissionState, unit: Unit, maxSteps: number): Search {
  const steps = new Map<string, number>([[key(unit.x, unit.y), 0]]);
  const parent = new Map<string, string>();
  const queue: Point[] = [{ x: unit.x, y: unit.y }];
  for (let i = 0; i < queue.length; i++) {
    const cur = queue[i];
    const d = steps.get(key(cur.x, cur.y))!;
    if (d >= maxSteps) continue;
    for (const dir of DIRS) {
      const nx = cur.x + dir.x;
      const ny = cur.y + dir.y;
      const k = key(nx, ny);
      if (steps.has(k) || !isWalkable(state.grid, nx, ny)) continue;
      if (standingAt(state, nx, ny)) continue;
      steps.set(k, d + 1);
      parent.set(k, key(cur.x, cur.y));
      queue.push({ x: nx, y: ny });
    }
  }
  return { steps, parent };
}

/** Tiles the unit can reach within `maxSteps`, with their step counts. Excludes the unit's own tile. */
export function reachable(state: MissionState, unit: Unit, maxSteps: number): Map<string, number> {
  const { steps } = search(state, unit, maxSteps);
  steps.delete(key(unit.x, unit.y));
  return steps;
}

/** The shortest path to `dest` (excluding the start), or null if it is not reachable in `maxSteps`. */
export function pathTo(state: MissionState, unit: Unit, dest: Point, maxSteps: number): Point[] | null {
  const { steps, parent } = search(state, unit, maxSteps);
  const destKey = key(dest.x, dest.y);
  if (destKey === key(unit.x, unit.y) || !steps.has(destKey)) return null;
  const path: Point[] = [];
  for (let k: string | undefined = destKey; k && k !== key(unit.x, unit.y); k = parent.get(k)) {
    const [x, y] = k.split(',').map(Number);
    path.unshift({ x, y });
  }
  return path;
}
