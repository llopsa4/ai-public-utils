/**
 * Night waves and day wanderers (DESIGN §7; PLAN R7). At dusk the next wave's map edge(s) are picked and
 * announced; at nightfall the wave trickles in from those edges and heads for the Headquarters along the
 * shared flow field. By day a few wanderers roam between random waypoints on their own flow field; at
 * dusk they join the night's attack. Zombies stop at buildings in their way and attack them (R8,
 * `sim/combat.ts`). At dawn the night's survivors retreat: by day the horde follows a flow field toward
 * the nearest map edge instead of the Headquarters and each zombie leaves the map when it reaches one
 * (no kill). It routes around buildings and breaks through only when walled in. Any still on the map at
 * nightfall turn back and attack again.
 * Pure TS, no Phaser.
 */

import { TICK_HZ } from '../config';
import { type BuildWorld } from './build';
import { type Clock, type ClockEvent } from './clock';
import { FlowField, UNREACHABLE } from './flow';
import { Horde, ZState } from './horde';
import { type VariantSpeed, speedFor } from './benchSetup';
import { Rng } from './rng';

export type Edge = 'north' | 'east' | 'south' | 'west';
export const EDGES: readonly Edge[] = ['north', 'east', 'south', 'west'];

export interface NightDef {
  count: number;
  /** How many map edges the wave comes from (1 or 2). */
  edges: 1 | 2;
  /** Share of each figures.json variant. */
  mix: number[];
}

export interface WavesData {
  /** Fraction of the night over which the wave trickles in. */
  spawnWindow: number;
  nights: NightDef[];
  wanderers: { perDay: number[]; mix: number[]; minHqDistance: number; retargetSeconds: number };
}

/** What happened on one night, for tests and the HUD. */
export interface NightRecord {
  night: number;
  edges: Edge[];
  planned: number;
  spawned: number;
}

const DT = 1 / TICK_HZ;

/** Validates the data file and returns it typed; throws a readable error. */
export function loadWaves(data: WavesData, variants: number): WavesData {
  if (!(data.spawnWindow > 0 && data.spawnWindow <= 1)) throw new Error('waves: spawnWindow must be in (0, 1]');
  const mixOk = (m: number[]) => m.length === variants && m.every((w) => w >= 0) && m.some((w) => w > 0);
  data.nights.forEach((n, i) => {
    if (!(n.count >= 0) || !Number.isInteger(n.count)) throw new Error(`waves: night ${i + 1} needs an integer count >= 0`);
    if (n.edges !== 1 && n.edges !== 2) throw new Error(`waves: night ${i + 1} needs 1 or 2 edges`);
    if (!mixOk(n.mix)) throw new Error(`waves: night ${i + 1} needs a mix with ${variants} weights`);
  });
  const w = data.wanderers;
  if (w.perDay.length === 0 || w.perDay.some((n) => !(n >= 0) || !Number.isInteger(n))) throw new Error('waves: wanderers.perDay needs whole numbers >= 0');
  if (!mixOk(w.mix)) throw new Error(`waves: wanderers.mix needs ${variants} weights`);
  if (!(w.retargetSeconds > 0) || !(w.minHqDistance >= 0)) throw new Error('waves: wanderers needs retargetSeconds > 0 and minHqDistance >= 0');
  return data;
}

function pickVariant(mix: number[], rng: Rng): number {
  let total = 0;
  for (const w of mix) total += w;
  let r = rng.next() * total;
  for (let v = 0; v < mix.length; v++) {
    r -= mix[v];
    if (r < 0) return v;
  }
  return mix.length - 1;
}

