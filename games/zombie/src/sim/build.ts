// Building at Ray's hut (DESIGN §28 *Buildings*, *Builders*): sites placed on the grid inside the buildable area,
// their materials reserved at once; townsfolk set as builders walk to the oldest site and build it (more builders,
// faster); finished buildings take workers, upgrade or come down for part of their cost. Housing gives the townsfolk
// homes. What buildings make is in sim/produce.ts. Walls and gates are low palisades zombies chew (the Base's
// barricades); guards, gates shutting and repairs are in sim/defense.ts. Pure TypeScript, no Phaser.
import data from '../data/buildings.json';
import { BUSH, COVER, FLOOR, type Grid, WALL, getTile, inBounds, isBlocked, setTile } from './grid';
import type { Incidents } from './events';
import { type Laws, lawWork } from './laws';
import { BUILDERS, leadBonus, removeLead } from './leads';
import type { SurvivorKind } from './mission';
import { type Pt, nearestFree } from './path';
import { type Stocked, amount, gain, spend } from './stock';
import { TICK_HZ } from './time';
import { type Town, type Townsperson, atWork, workRate } from './town';
import type { Trap, TrapKind } from './traps';

export interface BuildingType {
  name: string;
  category: string;
  size: number;
  cost: { wood?: number; scrap?: number };
  work: number;
  workers: number;
  houses?: number;
  flat?: boolean;
  line?: boolean;
  trap?: TrapKind;
  upgrade?: string;
  /** Reached only by upgrading: not in the Build menu. */
  upgradeOnly?: boolean;
  /** What one worker at the building adds every `everySec` seconds of work (sim/produce.ts). */
  makes?: Partial<Record<'food' | 'wood' | 'arrows', number>>;
  /** What each `makes` takes from the stock. */
  uses?: { wood?: number };
  everySec?: number;
  /** Wood cut per tree felled (woodcutters). */
  fells?: number;
  /** People a cookhouse worker cooks for at each meal. */
  serves?: number;
  /** What a storehouse adds to the caps. */
  caps?: Partial<Record<'food' | 'wood' | 'scrap' | 'ammo' | 'medicine', number>>;
  /** Wood a fire pit burns each night. */
  burns?: number;
  /** Sick people an infirmary beds while staffed (sim/morale.ts). */
  beds?: number;
  /** A palisade (wall, gate): blocks walking, not sight, and zombies chew its `hp` down (sim/defense.ts). */
  hp?: number;
  /** A gate: open ground by day, shut from dusk to dawn. */
  shuts?: boolean;
}

export const TYPES = data.types as unknown as Record<string, BuildingType>;
export const CATEGORIES: readonly string[] = data.categories;

/** A site or a finished building. `x`, `y` is the footprint's top (smallest) corner. */
export interface Building {
  id: string;
  type: string;
  x: number;
  y: number;
  done: boolean;
  /** Builder-ticks put in, toward `work` seconds (the site, or the upgrade under way). */
  progress: number;
  /** An Upgrade being built: the type it becomes. The building keeps working meanwhile. */
  upgrading: string | null;
  /** Ids of the townsfolk who work here (H8 gives them output). */
  workers: string[];
  /** The order sites and upgrades were asked for: builders take the oldest first. */
  queued: number;
  /** Worker-ticks toward the next `makes` (sim/produce.ts). */
  output: number;
  /** What was paid for the site or building, and for the upgrade under way (a lead builder makes them cheaper). */
  paid: Cost;
  upgradePaid?: Cost;
  /** A fire pit lit tonight (sim/upkeep.ts). */
  lit?: boolean;
  /** A gate shut for the night (sim/defense.ts). */
  shut?: boolean;
}

export interface Cost {
  wood: number;
  scrap: number;
}

