/** What guards can see. Pure TypeScript: no Phaser import. */
import { hasLineOfSight } from './combat';
import type { Point } from './grid';
import { key } from './path';
import { TUNING, type MissionState, type Unit } from './units';

/**
 * A standing guard sees a tile within its sight radius (a circle: dx² + dy² ≤ r²) when walls and
 * cover do not block the line, the same line a shot uses.
 */
export function canSee(state: MissionState, guard: Unit, p: Point): boolean {
  if (guard.side !== 'guard' || guard.downed) return false;
  const r = TUNING.sight[guard.kind as 'blade' | 'lookout'] ?? 0;
  const dx = p.x - guard.x;
  const dy = p.y - guard.y;
  if (dx * dx + dy * dy > r * r) return false;
  return hasLineOfSight(state, guard, p);
}

/**
 * The guards who would spot a turtle on this tile: standing guards who have not seen the squad yet.
 * Empty once the alarm has sounded, when being seen no longer changes anything.
 */
export function watchers(state: MissionState, p: Point): Unit[] {
  if (state.alarm) return [];
  return state.units.filter((g) => g.side === 'guard' && !g.alerted && canSee(state, g, p));
}

/** Every tile where a turtle would be spotted now, keyed "x,y". Empty after the alarm. */
export function riskyTiles(state: MissionState): Set<string> {
  const tiles = new Set<string>();
  if (state.alarm) return tiles;
  const { width, height } = state.grid;
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      if (watchers(state, { x, y }).length) tiles.add(key(x, y));
    }
  }
  return tiles;
}

/** The standing turtles this guard can see now. */
export function turtlesInView(state: MissionState, guard: Unit): Unit[] {
  return state.units.filter((u) => u.side === 'squad' && !u.downed && canSee(state, guard, u));
}