export class Waves {
  readonly data: WavesData;
  /** The night attackers (and the wanderers once dusk has taken them). */
  readonly horde: Horde;
  /** The day wanderers. */
  readonly wanderers: Horde;
  /** Edges announced at dusk for the coming night, until that night's wave has finished entering. */
  announced: { night: number; edges: Edge[] } | null = null;
  /** Bumped when `announced` changes, so the view knows to redraw. */
  announceVersion = 0;
  /** One record per announced night, in order. */
  readonly history: NightRecord[] = [];
  private readonly world: BuildWorld;
  private readonly clock: Clock;
  private readonly speeds: VariantSpeed[];
  private readonly rng: Rng;
  /** Open, reachable edge cells per side (terrain only: buildings never reach the edge). */
  private readonly edgeCells: Record<Edge, number[]> = { north: [], east: [], south: [], west: [] };
  /** Reachable cells far enough from the Headquarters for wanderers to start and roam to. */
  private readonly roam: number[] = [];
  private readonly wanderFlow: FlowField;
  /** By day: the way out to the nearest map edge, buildings costed by strength like the attack field. */
  private readonly exitFlow: FlowField;
  private readonly exitTargets: number[];
  /** `world.flow.version` the exit field was last built for (both change with the same buildings and HP). */
  private exitVersion = -1;
  private wanderSince = 0;
  private active: NightRecord | null = null;
  private spawnDebt = 0;
  private spawnPerTick = 0;

  /** `hpByVariant`: starting HP per variant (combat.json); omitted, every zombie starts at 1. */
  constructor(world: BuildWorld, data: WavesData, clock: Clock, speeds: VariantSpeed[], seed: number, hpByVariant: number[] = []) {
    this.world = world;
    this.data = loadWaves(data, speeds.length);
    this.clock = clock;
    this.speeds = speeds;
    this.rng = new Rng(seed);
    const { width: w, height: h, cell } = world.grid;
    const hordeWorld = { cell, width: w, height: h, blocked: world.blocked, occupancy: world.solid };
    this.horde = new Horde(hordeWorld, 512);
    this.wanderers = new Horde(hordeWorld, 16);
    this.horde.hpByVariant = this.wanderers.hpByVariant = hpByVariant;
    this.wanderFlow = new FlowField(w, h);
    const hq = world.headquarters;
    const hx = hq.cx + hq.def.size / 2;
    const hy = hq.cy + hq.def.size / 2;
    for (let i = 0; i < w * h; i++) {
      if (world.blocked[i] || world.flow.dist[i] === UNREACHABLE) continue;
      const x = i % w;
      const y = (i - x) / w;
      if (y === 0) this.edgeCells.north.push(i);
      else if (y === h - 1) this.edgeCells.south.push(i);
      else if (x === w - 1) this.edgeCells.east.push(i);
      else if (x === 0) this.edgeCells.west.push(i);
      if (Math.hypot(x + 0.5 - hx, y + 0.5 - hy) >= data.wanderers.minHqDistance) this.roam.push(i);
    }
    this.exitFlow = new FlowField(w, h);
    this.exitTargets = EDGES.flatMap((e) => this.edgeCells[e]);
    clock.on((e, n) => this.onClock(e, n));
    this.spawnWanderers(1);
  }

  /** Edges a wave can come from on this map (those with a reachable edge cell). */
  get usableEdges(): Edge[] {
    return EDGES.filter((e) => this.edgeCells[e].length > 0);
  }

  /** The planned wave for a night, or undefined past the last one. */
  night(n: number): NightDef | undefined {
    return this.data.nights[n - 1];
  }

  /** Advances one sim tick: trickles the wave in, steers both hordes, sends wanderers to new waypoints. */
  step(): void {
    this.trickle();
    if (this.clock.phase === 'day' && this.horde.count > 0) this.retreat();
    else this.horde.step(this.world.flow, DT);
    if (this.wanderers.count > 0) {
      this.wanderers.step(this.wanderFlow, DT);
      this.wanderSince += DT;
      if (this.wanderSince >= this.data.wanderers.retargetSeconds || this.mostlyArrived()) this.newWaypoint();
    }
  }

  /** Steps the horde toward the map edges and removes the zombies that reached one. */
  private retreat(): void {
    const flow = this.exitFlow;
    if (this.exitVersion !== this.world.flow.version) {
      flow.build(this.world.terrain, this.exitTargets, this.world.breach);
      this.exitVersion = this.world.flow.version;
    }
    const h = this.horde;
    h.step(flow, DT);
    const { cell, width, height } = this.world.grid;
    for (let i = h.count - 1; i >= 0; i--) {
      const cx = Math.floor(h.x[i] / cell);
      const cy = Math.floor(h.y[i] / cell);
      if (cx < 0 || cy < 0 || cx >= width || cy >= height || flow.dist[cy * width + cx] === 0) h.remove(i);
    }
  }

