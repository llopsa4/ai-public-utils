/**
 * Combat (DESIGN §5, §7; PLAN R8). Zombies that the horde put in the attack state against a building
 * cell hit that building when they touch it; a building at 0 HP is destroyed (the Headquarters stays at 0
 * and `hqDestroyed` is set for R9). Watchtowers and the Headquarters shoot the nearest zombie in range;
 * Watchtowers hold fire while there is no food (DESIGN §4). Shots are kept as events for the scene's
 * tracers and hit flashes. Spike traps (DESIGN §12; PLAN R16) hit each zombie standing on them once per
 * `interval`, the first hit on entry; each hit wears the trap by `wear` HP and a worn-out trap is
 * removed. Pure TS, no Phaser.
 */

import { TICK_HZ } from '../config';
import { type BreachData, type Building, type BuildWorld } from './build';
import { type Horde, ZState } from './horde';
import type { Cost } from './stock';

export interface ShooterDef {
  /** Cells from the footprint centre. */
  range: number;
  /** Seconds between shots. */
  reload: number;
  damage: number;
  /** Holds fire while there is no food. */
  needsFood: boolean;
}

/** A walkable building that hurts zombies on it. */
export interface TrapDef {
  /** Damage per hit to the zombie. */
  damage: number;
  /** Seconds between hits on the same zombie. */
  interval: number;
  /** HP the trap loses per hit. */
  wear: number;
}

export interface CombatData {
  zombies: { hp: number[]; damagePerSecond: number[]; reach: number };
  breach: { base: number; perHp: number; hpStep: number; rebuildSeconds: number };
  shooters: Record<string, ShooterDef>;
  traps: Record<string, TrapDef>;
  repair: { hpPerSecond: number; costRatio: number; repairCost: Record<string, Cost> };
}

/** One shot, in world px, for the scene's tracer and hit flash. */
export interface Shot {
  x0: number;
  y0: number;
  x1: number;
  y1: number;
  kill: boolean;
}

const DT = 1 / TICK_HZ;
/** Shots kept when nobody drains them (tests, a hidden tab). */
const MAX_SHOTS = 256;

/** Validates the data file and returns it typed; throws a readable error. */
export function loadCombat(data: CombatData, variants: number, buildingIds?: readonly string[]): CombatData {
  const z = data.zombies;
  if (z.hp.length !== variants || z.hp.some((h) => !(h > 0))) throw new Error(`combat: zombies.hp needs ${variants} values > 0`);
  if (z.damagePerSecond.length !== variants || z.damagePerSecond.some((d) => !(d >= 0))) throw new Error(`combat: zombies.damagePerSecond needs ${variants} values >= 0`);
  if (!(z.reach >= 0)) throw new Error('combat: zombies.reach must be >= 0');
  const b = data.breach;
  if (!(b.base >= 1) || !(b.perHp >= 0) || !(b.hpStep >= 1) || !(b.rebuildSeconds > 0)) throw new Error('combat: breach needs base >= 1, perHp >= 0, hpStep >= 1, rebuildSeconds > 0');
  for (const [id, s] of Object.entries(data.shooters)) {
    if (buildingIds && !buildingIds.includes(id)) throw new Error(`combat: shooter "${id}" is not a building`);
    if (!(s.range > 0) || !(s.reload > 0) || !(s.damage > 0)) throw new Error(`combat: shooter "${id}" needs range, reload and damage > 0`);
  }
  for (const [id, t] of Object.entries(data.traps ?? {})) {
    if (buildingIds && !buildingIds.includes(id)) throw new Error(`combat: trap "${id}" is not a building`);
    if (!(t.damage > 0) || !(t.interval > 0) || !(t.wear >= 0)) throw new Error(`combat: trap "${id}" needs damage and interval > 0, wear >= 0`);
  }
  const r = data.repair;
  if (!(r.hpPerSecond >= 0) || !(r.costRatio >= 0)) throw new Error('combat: repair needs hpPerSecond and costRatio >= 0');
  return data;
}

/** The breach settings in BuildWorld's form (rebuild interval in ticks). */
export function breachFor(data: CombatData): BreachData {
  const b = data.breach;
  return { base: b.base, perHp: b.perHp, hpStep: b.hpStep, rebuildTicks: Math.max(1, Math.round(b.rebuildSeconds * TICK_HZ)) };
}

export class Combat {
  readonly data: CombatData;
  /** Zombies killed this run (shot or by traps). */
  kills = 0;
  /** Of those, killed by traps. */
  trapKills = 0;
  /** Traps worn out and removed this run (not counted in `destroyed`). */
  trapsWorn = 0;
  /** Buildings destroyed this run (the Headquarters never counts: it stays at 0). */
  destroyed = 0;
  /** The Headquarters reached 0 HP (R9 ends the run on it). */
  hqDestroyed = false;
  private readonly world: BuildWorld;
  /** The hordes it fights; the Sim adds the wave and wanderer hordes after building them. */
  readonly hordes: Horde[];
  private readonly noFood: () => boolean;
  /** Seconds until each building (by id) may fire again. */
  private cooldown: number[] = [];
  /** Damage dealt to each building (by id) this tick. */
  private readonly dealt = new Map<number, number>();
  private shots: Shot[] = [];

