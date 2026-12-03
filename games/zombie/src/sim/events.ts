// Ray's hut events (DESIGN §28 *Events*): from day 18, one a day at a random daylight time; the game pauses on it until
// a choice is made. A follow-up due that day comes first, otherwise one the camp has not met from the pool (each once
// per campaign). A choice pays its sure costs (shown on the panel), applies its effects, rolls its hidden risks (told
// only in the wording) and may queue a follow-up days later. Everything is drawn from the sim's seeded rng and saved
// with the hut. Kept apart from `s.events`, the Base's list of things for the scene to show. Pure TypeScript, no Phaser.
// Events and numbers in `data/events.json`.
import data from '../data/events.json';
import { addNewcomer } from './bitten';
import { DAY_TICKS, WORK_TICKS, dayOf } from './clock';
import { addRoamer } from './defense';
import { tuning } from './difficulty';
import type { HutState } from './hut';
import { addMorale, fallSick, removePerson } from './morale';
import { startRaid } from './raid';
import { rngInt, rngNext } from './rng';
import { type Resource, RESOURCES, amount, gain, spend } from './stock';
import { TICK_HZ } from './time';

export interface Effects {
  food?: number;
  wood?: number;
  scrap?: number;
  ammo?: number;
  medicine?: number;
  arrows?: number;
  morale?: number;
  newcomers?: number;
  /** Each newcomer's chance of a hidden bite (never shown). */
  biteChance?: number;
  sick?: number;
  leave?: number;
  /** Zombies that drift in from an edge (never shown). */
  roamers?: number;
  /** Raider scouts at the camp's edge (never shown; sim/raid.ts). */
  scouts?: number;
  /** A raid of this many on Normal (scaled like a wave; never shown; sim/raid.ts). */
  raid?: number;
  /** A building type works at `factor` for `days` days (never shown). */
  slow?: { type: string; factor: number; days: number };
}

export interface Risk {
  chance: number;
  effects: Effects;
  note: string;
}

export interface Choice {
  label: string;
  effects: Effects;
  risks?: Risk[];
  followUp?: { event: string; days: number };
}

export interface GameEvent {
  id: string;
  /** In the random pool; a follow-up only otherwise. */
  pool: boolean;
  title: string;
  text: string;
  choices: Choice[];
}

export const EVENTS = data.events as GameEvent[];
const BY_ID = new Map(EVENTS.map((e) => [e.id, e]));
export const eventById = (id: string): GameEvent | undefined => BY_ID.get(id);
export const FIRST_EVENT_DAY = data.firstDay;

/** The hut's events, saved with it. */
export interface Incidents {
  /** Every event met so far (each once per campaign). */
  seen: string[];
  /** The day today's event time was drawn, and that time (a tick); `fired` once it came. */
  day: number;
  at: number;
  fired: boolean;
  /** Follow-ups to come: the event and its day. */
  queue: { id: string; day: number }[];
  /** The event on screen, waiting for a choice; the sim stands still meanwhile. */
  open: string | null;
  /** Buildings slowed by a choice: their type, the factor and the tick it ends. */
  slows: { type: string; factor: number; until: number }[];
}

export const createIncidents = (): Incidents => ({ seen: [], day: 0, at: -1, fired: false, queue: [], open: null, slows: [] });

/** The first tick of `day`. */
const dayStart = (day: number): number => (day - 16) * DAY_TICKS;

/** A random event time on `day`: inside the working daylight. */
function drawTime(s: HutState, day: number): number {
  const to = Math.min(data.toSec * TICK_HZ, WORK_TICKS - 1);
  return dayStart(day) + rngInt(s.rng, data.fromSec * TICK_HZ, to);
}

/** The event that comes today: a follow-up due, else an unmet pool event, else none. */
function pickEvent(s: HutState, day: number): string | null {
  const due = s.incidents.queue.findIndex((q) => q.day <= day);
  if (due >= 0) return s.incidents.queue.splice(due, 1)[0]!.id;
  const left = EVENTS.filter((e) => e.pool && !s.incidents.seen.includes(e.id));
  if (left.length === 0) return null;
  return left[rngInt(s.rng, 0, left.length - 1)]!.id;
}

/**
 * Every tick: on a new day from day 18 the event time is drawn; when it comes, the event opens and the scene shows it
 * (a Base event `incident`). Slows that ran out are dropped.
 */
export function stepIncidents(s: HutState): void {
  const inc = s.incidents;
  inc.slows = inc.slows.filter((w) => w.until > s.tick);
  const day = dayOf(s.tick);
  if (day < FIRST_EVENT_DAY || inc.open) return;
  if (inc.day !== day) {
    inc.day = day;
    inc.at = drawTime(s, day);
    inc.fired = false;
  }
  if (inc.fired || s.tick < inc.at) return;
  inc.fired = true;
  const id = pickEvent(s, day);
  if (!id) return;
  inc.seen.push(id);
  inc.open = id;
  s.events.push({ tick: s.tick, kind: 'incident' });
}

const RES = new Set<string>(RESOURCES);
const isRes = (k: string): k is Resource => RES.has(k);