export interface Camp {
  buildings: Building[];
  /** Who leads what: survivor id to a building's id or the builders (sim/leads.ts). */
  leads: Record<string, string>;
  /** Ids of the townsfolk who build. */
  builders: string[];
  /** Ids of the townsfolk who stand guard on the walls (sim/defense.ts). */
  guards: string[];
  /** The buildable area: a circle of tiles that grows as the woodcutters fell trees (sim/produce.ts). */
  area: { x: number; y: number; r: number };
  /** Trees felled, in order (the scene takes their sprites away). */
  felled: Pt[];
  /** Wood cut toward the next tree felled. */
  cut: number;
  /** No building on these tiles (Ray's hut). */
  keepOut: { x: number; y: number; w: number; h: number }[];
  nextId: number;
  nextQueue: number;
}

/** What a camp needs: the grid, the stock, the townsfolk, the traps and the named (to move them off a new building). */
export interface Builder extends Stocked {
  grid: Grid;
  town: Town;
  camp: Camp;
  traps: Trap[];
  survivors: { id: string; kind: SurvivorKind; x: number; y: number; hp: number }[];
  /** The Base's barricades: a finished wall or shut gate is one, so zombies chew it (sim/base.ts). */
  barricades?: { x: number; y: number; hp: number }[];
  /** The camp's morale (sim/morale.ts): low morale slows the work. */
  morale?: number;
  /** The signed laws (sim/laws.ts); a bare camp in tests has none. */
  laws?: Laws;
  /** The hut's events (sim/events.ts): a choice may slow a building type for some days. */
  incidents?: Incidents;
}

export type PlaceCheck = 'ok' | 'outside' | 'blocked' | 'wood' | 'scrap';

const ticks = (secs: number): number => Math.round(secs * TICK_HZ);
export const typeOf = (b: Building): BuildingType => TYPES[b.type]!;
const key = (x: number, y: number): string => `${x},${y}`;

export function createCamp(area: Camp['area'], keepOut: Camp['keepOut']): Camp {
  return { buildings: [], leads: {}, builders: [], guards: [], area, keepOut, felled: [], cut: 0, nextId: 1, nextQueue: 1 };
}

/** Every tile of a footprint of side `size` at (x, y). */
export function footprint(x: number, y: number, size: number): Pt[] {
  const out: Pt[] = [];
  for (let dy = 0; dy < size; dy++) for (let dx = 0; dx < size; dx++) out.push([x + dx, y + dy]);
  return out;
}

export const tilesOf = (b: Building): Pt[] => footprint(b.x, b.y, typeOf(b).size);

/** The building or site on a tile, if any. */
export function buildingAt(camp: Camp, x: number, y: number): Building | undefined {
  return camp.buildings.find((b) => {
    const n = typeOf(b).size;
    return x >= b.x && x < b.x + n && y >= b.y && y < b.y + n;
  });
}

/** Ground a building may stand on: open floor or a bush (cleared when it is built). */
const open = (g: Grid, x: number, y: number): boolean => getTile(g, x, y) === FLOOR || getTile(g, x, y) === BUSH;

export const inArea = (camp: Camp, x: number, y: number): boolean => Math.hypot(x - camp.area.x, y - camp.area.y) <= camp.area.r;

/** The menu's entries for a category: every type you can place directly, in data order. */
export function menuOf(category: string): string[] {
  return Object.entries(TYPES)
    .filter(([, t]) => t.category === category && !t.upgradeOnly)
    .map(([id]) => id);
}

/** What a `type` costs now: less while a lead builder is in camp, rounded up. */
export function costOf(s: Builder, type: string): Cost {
  const c = TYPES[type]!.cost;
  const k = leadBonus(s, BUILDERS)?.cost ?? 1;
  const cut = (n = 0): number => Math.max(0, Math.ceil(n * k - 1e-9));
  return { wood: cut(c.wood), scrap: cut(c.scrap) };
}

export function affordable(s: Stocked, cost: BuildingType['cost']): 'ok' | 'wood' | 'scrap' {
  if (amount(s, 'wood') < (cost.wood ?? 0)) return 'wood';
  if (amount(s, 'scrap') < (cost.scrap ?? 0)) return 'scrap';
  return 'ok';
}

