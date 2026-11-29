// Base 2 rules (DESIGN §25): Theo's house held against three waves of raiders, each from another side and larger than
// the last, with a repair gap before each. A calm Base state (no roamers, no herd) on the Mission 2 estate, so work,
// traps, barricades and combat are `base.ts`'s; this file adds the wave schedule, the zombies the gunfire draws and the
// per-wave checkpoint. Pure TypeScript, JSON-serialisable state.
import data from '../data/base2.json';
import m02 from '../data/missions/m02.json';
import { unlockGun } from './abilities';
import { route } from './ai';
import { type BaseState, HERD_EDGES, type HerdEdge, addRaider, addZombie, cloneBase, edgePoint, hungerTicks, isHerdEdge, placeSurvivors, stepBase } from './base';
import type { StartPose } from './campaign';
import { type Difficulty, isDifficulty, tuning } from './difficulty';
import { BUSH, FLOOR, type Grid, isBlocked } from './grid';
import { type MissionSpec, createMission, failText } from './mission';
import { type Pt, findPath, nearestFree } from './path';
import { TICK_HZ } from './time';

const secs = (s: number): number => Math.round(s * TICK_HZ);
const W = data.waves;

export const WAVE_COUNT = W.zombies.length;
export const WAVE_WARN_TICKS = secs(W.warn);

/** The wave schedule. `n` is the wave being prepared for or fought (0-based). */
export interface Waves {
  sides: HerdEdge[]; // the side each wave comes from
  n: number;
  stage: 'prep' | 'fight';
  at: number; // the tick the current wave arrives (or arrived)
  drawn: boolean; // this wave's gunfire has already drawn its zombies
  zombiesAt: number | null; // the tick the drawn zombies enter
  zombiesTo: [number, number] | null; // the shot they walk to
}

export type Base2State = BaseState & { waves: Waves };

export const isBase2 = (s: BaseState): s is Base2State => s.waves !== undefined;

/** A fresh run's sides: one per wave, all different. `rand` returns [0, 1). */
export function rollSides(rand: () => number = Math.random): HerdEdge[] {
  const left = [...HERD_EDGES];
  return Array.from({ length: WAVE_COUNT }, () => left.splice(Math.floor(rand() * left.length) % left.length, 1)[0]!);
}

/** The estate as Base 2 finds it: the bunker door open, the fence broken on three sides, the house's gaps open. */
function base2Map(): string[] {
  const rows = m02.map.map((r) => r.split(''));
  const floor = [...data.opened, ...data.breaches, ...data.openings.map((o) => [o.x, o.y])];
  for (const [x, y] of floor) rows[y!]![x!] = '.';
  return rows.map((r) => r.join(''));
}

const spec = (): MissionSpec => ({ seed: data.seed, map: base2Map(), survivors: data.survivors as MissionSpec['survivors'], enemies: [], bond: false });

/**
 * Base 2 at the start of wave 1's repair gap. `from` is what the survivors carry over (ammo and scrap, the bunker's
 * cache included); `start` puts each on the tile and facing where Mission 2 ended; `sides` is rolled with `rollSides`.
 */
export function createBase2(from?: { ammo?: number; scrap?: number; start?: readonly StartPose[] | null; difficulty?: Difficulty; sides?: readonly HerdEdge[] }): Base2State {
  const difficulty = from?.difficulty ?? 'normal';
  const mission = createMission({ ...spec(), difficulty, ammo: (from?.ammo ?? data.start.ammo) + tuning(difficulty).ammoBonus });
  const sides: HerdEdge[] = from?.sides?.length === WAVE_COUNT && from.sides.every(isHerdEdge) ? [...from.sides] : ['north', 'east', 'west'];
  const s: Base2State = {
    ...mission,
    foodOn: false, // no food before Ray's hut (DESIGN §25)
    food: 0,
    scrap: from?.scrap ?? data.start.scrap,
    barricades: [],
    openings: data.openings.map((o) => ({ ...o, kind: o.kind as 'door' | 'window', fixed: false, hp: 100 })),
    stove: { x: -1, y: -1 }, // none here
    traps: [],
    hunger: {},
    said: [],
    calm: true, // no roamers and no herd
    roamersSpawned: 0,
    layout: 0,
    herd: { from: 'north', warned: false, spawned: 0 },
    events: [],
    waves: { sides, n: 0, stage: 'prep', at: secs(W.firstPrep), drawn: false, zombiesAt: null, zombiesTo: null },
  };
  for (const u of s.survivors) s.hunger[u.id] = { left: hungerTicks(s), meal: false, warned: false, starveIn: 0 };
  unlockGun(s, 'fighter');
  if (from?.start) placeSurvivors(s, from.start);
  return s;
}

