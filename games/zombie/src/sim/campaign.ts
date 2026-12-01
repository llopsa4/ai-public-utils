// Story flow and the save slot (DESIGN §15, §18, §25, §28 *Saves*): New Game -> Intro -> Mission 1 -> Base 1 -> Mission 2
// -> Base 2 -> Ray's hut card -> the hut (day 16).
// One `localStorage` slot, written at the start of each scene, so Continue resumes there; the hut also writes it at
// every dawn and on save and quit (DESIGN §28 *Saves*). Pure
// TypeScript: no Phaser, storage is passed in so tests can fake it.
import story from '../data/story.json';
import { type BaseState, restoreBase } from './base';
import { restoreBase2 } from './base2';
import { restoreHut } from './hut';

export const SAVE_KEY = 'deadwoods.save';
const VERSION = 3; // a clean v3 for the hut (DESIGN §28 *Saves*): older saves are not read

/** The scenes of the story, in order. The save always names the one that is about to start. */
export const STAGES = ['intro', 'mission1', 'base1', 'mission2', 'base2', 'hut'] as const;
export type Stage = (typeof STAGES)[number];

/** Where a survivor stood and which way they faced when Mission 1 was won; Base 1 starts them there (DESIGN §12). */
export interface StartPose {
  id: string;
  x: number;
  y: number;
  facing: [number, number];
}

/** Everything the story keeps between scenes. JSON-serialisable. */
export interface Campaign {
  version: number;
  stage: Stage;
  food: number;
  scrap: number;
  ammo: number;
  /** Cass has taken back her pistol (Base 1 arrival beat, DESIGN §5). */
  cassGun: boolean;
  /**
   * Base 1 as it was when the herd warning came (DESIGN §12, §18), or Base 2 at the start of its latest repair gap
   * (DESIGN §25): the fail screen's Retry and Continue resume there. The hut keeps its latest dawn here (DESIGN §28).
   * Null until then.
   */
  checkpoint: BaseState | null;
  /** The hut as it was at save and quit: Continue resumes exactly there, once (DESIGN §28 *Saves*). Null otherwise. */
  resume: BaseState | null;
  /** The previous scene's end tiles and facings, for a base's start (DESIGN §12): Mission 1's for Base 1, Mission 2's for Base 2. Null otherwise (the hut starts everyone at its door). */
  start: StartPose[] | null;
}

/** What a mission hands to its base. */
export type Carry = { food: number; scrap: number; ammo: number; start?: readonly StartPose[] };
export type StorageLike = Pick<Storage, 'getItem' | 'setItem' | 'removeItem'>;

export const TITLES: Readonly<Record<Stage, string>> = story.stages;

/** How a stage is started: the Phaser scene, its start data and its location card (`src/scenes/Card.ts`). */
export interface SceneStart {
  key: 'Intro' | 'Mission' | 'Base';
  data?: { mission?: string; base2?: boolean; hut?: boolean };
  card?: string;
}

/** The scene that plays each stage. */
export const SCENES: Readonly<Record<Stage, SceneStart>> = {
  intro: { key: 'Intro' },
  mission1: { key: 'Mission' },
  base1: { key: 'Base' },
  mission2: { key: 'Mission', data: { mission: 'm02' }, card: 'Mission2' },
  base2: { key: 'Base', data: { base2: true }, card: 'Base2' },
  hut: { key: 'Base', data: { hut: true }, card: 'Hut' },
};

/** A new game starts at the Intro with nothing carried (the Intro and Mission 1 set their own start stock). */
export function newCampaign(): Campaign {
  return { version: VERSION, stage: 'intro', food: 0, scrap: 0, ammo: 0, cassGun: false, checkpoint: null, resume: null, start: null };
}

/** The Intro is over: Mission 1 starts with the ammo the Intro left. The old campaign is not changed. */
export function toMission1(c: Campaign, ammo: number): Campaign {
  return { ...c, stage: 'mission1', ammo, checkpoint: null, start: null };
}

/** Mission 1 is won: Base 1 starts with what the crates gave plus the ammo still unspent. */
export function toBase1(c: Campaign, carry: Carry): Campaign {
  return { ...c, stage: 'base1', food: carry.food, scrap: carry.scrap, ammo: carry.ammo, checkpoint: null, start: carry.start ? carry.start.map(copyPose) : null };
}

/** Base 1 is won: Mission 2 starts with the ammo and scrap left (the mission keeps at least 3 rounds, DESIGN §18). */
export function toMission2(c: Campaign, left: { food: number; scrap: number; ammo: number }): Campaign {
  return { ...c, stage: 'mission2', food: left.food, scrap: left.scrap, ammo: left.ammo, cassGun: true, checkpoint: null, start: null };
}