/** Whether a `type` can go with its top corner on (x, y), and if not, why. */
export function canPlace(s: Builder, type: string, x: number, y: number): PlaceCheck {
  const t = TYPES[type]!;
  const tiles = footprint(x, y, t.size);
  if (tiles.some(([tx, ty]) => !inBounds(s.grid, tx, ty) || !inArea(s.camp, tx, ty))) return 'outside';
  const out = s.camp.keepOut.some((k) => tiles.some(([tx, ty]) => tx >= k.x && tx < k.x + k.w && ty >= k.y && ty < k.y + k.h));
  if (out || tiles.some(([tx, ty]) => !open(s.grid, tx, ty) || buildingAt(s.camp, tx, ty))) return 'blocked';
  if (ring(s, x, y, t.size).length === 0) return 'blocked';
  return affordable(s, costOf(s, type));
}

/** Places a site and reserves its materials. Returns the new site's id, or why not. */
export function placeSite(s: Builder, type: string, x: number, y: number): string | Exclude<PlaceCheck, 'ok'> {
  const why = canPlace(s, type, x, y);
  if (why !== 'ok') return why;
  const paid = costOf(s, type);
  spend(s, 'wood', paid.wood);
  spend(s, 'scrap', paid.scrap);
  const b: Building = { id: `b${s.camp.nextId++}`, type, x, y, done: false, progress: 0, upgrading: null, workers: [], queued: s.camp.nextQueue++, output: 0, paid };
  s.camp.buildings.push(b);
  return b.id;
}

/** Starts the Upgrade of a finished building, reserving the new type's cost. */
export function startUpgrade(s: Builder, id: string): 'ok' | 'none' | 'wood' | 'scrap' {
  const b = s.camp.buildings.find((x) => x.id === id);
  const to = b?.done && !b.upgrading ? typeOf(b).upgrade : undefined;
  if (!b || !to) return 'none';
  const cost = costOf(s, to);
  const why = affordable(s, cost);
  if (why !== 'ok') return why;
  spend(s, 'wood', cost.wood);
  spend(s, 'scrap', cost.scrap);
  b.upgradePaid = cost;
  b.upgrading = to;
  b.progress = 0;
  b.queued = s.camp.nextQueue++;
  return 'ok';
}

const scaled = (cost: Cost, k: number): Cost => ({ wood: Math.floor(cost.wood * k), scrap: Math.floor(cost.scrap * k) });

/** What Demolish (or Cancel, on a site) gives back: all of a site's or an upgrade's cost, `refund` of a building's. */
export function refundOf(b: Building): Cost {
  const own = scaled(b.paid, b.done ? data.refund : 1);
  const up = b.upgrading ? b.upgradePaid! : { wood: 0, scrap: 0 };
  return { wood: own.wood + up.wood, scrap: own.scrap + up.scrap };
}

/** Takes a site or building down: materials back (up to the caps), its tiles open again, its workers idle. */
export function demolish(s: Builder, id: string): boolean {
  const i = s.camp.buildings.findIndex((x) => x.id === id);
  if (i < 0) return false;
  const b = s.camp.buildings[i]!;
  const back = refundOf(b);
  gain(s, 'wood', back.wood);
  gain(s, 'scrap', back.scrap);
  if (b.done) {
    const t = typeOf(b);
    for (const [x, y] of tilesOf(b)) {
      if (!t.flat || b.shut) setTile(s.grid, x, y, FLOOR);
      if (t.hp && s.barricades) s.barricades = s.barricades.filter((w) => w.x !== x || w.y !== y);
      const trap = t.trap ? s.traps.findIndex((tr) => tr.x === x && tr.y === y) : -1;
      if (trap >= 0) s.traps.splice(trap, 1);
    }
  }
  s.camp.buildings.splice(i, 1);
  removeLead(s, id);
  for (const p of s.town.people) if (p.post === id) p.post = null;
  return true;
}

