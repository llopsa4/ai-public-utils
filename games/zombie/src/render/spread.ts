/**
 * Raiders drawn apart (DESIGN §25 *Drawn apart*): walking units have no separation, so a wave can stand on one
 * tile. These offsets, in tiles, move only the drawing and the click target; the sim never sees them. Pure.
 */
export interface Offset {
  readonly dx: number;
  readonly dy: number;
}

interface Placed {
  readonly id: string;
  readonly x: number;
  readonly y: number;
}

export const SPREAD_NEAR = 0.5; // tiles: closer than this counts as the same spot
export const SPREAD_MAX = 0.75; // tiles: no figure is drawn further than this from where it stands
const EASE_MS = 120;
const SETTLED = 0.005;

/**
 * An offset for every unit that shares its spot with another; a unit on its own gets none. Units are taken in
 * id order, so the order of the list does not matter and each keeps its place while the group holds together.
 * A group stands on a ring round its first member, starting at screen right (tile direction 1, -1).
 */
export function spreadOffsets(units: readonly Placed[]): Map<string, Offset> {
  const groups: Placed[][] = [];
  for (const u of [...units].sort((a, b) => a.id.localeCompare(b.id, 'en', { numeric: true }))) {
    const g = groups.find((g) => Math.hypot(u.x - g[0]!.x, u.y - g[0]!.y) <= SPREAD_NEAR);
    if (g) g.push(u);
    else groups.push([u]);
  }
  const out = new Map<string, Offset>();
  for (const g of groups) {
    if (g.length < 2) continue;
    const r = Math.min(SPREAD_MAX, 0.3 + 0.1 * g.length);
    g.forEach((u, i) => {
      const a = -Math.PI / 4 + (2 * Math.PI * i) / g.length;
      const dx = g[0]!.x + r * Math.cos(a) - u.x;
      const dy = g[0]!.y + r * Math.sin(a) - u.y;
      const k = Math.min(1, SPREAD_MAX / Math.hypot(dx, dy));
      out.set(u.id, { dx: dx * k, dy: dy * k });
    });
  }
  return out;
}

/** The offsets `dt` ms later, on their way from `current` to `target`, so nothing jumps. One that has gone home is dropped. */
export function easeOffsets(current: ReadonlyMap<string, Offset>, target: ReadonlyMap<string, Offset>, dt: number): Map<string, Offset> {
  const k = 1 - Math.exp(-dt / EASE_MS);
  const out = new Map<string, Offset>();
  for (const id of new Set([...current.keys(), ...target.keys()])) {
    const from = current.get(id) ?? { dx: 0, dy: 0 };
    const to = target.get(id) ?? { dx: 0, dy: 0 };
    const next = { dx: from.dx + (to.dx - from.dx) * k, dy: from.dy + (to.dy - from.dy) * k };
    if (target.has(id) || Math.hypot(next.dx, next.dy) > SETTLED) out.set(id, next);
  }
  return out;
}
