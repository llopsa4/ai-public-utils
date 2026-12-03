// Meals and night heat at Ray's hut (DESIGN §28 *Food*, *Winter*). Everyone eats at dawn and dusk from the shared
// stock; a staffed cookhouse makes the food go further. When it runs short the townsfolk eat first and the named last;
// the unfed are hungry (they work at half speed) until a later meal. At dusk each occupied home burns wood, more on
// colder nights, then the fire pits; a home left unheated leaves its sleepers cold. What hunger and cold do to morale
// and health comes with H9. Pure TypeScript, no Phaser. Numbers in `data/upkeep.json`.
import data from '../data/upkeep.json';
import { type Builder, typeOf } from './build';
import { temperatureAt } from './clock';
import { type Difficulty, tuning } from './difficulty';
import { lawFood } from './laws';
import { amount, spend } from './stock';

/** A named survivor's share of the upkeep (townsfolk keep theirs on the Townsperson). */
export interface Upkept {
  missed: number;
  cold: boolean;
}

/** What the last meal or night did, for the scene's note. */
export interface UpkeepReport {
  tick: number;
  kind: 'dawn' | 'dusk';
  fed: number;
  cooked: number;
  hungry: number;
  food: number;
  /** Dusk only: wood burned, and homes and fire pits left without. */
  wood: number;
  coldHomes: number;
  pitsOut: number;
}

export interface Keeper extends Builder {
  upkeep: { named: Record<string, Upkept>; last: UpkeepReport | null };
  /** The level, read live (DESIGN §28 *Difficulty*): the food a meal costs and the wood a home burns. */
  difficulty?: Difficulty;
  survivors: (Builder['survivors'][number] & { id: string })[];
}

export function createUpkeep(ids: readonly string[]): Keeper['upkeep'] {
  return { named: Object.fromEntries(ids.map((id) => [id, { missed: 0, cold: false }])), last: null };
}

/** How many a meal can cook for: each staffed cookhouse's workers times `serves`. */
export function cookFor(s: Builder): number {
  let n = 0;
  for (const b of s.camp.buildings) if (b.done && typeOf(b).serves) n += b.workers.length * typeOf(b).serves!;
  return n;
}

/** The food `k` eaters need when up to `cook` of them get a cooked meal; `scale` is the level's food per person. */
export function mealCost(k: number, cook: number, scale = 1): number {
  const cooked = Math.min(k, cook);
  const per = data.perMeal * scale;
  return Math.ceil(cooked * data.cookedCost * per - 1e-9) + Math.ceil((k - cooked) * per - 1e-9);
}

/** Everyone who eats, townsfolk first; a newcomer waiting apart (Bite check) is not fed. */
function eaters(s: Keeper, tick = -1): Upkept[] {
  return [...s.town.people.filter((p) => tick < 0 || tick >= p.waitUntil), ...s.survivors.map((u) => s.upkeep.named[u.id] ?? (s.upkeep.named[u.id] = { missed: 0, cold: false }))];
}

/** A meal: feeds as many as the food allows, cooked first, and marks the rest hungry. */
export function serveMeal(s: Keeper, kind: 'dawn' | 'dusk', tick: number): UpkeepReport {
  const all = eaters(s, tick);
  const cook = cookFor(s);
  const scale = tuning(s.difficulty).hut.food * lawFood(s);
  let k = all.length;
  while (k > 0 && mealCost(k, cook, scale) > amount(s, 'food')) k--;
  const food = mealCost(k, cook, scale);
  spend(s, 'food', food);
  all.forEach((p, i) => (p.missed = i < k ? 0 : p.missed + 1));
  const report: UpkeepReport = { tick, kind, fed: k, cooked: Math.min(k, cook), hungry: all.length - k, food, wood: 0, coldHomes: 0, pitsOut: 0 };
  s.upkeep.last = report;
  return report;
}

/** The wood one occupied home burns on the night that starts at `tick`. */
export function homeBurn(tick: number, scale = 1): number {
  const below = Math.max(0, -temperatureAt(tick));
  return Math.max(1, Math.round((data.heat.perHome + Math.floor(below / data.heat.colderEvery)) * scale));
}

/** Dusk: each occupied home burns wood (Ray's hut first, where the named and the homeless sleep), then the fire pits. */
export function heatNight(s: Keeper, tick: number): Pick<UpkeepReport, 'wood' | 'coldHomes' | 'pitsOut'> {
  const per = homeBurn(tick, tuning(s.difficulty).hut.wood);
  const homes = [null, ...s.camp.buildings.filter((b) => b.done && typeOf(b).houses).map((b) => b.id)];
  let wood = 0;
  let coldHomes = 0;
  for (const home of homes) {
    const sleepers = s.town.people.filter((p) => p.housedIn === home);
    const named = home === null ? Object.values(s.upkeep.named) : [];
    if (sleepers.length + named.length === 0) continue;
    const warm = spend(s, 'wood', per);
    if (warm) wood += per;
    else coldHomes++;
    for (const p of [...sleepers, ...named]) p.cold = !warm;
  }
  let pitsOut = 0;
  for (const b of s.camp.buildings) {
    const burn = b.done ? typeOf(b).burns : undefined;
    if (!burn) continue;
    b.lit = spend(s, 'wood', burn);
    if (b.lit) wood += burn;
    else pitsOut++;
  }
  return { wood, coldHomes, pitsOut };
}

/** Dawn and dusk: the meal, and at dusk the night's wood. Returns the report (also kept as `upkeep.last`). */
export function upkeepAt(s: Keeper, kind: 'dawn' | 'dusk', tick: number): UpkeepReport {
  const r = serveMeal(s, kind, tick);
  if (kind === 'dusk') Object.assign(r, heatNight(s, tick));
  else for (const b of s.camp.buildings) b.lit = false;
  return r;
}

/** Whether anyone in the camp is hungry right now. */
export const hungryCount = (s: Keeper): number => eaters(s).filter((p) => p.missed > 0).length;