// ---- Who works where ----

/** The townsfolk free for a post: no post and not sick (the sick keep a post they had, and go back to it when well). */
const idle = (town: Town): Townsperson[] => town.people.filter((p) => p.post === null && !p.sick);
export const idleCount = (town: Town): number => idle(town).length;

/** Sets how many townsfolk hold a camp-wide post (`ids`, as `post`), taking idle people or sending the last taken back. */
function setPost(s: Builder, ids: string[], post: string, n: number): void {
  const want = Math.max(0, n);
  for (const p of idle(s.town)) {
    if (ids.length >= want) break;
    p.post = post;
    ids.push(p.id);
  }
  while (ids.length > want) {
    const id = ids.pop()!;
    const p = s.town.people.find((q) => q.id === id);
    if (p) p.post = null;
  }
}

/** Sets how many townsfolk build, taking idle people or sending the last ones taken back to idle. */
export const setBuilders = (s: Builder, n: number): void => setPost(s, s.camp.builders, 'builder', n);

/** Sets how many townsfolk stand guard on the walls (sim/defense.ts places them), the same way. */
export const setGuards = (s: Builder, n: number): void => setPost(s, s.camp.guards, 'guard', n);

/** Sets a finished building's workers (0 to its `workers`), the same way. */
export function setWorkers(s: Builder, id: string, n: number): void {
  const b = s.camp.buildings.find((x) => x.id === id);
  if (!b || !b.done) return;
  const want = Math.max(0, Math.min(n, typeOf(b).workers));
  for (const p of idle(s.town)) {
    if (b.workers.length >= want) break;
    p.post = b.id;
    b.workers.push(p.id);
  }
  while (b.workers.length > want) {
    const pid = b.workers.pop()!;
    const p = s.town.people.find((q) => q.id === pid);
    if (p) p.post = null;
  }
}

/**
 * The open tiles round a footprint where people stand to build or work, front (south and east, toward the camera)
 * first. A tile inside another building or site is left out.
 */
function ring(s: Pick<Builder, 'grid' | 'camp'>, x: number, y: number, size: number): Pt[] {
  const out: Pt[] = [];
  const add = (tx: number, ty: number): void => {
    if (inBounds(s.grid, tx, ty) && !isBlocked(s.grid, tx, ty) && !buildingAt(s.camp, tx, ty)) out.push([tx, ty]);
  };
  for (let d = 0; d < size; d++) add(x + d, y + size); // south side
  for (let d = 0; d < size; d++) add(x + size, y + d); // east side
  for (let d = 0; d < size; d++) add(x + d, y - 1); // north side
  for (let d = 0; d < size; d++) add(x - 1, y + d); // west side
  return out;
}

/** Where the n-th person working on or in `b` stands; null when nowhere round it is open. */
export function standAt(s: Pick<Builder, 'grid' | 'camp'>, b: Building, n: number): Pt | null {
  const r = ring(s, b.x, b.y, typeOf(b).size);
  return r.length === 0 ? null : r[n % r.length]!;
}

/** The site or upgrade the builders work on: the oldest asked for. */
export function currentJob(camp: Camp): Building | undefined {
  let best: Building | undefined;
  for (const b of camp.buildings) if ((!b.done || b.upgrading) && (!best || b.queued < best.queued)) best = b;
  return best;
}

/** The type a site or upgrade is turning into, and how far along it is (0 to 1). */
export function jobProgress(b: Building): { type: string; frac: number } {
  const type = b.done ? b.upgrading! : b.type;
  return { type, frac: Math.min(1, b.progress / ticks(TYPES[type]!.work)) };
}

