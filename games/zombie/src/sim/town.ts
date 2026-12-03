// Townsfolk at Ray's hut (DESIGN §28 *People*): the unnamed, counted people of the camp, seen as walkers. Each has a
// home and a job and keeps to the clock: out to work when the day starts, home when dusk begins. One who sees a zombie
// runs to the nearest shelter and goes back to the clock's task once it is quiet. `post` says what they do (builder, a
// building, or idle) and sim/build.ts turns it into today's `job` spot and gives them a home in housing; the
// homeless sleep in Ray's hut (`hutHome`), which is also the shelter.
// Guards (sim/defense.ts) never run: they hold their post, and on a wave night they stay out after dark. Zombies
// hunt the townsfolk outdoors (sim/defense.ts). Pure TypeScript, no Phaser.
import data from '../data/town.json';
import defense from '../data/defense.json';
import moraleData from '../data/morale.json';
import upkeep from '../data/upkeep.json';
import { route, walkPath } from './ai';
import { DAY_TICKS, LIGHT_TICKS, phaseOf } from './clock';
import type { Grid } from './grid';
import type { Enemy } from './mission';
import type { Pt } from './path';
import { TICK_HZ } from './time';
import { dist, lineOfSight } from './vision';

/**
 * `home` and `work` are standing at the spot; `toWork` and `toHome` walking there; `flee` running to shelter and
 * `shelter` waiting inside it.
 */
export type Task = 'home' | 'toWork' | 'work' | 'toHome' | 'flee' | 'shelter';

export interface Townsperson {
  id: string;
  x: number;
  y: number;
  path: Pt[];
  facing: [number, number];
  home: Pt;
  /** The bed in Ray's hut: home while they have no housing of their own. */
  hutHome: Pt;
  /** The housing building they sleep in, or null. */
  housedIn: string | null;
  /** Where today's work is; null: none, they stay home by day too. */
  job: Pt | null;
  /** 'builder', a building's id, or null (idle). */
  post: string | null;
  task: Task;
  /** Where the current walk or run ends; null while standing. */
  goal: Pt | null;
  /** Which of the figure's tints this person wears (looks only). */
  tint: number;
  /** Ticks this person leaves after the day starts or dusk begins, so the camp does not move as one. */
  stagger: number;
  /** While sheltering: the tick the last zombie was seen near. */
  lastFear: number;
  /** The tick a route was last asked for and none came: wait `retrySec` before asking again. */
  noRoute: number;
  /** Meals missed in a row (sim/upkeep.ts): hungry while above 0. */
  missed: number;
  /** Slept in an unheated home last night (sim/upkeep.ts). */
  cold: boolean;
  /** Unheated nights in a row (sim/morale.ts): the longest cold fall sick first. */
  coldNights: number;
  /** Sick (sim/morale.ts): cannot work; rests in an infirmary bed (`bed`) or at home. Null while well. */
  sick: Sickness | null;
  /** The infirmary spot this sick person rests at, or null (none free: they stay home). */
  bed: Pt | null;
  /** Hit points: zombies bite those outdoors (sim/defense.ts); healed each dawn, dead at 0. */
  hp: number;
  /** A guard (on the walls or a watchtower, sim/defense.ts): never runs, and keeps the post through a wave night. */
  guard: boolean;
  /** Bitten (sim/bitten.ts): turns into a zombie a day after `since` unless the infirmary finds it. Null: not bitten. */
  bitten: Bite | null;
  /** Bite check (sim/laws.ts): a newcomer kept apart until this tick, without work or meals. 0: not waiting. */
  waitUntil: number;
}

/** A bite (DESIGN §28 *Sick and Bitten*): hidden until the infirmary finds it; a found bite never turns. */
export interface Bite {
  /** The tick of the bite (a newcomer's hidden bite: the tick they arrived). */
  since: number;
  found: boolean;
}

