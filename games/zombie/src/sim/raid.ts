// Raiders at Ray's hut (DESIGN §28 *Events*, PLAN H20): only events bring them. *Chase them off* the Raider scouts puts
// the two scouts at the camp's edge for the named to fight: hurt one and they run; left alone they slip away and the
// raid comes after all. *Drive them off* the raid that follows lets the gang in from one edge, making for the stores;
// a raider who reaches them takes a load and walks back out with it, unless killed on the way (the load is dropped
// back). The guards and the named fight them; the raid is over when every raider is down or gone. The raiders' own
// moves (shooting, breaking through walls) are the Base's (sim/ai.ts, sim/base.ts); this file gives each the spot it
// makes for. Pure TypeScript, no Phaser. Numbers in `data/raid.json`.
import data from '../data/raid.json';
import { HERD_EDGES, type HerdEdge, addRaider } from './base';
import { dayOf } from './clock';
import { INWARD, campReach, edgeTile, takenTiles } from './defense';
import type { HutState } from './hut';
import { type Pt, nearestFree } from './path';
import { rngInt } from './rng';
import { type Resource, RESOURCES, amount, gain, spend } from './stock';
import { TICK_HZ } from './time';
import { dist } from './vision';

export type Load = Partial<Record<Resource, number>>;

export interface Raider {
  id: string;
  /** What it carries off. */
  load: Load;
  /** The tick it reached the stores, while it stands there taking. */
  since: number | null;
  /** On its way out. */
  leaving: boolean;
  /** Off the map with its load. */
  gone: boolean;
}

export interface Raid {
  kind: 'scouts' | 'raid';
  from: HerdEdge;
  /** The tile on the edge they leave by. */
  exit: Pt;
  /** The tick it started (scouts slip away `staySec` later). */
  start: number;
  raiders: Raider[];
  /** What the raiders got away with. */
  took: Load;
  /** Scouts: hurt or killed, the rest run; untouched and gone, the raid follows. */
  chased: boolean;
  over: boolean;
}

const secs = (n: number): number => Math.round(n * TICK_HZ);
const enemy = (s: HutState, id: string): HutState['enemies'][number] | undefined => s.enemies.find((e) => e.id === id);

/** A raid that is still on. */
export const raidOn = (s: HutState): Raid | null => (s.defense.raid && !s.defense.raid.over ? s.defense.raid : null);

/** Raiders still in play (alive, not gone). */
export const raidersLeft = (s: HutState): number => raidOn(s)?.raiders.filter((r) => !r.gone && (enemy(s, r.id)?.hp ?? 0) > 0).length ?? 0;

/** Where the stores are for a raider at `from`: the nearest finished storehouse, else Ray's hut. */
function storesFor(s: HutState, from: Pt): Pt {
  const spots: Pt[] = s.camp.buildings.filter((b) => b.done && b.type === 'storehouse').map((b) => [b.x, b.y]);
  if (s.town.shelters[0]) spots.push(s.town.shelters[0]);
  const near = spots.sort((p, q) => dist(p[0], p[1], from[0], from[1]) - dist(q[0], q[1], from[0], from[1]))[0];
  return (near && nearestFree(s.grid, near, new Set())) ?? [Math.round(s.camp.area.x), Math.round(s.camp.area.y)];
}

/** `count` free tiles on `side` near `along`, `spacing` apart, that reach the camp. */
function edgeTiles(s: HutState, side: HerdEdge, along: number, count: number): Pt[] {
  const reach = campReach(s);
  const taken = takenTiles(s);
  const n = s.grid.size;
  const out: Pt[] = [];
  for (let i = 0; out.length < count && i < count * 4; i++) {
    const a = Math.min(n - 1 - data.raid.inset, Math.max(data.raid.inset, along + (i % 2 === 1 ? 1 : -1) * Math.ceil(i / 2) * data.raid.spacing));
    const p = edgeTile(s, reach, side, a, taken);
    if (!p) continue;
    taken.add(p[1] * n + p[0]);
    out.push(p);
  }
  return out;
}

/** The scouts' spots: just beyond the buildable area's edge toward `side`, reachable from the camp. */
function scoutTiles(s: HutState, side: HerdEdge, count: number): Pt[] {
  const c = s.camp.area;
  const [ix, iy] = INWARD[side];
  const r = c.r + data.scouts.distance;
  const reach = campReach(s);
  const taken = takenTiles(s);
  const out: Pt[] = [];
  for (let i = 0; out.length < count && i < count * 4; i++) {
    const side2 = (i % 2 === 1 ? 1 : -1) * Math.ceil(i / 2) * 2; // spread across the way in
    const want: Pt = [Math.round(c.x - ix * r + iy * side2), Math.round(c.y - iy * r + ix * side2)];
    const p = nearestFree(s.grid, want, taken);
    if (!p || reach[p[1] * s.grid.size + p[0]] !== 1) continue;
    taken.add(p[1] * s.grid.size + p[0]);
    out.push(p);
  }
  return out;
}

/**
 * An event's raiders come: `scouts` at the camp's edge, or a `raid` of `count` from an edge, making for the stores.
 * A raid on while another comes is replaced (only events start them, one a day).
 */
