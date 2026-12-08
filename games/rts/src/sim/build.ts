/**
 * Buildings and placement (DESIGN §5, §6; PLAN R5). `BuildWorld` owns the buildings, which cells they
 * cover, the territory they claim, the stock that pays for them and the zombie flow field toward the
 * Headquarters, which it rebuilds whenever a building is added or removed.
 *
 * Breach cost (DESIGN §7; PLAN R8): for the flow field a building is not a wall but a costly cell whose
 * cost follows its remaining HP (in `hpStep` bands), so zombies favour gaps and weak walls. HP changes
 * mark the field stale; `refreshFlow()` rebuilds it at most once per `rebuildTicks`.
 *
 * Walkable buildings (the Spike trap, DESIGN §12; PLAN R16) take a cell in `occupancy` for placement but
 * are not in `blocked`, `breach` or `solid`: zombies walk over them and the flow field ignores them.
 * Pure TS, no Phaser.
 */

import { FlowField } from './flow';
import { CELL_KINDS, type Grid } from './grid';
import { type Cost, RESOURCES, Stock } from './stock';
import { Territory } from './territory';

export interface BuildingDef {
  id: string;
  name: string;
  /** Square footprint edge in cells. */
  size: number;
  hp: number;
  /** Territory radius in cells around the footprint centre. */
  territory: number;
  /** Production radius in cells (`sim/produce.ts`). */
  range: number;
  cost: Cost;
  /** Cannot be placed by the player (the Headquarters). */
  startOnly?: boolean;
  /** Placed by dragging a line of single cells. */
  line?: boolean;
  /** Added to the most of each resource the stock can hold: the Headquarters and each Storage shed (DESIGN §4, §12). */
  stockCap?: number;
  /** Most that may stand at once (the Workshop: 1); unlimited when absent. */
  max?: number;
  /** Buildings of one family are tiers of the same thing (walls); `tier` 1 is the one with a build button (DESIGN §12). */
  family?: string;
  tier?: number;
  /** Zombies walk over it: no blocking, no path cost, never attacked (the Spike trap, DESIGN §12). */
  walkable?: boolean;
}

export interface BuildingsData {
  stock: { start: Cost };
  headquarters: { cell: { cx: number; cy: number } };
  placeableOn: string[];
  buildings: BuildingDef[];
}

export interface Building {
  /** Index in `BuildWorld.buildings`; stable, never reused. */
  id: number;
  def: BuildingDef;
  /** Top-left cell of the footprint. */
  cx: number;
  cy: number;
  hp: number;
}

/** Breach cost tuning (combat.json `breach`). Costs are in the flow field's units: 10 = one straight cell. */
export interface BreachData {
  /** Cost of entering any building cell, however weak. */
  base: number;
  /** Added cost per remaining HP. */
  perHp: number;
  /** HP is rounded up to this step for the cost, so small hits do not stale the field. */
  hpStep: number;
  /** Most sim ticks between rebuilds caused by HP changes. */
  rebuildTicks: number;
}

export const BREACH_DEFAULTS: BreachData = { base: 20, perHp: 2, hpStep: 10, rebuildTicks: 20 };

/** Why a building cannot be upgraded: nothing there, no tiers, already the best researched, or too costly. */
export type UpgradeFail = 'none' | 'fixed' | 'best' | 'cost';

export type PlaceFail = 'unknown' | 'start-only' | 'locked' | 'bounds' | 'terrain' | 'occupied' | 'territory' | 'limit' | 'cost';

/** Validates the data file and returns it typed; throws a readable error. */
export function loadBuildings(data: BuildingsData): BuildingsData {
  const seen = new Set<string>();
  for (const b of data.buildings) {
    if (seen.has(b.id)) throw new Error(`buildings: duplicate id "${b.id}"`);
    seen.add(b.id);
    if (!(b.size >= 1) || !Number.isInteger(b.size)) throw new Error(`buildings: "${b.id}" needs an integer size >= 1`);
    if (!(b.hp > 0)) throw new Error(`buildings: "${b.id}" needs hp > 0`);
  }
  const hq = data.buildings.find((b) => b.id === 'headquarters');
  if (!hq) throw new Error('buildings: no headquarters');
  if (!((hq.stockCap ?? 0) > 0)) throw new Error('buildings: the headquarters needs stockCap > 0');
  for (const k of data.placeableOn) {
    if (!(CELL_KINDS as readonly string[]).includes(k)) throw new Error(`buildings: placeableOn names unknown kind "${k}"`);
  }
  return data;
}