/** An illness (DESIGN §28 *Sick and Bitten*): counted in dawns. */
export interface Sickness {
  /** The tick they fell sick (the first sick get the first beds). */
  since: number;
  /** What made them sick, for the note. */
  cause: 'cold' | 'hunger' | 'overwork' | 'event';
  /** Dawns spent in an infirmary bed. */
  bedDays: number;
  /** Dawns spent sick with no bed in a row: at `dieAfterDays` they die. */
  untreated: number;
  /** Given a medicine (it shortens the stay). */
  medicine: boolean;
}

export interface TownSpec {
  id: string;
  home: Pt;
  /** A fixed work spot (tests); in the game sim/build.ts sets it from the post. */
  job?: Pt | null;
  tint: number;
}

export interface Town {
  people: Townsperson[];
  /** Tiles people run to from zombies (Ray's hut for now). */
  shelters: Pt[];
}

const T = data;
const STAGGER = T.staggerSec * TICK_HZ;
const CALM = T.calmSec * TICK_HZ;
const RETRY = T.retrySec * TICK_HZ;
/** The tick of the day the walk home starts: the first tick of dusk. */
const DUSK_AT = ((): number => {
  let t = 0;
  while (t < LIGHT_TICKS && phaseOf(t) === 'day') t++;
  return t;
})();

/** A per-person offset from its id, the same every run (0 to STAGGER - 1 ticks). */
function staggerOf(id: string): number {
  let h = 2166136261;
  for (let i = 0; i < id.length; i++) h = Math.imul(h ^ id.charCodeAt(i), 16777619);
  return (h >>> 0) % STAGGER;
}

/** One townsperson at home, well and unbitten: the town's first people and every newcomer (sim/bitten.ts). */
export function newTownsperson(p: TownSpec): Townsperson {
  return {
    id: p.id,
    x: p.home[0],
    y: p.home[1],
    path: [],
    facing: [0, 1],
    home: [p.home[0], p.home[1]],
    hutHome: [p.home[0], p.home[1]],
    housedIn: null,
    job: p.job ? [p.job[0], p.job[1]] : null,
    post: null,
    task: 'home',
    goal: null,
    tint: p.tint,
    stagger: staggerOf(p.id),
    lastFear: -1e9,
    noRoute: -1e9,
    missed: 0,
    cold: false,
    coldNights: 0,
    sick: null,
    bed: null,
    hp: defense.townHp,
    guard: false,
    bitten: null,
    waitUntil: 0,
  };
}

/** The town on the morning it starts: everyone at home. */
export function createTown(specs: readonly TownSpec[], shelters: readonly Pt[]): Town {
  return { shelters: shelters.map((p) => [p[0], p[1]]), people: specs.map(newTownsperson) };
}

/**
 * Where the clock wants this person at `tick`: at work by day once their stagger has passed, at home otherwise.
 * `early`: ticks the walk home starts sooner (Curfew). A newcomer waiting apart (Bite check) does not work.
 */
export function wantsWork(p: Townsperson, tick: number, early = 0): boolean {
  if (!p.job || tick < p.waitUntil) return false;
  const t = tick % DAY_TICKS;
  return t >= p.stagger && t < DUSK_AT + p.stagger - early;
}

const at = (p: Townsperson, spot: Pt): boolean => Math.abs(p.x - spot[0]) < 1e-6 && Math.abs(p.y - spot[1]) < 1e-6;

/** A living zombie or raider (H20) this person sees within `fleeRadius`, or none. */
function zombieNear(g: Grid, p: Townsperson, enemies: readonly Enemy[], radius: number, needSight: boolean): boolean {
  return enemies.some((e) => e.hp > 0 && dist(p.x, p.y, e.x, e.y) <= radius && (!needSight || lineOfSight(g, p.x, p.y, e.x, e.y)));
}

