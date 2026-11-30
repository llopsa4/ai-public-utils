// Ray's hut's resources (DESIGN §28 *Resources*): five stocks, their caps and their change since this morning.
// Food, scrap and ammo stay where the sim already spends them (the Base state's food and scrap, the mission's ammo);
// only wood and medicine are the hut's own. Pure TypeScript, no Phaser.

export const RESOURCES = ['food', 'wood', 'scrap', 'ammo', 'medicine'] as const;
export type Resource = (typeof RESOURCES)[number];
export type Amounts = Record<Resource, number>;

export interface Stock {
  wood: number;
  medicine: number;
  /** The most each stock can grow to; storehouses raise these (H8). */
  caps: Amounts;
  /** What there was at the last dawn (or the hut's first morning), for the trend. */
  morning: Amounts;
}

/** A state that holds the five resources. */
export interface Stocked {
  food: number;
  scrap: number;
  ammo: number;
  stock: Stock;
}

export function amount(s: Stocked, r: Resource): number {
  return r === 'wood' || r === 'medicine' ? s.stock[r] : s[r];
}

function put(s: Stocked, r: Resource, v: number): void {
  if (r === 'wood' || r === 'medicine') s.stock[r] = v;
  else s[r] = v;
}

export function amounts(s: Stocked): Amounts {
  return Object.fromEntries(RESOURCES.map((r) => [r, amount(s, r)])) as Amounts;
}

/**
 * Adds up to `n`, stopping at the cap, and returns what fit. A stock already over its cap (carried in from the
 * missions) keeps what it has.
 */
export function gain(s: Stocked, r: Resource, n: number): number {
  const fits = Math.max(0, Math.min(n, s.stock.caps[r] - amount(s, r)));
  put(s, r, amount(s, r) + fits);
  return fits;
}

/** Takes `n`, all or nothing. */
export function spend(s: Stocked, r: Resource, n: number): boolean {
  if (n > amount(s, r)) return false;
  put(s, r, amount(s, r) - n);
  return true;
}

/** The change since this morning. */
export function trend(s: Stocked, r: Resource): number {
  return amount(s, r) - s.stock.morning[r];
}

/** Dawn: the trend counts from here. */
export function startDay(s: Stocked): void {
  s.stock.morning = amounts(s);
}