/** Raiders in wave `n` (0-based) on this scene's difficulty. */
export function waveSize(s: Pick<BaseState, 'difficulty'>, n: number): number {
  return W.sizes[isDifficulty(s.difficulty) ? s.difficulty : 'normal'][n] ?? 0;
}

/** Living raiders. */
export const raidersLeft = (s: BaseState): number => s.enemies.filter((e) => e.kind === 'human' && e.hp > 0).length;

let open: Grid | null = null;
/** The estate with nothing built on it: where a spawn tile must lead to, whatever the player has barricaded. */
const openGrid = (): Grid => (open ??= createMission(spec()).grid);

const INWARD: Readonly<Record<HerdEdge, Pt>> = { north: [0, 1], south: [0, -1], west: [1, 0], east: [-1, 0] };

/**
 * `count` free tiles on an edge's inset row or column, spread outward from `along` (a tile coordinate). A tile the
 * woods close off from the gate is passed over.
 */
function edgeTiles(s: BaseState, side: HerdEdge, along: number, count: number): Pt[] {
  const n = s.grid.size;
  const [ex, ey] = edgePoint(side, n, W.inset);
  const taken = new Set(s.enemies.filter((e) => e.hp > 0).map((e) => Math.round(e.y) * n + Math.round(e.x)));
  const clamp = (v: number): number => Math.min(n - 1 - W.inset, Math.max(W.inset, Math.round(v)));
  const out: Pt[] = [];
  for (let i = 0; out.length < count && i < n; i++) {
    const at = clamp(along + (i % 2 === 1 ? 1 : -1) * Math.ceil(i / 2) * W.spacing);
    const want: Pt = side === 'north' || side === 'south' ? [at, Math.round(ey)] : [Math.round(ex), at];
    const tile = isBlocked(s.grid, want[0], want[1]) || taken.has(want[1] * n + want[0]) ? nearestFree(s.grid, want, taken) : want;
    if (!tile || !findPath(openGrid(), tile, data.outsideGate as unknown as Pt)) continue;
    taken.add(tile[1] * n + tile[0]);
    out.push(tile);
  }
  return out;
}

/** The whole wave enters at the middle of its side. */
function spawnWave(s: Base2State): void {
  const side = s.waves.sides[s.waves.n]!;
  const tiles = edgeTiles(s, side, s.grid.size / 2, waveSize(s, s.waves.n));
  tiles.forEach(([x, y], i) => addRaider(s, x, y, INWARD[side], `g${s.waves.n + 1}-${i + 1}`));
}

/** The map edge nearest a point, and the point's coordinate along it. */
function nearestEdge(n: number, x: number, y: number): { side: HerdEdge; along: number } {
  const d: [HerdEdge, number, number][] = [['north', y, x], ['south', n - 1 - y, x], ['west', x, y], ['east', n - 1 - x, y]];
  const [side, , along] = d.sort((a, b) => a[1] - b[1])[0]!;
  return { side, along };
}

/** This wave's drawn zombies come in from the edge nearest the shot and walk to it. */
function spawnDrawn(s: Base2State): void {
  const to = s.waves.zombiesTo!;
  const { side, along } = nearestEdge(s.grid.size, to[0], to[1]);
  edgeTiles(s, side, along, W.zombies[s.waves.n]!).forEach(([x, y], i) => {
    addZombie(s, x, y, INWARD[side], `z${s.waves.n + 1}-${i + 1}`);
    const z = s.enemies[s.enemies.length - 1]!;
    z.ai.mode = 'investigate';
    z.ai.goal = [to[0], to[1]];
    z.path = route(s.grid, z, to);
  });
}

/** The first gunshot of a wave, by anyone, draws a few zombies a moment later. */
function stepDrawn(s: Base2State): void {
  const w = s.waves;
  if (w.zombiesAt !== null) {
    if (s.tick < w.zombiesAt) return;
    spawnDrawn(s);
    w.zombiesAt = null;
    return;
  }
  const shot = w.drawn || w.stage !== 'fight' ? undefined : s.noises.find((n) => n.kind === 'shot');
  if (!shot) return;
  w.drawn = true;
  w.zombiesAt = s.tick + secs(W.zombieDelay);
  w.zombiesTo = [Math.round(shot.x), Math.round(shot.y)];
}

/**
 * One 0.1 s tick: the Base tick, then the waves. A wave arrives when its repair gap ends and is beaten when every
 * raider is down (zombies may still walk); beating the last one wins. Any survivor dying fails, as in `stepBase`.
 */
