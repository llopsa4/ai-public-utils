/**
 * Shared flow fields (DESIGN §9): one Dijkstra pass from the target cells over the whole grid gives
 * every cell its distance to the target and the neighbour to step to next. All zombies heading for
 * the same target read the same field, so pathing costs nothing per zombie. Pure TS, no Phaser.
 *
 * Moves are 8-way. A diagonal step is allowed only when both cells beside it are open, so a path
 * never cuts a wall corner. Costs are 10 straight and 14 diagonal.
 *
 * Breach cost (DESIGN §7, PLAN R8): an optional `extra` cost per cell is added for entering it. Buildings
 * are not blocked for the field but cost their remaining strength, so the crowd takes the cheapest way
 * in: an open gap when the detour is short, otherwise the weakest building. A cell with `extra > 0`
 * still counts as solid for the corner rule.
 */

export const UNREACHABLE = 0xffffffff;
const STRAIGHT = 10;
const DIAGONAL = 14;
/** Neighbour offsets: four straight first, then four diagonal. */
const DX = [1, -1, 0, 0, 1, 1, -1, -1];
const DY = [0, 0, 1, -1, 1, -1, 1, -1];

export class FlowField {
  readonly width: number;
  readonly height: number;
  /** Distance to the nearest target in tenths of a cell; `UNREACHABLE` if there is no path. */
  readonly dist: Uint32Array;
  /** The neighbour cell index to step to; -1 on a target cell or where there is no path. */
  readonly next: Int32Array;
  /** Bumped on every build, so users can tell the field changed. */
  version = 0;
  /** Dial's bucket queue: costs are small integers, so buckets beat a heap. Reused across builds; grows to the largest step cost + 1. */
  private readonly buckets: number[][] = [];

  constructor(width: number, height: number) {
    this.width = width;
    this.height = height;
    this.dist = new Uint32Array(width * height);
    this.next = new Int32Array(width * height);
    for (let i = 0; i <= DIAGONAL; i++) this.buckets.push([]);
  }

  /**
   * Rebuilds the field toward `targets` (cell indices). `blocked[i] !== 0` marks a cell zombies cannot
   * enter; a blocked target is ignored. `extra[i]` (optional) is the added cost of entering cell i, so
   * `dist[n]` is the cheapest sum of steps and entry costs from n into a target (targets' own entry cost
   * included), and `next[n]` the neighbour m with the lowest `dist[m] + extra[m]`.
   */
  build(blocked: Uint8Array, targets: readonly number[], extra?: Uint16Array): void {
    const { width: w, height: h, dist, next, buckets } = this;
    dist.fill(UNREACHABLE);
    next.fill(-1);
    let maxExtra = 0;
    if (extra) for (let i = 0; i < w * h; i++) if (extra[i] > maxExtra) maxExtra = extra[i];
    while (buckets.length <= DIAGONAL + maxExtra) buckets.push([]);
    for (const b of buckets) b.length = 0;
    const nb = buckets.length;
    const solid = (i: number) => blocked[i] !== 0 || (extra !== undefined && extra[i] > 0);
    let pending = 0;
    for (const t of targets) {
      if (t < 0 || t >= w * h || blocked[t] || dist[t] === 0) continue;
      dist[t] = 0;
      buckets[0].push(t);
      pending++;
    }
    let d = 0;
    while (pending > 0) {
      const bucket = buckets[d % nb];
      while (bucket.length > 0) {
        const c = bucket.pop()!;
        pending--;
        if (dist[c] !== d) continue; // stale entry: a shorter path reached it first
        const cx = c % w;
        const cy = (c - cx) / w;
        const enter = extra ? extra[c] : 0; // what a zombie pays to step from a neighbour into c
        for (let k = 0; k < 8; k++) {
          const nx = cx + DX[k];
          const ny = cy + DY[k];
          if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
          const n = ny * w + nx;
          if (blocked[n]) continue;
          if (k >= 4 && (solid(cy * w + nx) || solid(ny * w + cx))) continue;
          const nd = d + (k < 4 ? STRAIGHT : DIAGONAL) + enter;
          if (nd < dist[n]) {
            dist[n] = nd;
            buckets[nd % nb].push(n);
            pending++;
          }
        }
      }
      d++;
    }
    // Each reachable cell steps to its lowest neighbour (same corner rule as above).
    for (let c = 0; c < w * h; c++) {
      if (dist[c] === 0 || dist[c] === UNREACHABLE) continue;
      const cx = c % w;
      const cy = (c - cx) / w;
      let best = dist[c];
      let bestN = -1;
      for (let k = 0; k < 8; k++) {
        const nx = cx + DX[k];
        const ny = cy + DY[k];
        if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
        const n = ny * w + nx;
        if (blocked[n] || dist[n] === UNREACHABLE) continue;
        const via = dist[n] + (extra ? extra[n] : 0);
        if (via >= best) continue;
        if (k >= 4 && (solid(cy * w + nx) || solid(ny * w + cx))) continue;
        best = via;
        bestN = n;
      }
      next[c] = bestN;
    }
    this.version++;
  }
}
