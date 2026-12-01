// Ray's hut guided days (DESIGN §28 *Teaching*): the objective line walks the player through the first jobs, one at a
// time, then shows the story goal and the next wave night. Lines and the marked tent site are in `data/guide.json`.
// Pure TypeScript, no Phaser.
import data from '../data/guide.json';
import { type Camp, buildingAt, footprint, typeOf } from './build';
import { dayOf, nextWave } from './clock';
import type { Pt } from './path';

export const TENT_SITE = data.tentSite;

export interface GuideStep {
  id: string;
  line: string;
  alt?: string;
  help: string;
}

export const GUIDE_STEPS = data.steps as readonly GuideStep[];

/** What the guide reads: the tick, the camp and how many steps are behind (saved, so a step never comes back). */
export interface Guided {
  tick: number;
  camp: Camp;
  guide: number;
}

const home = (camp: Camp): boolean => camp.buildings.some((b) => b.done && typeOf(b).houses);

const MET: Record<string, (camp: Camp) => boolean> = {
  builders: (c) => c.builders.length >= 2 || home(c),
  tent: home,
  woodcutters: (c) => c.buildings.some((b) => b.type === 'woodcutter' && b.done && b.workers.length > 0),
  fire: (c) => c.buildings.some((b) => b.type === 'fire_pit' && b.done),
};

/** The step the objective line is on, or `GUIDE_STEPS.length` once the guided days are over. */
export function guideAt(s: Guided): number {
  if (dayOf(s.tick) > data.lastDay) return GUIDE_STEPS.length;
  let i = s.guide;
  while (i < GUIDE_STEPS.length && MET[GUIDE_STEPS[i]!.id]!(s.camp)) i++;
  return i;
}

export function advanceGuide(s: Guided): void {
  s.guide = guideAt(s);
}

/** The objective line. */
export function guideLine(s: Guided): string {
  const step = GUIDE_STEPS[guideAt(s)];
  if (!step) {
    const wave = nextWave(s.tick);
    return wave ? data.goal.replace('{night}', String(wave.night)) : data.goalNoWave;
  }
  const standing = step.id === 'woodcutters' && s.camp.buildings.some((b) => b.type === 'woodcutter' && b.done);
  return standing ? step.alt! : step.line;
}

/** The current step's paragraph for Help *This scene*; none after the guided days. */
export function guideHelp(s: Guided): string[] {
  const step = GUIDE_STEPS[guideAt(s)];
  return step ? [step.help] : [];
}

/** The marked tent footprint while it is worth showing: in the guided days, with no home placed and the ground free. */
export function tentMark(s: Guided): Pt[] | null {
  if (dayOf(s.tick) > data.lastDay || s.camp.buildings.some((b) => typeOf(b).houses)) return null;
  const tiles = footprint(TENT_SITE.x, TENT_SITE.y, 2);
  return tiles.some(([x, y]) => buildingAt(s.camp, x, y)) ? null : tiles;
}
