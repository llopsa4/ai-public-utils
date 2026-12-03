/**
 * Production and upkeep (DESIGN §4; PLAN R6). Gatherers earn a resource from the terrain cells inside
 * their range; the Headquarters and every Watchtower eat food. Both are rates per day, spread evenly
 * over the ticks of a day, so the economy only needs the length of a day from the clock. Whole units move in and out of the stock;
 * the fractions wait in per-resource accumulators. Pure TS, no Phaser.
 */

import { TICK_HZ } from '../config';
import type { Building, BuildWorld } from './build';
import { CELL_KINDS } from './grid';
import { RESOURCES, type Resource } from './stock';

export interface ResourceInfo {
  id: Resource;
  name: string;
  about: string;
}

export interface ProducerDef {
  resource: Resource;
  kinds: string[];
  perCellPerDay: number;
}

export interface ResourcesData {
  resources: ResourceInfo[];
  /** Keyed by building id. */
  producers: Record<string, ProducerDef>;
  /** Keyed by building id; amounts per day. */
  upkeep: Record<string, Partial<Record<Resource, number>>>;
}

/** Validates the data file and returns it typed; throws a readable error. */
export function loadResources(data: ResourcesData, world?: BuildWorld): ResourcesData {
  for (const r of RESOURCES) {
    if (!data.resources.some((i) => i.id === r)) throw new Error(`resources: no entry for "${r}"`);
  }
  const known = (id: string) => !world || world.defs.has(id);
  for (const [id, p] of Object.entries(data.producers)) {
    if (!known(id)) throw new Error(`resources: producer "${id}" is not a building`);
    if (!(RESOURCES as readonly string[]).includes(p.resource)) throw new Error(`resources: producer "${id}" makes unknown "${p.resource}"`);
    if (!(p.perCellPerDay >= 0)) throw new Error(`resources: producer "${id}" needs perCellPerDay >= 0`);
    for (const k of p.kinds) {
      if (!(CELL_KINDS as readonly string[]).includes(k)) throw new Error(`resources: producer "${id}" names unknown kind "${k}"`);
    }
  }
  for (const id of Object.keys(data.upkeep)) {
    if (!known(id)) throw new Error(`resources: upkeep names "${id}", which is not a building`);
  }
  return data;
}

/** How many cells of `kinds` lie within `range` cells of the building's centre (the territory's circle rule). */
export function cellsInRange(world: BuildWorld, b: Building, kinds: readonly string[]): number {
  const range = b.def.range;
  if (range <= 0) return 0;
  const g = world.grid;
  const half = b.def.size / 2;
  const ccx = b.cx + half;
  const ccy = b.cy + half;
  const r2 = range * range;
  const wanted = new Set(kinds.map((k) => (CELL_KINDS as readonly string[]).indexOf(k)));
  let n = 0;
  for (let y = Math.max(0, Math.floor(ccy - range)); y <= Math.min(g.height - 1, Math.ceil(ccy + range)); y++) {
    for (let x = Math.max(0, Math.floor(ccx - range)); x <= Math.min(g.width - 1, Math.ceil(ccx + range)); x++) {
      const dx = x + 0.5 - ccx;
      const dy = y + 0.5 - ccy;
      if (dx * dx + dy * dy <= r2 && wanted.has(g.kinds[y * g.width + x])) n++;
    }
  }
  return n;
}

type Rates = Record<Resource, number>;
const zero = (): Rates => ({ wood: 0, scrap: 0, food: 0 });

export class Economy {
  readonly data: ResourcesData;
  /** Production per day by resource, from the live gatherers. */
  readonly production: Rates = zero();
  /** Upkeep per day by resource, from the live eaters. */
  readonly upkeep: Rates = zero();
  /** True while there is no food in stock: Watchtowers do not fire and are drawn idle (DESIGN §4). */
  towersIdle = false;
  /** Bumped when `towersIdle` flips, so the view knows to redraw. */
  idleVersion = 0;
  private readonly world: BuildWorld;
  private readonly gain = zero();
  private readonly owed = zero();
  private readonly dayTicks: number;
  private ratesVersion = -1;

  /** `cycleSeconds` is one day plus its night, from the clock (`Clock.cycleSeconds`): what "per day" spans. */
  constructor(world: BuildWorld, data: ResourcesData, cycleSeconds: number) {
    if (!(cycleSeconds > 0)) throw new Error('economy: cycleSeconds must be positive');
    this.world = world;
    this.data = loadResources(data, world);
    this.dayTicks = cycleSeconds * TICK_HZ;
    this.refreshRates();
    this.updateIdle();
  }

  /** Production per day of one gatherer (cells in range × rate), for tooltips. */
  gathererRate(b: Building): number {
    const p = this.data.producers[b.def.id];
    return p ? cellsInRange(this.world, b, p.kinds) * p.perCellPerDay : 0;
  }

  /** The stock this economy fills (for the HUD). */
  stock(): BuildWorld['stock'] {
    return this.world.stock;
  }

  /** Net change per day of a resource, production minus upkeep. */
  net(r: Resource): number {
    return this.production[r] - this.upkeep[r];
  }

  /** Advances one sim tick: gathers, eats, and updates whether Watchtowers are idle. */
  step(): void {
    if (this.ratesVersion !== this.world.version) this.refreshRates();
    const stock = this.world.stock;
    for (const r of RESOURCES) {
      this.gain[r] += this.production[r] / this.dayTicks;
      const whole = Math.floor(this.gain[r]);
      if (whole > 0) {
        this.gain[r] -= whole;
        stock.add(r, whole);
      }
      // At the cap the fraction is thrown away, so a full stock does not bank a burst for later.
      if (stock[r] >= stock.cap) this.gain[r] = 0;
      this.owed[r] += this.upkeep[r] / this.dayTicks;
      while (this.owed[r] >= 1 && stock[r] >= 1) {
        stock[r] -= 1;
        this.owed[r] -= 1;
      }
      // Hunger does not pile up a debt: at most one unit stays owed.
      if (this.owed[r] > 1) this.owed[r] = 1;
    }
    this.updateIdle();
  }

  /** Runs `n` ticks (tests and `lp.step`). */
  run(n: number): void {
    for (let i = 0; i < n; i++) this.step();
  }

  private updateIdle(): void {
    const idle = this.world.stock.food < 1;
    if (idle !== this.towersIdle) {
      this.towersIdle = idle;
      this.idleVersion++;
    }
  }

  private refreshRates(): void {
    this.ratesVersion = this.world.version;
    for (const r of RESOURCES) {
      this.production[r] = 0;
      this.upkeep[r] = 0;
    }
    for (const b of this.world.buildings) {
      if (b.hp < 0) continue;
      const p = this.data.producers[b.def.id];
      if (p) this.production[p.resource] += cellsInRange(this.world, b, p.kinds) * p.perCellPerDay;
      const u = this.data.upkeep[b.def.id];
      if (u) for (const r of RESOURCES) this.upkeep[r] += u[r] ?? 0;
    }
  }
}
