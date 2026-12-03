// Ray's hut, the main camp from day 16 (DESIGN §28): the five named survivors and the townsfolk on the 128 x 128 camp
// map, with no enemies yet, what they build (sim/build.ts), make (sim/produce.ts), eat and burn (sim/upkeep.ts), and
// the morale, cold and sickness that follow (sim/morale.ts), and the roamers, wave nights, guards and wounds
// (sim/defense.ts) and the raiders events bring (sim/raid.ts), the Bitten and newcomers (sim/bitten.ts), the signed laws (sim/laws.ts, sim/lawDays.ts), with the
// guided first days (sim/guide.ts) and the daily events (sim/events.ts), which hold the camp still until answered.
// Pure TypeScript, no Phaser.
import buildings from '../data/buildings.json';
import hut from '../data/hut.json';
import { unlockGun } from './abilities';
import { type BaseState, cloneBase, hungerTicks, stepBase } from './base';
import { stepBitten } from './bitten';
import { type Camp, TYPES, createCamp, stepBuild } from './build';
import { playEnds, turnAt } from './clock';
import { type Defense, createDefense, dawnDefense, onWatch, stepDefense } from './defense';
import { type Difficulty, isDifficulty } from './difficulty';
import { WATER } from './grid';
import { GUIDE_STEPS, advanceGuide } from './guide';
import { dawnLaws, duskLaws } from './lawDays';
import { type Laws, createLaws, lawEarly, restoreLaws } from './laws';
import { type Incidents, createIncidents, restoreIncidents, stepIncidents } from './events';
import { type MissionSpec, createMission } from './mission';
import type { Pt } from './path';
import { type Care, afterMeal, atDawn, createCare, stepCare } from './morale';
import { stepProduce } from './produce';
import { stepRaid } from './raid';
import { type Amounts, type Stock, startDay } from './stock';
import { type Town, type TownSpec, createTown, stepTown } from './town';
import { type Keeper, createUpkeep, upkeepAt } from './upkeep';

/** The hut map as the game reads it (`src/data/hut.json`, made by `scripts/hut-map.mjs`). */
export const HUT_SPEC = hut as unknown as MissionSpec & {
  roof: { x: number; y: number; w: number; h: number };
  stock: { food: number; wood: number; medicine: number };
  caps: Amounts;
  morale: number;
  townsfolk: TownSpec[];
  shelters: Pt[];
  clearing: { x: number; y: number; w: number; h: number };
};

/**
 * The hut's state: a Base state with the hut's stores, the morale meter and its dawn reports (`care`), the townsfolk,
 * the camp, the pooled arrows the workshop makes and the meals and heat (`upkeep`).
 */
export type HutState = BaseState & { stock: Stock; morale: number; care: Care; town: Town; camp: Camp; arrows: number; upkeep: Keeper['upkeep']; defense: Defense; guide: number; laws: Laws; incidents: Incidents };

export const isHut = (s: BaseState): s is HutState => 'stock' in s;

/**
 * The camp on the morning of day 16. `from` is what the survivors carry from Base 2: the scrap, the ammo and the food
 * hidden since Mission 1, which joins the hut's own stock (DESIGN §28 *Resources*). `quiet` leaves out the roamers and
 * the waves (tests of the other rules).
 */
export function createHut(from?: { food?: number; scrap?: number; ammo?: number; difficulty?: Difficulty; quiet?: boolean }): HutState {
  const difficulty = from?.difficulty ?? 'normal';
  const mission = createMission({ seed: HUT_SPEC.seed, map: HUT_SPEC.map, survivors: HUT_SPEC.survivors, enemies: [], bond: false, ammo: from?.ammo ?? 0, difficulty });
  const none: Amounts = { food: 0, wood: 0, scrap: 0, ammo: 0, medicine: 0 };
  const s: HutState = {
    ...mission,
    foodOn: false, // the §12 timers, Cook, Eat and Give are not used at the hut (DESIGN §28 *Food*)
    food: HUT_SPEC.stock.food + (from?.food ?? 0),
    stock: { wood: HUT_SPEC.stock.wood, medicine: HUT_SPEC.stock.medicine, caps: { ...HUT_SPEC.caps }, morning: none },
    morale: HUT_SPEC.morale,
    care: createCare(HUT_SPEC.morale),
    town: createTown(HUT_SPEC.townsfolk, HUT_SPEC.shelters),
    camp: createCamp(campArea(), [HUT_SPEC.roof]),
    arrows: 0,
    guide: 0,
    laws: createLaws(),
    incidents: createIncidents(),
    upkeep: createUpkeep(mission.survivors.map((u) => u.id)),
    defense: createDefense(from?.quiet ?? false),
    downOk: true, // no named survivor ever dies here: at 0 HP they are badly wounded (DESIGN §28 *Wounds and death*)
    scrap: from?.scrap ?? 0,
    barricades: [],
    openings: [],
    stove: { x: -1, y: -1 },
    traps: [],
    hunger: {},
    said: [],
    calm: true, // the Base's own roamers and herd stay off: the hut's are in sim/defense.ts
    roamersSpawned: 0,
    layout: 0,
    herd: { from: 'north', warned: false, spawned: 0 },
    events: [],
  };
  for (const u of s.survivors) s.hunger[u.id] = { left: hungerTicks(s), meal: false, warned: false, starveIn: 0 };
  unlockGun(s, 'fighter');
  startDay(s);
  return s;
}