/** Terrain zombies cannot enter. */
const BLOCKING_KINDS = ['water', 'ruin'];

export class BuildWorld {
  readonly grid: Grid;
  readonly data: BuildingsData;
  readonly defs = new Map<string, BuildingDef>();
  readonly buildings: Building[] = [];
  /** Building id covering each cell, or -1. Placement and `buildingAt` use it; walkable buildings included. */
  readonly occupancy: Int32Array;
  /** Like `occupancy` but only buildings zombies cannot walk through: what the horde attacks. */
  readonly solid: Int32Array;
  /** 1 where zombies cannot enter: blocking terrain plus every building footprint. */
  readonly blocked: Uint8Array;
  /** 1 on blocking terrain only (water, ruins): the zombie flow field's mask. */
  readonly terrain: Uint8Array;
  /** Flow-field cost of entering each building cell (0 off buildings). */
  readonly breach: Uint16Array;
  readonly breachCfg: BreachData;
  /** Bumped whenever any building's HP changes (damage, repair), so views can redraw. */
  hpVersion = 0;
  readonly territory: Territory;
  readonly stock: Stock;
  readonly flow: FlowField;
  /** Whether the player may build `id` yet (R13 unlocks); everything by default. */
  isUnlocked: (id: string) => boolean = () => true;
  /** Bumped whenever a building is added or removed. */
  version = 0;
  private readonly placeable: Uint8Array;
  private hq: Building | undefined;
  /** HP changed a breach cost since the last flow rebuild. */
  private flowStale = false;
  private ticksSinceFlow = 0;

  constructor(grid: Grid, data: BuildingsData, breach: BreachData = BREACH_DEFAULTS) {
    this.breachCfg = breach;
    this.grid = grid;
    this.data = loadBuildings(data);
    for (const d of data.buildings) this.defs.set(d.id, d);
    const n = grid.width * grid.height;
    this.occupancy = new Int32Array(n).fill(-1);
    this.solid = new Int32Array(n).fill(-1);
    this.blocked = new Uint8Array(n);
    this.terrain = new Uint8Array(n);
    this.breach = new Uint16Array(n);
    this.placeable = new Uint8Array(n);
    for (let i = 0; i < n; i++) {
      const kind = grid.kindAt(i % grid.width, Math.floor(i / grid.width))!;
      if (BLOCKING_KINDS.includes(kind)) this.blocked[i] = this.terrain[i] = 1;
      if (data.placeableOn.includes(kind)) this.placeable[i] = 1;
    }
    this.territory = new Territory(grid.width, grid.height);
    this.stock = new Stock(data.stock.start, this.defs.get('headquarters')!.stockCap!);
    this.flow = new FlowField(grid.width, grid.height);
    const { cx, cy } = data.headquarters.cell;
    const hq = this.add(this.defs.get('headquarters')!, cx, cy);
    if (!hq) throw new Error(`buildings: the Headquarters does not fit at ${cx},${cy}`);
    this.hq = hq;
    this.rebuildFlow();
  }

  get headquarters(): Building {
    return this.hq!;
  }

  /** Why `defId` cannot be placed with its top-left at (cx, cy) now, or null if it can. */
  check(defId: string, cx: number, cy: number): PlaceFail | null {
    const def = this.defs.get(defId);
    if (!def) return 'unknown';
    if (def.startOnly) return 'start-only';
    if (!this.isUnlocked(defId)) return 'locked';
    if (def.max !== undefined && this.count(defId) >= def.max) return 'limit';
    const fail = this.checkSite(def, cx, cy);
    if (fail) return fail;
    return this.stock.canAfford(this.bestDef(defId)!.cost) ? null : 'cost';
  }