/** Homes: each housing building sleeps `houses`; people keep their bed; the rest sleep in Ray's hut. */
function house(s: Builder): void {
  const homes = s.camp.buildings.filter((b) => b.done && typeOf(b).houses);
  const beds = new Map(homes.map((b) => [b.id, typeOf(b).houses!]));
  for (const p of s.town.people) {
    if (p.housedIn && beds.has(p.housedIn)) beds.set(p.housedIn, beds.get(p.housedIn)! - 1);
    else p.housedIn = null;
  }
  for (const p of s.town.people) {
    if (p.housedIn) continue;
    const b = homes.find((h) => beds.get(h.id)! > 0);
    if (!b) break;
    p.housedIn = b.id;
    beds.set(b.id, beds.get(b.id)! - 1);
  }
  for (const b of homes) {
    s.town.people.filter((p) => p.housedIn === b.id).forEach((p, i) => (p.home = standAt(s, b, i) ?? p.hutHome));
  }
  for (const p of s.town.people) if (!p.housedIn) p.home = p.hutHome;
}

/** Gives every townsperson the spot their post puts them at today: a site, a building, or none (home). */
function assign(s: Builder): void {
  const job = currentJob(s.camp);
  s.camp.builders.forEach((id, i) => {
    const p = s.town.people.find((q) => q.id === id);
    if (p) p.job = job ? standAt(s, job, i) : null;
  });
  for (const b of s.camp.buildings) {
    b.workers.forEach((id, i) => {
      const p = s.town.people.find((q) => q.id === id);
      if (p) p.job = b.done ? standAt(s, b, i) : null;
    });
  }
  for (const p of s.town.people) if (p.post === null) p.job = null;
}

/**
 * A finished footprint: solid buildings block their tiles (anyone standing there steps off), a wall is a palisade
 * zombies chew (a cover tile and a barricade), traps are laid.
 */
export function complete(s: Builder, b: Building): void {
  const t = typeOf(b);
  b.done = true;
  b.progress = 0;
  const tiles = tilesOf(b);
  const palisade = t.hp !== undefined && !t.flat;
  for (const [x, y] of tiles) {
    setTile(s.grid, x, y, t.flat ? FLOOR : palisade ? COVER : WALL);
    if (palisade) s.barricades?.push({ x, y, hp: t.hp! });
    if (t.trap) s.traps.push({ id: `t${s.traps.length + 1}`, kind: t.trap, x, y, armed: true, cooldown: 0 });
  }
  if (t.flat) return;
  const solid = new Set(tiles.map(([x, y]) => key(x, y)));
  for (const u of [...s.survivors, ...s.town.people]) {
    if (!solid.has(key(Math.round(u.x), Math.round(u.y)))) continue;
    const to = nearestFree(s.grid, [Math.round(u.x), Math.round(u.y)], new Set());
    if (!to) continue;
    u.x = to[0];
    u.y = to[1];
    if ('path' in u) (u as { path: Pt[] }).path = [];
  }
}

/** One sim tick of building: each builder standing at the current job adds a tick of work; homes and posts update. */
export function stepBuild(s: Builder): void {
  house(s);
  assign(s);
  const job = currentJob(s.camp);
  if (!job) return;
  let at = 0;
  for (const id of s.camp.builders) {
    const p = s.town.people.find((q) => q.id === id);
    if (p && atWork(p)) at += workRate(p, s.morale, lawWork(s));
  }
  if (at === 0) return;
  job.progress += at * (leadBonus(s, BUILDERS)?.work ?? 1);
  const { type } = jobProgress(job);
  if (job.progress < ticks(TYPES[type]!.work)) return;
  if (job.done) {
    // an upgrade keeps the footprint (data: same size, both solid): only the type changes
    job.type = job.upgrading!;
    job.paid = job.upgradePaid!;
    const hp = TYPES[job.type]!.hp;
    const wall = hp ? s.barricades?.find((w) => w.x === job.x && w.y === job.y) : undefined;
    if (wall) wall.hp = hp!;
    job.upgrading = null;
    job.progress = 0;
  } else complete(s, job);
}
