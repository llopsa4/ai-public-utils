// Threats and defense at Ray's hut (DESIGN §28 *Threats by day*, *Wave nights*, *Wounds and death*, *Losing*):
// roamers drifting in day and night, more as the days pass; the herd on a wave night, told at dusk (earlier with a
// watchtower guard, earlier again with Cass as captain); zombies biting the townsfolk caught outdoors; guards on the
// walls and watchtowers firing the pooled arrows (gathered back at dawn) or striking at the gate when they run dry;
// walls and gates chewed down and repaired by the builders; the named badly wounded at 0 HP, never dead; and the camp
// lost when every townsperson is dead and every named survivor is down at once. The zombies themselves, the herd's
// march on the named and the chewing are the Base's (sim/base.ts). Pure TypeScript, no Phaser. Numbers in
// `data/defense.json`.
import data from '../data/defense.json';
import enemies from '../data/enemies.json';
import { REPATH, reachableTiles, route } from './ai';
import { afterBite } from './bitten';
import { type BaseEvent, HERD_EDGES, type HerdEdge, addZombie } from './base';
import { type Building, inArea, typeOf } from './build';
import { DAY_TICKS, FIRST_DAY, LIGHT_TICKS, WORK_TICKS, dayOf, nextWave, phaseOf } from './clock';
import { damage, face } from './combat';
import { type Difficulty, tuning } from './difficulty';
import { COVER, FLOOR, type Grid, inBounds, isBlocked, setTile } from './grid';
import type { HutState } from './hut';
import { curfew, lawGuardHit, lawWoundDays } from './laws';
import { leadBonus } from './leads';
import type { Raid } from './raid';
import type { Enemy } from './mission';
import { addMorale, openInfirmaries, personKilled } from './morale';
import { type Pt, nearestFree } from './path';
import { rngInt, rngNext } from './rng';
import { spend } from './stock';
import { TICK_HZ } from './time';
import { type Townsperson, indoors } from './town';
import { ADJACENT, dist, lineOfSight, seesPoint } from './vision';

const R = data.roamers;
const W = data.wave;
const G = data.guard;
const secs = (n: number): number => Math.round(n * TICK_HZ);

/** One wave night (DESIGN §28 *Wave nights*). */
export interface Wave {
  night: number;
  from: HerdEdge;
  /** The direction has been told. */
  warned: boolean;
  arrived: boolean;
  spawned: number;
  total: number;
  /** Every zombie of it has entered and none is left alive. */
  beaten: boolean;
}

/** A guard's shot, kept a moment for the scene to draw. */
export interface Shot {
  tick: number;
  from: Pt;
  to: Pt;
  hit: boolean;
}

/** A named survivor badly wounded: carried in at the next dawn, up again after `need` dawns (set then). */
export interface Wound {
  dawns: number;
  need: number | null;
}

export interface Defense {
  /** No roamers and no waves (tests of the other rules). */
  quiet: boolean;
  /** Roamers spawned so far (their ids). */
  roamers: number;
  wave: Wave | null;
  /** The tick each guard may strike again. */
  ready: Record<string, number>;
  /** Arrows shot since the last dawn: some are gathered back at dawn. */
  spent: number;
  /** Arrows gathered back at the last dawn (the note). */
  gathered: number;
  shots: Shot[];
  wounds: Record<string, Wound>;
  /** Lost: every townsperson dead and every named survivor down. */
  fallen: boolean;
  /** Raiders brought by an event (sim/raid.ts): the scouts or the raid; kept once over, for its note. */
  raid: Raid | null;
  /** Raids and scouts so far (their raiders' ids). */
  raids: number;
}

export const createDefense = (quiet = false): Defense => ({ quiet, roamers: 0, wave: null, ready: {}, spent: 0, gathered: 0, shots: [], wounds: {}, fallen: false, raid: null, raids: 0 });

const live = (e: Enemy): boolean => e.side === 'zombie' && e.hp > 0;
export const INWARD: Readonly<Record<HerdEdge, Pt>> = { north: [0, 1], south: [0, -1], west: [1, 0], east: [-1, 0] };
const OUTWARD_ANGLE: Readonly<Record<HerdEdge, number>> = { north: -Math.PI / 2, south: Math.PI / 2, west: Math.PI, east: 0 };

