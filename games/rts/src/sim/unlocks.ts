/**
 * What the player may build (DESIGN §12; PLAN R13). The run starts with `start`; each dawn adds its list
 * from `unlocks.json`; research (R14) adds the rest through `unlock()`. Dawn `n` is the dawn after night
 * `n`, i.e. the clock's `dawn` event that begins day `n + 1`. `BuildWorld.isUnlocked` asks `has()`.
 * With no data every building is unlocked (tests and the bench). Pure TS, no Phaser.
 */

import type { Clock } from './clock';

export interface UnlocksData {
  start: string[];
  /** Key = dawn number (as text), value = building ids unlocked then. */
  dawn: Record<string, string[]>;
  /** Ids only research unlocks. */
  research: string[];
}

/** What the last dawn unlocked, for the banner. */
export interface UnlockNotice {
  dawn: number;
  ids: string[];
  /** Clock tick it happened at. */
  tick: number;
}

/** Validates the data file and returns it typed; throws a readable error. */
export function loadUnlocks(data: UnlocksData): UnlocksData {
  const seen = new Set<string>();
  const note = (id: unknown, where: string) => {
    if (typeof id !== 'string' || id === '') throw new Error(`unlocks: ${where} needs building ids as text`);
    if (seen.has(id)) throw new Error(`unlocks: "${id}" is listed twice`);
    seen.add(id);
  };
  data.start.forEach((id) => note(id, 'start'));
  for (const [k, ids] of Object.entries(data.dawn)) {
    if (!Number.isInteger(Number(k)) || Number(k) < 1) throw new Error(`unlocks: dawn key "${k}" must be a whole number >= 1`);
    ids.forEach((id) => note(id, `dawn ${k}`));
  }
  data.research.forEach((id) => note(id, 'research'));
  if (!data.start.includes('headquarters')) throw new Error('unlocks: start must include the headquarters');
  return data;
}

export class Unlocks {
  /** Bumped whenever the set grows, so views can redraw. */
  version = 0;
  notice: UnlockNotice | null = null;
  private readonly open = new Set<string>();
  private readonly data: UnlocksData | null;

  /** `data` null = everything unlocked. `clock` drives the dawn lists. */
  constructor(data: UnlocksData | null, clock?: Clock) {
    this.data = data && loadUnlocks(data);
    if (!this.data) return;
    this.data.start.forEach((id) => this.open.add(id));
    clock?.on((event, n) => {
      if (event === 'dawn') this.dawn(n - 1, clock.tick);
    });
  }

  has(id: string): boolean {
    return this.data === null || this.open.has(id);
  }

  /** Unlocks one building (research calls this). */
  unlock(id: string): void {
    if (this.data === null || this.open.has(id)) return;
    this.open.add(id);
    this.version++;
  }

  /** Applies the `n`-th dawn's list and records it for the banner. */
  dawn(n: number, tick = 0): void {
    const ids = (this.data?.dawn[String(n)] ?? []).filter((id) => !this.open.has(id));
    if (ids.length === 0) return;
    ids.forEach((id) => this.open.add(id));
    this.version++;
    this.notice = { dawn: n, ids, tick };
  }

  /** "Dawn 2" or "Research" for a locked building, else null (unlocked, or not named in the data). */
  lockLabel(id: string): string | null {
    if (this.has(id) || !this.data) return null;
    for (const [k, ids] of Object.entries(this.data.dawn)) if (ids.includes(id)) return `Dawn ${k}`;
    return this.data.research.includes(id) ? 'Research' : null;
  }

  /** Every id that is unlocked now (data mode only; empty means "all"). */
  get unlocked(): string[] {
    return [...this.open];
  }
}