  /** The definition a placement of `defId` builds: the best unlocked tier for a tier-1 building with a family, else itself. */
  bestDef(defId: string): BuildingDef | undefined {
    const def = this.defs.get(defId);
    if (!def?.family || (def.tier ?? 1) !== 1) return def;
    return this.bestOfFamily(def.family) ?? def;
  }

  /** The highest unlocked tier of a family. */
  bestOfFamily(family: string): BuildingDef | undefined {
    let best: BuildingDef | undefined;
    for (const d of this.defs.values()) {
      if (d.family !== family || !this.isUnlocked(d.id)) continue;
      if (!best || (d.tier ?? 1) > (best.tier ?? 1)) best = d;
    }
    return best;
  }

  /** Why the building at (cx, cy) cannot be upgraded to the best researched tier now, or null. */
  checkUpgrade(cx: number, cy: number): UpgradeFail | null {
    const b = this.buildingAt(cx, cy);
    if (!b) return 'none';
    const to = this.upgradeTarget(b);
    if (!b.def.family) return 'fixed';
    if (!to) return 'best';
    return this.stock.canAfford(upgradeCost(b.def, to)) ? null : 'cost';
  }

  /** Upgrades the building at (cx, cy) in place: pays the cost difference, raises max and current HP. */
  upgrade(cx: number, cy: number): UpgradeFail | null {
    const fail = this.checkUpgrade(cx, cy);
    if (fail) return fail;
    this.applyUpgrade(this.buildingAt(cx, cy)!);
    this.rebuildFlow();
    return null;
  }

  /**
   * Upgrades every upgradable building on the cells, in order, each paid as it goes; stops at the first
   * one that cannot be afforded. Rebuilds the flow field once. `fail` is the first reason a cell was
   * skipped or stopped the run (null when every cell was upgraded).
   */
  upgradeLine(cells: ReadonlyArray<readonly [number, number]>): { done: number; fail: UpgradeFail | null } {
    let done = 0;
    let fail: UpgradeFail | null = null;
    const seen = new Set<Building>();
    for (const [cx, cy] of cells) {
      const b = this.buildingAt(cx, cy);
      if (b && seen.has(b)) continue;
      if (b) seen.add(b);
      const f = this.checkUpgrade(cx, cy);
      if (f) {
        fail ??= f;
        if (f === 'cost') break;
        continue;
      }
      this.applyUpgrade(b!);
      done++;
    }
    if (done > 0) this.rebuildFlow();
    return { done, fail };
  }

  /** The better tier `b` would become, or undefined when it has none or is already the best researched. */
  private upgradeTarget(b: Building): BuildingDef | undefined {
    if (!b.def.family) return undefined;
    const best = this.bestOfFamily(b.def.family);
    return best && (best.tier ?? 1) > (b.def.tier ?? 1) ? best : undefined;
  }

  private applyUpgrade(b: Building): void {
    const to = this.upgradeTarget(b)!;
    this.stock.pay(upgradeCost(b.def, to));
    const gain = to.hp - b.def.hp;
    b.def = to;
    this.setHp(b, b.hp + gain); // max first, then current: breach cost follows the new HP
    this.hpVersion++;
    this.version++;
  }

  /** Places and pays for a building; returns it, or the reason it could not be placed. */
  place(defId: string, cx: number, cy: number): Building | PlaceFail {
    const fail = this.check(defId, cx, cy);
    if (fail) return fail;
    const def = this.bestDef(defId)!;
    this.stock.pay(def.cost);
    const b = this.add(def, cx, cy)!;
    if (!def.walkable) this.rebuildFlow();
    return b;
  }