const isObject = (v: unknown): v is Record<string, unknown> => typeof v === 'object' && v !== null && !Array.isArray(v);
const finite = (v: unknown): v is number => typeof v === 'number' && Number.isFinite(v);

/** Every field of a fresh hut's object is there with the same type (one that starts null may hold anything). */
function sameShape(r: unknown, t: unknown): boolean {
  if (!isObject(r) || !isObject(t)) return false;
  return Object.entries(t).every(([k, want]) => want === null || want === undefined || (r[k] !== null && typeof r[k] === typeof want && Array.isArray(r[k]) === Array.isArray(want)));
}

/**
 * A saved hut back into a state (the dawn save, or save and quit; DESIGN §28 *Saves*), or null when it is missing or
 * does not fit this build's hut (damage, an edited slot, changed data). A bad one is only ignored: the save stays.
 */
export function restoreHut(raw: unknown): HutState | null {
  if (!isObject(raw)) return null;
  const town = isObject(raw.town) && Array.isArray(raw.town.people) ? raw.town.people : [];
  for (const p of town) if (isObject(p) && p.bitten === undefined) p.bitten = null; // a save from before bites (H16)
  for (const p of town) if (isObject(p) && p.waitUntil === undefined) p.waitUntil = 0; // from before Bite check (H17)
  if (isObject(raw.defense) && raw.defense.raid === undefined) Object.assign(raw.defense, { raid: null, raids: 0 }); // from before raids (H20)
  const laws = restoreLaws(raw.laws);
  if (!laws) return null;
  raw.laws = laws;
  const incidents = restoreIncidents(raw.incidents);
  if (!incidents) return null;
  raw.incidents = incidents;
  const t = createHut() as unknown as Record<string, unknown>;
  if (!sameShape(raw, t)) return null;
  if (!['stock', 'care', 'town', 'camp', 'upkeep', 'defense', 'herd', 'rng', 'grid'].every((k) => sameShape(raw[k], t[k]))) return null;
  const s = raw as unknown as HutState;
  if (s.status !== 'playing' || !Number.isInteger(s.tick) || s.tick < 0 || !finite(s.rng.s) || !isDifficulty(s.difficulty)) return null;
  if (!Number.isInteger(s.guide) || s.guide < 0 || s.guide > GUIDE_STEPS.length) return null;
  const size = (t.grid as HutState['grid']).size;
  if (s.grid.size !== size || s.grid.tiles.length !== size * size || !s.grid.tiles.every((k) => Number.isInteger(k) && k >= 0 && k <= WATER)) return null;
  const named = t.survivors as HutState['survivors'];
  if (s.survivors.length !== named.length || !s.survivors.every((u, i) => u?.id === named[i]!.id && finite(u.x) && finite(u.y) && finite(u.hp))) return null;
  if (!s.camp.buildings.every((b) => b && TYPES[b.type] && finite(b.x) && finite(b.y))) return null;
  if (!s.town.people.every((p) => p && typeof p.id === 'string' && finite(p.x) && finite(p.y) && Array.isArray(p.path))) return null;
  if (!s.enemies.every((e) => e && typeof e.id === 'string' && finite(e.x) && finite(e.y) && finite(e.hp) && Array.isArray(e.path))) return null;
  return cloneBase(s) as HutState;
}

/** The buildable area on day 16: a circle in the middle of the clearing (DESIGN §28 *Buildings*). */
function campArea(): Camp['area'] {
  const c = HUT_SPEC.clearing;
  return { x: c.x + (c.w - 1) / 2, y: c.y + (c.h - 1) / 2, r: buildings.area.radius };
}

/**
 * One sim tick at the hut: the Base tick, building, beds for the sick, production, the townsfolk, then the threats and
 * the defense; each dawn the trends start again, the arrows are gathered and wounds tended, the night's cold, sickness
 * and leaving are settled and everyone eats; each dusk everyone eats and the homes and fires burn the night's wood.
 * Morale follows each of these; at 0, or with everyone down at once, the hut is lost.
 */
export function stepHut(s: BaseState): void {
  if (isHut(s) && s.incidents.open) return; // an event waits for a choice: the camp stands still (DESIGN §28 *Events*)
  const was = s.tick;
  stepBase(s);
  if (!isHut(s) || s.tick === was) return;
  stepBuild(s);
  stepCare(s);
  stepProduce(s, HUT_SPEC.caps);
  stepTown(s.grid, s.town, s.enemies, s.tick, onWatch(s), lawEarly(s));
  stepDefense(s);
  stepRaid(s);
  stepBitten(s);
  advanceGuide(s);
  stepIncidents(s);
  const turn = turnAt(s.tick);
  if (playEnds(s.tick)) s.events.push({ tick: s.tick, kind: 'hutEnd' });
  if (turn === 'dawn') {
    startDay(s);
    dawnDefense(s);
    atDawn(s, s.tick);
    if (s.status === 'playing') dawnLaws(s);
    s.care.morning = s.morale;
  }
  if (turn && s.status === 'playing') afterMeal(s, upkeepAt(s, turn, s.tick));
  if (turn === 'dusk' && s.status === 'playing') duskLaws(s);
}