/** Whether the stores can pay every sure cost of `c`. */
export function canChoose(s: HutState, c: Choice): boolean {
  for (const [k, n] of Object.entries(c.effects)) {
    if (typeof n !== 'number' || n >= 0) continue;
    if (k === 'arrows' && s.arrows < -n) return false;
    if (isRes(k) && amount(s, k) < -n) return false;
  }
  return true;
}

const count = (n: number, one: string, many: string): string => `${n} ${n === 1 ? one : many}`;
const signed = (n: number): string => (n > 0 ? `+${n}` : `−${-n}`);

/** A choice's sure effects as the panel lists them ('−10 food · +1 person'); hidden risks and slows are left out. */
export function costLine(c: Choice): string {
  const e = c.effects;
  const parts: string[] = [];
  for (const k of [...RESOURCES, 'arrows'] as const) {
    const n = e[k];
    if (n) parts.push(`${signed(n)} ${k}`);
  }
  if (e.morale) parts.push(`${signed(e.morale)} morale`);
  if (e.newcomers) parts.push(`+${count(e.newcomers, 'person', 'people')}`);
  if (e.leave) parts.push(`−${count(e.leave, 'person', 'people')}`);
  if (e.sick) parts.push(`${count(e.sick, 'person', 'people')} sick`);
  return parts.join(' · ');
}

/** Applies effects: stores gained up to their caps or paid, morale, newcomers, sickness, leaving, roamers, raiders, slows. */
function apply(s: HutState, e: Effects): void {
  for (const k of RESOURCES) {
    const n = e[k];
    if (!n) continue;
    if (n > 0) gain(s, k, n);
    else spend(s, k, Math.min(-n, amount(s, k)));
  }
  if (e.arrows) s.arrows = Math.max(0, s.arrows + e.arrows);
  if (e.morale) addMorale(s, e.morale, s.tick);
  for (let i = 0; i < (e.newcomers ?? 0); i++) addNewcomer(s, { bitten: rngNext(s.rng) < (e.biteChance ?? 0) });
  const well = (): HutState['town']['people'] => s.town.people.filter((p) => !p.sick && s.tick >= p.waitUntil);
  for (let i = 0; i < (e.sick ?? 0); i++) {
    const pool = well();
    if (pool.length === 0) break;
    fallSick(s, pool[rngInt(s.rng, 0, pool.length - 1)]!, 'event', s.tick);
  }
  for (let i = 0; i < (e.leave ?? 0); i++) {
    const who = [...well()].reverse()[0];
    if (who) removePerson(s, who.id);
  }
  for (let i = 0; i < (e.roamers ?? 0); i++) addRoamer(s);
  if (e.scouts) startRaid(s, 'scouts', e.scouts);
  if (e.raid) startRaid(s, 'raid', Math.max(1, Math.round(e.raid * tuning(s.difficulty).hut.wave)));
  if (e.slow) s.incidents.slows.push({ type: e.slow.type, factor: e.slow.factor, until: s.tick + Math.round(e.slow.days * DAY_TICKS) });
}

/** The open event as the panel shows it, or null. */
export function incidentView(s: HutState): { title: string; text: string; choices: { label: string; cost: string; ok: boolean }[] } | null {
  const e = s.incidents.open ? eventById(s.incidents.open) : undefined;
  if (!e) return null;
  return { title: e.title, text: e.text, choices: e.choices.map((c) => ({ label: c.label, cost: costLine(c), ok: canChoose(s, c) })) };
}

/**
 * The player picks choice `i` of the open event: its sure effects, its risks rolled, its follow-up queued; the event
 * closes and the sim runs on. Returns the notes of the risks that happened, or null when the choice cannot be made.
 */
export function chooseIncident(s: HutState, i: number): string[] | null {
  const e = s.incidents.open ? eventById(s.incidents.open) : undefined;
  const c = e?.choices[i];
  if (!c || !canChoose(s, c)) return null;
  apply(s, c.effects);
  const notes: string[] = [];
  for (const r of c.risks ?? []) {
    if (rngNext(s.rng) >= r.chance) continue;
    apply(s, r.effects);
    notes.push(r.note);
  }
  if (c.followUp) s.incidents.queue.push({ id: c.followUp.event, day: dayOf(s.tick) + c.followUp.days });
  s.incidents.open = null;
  return notes;
}

/** A saved events record that fits, or null. A save from before events (H18) gets a fresh one. */
export function restoreIncidents(raw: unknown): Incidents | null {
  if (raw === undefined) return createIncidents();
  if (typeof raw !== 'object' || raw === null) return null;
  const r = raw as Incidents;
  const fine =
    Array.isArray(r.seen) &&
    r.seen.every((id) => eventById(id)) &&
    Number.isInteger(r.day) &&
    Number.isInteger(r.at) &&
    typeof r.fired === 'boolean' &&
    Array.isArray(r.queue) &&
    r.queue.every((q) => q && eventById(q.id) && Number.isInteger(q.day)) &&
    (r.open === null || !!eventById(r.open)) &&
    Array.isArray(r.slows) &&
    r.slows.every((w) => w && typeof w.type === 'string' && Number.isFinite(w.factor) && Number.isInteger(w.until));
  return fine ? r : null;
}