// ---- Walls and gates ----

const key = (x: number, y: number): string => `${x},${y}`;

/** A chewed-down wall or gate becomes a site again; the builders repair it for nothing. */
function toRepair(s: HutState, b: Building): void {
  b.done = false;
  b.shut = false;
  b.progress = 0;
  b.paid = { wood: 0, scrap: 0 };
  b.queued = s.camp.nextQueue++;
}

/**
 * Every tick: a wall with no barricade left was chewed down (repair it); a gate shuts at dusk once nobody stands in it,
 * opens again at dawn, and one chewed down while shut is repaired too.
 */
function stepWalls(s: HutState): void {
  const standing = new Set(s.barricades.map((w) => key(w.x, w.y)));
  const dark = phaseOf(s.tick) === 'dusk' || phaseOf(s.tick) === 'night';
  for (const b of s.camp.buildings) {
    const t = typeOf(b);
    if (!t.hp || !b.done) continue;
    const k = key(b.x, b.y);
    if (!t.shuts) {
      if (!standing.has(k)) toRepair(s, b);
      continue;
    }
    if (b.shut && !standing.has(k)) toRepair(s, b);
    else if (b.shut && !dark) {
      s.barricades = s.barricades.filter((w) => w.x !== b.x || w.y !== b.y);
      setTile(s.grid, b.x, b.y, FLOOR);
      b.shut = false;
    } else if (!b.shut && dark) {
      const busy = [...s.survivors, ...s.enemies, ...s.town.people].some((u) => (!('hp' in u) || u.hp > 0) && Math.round(u.x) === b.x && Math.round(u.y) === b.y);
      if (busy) continue;
      setTile(s.grid, b.x, b.y, COVER);
      s.barricades.push({ x: b.x, y: b.y, hp: t.hp });
      b.shut = true;
    }
  }
}

// ---- Edges: where roamers and the herd come in ----

/**
 * The tiles joined to the camp's middle by open ground, with walls and gates counted as open (they are chewed through):
 * a zombie entered there can reach the camp. Forest pockets the trees close off are left out.
 */
export function campReach(s: HutState): Uint8Array {
  const g: Grid = { size: s.grid.size, tiles: s.grid.tiles.map((k) => (k === COVER ? FLOOR : k)) };
  const start = nearestFree(g, [Math.round(s.camp.area.x), Math.round(s.camp.area.y)], new Set());
  const has = new Uint8Array(g.size * g.size);
  if (start) for (const k of reachableTiles(g, start)) has[k] = 1;
  return has;
}

/** A free tile on an edge's inset line near `along` (or a little deeper in) that reaches the camp, or null. */
export function edgeTile(s: HutState, reach: Uint8Array, side: HerdEdge, along: number, taken: Set<number>): Pt | null {
  const n = s.grid.size;
  for (let depth = R.inset; depth < R.inset + 10; depth++) {
    for (let i = 0; i < 16; i++) {
      const a = Math.round(along) + (i % 2 === 1 ? 1 : -1) * Math.ceil(i / 2);
      const p: Pt = side === 'north' ? [a, depth] : side === 'south' ? [a, n - 1 - depth] : side === 'west' ? [depth, a] : [n - 1 - depth, a];
      if (!inBounds(s.grid, p[0], p[1])) continue;
      const k = p[1] * n + p[0];
      if (reach[k] === 1 && !taken.has(k) && !isBlocked(s.grid, p[0], p[1])) return p;
    }
  }
  return null;
}

export const takenTiles = (s: HutState): Set<number> => new Set(s.enemies.filter((e) => e.hp > 0).map((e) => Math.round(e.y) * s.grid.size + Math.round(e.x)));

// ---- Roamers ----

/** How many roamers may be about at once today. */
export const roamerCap = (tick: number): number => Math.min(R.max, R.start + R.perDay * (dayOf(tick) - FIRST_DAY));

/** The first roamer comes `firstSec` into day 16, then one every `everySec` while under today's cap. */
function stepRoamers(s: HutState): void {
  const t = s.tick - secs(R.firstSec);
  if (t < 0 || t % secs(R.everySec) !== 0) return;
  if (s.enemies.filter((e) => live(e) && e.id.startsWith('r')).length >= roamerCap(s.tick)) return;
  addRoamer(s);
}