export function stepBase2(s: Base2State): void {
  if (s.status !== 'playing') return;
  stepBase(s);
  if ((s.status as BaseState['status']) !== 'playing' || s.bond?.run) return;
  const w = s.waves;
  if (w.stage === 'prep' && s.tick >= w.at) {
    // zombies the last wave drew but that never came are dropped
    Object.assign(w, { stage: 'fight', drawn: false, zombiesAt: null, zombiesTo: null });
    spawnWave(s);
    s.events.push({ tick: s.tick, kind: 'waveArrives' });
    return;
  }
  stepDrawn(s); // in a repair gap too: zombies drawn late by the last wave still arrive
  if (w.stage !== 'fight' || raidersLeft(s) > 0) return;
  if (w.n >= WAVE_COUNT - 1) {
    s.status = 'success';
    s.events.push({ tick: s.tick, kind: 'win' });
    return;
  }
  w.n++;
  w.stage = 'prep';
  w.at = s.tick + secs(W.prep);
  s.events.push({ tick: s.tick, kind: 'waveBeaten' });
}

/** Seconds until the wave arrives (0 while it is fought). */
export function waveSeconds(s: Base2State): number {
  return s.waves.stage === 'prep' ? Math.max(0, Math.ceil((s.waves.at - s.tick) / TICK_HZ)) : 0;
}

/** True in the last seconds of a repair gap, when the side is known: the arrow shows. */
export const waveWarned = (s: Base2State): boolean => s.waves.stage === 'prep' && s.waves.at - s.tick <= WAVE_WARN_TICKS;

/** The HUD objective line. */
export function waveObjective(s: Base2State): string {
  const sec = waveSeconds(s);
  const line = s.waves.stage === 'fight' ? data.objective.fight : waveWarned(s) ? data.objective.coming : data.objective.prep;
  return line
    .replace('{n}', String(s.waves.n + 1))
    .replace('{of}', String(WAVE_COUNT))
    .replace('{time}', `${Math.floor(sec / 60)}:${String(sec % 60).padStart(2, '0')}`)
    .replace('{side}', s.waves.sides[s.waves.n]!)
    .replace('{left}', String(raidersLeft(s)));
}

export const base2Hints = (): string[] => [...data.hints];

/** The fail-screen line: here the humans are raiders, not guards. */
export const base2FailText = (s: BaseState): string => failText(s).replaceAll('by a guard', 'by a raider');

// ---- The checkpoint before each wave (DESIGN §25) ----

/** A copy of the state during a repair gap, or null while a wave is fought or once the run is over. */
export function checkpointOf2(s: Base2State): Base2State | null {
  return s.status === 'playing' && s.waves.stage === 'prep' ? (cloneBase(s) as Base2State) : null;
}

const finite = (v: unknown): v is number => typeof v === 'number' && Number.isFinite(v);

/** A stored wave checkpoint back into a state, or null when it is missing or does not fit this build's Base 2. */
export function restoreBase2(raw: unknown): Base2State | null {
  if (typeof raw !== 'object' || raw === null) return null;
  const r = raw as Record<string, unknown>;
  const t = createBase2() as unknown as Record<string, unknown>;
  for (const k of Object.keys(t)) {
    if (typeof r[k] !== typeof t[k] || Array.isArray(r[k]) !== Array.isArray(t[k]) || (r[k] === null) !== (t[k] === null)) return null;
  }
  const s = r as unknown as Base2State;
  const tt = t as unknown as Base2State;
  const w = s.waves;
  if (!Array.isArray(w.sides) || w.sides.length !== WAVE_COUNT || !w.sides.every(isHerdEdge)) return null;
  if (!Number.isInteger(w.n) || w.n < 0 || w.n >= WAVE_COUNT || w.stage !== 'prep' || !Number.isInteger(w.at)) return null;
  if (!isDifficulty(s.difficulty) || s.status !== 'playing' || !Number.isInteger(s.tick) || s.tick < 0 || !finite(s.rng.s)) return null;
  if (s.grid.size !== tt.grid.size || !Array.isArray(s.grid.tiles) || s.grid.tiles.length !== s.grid.size ** 2) return null;
  if (!s.grid.tiles.every((k) => Number.isInteger(k) && k >= FLOOR && k <= BUSH)) return null;
  const sameIds = s.survivors.length === tt.survivors.length && s.survivors.every((u, i) => u?.id === tt.survivors[i]!.id && finite(u.x) && finite(u.y) && finite(u.hp) && u.hp > 0);
  const units = s.enemies.every((e) => typeof e?.id === 'string' && finite(e.x) && finite(e.y) && finite(e.hp) && Array.isArray(e.path) && typeof e.ai === 'object' && e.ai !== null);
  const openings = s.openings.length === tt.openings.length && s.openings.every((o, i) => o?.id === tt.openings[i]!.id && typeof o.fixed === 'boolean' && finite(o.hp));
  return sameIds && units && openings ? (cloneBase(s) as Base2State) : null;
}
