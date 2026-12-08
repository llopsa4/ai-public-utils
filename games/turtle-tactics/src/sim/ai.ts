/**
 * The guards' turn. Pure TypeScript: no Phaser import.
 *
 * Before the alarm, guards only watch: blade patrols walk their routes and lookouts hold their posts,
 * and a guard who sees a turtle is alerted (alarm.ts). After the alarm, blades hold their posts and
 * strike turtles who come near, and lookouts shoot.
 */
import { alert, raiseAlarm } from './alarm';
import { previewAttack, resolveAttack, type AttackKind, type AttackPreview, type AttackResult } from './combat';
import type { Point } from './grid';
import { key, pathTo, reachable } from './path';
import type { Roll } from './rng';
import { TUNING, type MissionState, type Unit } from './units';
import { turtlesInView } from './vision';

/** What happened during the guards' turn, in order, so the scene can play it back. */
export type GuardEvent =
  | { type: 'move'; unitId: string; path: Point[] }
  | { type: 'attack'; result: AttackResult }
  /** A guard sees these turtles and is alerted. */
  | { type: 'spot'; unitId: string; seen: string[] }
  /** A guard raises the alarm, which spends their turn. */
  | { type: 'alarm'; unitId: string };

const ATTACK_OF: Partial<Record<Unit['kind'], AttackKind>> = { blade: 'melee', lookout: 'shot' };

/**
 * The best attack a guard can make now: the highest hit chance, then the target with the fewest
 * hit points, then the first in the unit list. Null when no turtle is a valid target.
 */
export function bestTarget(state: MissionState, guard: Unit): AttackPreview | null {
  const kind = ATTACK_OF[guard.kind];
  if (!kind) return null;
  let best: { preview: AttackPreview; hp: number } | null = null;
  for (const u of state.units) {
    if (u.side !== 'squad' || u.downed) continue;
    const preview = previewAttack(state, guard.id, u.id, kind);
    if (!preview.allowed) continue;
    if (!best || preview.chance > best.preview.chance || (preview.chance === best.preview.chance && u.hp < best.hp)) best = { preview, hp: u.hp };
  }
  return best?.preview ?? null;
}

const nextToTurtle = (state: MissionState, at: Point): boolean =>
  state.units.some((u) => u.side === 'squad' && !u.downed && Math.abs(u.x - at.x) + Math.abs(u.y - at.y) === 1);

/**
 * Walks a patrolling guard up to `TUNING.patrolStep` tiles along its looping route. The guard stops
 * early when `stopAt` says so (by default, beside a standing turtle), and never ends on a tile
 * holding a body. Returns the tiles walked.
 */
export function patrol(state: MissionState, guard: Unit, stopAt: (guard: Unit) => boolean = (g) => nextToTurtle(state, g)): Point[] {
  const route = guard.route;
  if (!route.length) return [];
  const start = { x: guard.x, y: guard.y };
  const walked: Point[] = [];
  const limit = state.grid.width * state.grid.height;
  let left = TUNING.patrolStep;
  // Each pass reaches a waypoint or stops; bound the passes so a blocked route cannot spin.
  for (let pass = 0; left > 0 && pass <= route.length; pass++) {
    const waypoint = route[guard.routeIndex];
    if (guard.x === waypoint.x && guard.y === waypoint.y) {
      guard.routeIndex = (guard.routeIndex + 1) % route.length;
      continue;
    }
    // A standing unit on the path or the waypoint blocks it; the guard waits this turn.
    const path = pathTo(state, guard, waypoint, limit);
    if (!path) break;
    let stop = false;
    for (const step of path.slice(0, left)) {
      guard.x = step.x;
      guard.y = step.y;
      walked.push(step);
      left -= 1;
      if (stopAt(guard)) {
        stop = true;
        break;
      }
    }
    if (guard.x === waypoint.x && guard.y === waypoint.y) guard.routeIndex = (guard.routeIndex + 1) % route.length;
    if (stop) break;
  }
  // Do not end on a body: step back to the last free tile.
  const shared = () => state.units.some((u) => u !== guard && u.x === guard.x && u.y === guard.y);
  while (walked.length && shared()) {
    walked.pop();
    const back = walked[walked.length - 1] ?? start;
    guard.x = back.x;
    guard.y = back.y;
  }
  return walked;
}

