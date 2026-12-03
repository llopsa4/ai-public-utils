// What makes each base different, for the one Base scene that plays them all (Z114): Base 1, the house from Mission 1
// (DESIGN §12), Base 2, Theo's house against three raider waves (DESIGN §25), and Ray's hut, the main camp from day 16
// (DESIGN §28). The scene keeps the shared drawing, input and flow; everything that depends on which base it is lives here.
import m01 from '../data/missions/m01.json';
import m02 from '../data/missions/m02.json';
import estate from '../data/base2.json';
import hut from '../data/hut.json';
import type { HouseMap } from '../render/dressing';
import type { WallSet } from '../render/terrain';
import { type BaseState, type HerdEdge, baseHints, herdCount, objectiveText, stepBase } from '../sim/base';
import { base2FailText, base2Hints, isBase2, stepBase2, waveObjective, waveSeconds, waveWarned } from '../sim/base2';
import { progressOfBase, progressOfBase2, progressOfHut } from '../sim/bios';
import { type Campaign, toHut, toMission2 } from '../sim/campaign';
import { type Phase, dayOf, nextWave, phaseOf, temperatureAt } from '../sim/clock';
import { type HutState, isHut, stepHut } from '../sim/hut';
import { fallen, herdComing, herdSecondsAt } from '../sim/defense';
import { guideHelp, guideLine } from '../sim/guide';
import { raidLine } from '../sim/raid';
import { lostToMorale, sickCount } from '../sim/morale';
import { RESOURCES, amount, trend } from '../sim/stock';
import { hudIconKey } from '../render/ui';
import { type Counter, counterTip, stockDetail, stockText, waveText } from '../render/uiview';
import { failText } from '../sim/mission';

const clock = (sec: number): string => `${Math.floor(sec / 60)}:${String(sec % 60).padStart(2, '0')}`;

/** How the scene is entered: Base 1 with no data; Base 2 with `base2`, `retry` to resume at the last wave checkpoint; the hut with `hut`, `retry` from this morning. */
export interface BaseData {
  base2?: boolean;
  hut?: boolean;
  retry?: boolean;
  /** Base 2 or the hut from its beginning, whatever the save holds (Restart Base 2, restart from day 16). */
  restart?: boolean;
}

/** One base's map, looks, texts and rules hooks. `wave` is the wave the held checkpoint is before (0-based; Base 2). */
export interface BaseKind {
  /** Its campaign stage, also its Help *This scene* key (DESIGN §27). */
  readonly stage: 'base1' | 'base2' | 'hut';
  /** The map the house is drawn from. */
  readonly map: HouseMap;
  /** The house's wall art. */
  readonly walls: WallSet;
  /** Theo's estate: its own props, the fence's broken sections and the outbuilding doors are drawn (DESIGN §25). */
  readonly estate: boolean;
  /** The fence's broken sections, drawn under whoever stands there (looks only). */
  readonly breaches: readonly (readonly [number, number])[];
  /** Finish is offered on fallen raiders about to turn (DESIGN §26). */
  readonly finish: boolean;
  /** Added to the bond aiming hint. */
  readonly bondNote: string;
  /** Dusk and rain follow the herd's clock (DESIGN §20). */
  readonly weather: boolean;
  /** The day clock runs: day and night, and the 1x / 2x / 3x speeds (DESIGN §28 *Time*). */
  readonly clock: boolean;
  /** The hut's top bar, in place of the loot counters (DESIGN §28 *Screen*). */
  readonly topBar?: (s: BaseState, speed: number) => Counter[];
  /** The stove is the hearth the feel effects warm (DESIGN §19). */
  readonly hearth: boolean;
  /** Quit from Pause saves the state as it is, and Continue resumes it once (the hut, DESIGN §28 *Saves*). */
  readonly savesOnQuit?: boolean;
  /** The scene data that starts it again: from the last checkpoint (`retry`) or its beginning. */
  again(retry: boolean): BaseData;
  /** One sim tick. */
  step(s: BaseState): void;
  hints(s: BaseState): string[];
  progress(s: BaseState): ReturnType<typeof progressOfBase>;
  objective(s: BaseState): string;
  /** The edge the next attackers come from, while it is worth showing. */
  comingFrom(s: BaseState): HerdEdge | null;
  /** The label on that edge; `herdText` is the herd counter's text. */
  edgeText(s: BaseState, herdText: string): string;
  /** The fail banner: why, then the keys. */
  failBanner(s: BaseState, retryable: boolean, wave: number): string;
  /** The pause menu's note on what Continue resumes. */
  quitNote(retryable: boolean, wave: number): string;
  /** The toast on resuming from a checkpoint. */
  resumeToast(wave: number): string;
  /** The save once the base is won (DESIGN §18). */
  won(from: Campaign, s: BaseState): Campaign;
}

export const BASE1: BaseKind = {
  stage: 'base1',
  map: m01 as unknown as HouseMap,
  walls: 'cabin',
  estate: false,
  breaches: [],
  finish: false,
  bondNote: '; the herd cannot be marked',
  weather: true,
  clock: false,
  hearth: true,
  again: () => ({}),
  step: stepBase,
  hints: (s) => baseHints(s.foodOn),
  progress: (s) => progressOfBase(s),
  objective: objectiveText,
  comingFrom: (s) => (s.herd.warned && s.herd.spawned < herdCount(s) ? s.herd.from : null),
  edgeText: (_s, herdText) => herdText,
  failBanner: (s, retryable) => `${failText(s)}\n${retryable ? 'Enter: retry from the herd warning\nR: restart Base 1' : 'Press any key to try again.'}`,
  quitNote: (retryable) => (retryable ? 'Continue resumes at the herd warning.' : 'Progress in this scene is lost; Continue starts it again from its beginning.'),
  resumeToast: () => 'Back at the herd warning',
  won: (from, s) => toMission2(from, { food: s.food, scrap: s.scrap, ammo: s.ammo }),
};