  /**
   * Places a line of wall cells (the cells from `lineCells`), in order, each paid for as it goes; stops at
   * the first cell that cannot be afforded. Cells that are invalid for other reasons are skipped.
   * Rebuilds the flow field once. Returns how many were placed.
   */
  placeLine(defId: string, cells: ReadonlyArray<readonly [number, number]>): number {
    const def = this.bestDef(defId);
    if (!def || def.startOnly || !this.isUnlocked(defId)) return 0;
    let placed = 0;
    for (const [cx, cy] of cells) {
      if (def.max !== undefined && this.count(defId) >= def.max) break;
      const fail = this.checkSite(def, cx, cy);
      if (fail) continue;
      if (!this.stock.pay(def.cost)) break;
      this.add(def, cx, cy);
      placed++;
    }
    if (placed > 0 && !def.walkable) this.rebuildFlow();
    return placed;
  }

  /** Removes a building (R8: destroyed). The Headquarters cannot be removed here. */
  remove(id: number): void {
    const b = this.buildings[id];
    if (!b || b === this.hq || b.hp < 0) return;
    const { size } = b.def;
    for (let y = b.cy; y < b.cy + size; y++) {
      for (let x = b.cx; x < b.cx + size; x++) {
        const i = y * this.grid.width + x;
        this.occupancy[i] = -1;
        this.solid[i] = -1;
        this.blocked[i] = this.terrain[i];
        this.breach[i] = 0;
      }
    }
    b.hp = -1; // marks it gone; the slot is kept so ids stay stable
    this.territory.clear();
    for (const o of this.buildings) if (o.hp >= 0) this.stampTerritory(o);
    this.version++;
    this.updateCap();
    if (!b.def.walkable) this.rebuildFlow();
  }

  /** How many buildings of this kind stand now. */
  count(defId: string): number {
    let n = 0;
    for (const b of this.buildings) if (b.hp >= 0 && b.def.id === defId) n++;
    return n;
  }

  /** The live building covering a cell, if any. */
  buildingAt(cx: number, cy: number): Building | undefined {
    if (!this.grid.inBounds(cx, cy)) return undefined;
    const id = this.occupancy[cy * this.grid.width + cx];
    return id < 0 ? undefined : this.buildings[id];
  }

  /**
   * Sets a building's HP (clamped to 0..max) and updates its breach cost; returns the new HP. Does not
   * destroy it: the caller removes a building at 0 (the Headquarters stays, its loss ends the run).
   */
  setHp(b: Building, hp: number): number {
    if (b.hp < 0) return b.hp;
    const v = Math.max(0, Math.min(b.def.hp, hp));
    if (v === b.hp) return v;
    b.hp = v;
    this.hpVersion++;
    if (b.def.walkable) return v; // no breach cost to follow
    const cost = this.breachCost(b);
    const w = this.grid.width;
    if (this.breach[b.cy * w + b.cx] !== cost) {
      this.stampBreach(b, cost);
      this.flowStale = true;
    }
    return v;
  }

  /** Call once per sim tick: rebuilds the flow field if HP changes made it stale and enough ticks passed. */
  refreshFlow(): void {
    this.ticksSinceFlow++;
    if (this.flowStale && this.ticksSinceFlow >= this.breachCfg.rebuildTicks) this.rebuildFlow();
  }

  /** The flow-field cost of entering one of this building's cells at its current HP. */
  breachCost(b: Building): number {
    const { base, perHp, hpStep } = this.breachCfg;
    // The Headquarters is the goal, not a way through: a flat cost keeps its damage from staling the field.
    if (b.def.startOnly) return Math.max(1, base);
    const banded = Math.ceil(Math.max(0, b.hp) / hpStep) * hpStep;
    return Math.min(0xffff, Math.max(1, Math.round(base + banded * perHp)));
  }

  /** Recomputes the shared flow field toward the Headquarters' cells, buildings costed by strength. */
  rebuildFlow(): void {
    const hq = this.hq;
    if (!hq) return;
    const w = this.grid.width;
    const s = hq.def.size;
    const targets: number[] = [];
    for (let y = hq.cy; y < hq.cy + s; y++) for (let x = hq.cx; x < hq.cx + s; x++) targets.push(y * w + x);
    this.flow.build(this.terrain, targets, this.breach);
    this.flowStale = false;
    this.ticksSinceFlow = 0;
  }