/** The nearest shelter tile no other fleeing or sheltering person is making for (the nearest at all when every one is). */
function shelterFor(town: Town, p: Townsperson): Pt {
  const taken = new Set(town.people.filter((o) => o !== p && (o.task === 'flee' || o.task === 'shelter') && o.goal).map((o) => `${o.goal![0]},${o.goal![1]}`));
  const free = town.shelters.filter((t) => !taken.has(`${t[0]},${t[1]}`));
  const pool = free.length > 0 ? free : town.shelters;
  let best: Pt = pool[0] ?? p.home;
  for (const t of pool) if (dist(p.x, p.y, t[0], t[1]) < dist(p.x, p.y, best[0], best[1])) best = t;
  return best;
}

const ARRIVED: Record<'toWork' | 'toHome' | 'flee', Task> = { toWork: 'work', toHome: 'home', flee: 'shelter' };

/** Heads for `spot` as `task` (or stands there, arrived); with no route it waits `retrySec` where it is. */
function headFor(g: Grid, p: Townsperson, spot: Pt, task: 'toWork' | 'toHome' | 'flee', tick: number): void {
  const same = p.goal !== null && p.goal[0] === spot[0] && p.goal[1] === spot[1];
  if (at(p, spot)) {
    p.task = ARRIVED[task];
    p.goal = spot;
    p.path = [];
    return;
  }
  if (same && p.task === task && p.path.length > 0) return;
  p.task = task;
  p.goal = spot;
  if (tick - p.noRoute < RETRY) return;
  p.path = route(g, p, spot);
  if (p.path.length === 0) p.noRoute = tick;
}

/** Indoors: at home or in the shelter, out of the zombies' sight. */
export const indoors = (p: Townsperson): boolean => p.task === 'home' || p.task === 'shelter';

/**
 * One sim tick for every townsperson. `watch`: a wave night, when the guards stay at their posts after dark; `early`:
 * ticks the walk home starts sooner (Curfew).
 */
export function stepTown(g: Grid, town: Town, enemies: readonly Enemy[], tick: number, watch = false, early = 0): void {
  const look = tick % T.lookEveryTicks === 0;
  for (const p of town.people) {
    const onGuard = p.guard && !p.sick && p.job !== null;
    if (look && !onGuard) {
      const hiding = p.task === 'flee' || p.task === 'shelter';
      // Seen within fleeRadius starts the fear; while hiding, any zombie within calmRadius (seen or not) keeps it up.
      if (zombieNear(g, p, enemies, T.fleeRadius, true) || (hiding && zombieNear(g, p, enemies, T.calmRadius, false))) p.lastFear = tick;
    }
    if (!onGuard && tick - p.lastFear < CALM) {
      const keep = (p.task === 'flee' || p.task === 'shelter') && p.goal ? p.goal : shelterFor(town, p);
      headFor(g, p, keep, 'flee', tick);
    } else if (p.sick) headFor(g, p, p.bed ?? p.home, 'toHome', tick); // the sick rest, in a bed when there is one
    else if (wantsWork(p, tick, early) || (onGuard && watch)) headFor(g, p, p.job!, 'toWork', tick);
    else headFor(g, p, p.home, 'toHome', tick);
    if (p.path.length === 0) continue;
    walkPath(g, p, p.task === 'flee' ? T.speed.run : T.speed.walk);
    if (p.path.length === 0 && p.goal && at(p, p.goal) && p.task in ARRIVED) p.task = ARRIVED[p.task as keyof typeof ARRIVED];
  }
}

/**
 * How fast this person works, building or producing: not at all while sick, slower while hungry (DESIGN §28 *Food*)
 * and slower again while the camp's morale is low (*Morale*); `law` is the signed laws' share (Long shifts, Rest days).
 */
export function workRate(p: Townsperson, morale = 100, law = 1): number {
  if (p.sick) return 0;
  return law * (p.missed > 0 ? upkeep.hungryWork : 1) * (morale < moraleData.low.below ? moraleData.low.work : 1);
}

/** Whether this person is standing at today's work spot, working. */
export const atWork = (p: Townsperson): boolean => p.task === 'work' && p.job !== null && p.x === p.job[0] && p.y === p.job[1];

/** How many townsfolk the camp has (the dead and those who left are gone from `people`). */
export const headcount = (town: Town): number => town.people.length;
