/** Turns and movement. Pure TypeScript: no Phaser import. */
import { runGuardTurn, type GuardEvent } from './ai';
import { alert } from './alarm';
import type { Point } from './grid';
import { key, pathTo, reachable } from './path';
import type { Roll } from './rng';
import { getUnit, TUNING, type MissionState } from './units';
import { watchers } from './vision';

export interface MoveOption {
  /** Actions the move would spend: 1 for a standard move, 2 for a dash. */
  cost: 1 | 2;
  steps: number;
}

export type MoveResult =
  | {
      ok: true;
      cost: 1 | 2;
      /** The tiles walked. Shorter than planned when a guard spotted the turtle on the way. */
      path: Point[];
      /** Guards who spotted the turtle and are now alerted; the move stopped on the tile they saw. */
      spottedBy: string[];
    }
  | { ok: false; reason: string };

/**
 * Where a planned path would be seen: the index of the first tile an unalerted guard sees, or -1.
 * The move stops there (DESIGN.md §3).
 */
export function firstSeenStep(state: MissionState, path: Point[]): number {
  return path.findIndex((p) => watchers(state, p).length > 0);
}

/** Tiles the unit can move to now, keyed "x,y". A dash needs both actions. */
export function moveOptions(state: MissionState, unitId: string): Map<string, MoveOption> {
  const unit = getUnit(state, unitId);
  const options = new Map<string, MoveOption>();
  if (unit.side !== 'squad' || unit.downed || unit.actions < 1) return options;
  const limit = unit.actions >= 2 ? TUNING.dashRange : TUNING.moveRange;
  for (const [k, steps] of reachable(state, unit, limit)) {
    options.set(k, { cost: steps <= TUNING.moveRange ? 1 : 2, steps });
  }
  return options;
}

export function moveUnit(state: MissionState, unitId: string, x: number, y: number): MoveResult {
  const option = moveOptions(state, unitId).get(key(x, y));
  if (!option) return { ok: false, reason: 'That tile is out of reach.' };
  const unit = getUnit(state, unitId);
  const planned = pathTo(state, unit, { x, y }, option.steps)!;
  const seenAt = firstSeenStep(state, planned);
  const path = seenAt < 0 ? planned : planned.slice(0, seenAt + 1);
  const end = path[path.length - 1];
  const spottedBy = seenAt < 0 ? [] : alert(watchers(state, end)).map((g) => g.id);
  // A stopped move costs what was walked: a dash cut short within move range spends one action.
  const cost: 1 | 2 = path.length <= TUNING.moveRange ? 1 : 2;
  unit.x = end.x;
  unit.y = end.y;
  unit.actions -= cost;
  return { ok: true, cost, path, spottedBy };
}

/**
 * Ends the squad's turn: the guards act, then the next squad turn starts. Standing squad members get
 * their actions back; a downed turtle stays down with none. Returns the guards' events for playback.
 */
export function endSquadTurn(state: MissionState, roll: Roll): GuardEvent[] {
  for (const u of state.units) if (u.side === 'squad') u.actions = 0;
  const events = runGuardTurn(state, roll);
  state.turn += 1;
  for (const u of state.units) {
    if (u.side === 'squad') u.actions = u.downed ? 0 : TUNING.actionsPerTurn;
  }
  return events;
}
