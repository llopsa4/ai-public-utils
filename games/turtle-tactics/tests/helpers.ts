import rescue from '../src/data/rescue.json';
import type { GuardEvent } from '../src/sim/ai';
import { parseMap, type MapData } from '../src/sim/grid';
import { createMission, getUnit, type MissionState } from '../src/sim/units';

/** The rescue, concealed unless `exposed`. */
export const fresh = (exposed = false): MissionState => createMission(parseMap(rescue as MapData), { exposed });

/** A roll that always returns `value`: 0 always hits, 0.99 always misses. */
export const always = (value: number) => () => value;

export const at = (s: MissionState, id: string): number[] => {
  const u = getUnit(s, id);
  return [u.x, u.y];
};

export const attacks = (events: GuardEvent[]) => events.flatMap((e) => (e.type === 'attack' ? [e.result] : []));

/** Tiles in the cell room that no guard sees or can shoot from its route or post. ((2,2) is in view of lookout-s, diagonally through the gap.) */
const HIDDEN = [
  [1, 1],
  [1, 2],
  [4, 2],
  [4, 1],
];

/** Puts the four turtles in the cell room, out of every guard's sight. */
export function hideSquad(s: MissionState): void {
  s.units
    .filter((u) => u.side === 'squad')
    .forEach((u, i) => {
      [u.x, u.y] = HIDDEN[i];
    });
}

/** Places a unit. */
export function put(s: MissionState, id: string, x: number, y: number): void {
  const u = getUnit(s, id);
  u.x = x;
  u.y = y;
}