/** One roamer from a random edge, cap or not (an event can bring them too); none if the edge has no free tile. */
export function addRoamer(s: HutState): void {
  const side = HERD_EDGES[rngInt(s.rng, 0, HERD_EDGES.length - 1)]!;
  const n = s.grid.size;
  const at = edgeTile(s, campReach(s), side, rngInt(s.rng, R.inset, n - 1 - R.inset), takenTiles(s));
  if (!at) return;
  const id = `r${++s.defense.roamers}`;
  addZombie(s, at[0], at[1], INWARD[side], id);
  // it drifts in toward a spot near the camp's edge, then wanders there
  const a = rngNext(s.rng) * 2 * Math.PI;
  const r = s.camp.area.r + rngInt(s.rng, -R.aim, R.aim);
  const goal = nearestFree(s.grid, [Math.round(s.camp.area.x + Math.cos(a) * r), Math.round(s.camp.area.y + Math.sin(a) * r)], new Set());
  const z = s.enemies.find((e) => e.id === id)!;
  if (!goal) return;
  z.ai.mode = 'investigate';
  z.ai.goal = goal;
  z.path = route(s.grid, z, goal);
}

// ---- Wave nights ----

/** Whether a well guard stands at a watchtower, and whether Cass leads one (in camp, not down). */
function towers(s: HutState): { manned: boolean; captain: boolean } {
  const list = s.camp.buildings.filter((b) => b.done && b.type === 'watchtower');
  const working = new Set(s.town.people.filter((p) => !p.sick && p.task === 'work').map((p) => p.id));
  return { manned: list.some((b) => b.workers.some((id) => working.has(id))), captain: list.some((b) => leadBonus(s, b.id) !== null) };
}

const nightStart = (w: Wave): number => (w.night - FIRST_DAY) * DAY_TICKS;
/** The tick the herd starts entering. */
export const arrivalTick = (w: Wave): number => nightStart(w) + LIGHT_TICKS + secs(W.arriveSec);

/** The tick the direction is told: dusk, earlier for a manned watchtower and again for Cass leading one. */
export function warningTick(s: HutState, w: Wave): number {
  const t = towers(s);
  return nightStart(w) + WORK_TICKS - (t.manned ? secs(W.towerEarlySec) : 0) - (t.captain ? secs(W.captainEarlySec) : 0);
}

const isWaveZombie = (w: Wave, e: Enemy): boolean => e.id.startsWith(`h${w.night}-`);

/** The herd zombie `i` enters on the wave's edge, spread out from its middle. */
function spawnHerd(s: HutState, w: Wave, reach: Uint8Array): void {
  const n = s.grid.size;
  const i = w.spawned++;
  const along = n / 2 + (i % 2 === 1 ? 1 : -1) * Math.ceil(i / 2) * 2;
  const at = edgeTile(s, reach, w.from, Math.min(n - 1 - R.inset, Math.max(R.inset, along)), takenTiles(s));
  if (at) addZombie(s, at[0], at[1], INWARD[w.from], `h${w.night}-${i + 1}`);
}

const event = (s: HutState, kind: BaseEvent['kind']): number => s.events.push({ tick: s.tick, kind });

/** How big a wave night's herd is on a level (DESIGN §28 *Difficulty*). */
export function waveSize(night: number, difficulty: Difficulty): number {
  return Math.round(((W.sizes as Record<string, number>)[String(night)] ?? 0) * tuning(difficulty).hut.wave);
}