  private onClock(event: ClockEvent, n: number): void {
    if (event === 'dusk-warning') this.announce(n);
    else if (event === 'night') this.beginNight(n);
    else if (event === 'dawn') this.spawnWanderers(n);
  }

  private announce(n: number): void {
    const def = this.night(n);
    if (!def) return;
    const pool = this.usableEdges;
    const edges: Edge[] = [];
    while (edges.length < Math.min(def.edges, pool.length)) {
      const e = pool[this.rng.int(pool.length)];
      if (!edges.includes(e)) edges.push(e);
    }
    this.announced = { night: n, edges };
    this.announceVersion++;
    this.active = { night: n, edges, planned: def.count, spawned: 0 };
    this.history.push(this.active);
  }

  private beginNight(n: number): void {
    // Wanderers join the attack.
    const w = this.wanderers;
    for (let i = 0; i < w.count; i++) {
      const j = this.horde.spawn(w.x[i], w.y[i], w.variant[i], w.speed[i], w.seed[i], w.facing[i]);
      this.horde.hp[j] = w.hp[i];
    }
    w.count = 0;
    const def = this.night(n);
    if (!def || !this.active || this.active.night !== n) return;
    this.spawnDebt = 0;
    this.spawnPerTick = def.count / Math.max(1, Math.round(this.clock.nightTicks * this.data.spawnWindow));
  }

  private trickle(): void {
    const a = this.active;
    if (!a || this.clock.phase !== 'night' || this.clock.day !== a.night) return;
    this.spawnDebt += this.spawnPerTick;
    while (this.spawnDebt >= 1 && a.spawned < a.planned) {
      this.spawnDebt -= 1;
      this.spawnOne(a);
    }
    if (a.spawned >= a.planned) {
      this.active = null;
      this.announced = null;
      this.announceVersion++;
    }
  }

  private spawnOne(a: NightRecord): void {
    const def = this.night(a.night)!;
    const edge = a.edges[this.rng.int(a.edges.length)];
    const cells = this.edgeCells[edge];
    const [x, y] = this.pointIn(cells[this.rng.int(cells.length)]);
    const v = pickVariant(def.mix, this.rng);
    this.horde.spawn(x, y, v, speedFor(this.speeds[v], this.rng), this.rng.next(), this.rng.range(-Math.PI, Math.PI));
    a.spawned++;
  }

  private spawnWanderers(day: number): void {
    const per = this.data.wanderers.perDay;
    const count = per[Math.min(day, per.length) - 1];
    if (this.roam.length === 0) return;
    for (let k = 0; k < count; k++) {
      const [x, y] = this.pointIn(this.roam[this.rng.int(this.roam.length)]);
      const v = pickVariant(this.data.wanderers.mix, this.rng);
      this.wanderers.spawn(x, y, v, speedFor(this.speeds[v], this.rng), this.rng.next(), this.rng.range(-Math.PI, Math.PI));
    }
    this.newWaypoint();
  }

  private newWaypoint(): void {
    this.wanderSince = 0;
    if (this.roam.length === 0) return;
    for (let tries = 0; tries < 20; tries++) {
      const c = this.roam[this.rng.int(this.roam.length)];
      if (this.world.blocked[c]) continue;
      this.wanderFlow.build(this.world.blocked, [c]);
      return;
    }
  }

  /** True once half the wanderers stand on the waypoint (the flow's target). */
  private mostlyArrived(): boolean {
    const w = this.wanderers;
    let at = 0;
    for (let i = 0; i < w.count; i++) if (w.state[i] === ZState.attack && w.timer[i] > 3) at++;
    return at * 2 >= w.count;
  }

  private pointIn(c: number): [number, number] {
    const { cell, width } = this.world.grid;
    const cx = c % width;
    const cy = (c - cx) / width;
    return [(cx + this.rng.range(0.3, 0.7)) * cell, (cy + this.rng.range(0.3, 0.7)) * cell];
  }
}
