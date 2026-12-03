// Ray's hut laws (DESIGN §28 *Laws*): permanent rules the player signs, the first on day 17 and then one every 3 days;
// the two laws of a pair exclude each other. This module keeps what is signed and answers what the laws change
// (work, food, deaths, newcomers, guards, the infirmary); the rest of the sim asks it. It imports no other sim module
// but the clock, so any of them can read it. The dawn and dusk effects are in sim/lawDays.ts. Numbers and the panel's
// wording in `data/laws.json`. Pure TypeScript, no Phaser.
import data from '../data/laws.json';
import { DAY_TICKS, dayOf } from './clock';
import type { Pt } from './path';

export type LawId =
  | 'rationing'
  | 'long_shifts'
  | 'rest_days'
  | 'curfew'
  | 'triage'
  | 'burn_dead'
  | 'burial_ground'
  | 'open_gate'
  | 'bite_check'
  | 'armed_watch'
  | 'scavengers_share'
  | 'fireside';

export interface Law {
  id: LawId;
  name: string;
  text: string;
  food?: number;
  dawnMorale?: number;
  work?: number;
  overworkSick?: number;
  earlyHours?: number;
  woundDays?: number;
  sickDays?: number;
  deathMorale?: number;
  deathScale?: number;
  rise?: boolean;
  newcomerDays?: number;
  bitten?: number;
  waitDays?: number;
  guardHit?: number;
  guardFood?: number;
  loot?: number;
  missionMorale?: number;
  pitMorale?: number;
  pits?: number;
}

export const LAWS = data.laws as Law[];
export const LAW = Object.fromEntries(LAWS.map((l) => [l.id, l])) as Record<LawId, Law>;
export const FIRST_LAW_DAY = data.firstDay;
export const LAW_EVERY = data.everyDays;

/** What the camp has signed (saved with the hut). */
export interface Laws {
  /** In the order signed, with the day of each. */
  signed: { id: LawId; day: number }[];
  /** Where townsfolk with a hidden bite died: each rises as a zombie when night next falls (unless the dead are burnt). */
  graves: Pt[];
}

export const createLaws = (): Laws => ({ signed: [], graves: [] });

/** Anything that may carry the laws: the hut's state, or a test's bare camp (no laws). */
export interface Lawful {
  laws?: Laws;
}

export const isLaw = (id: unknown): id is LawId => typeof id === 'string' && id in LAW;

/** Whether `id` is signed. */
export const lawOn = (s: Lawful, id: LawId): boolean => !!s.laws?.signed.some((l) => l.id === id);

/** The day `id` was signed, or null. */
export const signedOn = (s: Lawful, id: LawId): number | null => s.laws?.signed.find((l) => l.id === id)?.day ?? null;

/** The other law of `id`'s pair, or null. */
export function rivalOf(id: LawId): LawId | null {
  const pair = data.pairs.find((p) => p.includes(id));
  return pair ? (pair.find((x) => x !== id) as LawId) : null;
}

/** The first day the next law can be signed: day 17, then 3 days after the last signing. */
export function nextSignDay(s: Lawful): number {
  const last = s.laws?.signed.at(-1);
  return last ? last.day + LAW_EVERY : FIRST_LAW_DAY;
}

export type SignCheck = 'ok' | 'signed' | 'locked' | 'wait';

/** Whether `id` can be signed at `tick`: not twice, not against its pair, not before the next signing day. */
export function canSign(s: Lawful & { tick: number }, id: LawId): SignCheck {
  if (lawOn(s, id)) return 'signed';
  const rival = rivalOf(id);
  if (rival && lawOn(s, rival)) return 'locked';
  return dayOf(s.tick) >= nextSignDay(s) ? 'ok' : 'wait';
}

/** Signs `id` if it can be signed now. */
export function signLaw(s: { laws: Laws; tick: number }, id: LawId): SignCheck {
  const r = canSign(s, id);
  if (r === 'ok') s.laws.signed.push({ id, day: dayOf(s.tick) });
  return r;
}