/** Sets up tonight's wave on its day, tells its direction, lets the herd in and sees it beaten. */
function stepWave(s: HutState): void {
  const next = nextWave(s.tick);
  if (next?.inDays === 0 && s.defense.wave?.night !== next.night) {
    const total = waveSize(next.night, s.difficulty);
    s.defense.wave = { night: next.night, from: HERD_EDGES[rngInt(s.rng, 0, HERD_EDGES.length - 1)]!, warned: false, arrived: false, spawned: 0, total, beaten: false };
  }
  const w = s.defense.wave;
  if (!w || w.beaten || dayOf(s.tick) !== w.night) return;
  if (!w.warned && s.tick >= warningTick(s, w)) {
    w.warned = true;
    event(s, 'herdWarning');
  }
  const t = s.tick - arrivalTick(w);
  if (t < 0) return;
  if (!w.arrived) {
    w.arrived = true;
    w.total = waveSize(w.night, s.difficulty); // the level at the moment the herd arrives
    event(s, 'herdArrives');
  }
  const due = Math.min(w.total, Math.floor((t * w.total) / secs(W.overSec)) + 1);
  if (w.spawned < due) {
    const reach = campReach(s);
    while (w.spawned < due) spawnHerd(s, w, reach);
  }
  if (w.spawned >= w.total && !s.enemies.some((e) => live(e) && isWaveZombie(w, e))) {
    w.beaten = true;
    event(s, 'waveBeaten');
  }
}

/** A wave night from its warning to the dawn after: the guards stay at their posts. */
export function onWatch(s: HutState): boolean {
  const w = s.defense.wave;
  return !!w && w.warned && dayOf(s.tick) === w.night;
}

/** The edge tonight's herd comes from, while it is worth showing: told and not all in yet. */
export function herdComing(s: HutState): HerdEdge | null {
  const w = s.defense.wave;
  return w && w.warned && !w.beaten && w.spawned < w.total && dayOf(s.tick) === w.night ? w.from : null;
}

/** Seconds until the herd starts entering (0 once it has). */
export const herdSecondsAt = (s: HutState): number => (s.defense.wave ? Math.max(0, Math.ceil((arrivalTick(s.defense.wave) - s.tick) / TICK_HZ)) : 0);

// ---- Zombies and the townsfolk ----

/**
 * A zombie that is not chasing one of the named goes for the nearest townsperson outdoors it senses (its sight
 * cone, a clear line), and bites when beside them. Indoors (at home or in the shelter) nobody is seen; under Curfew
 * nobody but a guard is out beyond the camp after dusk, so nobody is bitten there.
 */
function huntTownsfolk(s: HutState): void {
  const sight = tuning(s.difficulty).zombieSight;
  const bite = enemies.zombie.bite;
  const kept = curfew(s) && phaseOf(s.tick) !== 'day';
  for (const e of s.enemies) {
    if (!live(e) || e.ai.mode === 'chase') continue;
    let prey: Townsperson | null = null;
    let bd = Infinity;
    for (const p of s.town.people) {
      if (indoors(p) || (kept && !p.guard && !inArea(s.camp, Math.round(p.x), Math.round(p.y)))) continue;
      const d = dist(e.x, e.y, p.x, p.y);
      const v = { x: e.x, y: e.y, facing: e.facing, range: sight.radius, angle: sight.angle };
      if (d < bd && seesPoint(s.grid, v, p.x, p.y)) [prey, bd] = [p, d];
    }
    if (!prey) continue;
    prey.lastFear = s.tick;
    if (bd <= ADJACENT) {
      e.path = [];
      face(e, prey.x, prey.y);
      if (e.cooldown > 0) continue;
      e.cooldown = secs(bite.cooldown);
      e.act = { kind: 'bite', tick: s.tick };
      prey.hp -= bite.damage;
      if (prey.hp > 0) {
        addMorale(s, data.woundMorale, s.tick);
        afterBite(s, prey);
      }
      else {
        s.decals.push({ x: Math.round(prey.x), y: Math.round(prey.y) });
        personKilled(s, prey.id, s.tick);
      }
      continue;
    }
    const goal: Pt = [Math.round(prey.x), Math.round(prey.y)];
    const moved = !e.ai.goal || e.ai.goal[0] !== goal[0] || e.ai.goal[1] !== goal[1];
    e.ai.mode = 'investigate';
    e.ai.goal = goal;
    e.ai.prey = 'human';
    if (e.path.length === 0 || (moved && s.tick % REPATH === 0)) e.path = route(s.grid, e, goal);
  }
}

// ---- Guards ----

/** Guards are the townsfolk set as guards and the watchtowers' workers. */
function markGuards(s: HutState): Set<string> {
  const tower = new Set(s.camp.buildings.filter((b) => b.done && b.type === 'watchtower').flatMap((b) => b.workers));
  const wall = new Set(s.camp.guards);
  for (const p of s.town.people) p.guard = wall.has(p.id) || tower.has(p.id);
  return tower;
}