/** Spots any turtle in view: alerts the guard and records the event. True if the guard is now alerted. */
function look(state: MissionState, guard: Unit, events: GuardEvent[]): boolean {
  if (guard.alerted) return true;
  const seen = turtlesInView(state, guard);
  if (!seen.length) return false;
  alert([guard]);
  events.push({ type: 'spot', unitId: guard.id, seen: seen.map((u) => u.id) });
  return true;
}

/** Before the alarm: a blade patrols and stops when it spots a turtle; a lookout watches. Nobody attacks. */
function watchTurn(state: MissionState, guard: Unit, events: GuardEvent[]): void {
  if (look(state, guard, events) || guard.kind !== 'blade') return;
  const spotted: GuardEvent[] = [];
  const path = patrol(state, guard, (g) => look(state, g, spotted));
  if (path.length) events.push({ type: 'move', unitId: guard.id, path });
  events.push(...spotted);
  // A step back off a body can leave the guard on a tile with a different view.
  if (!spotted.length) look(state, guard, events);
}

const steps = (a: Point, b: Point): number => Math.abs(a.x - b.x) + Math.abs(a.y - b.y);

/**
 * After the alarm, a blade holds its post. It strikes a turtle beside it; otherwise it walks up to
 * `patrolStep` tiles to reach a turtle, staying within `holdRange` steps of its post, and strikes;
 * otherwise it walks back toward its post.
 */
function holdTurn(state: MissionState, guard: Unit, roll: Roll, events: GuardEvent[]): void {
  let target = bestTarget(state, guard);
  if (!target) {
    const reach = reachable(state, guard, TUNING.patrolStep);
    let best: { at: Point; d: number; post: number } | null = null;
    for (const t of state.units) {
      if (t.side !== 'squad' || t.downed) continue;
      for (const n of [{ x: t.x + 1, y: t.y }, { x: t.x - 1, y: t.y }, { x: t.x, y: t.y + 1 }, { x: t.x, y: t.y - 1 }]) {
        const d = reach.get(key(n.x, n.y));
        const post = steps(n, guard.post);
        if (d === undefined || post > TUNING.holdRange) continue;
        if (!best || d < best.d || (d === best.d && post < best.post)) best = { at: n, d, post };
      }
    }
    const dest = best?.at ?? (guard.x === guard.post.x && guard.y === guard.post.y ? null : guard.post);
    if (dest) {
      // The post may be taken or walled off by bodies and units: walk as far as the path allows.
      const path = pathTo(state, guard, dest, state.grid.width * state.grid.height)?.slice(0, TUNING.patrolStep) ?? [];
      const free = (p: Point) => !state.units.some((u) => u !== guard && u.x === p.x && u.y === p.y);
      while (path.length && !free(path[path.length - 1])) path.pop();
      if (path.length) {
        const end = path[path.length - 1];
        guard.x = end.x;
        guard.y = end.y;
        guard.actions -= 1;
        events.push({ type: 'move', unitId: guard.id, path });
        target = bestTarget(state, guard);
      }
    }
  }
  if (target) events.push({ type: 'attack', result: resolveAttack(state, guard.id, target.targetId, target.kind, roll()) });
}

/**
 * Runs the guards' turn. First, any guard alerted before this turn raises the alarm, which spends
 * that guard's turn and alerts every guard. Then every other standing guard acts in unit order:
 * watching before the alarm, holding and attacking after it. Rolls come from `roll`, one per attack.
 */
export function runGuardTurn(state: MissionState, roll: Roll): GuardEvent[] {
  const events: GuardEvent[] = [];
  const raisers = new Set(raiseAlarm(state));
  for (const g of raisers) events.push({ type: 'alarm', unitId: g.id });
  for (const guard of state.units) {
    if (guard.side !== 'guard' || guard.downed || raisers.has(guard)) continue;
    guard.actions = TUNING.actionsPerTurn;
    if (!state.alarm) watchTurn(state, guard, events);
    else if (guard.kind === 'blade') holdTurn(state, guard, roll, events);
    else {
      const target = bestTarget(state, guard);
      if (target) events.push({ type: 'attack', result: resolveAttack(state, guard.id, target.targetId, target.kind, roll()) });
    }
    guard.actions = 0;
  }
  return events;
}