  /** `noFood` says whether Watchtowers are idle (the economy's `towersIdle`). */
  constructor(world: BuildWorld, data: CombatData, hordes: Horde[], noFood: () => boolean) {
    this.world = world;
    this.data = data;
    this.hordes = hordes;
    this.noFood = noFood;
  }

  /** Advances one sim tick: zombies hit buildings, then the defences fire. */
  step(): void {
    this.melee();
    this.traps();
    this.shoot();
  }

  /** The shots fired since the last call (oldest first); clears them. */
  drainShots(): Shot[] {
    const s = this.shots;
    this.shots = [];
    return s;
  }

  /** The shooter stats of a building, if it fires. */
  shooter(b: Building): ShooterDef | undefined {
    return this.data.shooters[b.def.id];
  }

  private melee(): void {
    const { world } = this;
    const { cell, width } = world.grid;
    const occ = world.solid;
    const dps = this.data.zombies.damagePerSecond;
    this.dealt.clear();
    for (const h of this.hordes) {
      const reach = h.cfg.radius + this.data.zombies.reach;
      for (let i = 0; i < h.count; i++) {
        if (h.state[i] !== ZState.attack) continue;
        const t = h.target[i];
        if (t < 0) continue;
        const id = occ[t];
        if (id < 0) continue;
        // Touching the target cell: distance from the body centre to the cell's square.
        const tx = (t % width) * cell;
        const ty = Math.floor(t / width) * cell;
        const dx = Math.max(tx - h.x[i], 0, h.x[i] - (tx + cell));
        const dy = Math.max(ty - h.y[i], 0, h.y[i] - (ty + cell));
        if (dx * dx + dy * dy > reach * reach) continue;
        this.dealt.set(id, (this.dealt.get(id) ?? 0) + dps[h.variant[i]] * DT);
      }
    }
    for (const [id, dmg] of this.dealt) {
      const b = world.buildings[id];
      if (!b || b.hp < 0) continue;
      if (world.setHp(b, b.hp - dmg) > 0) continue;
      if (b === world.headquarters) this.hqDestroyed = true;
      else {
        world.remove(id);
        this.destroyed++;
      }
    }
  }

  private traps(): void {
    const { world } = this;
    const traps = this.data.traps;
    if (!traps) return;
    const { cell, width, height } = world.grid;
    const occ = world.occupancy;
    this.dealt.clear();
    for (const h of this.hordes) {
      // Backwards, so the swap-remove of a kill only moves an already-visited zombie into slot i.
      for (let i = h.count - 1; i >= 0; i--) {
        const cd = h.trapCd[i] - DT;
        h.trapCd[i] = cd > 0 ? cd : 0;
        if (cd > 0) continue;
        const cx = Math.floor(h.x[i] / cell);
        const cy = Math.floor(h.y[i] / cell);
        if (cx < 0 || cy < 0 || cx >= width || cy >= height) continue;
        const id = occ[cy * width + cx];
        if (id < 0) continue;
        const b = world.buildings[id];
        const t = traps[b.def.id];
        if (!t || b.hp <= 0) continue;
        h.trapCd[i] = t.interval;
        this.dealt.set(id, (this.dealt.get(id) ?? 0) + t.wear);
        h.hp[i] -= t.damage;
        if (h.hp[i] <= 0) {
          h.remove(i);
          this.kills++;
          this.trapKills++;
        }
      }
    }
    for (const [id, wear] of this.dealt) {
      const b = world.buildings[id];
      if (!b || b.hp < 0 || wear <= 0) continue;
      if (world.setHp(b, b.hp - wear) > 0) continue;
      world.remove(id);
      this.trapsWorn++;
    }
  }

  private shoot(): void {
    const { world } = this;
    const cell = world.grid.cell;
    const idle = this.noFood();
    for (const b of world.buildings) {
      if (b.hp <= 0) continue;
      const s = this.data.shooters[b.def.id];
      if (!s) continue;
      const cd = (this.cooldown[b.id] ?? 0) - DT;
      this.cooldown[b.id] = cd > 0 ? cd : 0;
      if (cd > 0 || (s.needsFood && idle)) continue;
      const half = (b.def.size * cell) / 2;
      const bx = b.cx * cell + half;
      const by = b.cy * cell + half;
      // Nearest zombie in range, over every horde.
      let best = (s.range * cell) ** 2;
      let bh: Horde | null = null;
      let bi = -1;
      for (const h of this.hordes) {
        for (let i = 0; i < h.count; i++) {
          const dx = h.x[i] - bx;
          const dy = h.y[i] - by;
          const d2 = dx * dx + dy * dy;
          if (d2 <= best) {
            best = d2;
            bh = h;
            bi = i;
          }
        }
      }
      if (!bh) continue;
      this.cooldown[b.id] = s.reload;
      bh.hp[bi] -= s.damage;
      const kill = bh.hp[bi] <= 0;
      if (this.shots.length < MAX_SHOTS) this.shots.push({ x0: bx, y0: by, x1: bh.x[bi], y1: bh.y[bi], kill });
      if (kill) {
        bh.remove(bi);
        this.kills++;
      }
    }
  }
}