/**
 * Where the wall guards stand: inside the walls (the open tile beside a wall nearest the camp's middle), spread along
 * them, on the side the herd comes from when it has been told. With no walls, on a ring just inside the buildable
 * area's edge.
 */
export function guardSpots(s: HutState, n: number, from: HerdEdge | null): Pt[] {
  if (n === 0) return [];
  const c = s.camp.area;
  const facing = from ? OUTWARD_ANGLE[from] : null;
  const gap = (a: number): number => Math.abs(Math.atan2(Math.sin(a - facing!), Math.cos(a - facing!)));
  const seen = new Set<string>();
  const spots: { p: Pt; a: number }[] = [];
  for (const w of s.barricades) {
    let best: Pt | null = null;
    for (let dy = -1; dy <= 1; dy++) {
      for (let dx = -1; dx <= 1; dx++) {
        const p: Pt = [w.x + dx, w.y + dy];
        if (isBlocked(s.grid, p[0], p[1]) || dist(p[0], p[1], c.x, c.y) >= dist(w.x, w.y, c.x, c.y)) continue;
        if (!best || dist(p[0], p[1], c.x, c.y) < dist(best[0], best[1], c.x, c.y)) best = p;
      }
    }
    if (best && !seen.has(key(...best))) {
      seen.add(key(...best));
      spots.push({ p: best, a: Math.atan2(w.y - c.y, w.x - c.x) });
    }
  }
  if (spots.length > 0) {
    const near = facing === null ? spots : spots.filter((q) => gap(q.a) <= Math.PI / 2.5);
    const pool = (near.length >= n ? near : spots).sort((p, q) => p.a - q.a);
    return Array.from({ length: n }, (_, i) => pool[Math.floor(((i + 0.5) * pool.length) / n) % pool.length]!.p);
  }
  const r = Math.max(1, c.r - 2);
  const out: Pt[] = [];
  const taken = new Set<number>();
  for (let i = 0; i < n; i++) {
    const a = facing === null ? (i * 2 * Math.PI) / n : facing + ((i + 0.5) / n - 0.5) * (Math.PI / 1.5);
    const p = nearestFree(s.grid, [Math.round(c.x + Math.cos(a) * r), Math.round(c.y + Math.sin(a) * r)], taken);
    if (!p) continue;
    taken.add(p[1] * s.grid.size + p[0]);
    out.push(p);
  }
  return out;
}

/** The wall guards' posts for today (or tonight's side), every second. */
function postGuards(s: HutState): void {
  if (s.tick % TICK_HZ !== 0 && s.town.people.every((p) => p.post !== 'guard' || p.job)) return;
  const spots = guardSpots(s, s.camp.guards.length, herdComing(s) ?? (onWatch(s) ? s.defense.wave!.from : null));
  s.camp.guards.forEach((id, i) => {
    const p = s.town.people.find((q) => q.id === id);
    if (p) p.job = spots[i] ?? null;
  });
}

/** Cass leading a watchtower (in camp, not down) steadies every guard's aim. */
const captainAim = (s: HutState): number => (towers(s).captain ? G.captainHit : 0);

/** The nearest living zombie or raider within `range` of a guard and in clear sight of them. */
function targetOf(s: HutState, p: Townsperson, range: number): Enemy | null {
  let best: Enemy | null = null;
  let bd = Infinity;
  for (const e of s.enemies) {
    if (e.hp <= 0) continue;
    const d = dist(p.x, p.y, e.x, e.y);
    if (d <= range && d < bd && lineOfSight(s.grid, p.x, p.y, e.x, e.y)) [best, bd] = [e, d];
  }
  return best;
}

/**
 * Each guard at their post fires a pooled arrow at the nearest zombie or raider in range (a watchtower reaches
 * further); with none left they strike one beside them.
 */