/** The product of a field over the signed laws (1 with none). */
function times(s: Lawful, key: 'work' | 'food' | 'deathScale'): number {
  let n = 1;
  for (const l of s.laws?.signed ?? []) n *= LAW[l.id][key] ?? 1;
  return n;
}

/** The sum of a field over the signed laws (0 with none). */
function plus(s: Lawful, key: 'dawnMorale' | 'woundDays' | 'sickDays' | 'deathMorale' | 'guardHit'): number {
  let n = 0;
  for (const l of s.laws?.signed ?? []) n += LAW[l.id][key] ?? 0;
  return n;
}

/** Every townsperson's work: Long shifts or Rest days. */
export const lawWork = (s: Lawful): number => times(s, 'work');

/** The food each eater needs: Rationing. */
export const lawFood = (s: Lawful): number => times(s, 'food');

/** Morale each dawn: Rationing, Rest days. */
export const lawDawnMorale = (s: Lawful): number => plus(s, 'dawnMorale');

/** Dawns a badly wounded named survivor stays down with an infirmary staffed: Triage. */
export const lawWoundDays = (s: Lawful): number => plus(s, 'woundDays');

/** Dawns the sick stay in an infirmary bed: Triage. */
export const lawSickDays = (s: Lawful): number => plus(s, 'sickDays');

/** Guards' extra hit chance: Armed watch. */
export const lawGuardHit = (s: Lawful): number => plus(s, 'guardHit');

/** A death's morale cost from its base cost: Burn the dead adds to it, Burial ground halves it. */
export function lawDeath(s: Lawful, base: number): number {
  return base * times(s, 'deathScale') + plus(s, 'deathMorale');
}

/** Whether a townsperson with a hidden bite who dies rises at night: always, unless the dead are burnt. */
export const deadRise = (s: Lawful): boolean => !(s.laws?.signed ?? []).some((l) => LAW[l.id].rise === false);

/** How many ticks earlier the walk home starts: Curfew (an hour of the 24-hour day). */
export const lawEarly = (s: Lawful): number => {
  let h = 0;
  for (const l of s.laws?.signed ?? []) h += LAW[l.id].earlyHours ?? 0;
  return Math.round((h * DAY_TICKS) / 24);
};

/** Curfew: no night bites outside the camp. */
export const curfew = (s: Lawful): boolean => lawOn(s, 'curfew');

/** Bite check: the ticks a newcomer waits apart, or 0. */
export const biteCheckTicks = (s: Lawful): number => (lawOn(s, 'bite_check') ? Math.round((LAW.bite_check.waitDays ?? 1) * DAY_TICKS) : 0);

/** Scavenger's share: mission loot (missions come with the map board; nothing reads it yet). */
export const lawLoot = (s: Lawful): number => (lawOn(s, 'scavengers_share') ? (LAW.scavengers_share.loot ?? 1) : 1);

/** A saved laws record that fits, or null. */
export function restoreLaws(raw: unknown): Laws | null {
  if (raw === undefined) return createLaws(); // a save from before laws (H17)
  if (typeof raw !== 'object' || raw === null) return null;
  const r = raw as { signed?: unknown; graves?: unknown };
  if (!Array.isArray(r.signed) || !Array.isArray(r.graves)) return null;
  const seen = new Set<string>();
  for (const l of r.signed as { id?: unknown; day?: unknown }[]) {
    if (!l || !isLaw(l.id) || !Number.isInteger(l.day) || seen.has(l.id)) return null;
    seen.add(l.id);
  }
  for (const [a, b] of data.pairs) if (seen.has(a!) && seen.has(b!)) return null;
  if (!(r.graves as unknown[]).every((g) => Array.isArray(g) && g.length === 2 && g.every((n) => Number.isFinite(n)))) return null;
  return r as Laws;
}
