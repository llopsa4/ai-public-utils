/**
 * Concealment and the alarm (DESIGN.md §3, §5). Pure TypeScript: no Phaser import.
 *
 * A guard who spots the squad, or is attacked and survives, is alerted. At the start of the next
 * guards' turn every standing alerted guard raises the alarm, which spends that guard's turn. The
 * alarm alerts every guard already on the map and spawns no one.
 */
import type { Unit, MissionState } from './units';

/** The squad is concealed until any guard is alerted. */
export function isConcealed(state: MissionState): boolean {
  return !state.alarm && !state.units.some((u) => u.side === 'guard' && !u.downed && u.alerted);
}

/** Alerts these guards. Returns the ones who were not alerted before. */
export function alert(guards: Unit[]): Unit[] {
  const fresh = guards.filter((g) => !g.alerted && !g.downed);
  for (const g of fresh) g.alerted = true;
  return fresh;
}

/**
 * Called at the start of the guards' turn. If any standing guard was alerted before this turn, the
 * alarm sounds: every guard is alerted. Returns the guards who raised it (they spend their turn).
 */
export function raiseAlarm(state: MissionState): Unit[] {
  if (state.alarm) return [];
  const raisers = state.units.filter((u) => u.side === 'guard' && !u.downed && u.alerted);
  if (!raisers.length) return [];
  soundAlarm(state);
  return raisers;
}

/** Sets the alarm and alerts every guard on the map, standing or not. */
export function soundAlarm(state: MissionState): void {
  state.alarm = true;
  for (const u of state.units) if (u.side === 'guard') u.alerted = true;
}
