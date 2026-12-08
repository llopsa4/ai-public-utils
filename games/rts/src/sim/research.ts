/**
 * Workshop research (DESIGN §12; PLAN R14). The player starts one item: its cost is paid up front, then
 * `seconds` of game time pass and `Unlocks.unlock(id)` opens it. One item at a time. Progress only runs
 * while a Workshop stands; losing it pauses and keeps the progress, rebuilding resumes. Pure TS, no Phaser.
 */

import { TICK_HZ } from '../config';
import type { BuildWorld } from './build';
import type { Cost } from './stock';
import type { Unlocks } from './unlocks';

export interface ResearchItem {
  /** The building id it unlocks. */
  id: string;
  name: string;
  cost: Cost;
  seconds: number;
}

export interface ResearchData {
  items: ResearchItem[];
}

export type ResearchFail = 'unknown' | 'done' | 'busy' | 'no-workshop' | 'cost';

/** Validates the data file (and, when given, that every item is one `unlocks.json` leaves to research). */
export function loadResearch(data: ResearchData, researchIds?: string[]): ResearchData {
  const seen = new Set<string>();
  for (const it of data.items) {
    if (seen.has(it.id)) throw new Error(`research: duplicate id "${it.id}"`);
    seen.add(it.id);
    if (!(it.seconds > 0)) throw new Error(`research: "${it.id}" needs seconds > 0`);
    if (researchIds && !researchIds.includes(it.id)) throw new Error(`research: "${it.id}" is not in unlocks.json research`);
  }
  return data;
}

export const WORKSHOP_ID = 'workshop';

export class Research {
  /** Bumped on start and on completion, so views can redraw. */
  version = 0;
  /** The item being researched and the ticks it still needs, or null. */
  active: { id: string; left: number; total: number } | null = null;
  /** Id of the item finished most recently (for the message). */
  lastDone: string | null = null;
  readonly items: ResearchItem[];
  private readonly byId = new Map<string, ResearchItem>();

  constructor(
    private readonly world: BuildWorld,
    data: ResearchData,
    private readonly unlocks: Unlocks,
  ) {
    this.items = data.items;
    for (const it of data.items) this.byId.set(it.id, it);
  }

  get workshopStands(): boolean {
    return this.world.count(WORKSHOP_ID) > 0;
  }

  /** An item is researched once the build list has it (also true for everything when unlocks are off). */
  isDone(id: string): boolean {
    return this.unlocks.has(id);
  }

  /** Progress of the active item, 0..1 (0 when none). */
  get progress(): number {
    const a = this.active;
    return a ? 1 - a.left / a.total : 0;
  }

  /** Active but waiting for a Workshop. */
  get paused(): boolean {
    return this.active !== null && !this.workshopStands;
  }

  /** Why `id` cannot be started now, or null. */
  check(id: string): ResearchFail | null {
    const it = this.byId.get(id);
    if (!it) return 'unknown';
    if (this.isDone(id)) return 'done';
    if (this.active) return 'busy';
    if (!this.workshopStands) return 'no-workshop';
    return this.world.stock.canAfford(it.cost) ? null : 'cost';
  }

  /** Pays and starts `id`; returns the reason it could not. */
  start(id: string): ResearchFail | null {
    const fail = this.check(id);
    if (fail) return fail;
    const it = this.byId.get(id)!;
    this.world.stock.pay(it.cost);
    const total = Math.max(1, Math.round(it.seconds * TICK_HZ));
    this.active = { id, left: total, total };
    this.version++;
    return null;
  }

  /** One sim tick. */
  step(): void {
    const a = this.active;
    if (!a || !this.workshopStands) return;
    if (--a.left > 0) return;
    this.active = null;
    this.lastDone = a.id;
    this.unlocks.unlock(a.id);
    this.version++;
  }
}