const ESTATE = m02 as unknown as HouseMap; // Base 2 is fought on Mission 2's map (DESIGN §26)

export const BASE2: BaseKind = {
  stage: 'base2',
  map: ESTATE,
  walls: ESTATE.walls ?? 'cabin',
  estate: true,
  breaches: estate.breaches as [number, number][],
  finish: true,
  bondNote: '',
  weather: false,
  clock: false,
  hearth: false,
  again: (retry) => ({ base2: true, retry, restart: !retry }),
  step: (s) => (isBase2(s) ? stepBase2(s) : stepBase(s)),
  hints: () => base2Hints(),
  progress: () => progressOfBase2(),
  objective: (s) => (isBase2(s) ? waveObjective(s) : objectiveText(s)),
  comingFrom: (s) => (isBase2(s) && waveWarned(s) && s.status === 'playing' ? s.waves.sides[s.waves.n]! : null),
  edgeText: (s, _herdText) => (isBase2(s) && BASE2.comingFrom(s) ? `Raiders in ${clock(waveSeconds(s))}` : ''),
  failBanner: (s, _retryable, wave) => `${base2FailText(s)}\nEnter: retry from wave ${wave + 1}\nR: restart Base 2`,
  quitNote: (_retryable, wave) => `Continue resumes before wave ${wave + 1}.`,
  resumeToast: (wave) => `Back before wave ${wave + 1}`,
  won: (from, s) => toHut(from, { scrap: s.scrap, ammo: s.ammo }),
};

/** Morale with its change since dawn, and how many are sick (DESIGN §28 *Screen*). */
function moraleText(s: HutState): string {
  const d = s.morale - s.care.morning;
  const sick = sickCount(s);
  return `Morale ${s.morale}${d === 0 ? '' : ` (${d > 0 ? '+' : '−'}${Math.abs(d)})`}${sick > 0 ? `  ·  ${sick} sick` : ''}`;
}

const PHASE_NAME: Record<Phase, string> = { day: 'Daylight', dusk: 'Dusk', night: 'Night', dawn: 'Dawn' };

/** The five resources with their trends, morale, the day, time and temperature, and the next wave night. */
function hutTopBar(s: BaseState, speed: number): Counter[] {
  if (!isHut(s)) return [];
  const wave = nextWave(s.tick);
  const phase = phaseOf(s.tick);
  const text = (t: string, tip: string): Counter => ({ icon: null, text: t, tip });
  return [
    ...RESOURCES.map((r) => ({ icon: hudIconKey(r), text: stockText(amount(s, r), trend(s, r)), tip: counterTip(r, stockDetail(amount(s, r), s.stock.caps[r], trend(s, r))) })),
    text(moraleText(s), counterTip('morale', `${s.morale} of 100`)),
    text(`Day ${dayOf(s.tick)}  ·  ${PHASE_NAME[phase]}  ·  ${temperatureAt(s.tick)} °C  ·  ${speed}×`, counterTip('clock')),
    ...(wave ? [text(waveText(wave.inDays, phase === 'night' || phase === 'dawn'), counterTip('wave'))] : []),
  ];
}

/** The hut's fail banner: morale gone, or everyone down at once (DESIGN §28 *Losing*). */
function hutLoss(s: BaseState): string {
  if (isHut(s) && lostToMorale(s)) return 'Morale reached 0: the camp broke apart.';
  if (isHut(s) && fallen(s)) return 'Everyone is down: the camp has fallen.';
  return failText(s);
}

/**
 * Ray's hut (DESIGN §28): the camp map, the five named and the townsfolk, the day clock and the resources on the top
 * bar, roamers and the wave nights. The objective line walks the guided days, then shows the goal and the next wave.
 */
export const HUT: BaseKind = {
  stage: 'hut',
  map: hut as unknown as HouseMap,
  walls: 'cabin',
  estate: false,
  breaches: [],
  finish: false,
  bondNote: '',
  weather: false,
  clock: true,
  hearth: false,
  savesOnQuit: true,
  again: (retry) => ({ hut: true, retry, restart: !retry }),
  topBar: hutTopBar,
  step: stepHut,
  hints: (s) => (isHut(s) ? guideHelp(s) : []),
  progress: () => progressOfHut(),
  objective: (s) => (isHut(s) ? (raidLine(s) ?? guideLine(s)) : ''),
  comingFrom: (s) => (isHut(s) && s.status === 'playing' ? herdComing(s) : null),
  edgeText: (s) => {
    if (!isHut(s) || !herdComing(s)) return '';
    const left = herdSecondsAt(s);
    return left > 0 ? `Herd in ${clock(left)}` : 'The herd is coming in!';
  },
  failBanner: (s, retryable) => `${hutLoss(s)}\n${retryable ? 'Enter: retry from this morning\nR: restart from day 16' : 'Press any key to try again.'}`,
  quitNote: () => 'The camp is saved as it is.\nContinue resumes here once; after that, from this morning.',
  resumeToast: () => '',
  won: (from) => from, // the hut is not won yet: the final night comes in Milestone 4
};

/** The base a scene start plays. */
export const baseKindOf = (data?: BaseData): BaseKind => (data?.hut === true ? HUT : data?.base2 === true ? BASE2 : BASE1);