/** Mission 2 is won: Base 2 starts with what it ends with, Theo's cache included, and everyone on their end tiles. */
export function toBase2(c: Campaign, carry: Carry): Campaign {
  return { ...toBase1(c, carry), stage: 'base2', cassGun: true };
}

/** Base 2 is won: the hut starts with the scrap and ammo left and the food carried (DESIGN §28 *Resources*). */
export function toHut(c: Campaign, left: { scrap: number; ammo: number }): Campaign {
  return { ...c, stage: 'hut', scrap: left.scrap, ammo: left.ammo, cassGun: true, checkpoint: null, start: null };
}

/** Keeps (or, with null, drops) the herd checkpoint. The old campaign is not changed. */
export function withCheckpoint(c: Campaign, checkpoint: BaseState | null): Campaign {
  return { ...c, checkpoint };
}

/** Keeps (or, with null, spends) the hut's save-and-quit state. The old campaign is not changed. */
export function withResume(c: Campaign, resume: BaseState | null): Campaign {
  return { ...c, resume };
}

/** The Base 1 arrival beat has played: Cass keeps her pistol from now on. The old campaign is not changed. */
export function withCassGun(c: Campaign): Campaign {
  return { ...c, cassGun: true };
}

const copyPose = (p: StartPose): StartPose => ({ id: p.id, x: p.x, y: p.y, facing: [p.facing[0], p.facing[1]] });

/** Saved poses, or null when missing or malformed; one bad entry drops the lot (Base 1 then starts at the usual tiles). */
function parseStart(raw: unknown): StartPose[] | null {
  if (!Array.isArray(raw)) return null;
  const fin = (v: unknown): v is number => typeof v === 'number' && Number.isFinite(v);
  const out: StartPose[] = [];
  for (const p of raw as unknown[]) {
    const r = p as Record<string, unknown> | null;
    const f = r?.facing;
    if (typeof r !== 'object' || r === null || typeof r.id !== 'string' || !fin(r.x) || !fin(r.y)) return null;
    if (!Array.isArray(f) || f.length !== 2 || !fin(f[0]) || !fin(f[1])) return null;
    out.push({ id: r.id, x: r.x, y: r.y, facing: [f[0], f[1]] });
  }
  return out;
}

const count = (v: unknown): v is number => typeof v === 'number' && Number.isInteger(v) && v >= 0;

/** Parses a saved slot. Returns null for anything missing, malformed or from another version. */
export function parseSave(text: string | null): Campaign | null {
  if (!text) return null;
  let raw: unknown;
  try {
    raw = JSON.parse(text);
  } catch {
    return null;
  }
  if (typeof raw !== 'object' || raw === null) return null;
  const r = raw as Record<string, unknown>;
  const stage = STAGES.find((s) => s === r.stage);
  if (r.version !== VERSION || !stage || !count(r.food) || !count(r.scrap) || !count(r.ammo)) return null;
  // A checkpoint that does not fit this build is dropped alone; the rest of the save still loads.
  const checkpoint = stage === 'base1' ? restoreBase(r.checkpoint) : stage === 'base2' ? restoreBase2(r.checkpoint) : stage === 'hut' ? restoreHut(r.checkpoint) : null;
  const resume = stage === 'hut' ? restoreHut(r.resume) : null;
  const posed = stage === 'base1' || stage === 'base2';
  const cassGun = r.cassGun === true || STAGES.indexOf(stage) >= STAGES.indexOf('mission2'); // hers from Base 1 on
  return { version: VERSION, stage, food: r.food, scrap: r.scrap, ammo: r.ammo, cassGun, checkpoint, resume, start: posed ? parseStart(r.start) : null };
}

/** Storage can be missing or throw (private window, blocked site data): saving then quietly fails. */
export function saveCampaign(storage: StorageLike | undefined, c: Campaign): boolean {
  try {
    storage?.setItem(SAVE_KEY, JSON.stringify(c));
    return storage !== undefined;
  } catch {
    return false;
  }
}

export function clearSave(storage: StorageLike | undefined): void {
  try {
    storage?.removeItem(SAVE_KEY);
  } catch {
    // nothing to clear
  }
}

/** The saved campaign, or null. A slot that is there but unusable (the slice's v1 save, damage) is ignored and kept. */
export function loadCampaign(storage: StorageLike | undefined): Campaign | null {
  try {
    return parseSave(storage?.getItem(SAVE_KEY) ?? null);
  } catch {
    return null;
  }
}

/** True when the slot holds anything at all, readable or not: New Game must ask before replacing it. */
export function hasSlot(storage: StorageLike | undefined): boolean {
  try {
    return (storage?.getItem(SAVE_KEY) ?? null) !== null;
  } catch {
    return false;
  }
}

/** The browser's storage, or undefined when even touching it throws. */
export function browserStorage(): StorageLike | undefined {
  try {
    return window.localStorage;
  } catch {
    return undefined;
  }
}
