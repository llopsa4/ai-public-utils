// Ray's hut, the main camp from day 16 (DESIGN §28): the five named survivors and the townsfolk on the 128 x 128 camp
// map, with no enemies yet, what they build (sim/build.ts), make (sim/produce.ts), eat and burn (sim/upkeep.ts), and
// the morale, cold and sickness that follow (sim/morale.ts). Waves come in H11.
// Pure TypeScript, no Phaser.
import buildings from '../data/buildings.json';
import hut from '../data/hut.json';
import { unlockGun } from './abilities';
import { type BaseState, hungerTicks, stepBase } from './base';
import { type Camp, createCamp, stepBuild } from './build';
import { turnAt } from './clock';
import type { Difficulty } from './difficulty';
import { type MissionSpec, createMission } from './mission';
import type { Pt } from './path';
import { type Care, afterMeal, atDawn, createCare, stepCare } from './morale';
import { stepProduce } from './produce';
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
export type HutState = BaseState & { stock: Stock; morale: number; care: Care; town: Town; camp: Camp; arrows: number; upkeep: Keeper['upkeep'] };

export const isHut = (s: BaseState): s is HutState => 'stock' in s;

/**
 * The camp on the morning of day 16. `from` is what the survivors carry from Base 2: the scrap, the ammo and the food
 * hidden since Mission 1, which joins the hut's own stock (DESIGN §28 *Resources*).
 */
export function createHut(from?: { food?: number; scrap?: number; ammo?: number; difficulty?: Difficulty }): HutState {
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
    upkeep: createUpkeep(mission.survivors.map((u) => u.id)),
    scrap: from?.scrap ?? 0,
    barricades: [],
    openings: [],
    stove: { x: -1, y: -1 },
    traps: [],
    hunger: {},
    said: [],
    calm: true, // no roamers and no herd yet (H11)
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

/** The buildable area on day 16: a circle in the middle of the clearing (DESIGN §28 *Buildings*). */
function campArea(): Camp['area'] {
  const c = HUT_SPEC.clearing;
  return { x: c.x + (c.w - 1) / 2, y: c.y + (c.h - 1) / 2, r: buildings.area.radius };
}

/**
 * One sim tick at the hut: the Base tick, building, beds for the sick, production, the townsfolk; each dawn the trends
 * start again, the night's cold, sickness and leaving are settled and everyone eats; each dusk everyone eats and the
 * homes and fires burn the night's wood. Morale follows each of these; at 0 the hut is lost.
 */
export function stepHut(s: BaseState): void {
  const was = s.tick;
  stepBase(s);
  if (!isHut(s) || s.tick === was) return;
  stepBuild(s);
  stepCare(s);
  stepProduce(s, HUT_SPEC.caps);
  stepTown(s.grid, s.town, s.enemies, s.tick);
  const turn = turnAt(s.tick);
  if (turn === 'dawn') {
    startDay(s);
    atDawn(s, s.tick);
    s.care.morning = s.morale;
  }
  if (turn && s.status === 'playing') afterMeal(s, upkeepAt(s, turn, s.tick));
}