function stepGuards(s: HutState, tower: Set<string>): void {
  const hit = G.hit + captainAim(s) + lawGuardHit(s);
  for (const p of s.town.people) {
    if (!p.guard || p.sick || p.task !== 'work' || s.tick < (s.defense.ready[p.id] ?? 0)) continue;
    if (s.arrows > 0) {
      const z = targetOf(s, p, G.range + (tower.has(p.id) ? G.towerRange : 0));
      if (!z) continue;
      s.arrows--;
      s.defense.spent++;
      const lands = rngNext(s.rng) < hit;
      if (lands) damage(s, z, G.damage, 'guard');
      s.defense.shots.push({ tick: s.tick, from: [p.x, p.y], to: [z.x, z.y], hit: lands });
      s.defense.ready[p.id] = s.tick + secs(G.cooldownSec);
      p.facing = [z.x - p.x, z.y - p.y];
      continue;
    }
    const z = targetOf(s, p, ADJACENT);
    if (!z) continue;
    damage(s, z, G.melee, 'guard');
    s.defense.ready[p.id] = s.tick + secs(G.meleeSec);
  }
  s.defense.shots = s.defense.shots.filter((q) => s.tick - q.tick < TICK_HZ);
}

// ---- The named: badly wounded, never dead ----

/** A named survivor at 0 HP is badly wounded: they stop where they fell until the next dawn. */
function stepWounds(s: HutState): void {
  for (const u of s.survivors) {
    if (u.hp > 0 || s.defense.wounds[u.id]) continue;
    s.defense.wounds[u.id] = { dawns: 0, need: null };
    u.order = null;
    u.path = [];
  }
}

/** Dawns a named survivor stays down from now: shorter in a staffed infirmary, a day less with a medicine. */
function woundDays(s: HutState): number {
  const bed = openInfirmaries(s).length > 0;
  const days = (bed ? data.wound.bedDays + lawWoundDays(s) : data.wound.noBedDays) + tuning(s.difficulty).hut.woundDays;
  return Math.max(1, days - (spend(s, 'medicine', 1) ? data.wound.medicineDays : 0));
}

/** At dawn the badly wounded are carried in (a free tile by the infirmary or Ray's hut); those healed get up. */
function dawnWounds(s: HutState): void {
  const taken = new Set<number>();
  for (const u of s.survivors) {
    const w = s.defense.wounds[u.id];
    if (!w) continue;
    if (w.need === null) {
      w.need = woundDays(s);
      const inf = openInfirmaries(s)[0];
      const near: Pt = inf ? [inf.x, inf.y] : (s.town.shelters[0] ?? [Math.round(u.x), Math.round(u.y)]);
      const spot = nearestFree(s.grid, near, taken);
      if (spot) {
        [u.x, u.y] = spot;
        taken.add(spot[1] * s.grid.size + spot[0]);
      }
      s.bodies = s.bodies.filter((b) => b.id !== u.id);
    }
    if (++w.dawns < w.need) continue;
    delete s.defense.wounds[u.id];
    u.hp = Math.max(1, Math.round(u.maxHp * data.wound.hp));
    delete u.killedBy;
  }
}

/** Dawns before a badly wounded survivor is up again, or null when they are not down (unknown until carried in). */
export function woundLeft(s: HutState, id: string): number | null {
  const w = s.defense.wounds[id];
  return w ? (w.need === null ? null : w.need - w.dawns) : null;
}

// ---- The tick ----

/** Every tick, after the Base tick and the townsfolk: walls and gates, guards, roamers, the wave, bites, wounds, the loss. */
export function stepDefense(s: HutState): void {
  stepWalls(s);
  const tower = markGuards(s);
  postGuards(s);
  if (!s.defense.quiet) {
    stepRoamers(s);
    stepWave(s);
  }
  huntTownsfolk(s);
  stepGuards(s, tower);
  stepWounds(s);
  if (s.status === 'playing' && s.town.people.length === 0 && s.survivors.every((u) => u.hp <= 0)) {
    s.defense.fallen = true;
    s.status = 'failed';
  }
}

/** Dawn: the night's arrows are gathered (some broke or were lost), the townsfolk's wounds heal, the wounded are tended. */
export function dawnDefense(s: HutState): void {
  s.defense.gathered = Math.floor(s.defense.spent * G.recover);
  s.arrows += s.defense.gathered;
  s.defense.spent = 0;
  for (const p of s.town.people) p.hp = data.townHp;
  dawnWounds(s);
}

/** Whether the camp fell (everyone down at once), for the banner. */
export const fallen = (s: HutState): boolean => s.status === 'failed' && s.defense.fallen;