export function startRaid(s: HutState, kind: Raid['kind'], count: number): void {
  const from = HERD_EDGES[rngInt(s.rng, 0, HERD_EDGES.length - 1)]!;
  const along = from === 'north' || from === 'south' ? s.camp.area.x : s.camp.area.y;
  const tiles = kind === 'scouts' ? scoutTiles(s, from, count) : edgeTiles(s, from, along, count);
  const exit = (kind === 'scouts' ? edgeTiles(s, from, along, 1)[0] : tiles[0]) ?? [Math.round(s.camp.area.x), Math.round(s.camp.area.y)];
  const n = ++s.defense.raids;
  const raid: Raid = { kind, from, exit, start: s.tick, raiders: [], took: {}, chased: false, over: false };
  tiles.forEach(([x, y], i) => {
    const id = `x${n}-${i + 1}`; // not r… (roamers) or h… (herd)
    addRaider(s, x, y, INWARD[from], id);
    enemy(s, id)!.ai.aim = kind === 'scouts' ? [x, y] : storesFor(s, [x, y]);
    raid.raiders.push({ id, load: {}, since: null, leaving: false, gone: false });
  });
  s.defense.raid = raid;
  s.events.push({ tick: s.tick, kind: 'raidArrives' });
}

/** A raider at the stores takes its load from what is there. */
function take(s: HutState, raid: Raid, r: Raider): void {
  for (const k of RESOURCES) {
    const n = Math.min((data.raid.carry as Load)[k] ?? 0, amount(s, k));
    if (n <= 0 || !spend(s, k, n)) continue;
    r.load[k] = n;
    raid.took[k] = (raid.took[k] ?? 0) + n;
  }
}

/** A raider killed with a load drops it: it goes back to the stores (up to the caps). */
function drop(s: HutState, raid: Raid, r: Raider): void {
  for (const k of RESOURCES) {
    const n = r.load[k];
    if (!n) continue;
    gain(s, k, n);
    raid.took[k] = Math.max(0, (raid.took[k] ?? 0) - n);
  }
  r.load = {};
}

const leave = (s: HutState, raid: Raid, r: Raider): void => {
  r.leaving = true;
  r.since = null;
  const e = enemy(s, r.id);
  if (e) {
    e.ai.aim = [raid.exit[0], raid.exit[1]];
    e.path = [];
  }
};

/**
 * Every tick at the hut: raiders at the stores take their load and turn for home, those at the exit leave the map,
 * the dead drop theirs; scouts run once one of them is hurt, or slip away left alone (and the raid comes); over when
 * none is left.
 */
export function stepRaid(s: HutState): void {
  const raid = raidOn(s);
  if (!raid) return;
  const scouts = raid.kind === 'scouts';
  const leaving = raid.raiders.some((r) => r.leaving);
  if (scouts && !raid.chased && raid.raiders.some((r) => (enemy(s, r.id)?.hp ?? Infinity) < (enemy(s, r.id)?.maxHp ?? 0))) {
    raid.chased = true;
    for (const r of raid.raiders) leave(s, raid, r);
  }
  else if (scouts && !leaving && s.tick - raid.start >= secs(data.scouts.staySec)) {
    for (const r of raid.raiders) leave(s, raid, r);
    s.incidents.queue.push({ id: 'raider_raid', day: dayOf(s.tick) + data.scouts.raidDays });
  }
  for (const r of raid.raiders) {
    if (r.gone) continue;
    const e = enemy(s, r.id);
    if (!e || e.hp <= 0) {
      drop(s, raid, r);
      continue;
    }
    const aim = e.ai.aim;
    if (!aim || dist(e.x, e.y, aim[0], aim[1]) > 1.5) {
      r.since = null;
      continue;
    }
    if (r.leaving) {
      r.gone = true;
      s.enemies = s.enemies.filter((q) => q.id !== r.id); // off the map: no body
      continue;
    }
    if (scouts) continue; // holding their spot
    r.since ??= s.tick;
    if (s.tick - r.since < secs(data.raid.lootSec)) continue;
    take(s, raid, r);
    leave(s, raid, r);
  }
  if (raid.raiders.every((r) => r.gone || (enemy(s, r.id)?.hp ?? 0) <= 0)) {
    raid.over = true;
    s.events.push({ tick: s.tick, kind: 'raidOver' });
  }
}

/** The objective line while raiders are about, or null. Stand-in wording (H20) for the user's approval. */
export function raidLine(s: HutState): string | null {
  const raid = raidOn(s);
  if (!raid) return null;
  const left = raidersLeft(s);
  if (raid.kind === 'scouts') return raid.chased ? 'The scouts are running off.' : `Chase off the scouts at the ${raid.from} edge of the camp.`;
  return `Raiders in the camp: ${left} left. Guard the stores.`;
}

/** The toast when raiders come or the raid is over. Stand-in wording (H20) for the user's approval. */
export function raidNote(s: HutState, kind: 'raidArrives' | 'raidOver'): string {
  const raid = s.defense.raid;
  if (!raid) return '';
  if (kind === 'raidArrives') return raid.kind === 'scouts' ? `The scouts wait at the ${raid.from} edge of the camp.` : `Raiders from the ${raid.from}! They are going for the stores.`;
  if (raid.kind === 'scouts') return raid.chased ? 'The scouts ran off.' : 'The scouts slipped away. They may come back with friends.';
  const took = RESOURCES.filter((k) => (raid.took[k] ?? 0) > 0).map((k) => `${raid.took[k]} ${k}`);
  return took.length > 0 ? `The raiders got away with ${took.join(', ')}.` : 'The raiders are beaten. The stores are safe.';
}