  private stampBreach(b: Building, cost: number): void {
    const w = this.grid.width;
    for (let y = b.cy; y < b.cy + b.def.size; y++) for (let x = b.cx; x < b.cx + b.def.size; x++) this.breach[y * w + x] = cost;
  }

  /** Footprint, terrain, occupancy and territory checks (not cost). The Headquarters skips territory. */
  private checkSite(def: BuildingDef, cx: number, cy: number): PlaceFail | null {
    const { width: w, height: h } = this.grid;
    const s = def.size;
    if (cx < 0 || cy < 0 || cx + s > w || cy + s > h) return 'bounds';
    let outside = false;
    for (let y = cy; y < cy + s; y++) {
      for (let x = cx; x < cx + s; x++) {
        const i = y * w + x;
        if (!this.placeable[i]) return 'terrain';
        if (this.occupancy[i] >= 0) return 'occupied';
        if (this.hq && !this.territory.mask[i]) outside = true;
      }
    }
    return outside ? 'territory' : null;
  }

  private add(def: BuildingDef, cx: number, cy: number): Building | null {
    if (this.hq && this.checkSite(def, cx, cy)) return null;
    if (!this.hq) {
      // The Headquarters: terrain and occupancy only.
      const { width: w } = this.grid;
      for (let y = cy; y < cy + def.size; y++) {
        for (let x = cx; x < cx + def.size; x++) {
          if (!this.grid.inBounds(x, y) || !this.placeable[y * w + x]) return null;
        }
      }
    }
    const b: Building = { id: this.buildings.length, def, cx, cy, hp: def.hp };
    this.buildings.push(b);
    const w = this.grid.width;
    for (let y = cy; y < cy + def.size; y++) {
      for (let x = cx; x < cx + def.size; x++) {
        this.occupancy[y * w + x] = b.id;
        if (def.walkable) continue;
        this.solid[y * w + x] = b.id;
        this.blocked[y * w + x] = 1;
      }
    }
    if (!def.walkable) this.stampBreach(b, this.breachCost(b));
    this.stampTerritory(b);
    this.version++;
    this.updateCap();
    return b;
  }

  /** Stock cap = every standing building's `stockCap` (Headquarters + sheds); trims stock above it. */
  private updateCap(): void {
    let cap = 0;
    for (const o of this.buildings) if (o.hp >= 0) cap += o.def.stockCap ?? 0;
    if (cap !== this.stock.cap) this.stock.setCap(cap);
  }

  private stampTerritory(b: Building): void {
    const half = b.def.size / 2;
    this.territory.stamp(b.cx + half, b.cy + half, b.def.territory);
  }
}

/** What upgrading from `from` to `to` costs: the per-resource difference, never negative. */
export function upgradeCost(from: BuildingDef, to: BuildingDef): Cost {
  const cost: Cost = {};
  for (const r of RESOURCES) {
    const d = (to.cost[r] ?? 0) - (from.cost[r] ?? 0);
    if (d > 0) cost[r] = d;
  }
  return cost;
}

/** Cells on the straight line from (x0, y0) to (x1, y1), both included (Bresenham). Used for wall drags. */
export function lineCells(x0: number, y0: number, x1: number, y1: number): Array<[number, number]> {
  const out: Array<[number, number]> = [];
  const dx = Math.abs(x1 - x0);
  const dy = -Math.abs(y1 - y0);
  const sx = x0 < x1 ? 1 : -1;
  const sy = y0 < y1 ? 1 : -1;
  let err = dx + dy;
  let x = x0;
  let y = y0;
  for (;;) {
    out.push([x, y]);
    if (x === x1 && y === y1) break;
    const e2 = 2 * err;
    if (e2 >= dy) {
      err += dy;
      x += sx;
    }
    if (e2 <= dx) {
      err += dx;
      y += sy;
    }
  }
  return out;
}
