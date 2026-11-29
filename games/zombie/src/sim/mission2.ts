// Mission 2's carry-in (DESIGN §18): the ammo and scrap left from Base 1, with at least `MIN_CARRY_AMMO` rounds, and
// Cass's pistol, which is hers from Base 1 on. Pure TypeScript: no Phaser.
import { unlockGun } from './abilities';
import type { Difficulty } from './difficulty';
import { type MissionSpec, type MissionState, createMission, withDifficulty } from './mission';

export const MIN_CARRY_AMMO = 3;

/**
 * Mission 2 at its start. `from` is the stock the story carries in (an old "Base 1 held" save holds Base 1's starting
 * stock); without it the spec's own ammo and no scrap. The difficulty's ammo bonus comes on top, as in every scene.
 * Scrap sits in the mission loot, which the HUD shows and the door scene adds Theo's cache to.
 */
export function createMission2(spec: MissionSpec, from: { ammo: number; scrap: number } | null, difficulty: Difficulty): MissionState {
  const carried = from ? { ...spec, ammo: Math.max(MIN_CARRY_AMMO, from.ammo) } : spec;
  const s = createMission(withDifficulty(carried, difficulty));
  s.loot.scrap = from?.scrap ?? 0;
  unlockGun(s, 'fighter');
  return s;
}
