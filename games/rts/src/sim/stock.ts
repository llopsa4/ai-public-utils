/** The central stock (DESIGN §4): wood, scrap and food in one pool, capped by the Headquarters. Pure TS. */

export const RESOURCES = ['wood', 'scrap', 'food'] as const;
export type Resource = (typeof RESOURCES)[number];
export type Cost = Partial<Record<Resource, number>>;

export class Stock {
  wood = 0;
  scrap = 0;
  food = 0;
  cap: number;

  constructor(start: Cost, cap: number) {
    this.cap = cap;
    for (const r of RESOURCES) this[r] = Math.min(start[r] ?? 0, cap);
  }

  canAfford(cost: Cost): boolean {
    return RESOURCES.every((r) => (cost[r] ?? 0) <= this[r]);
  }

  /** Takes `cost` from stock; returns false and changes nothing if it is not affordable. */
  pay(cost: Cost): boolean {
    if (!this.canAfford(cost)) return false;
    for (const r of RESOURCES) this[r] -= cost[r] ?? 0;
    return true;
  }

  /** Changes the cap; stock above the new cap is lost (DESIGN §12). */
  setCap(cap: number): void {
    this.cap = cap;
    for (const r of RESOURCES) this[r] = Math.min(this[r], cap);
  }

  /** Adds up to the cap; returns the amount actually stored. */
  add(r: Resource, amount: number): number {
    const stored = Math.max(0, Math.min(amount, this.cap - this[r]));
    this[r] += stored;
    return stored;
  }
}
