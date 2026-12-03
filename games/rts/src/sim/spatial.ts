/**
 * Spatial hash for neighbour queries (DESIGN §9): a uniform grid of buckets rebuilt each tick by a
 * counting sort, so building is O(n), allocates nothing and queries touch only nearby buckets.
 * Pure TS, no Phaser.
 *
 * After `build`, the entities in bucket b are `items[start[b]] .. items[start[b + 1] - 1]`.
 */
export class SpatialHash {
  readonly size: number;
  readonly cols: number;
  readonly rows: number;
  /** Bucket b's entities start at `start[b]`; `start[cols * rows]` is the entity count. */
  readonly start: Int32Array;
  /** Entity indices sorted by bucket. */
  items: Int32Array;
  private bucketOf: Int32Array;
  /** Write position per bucket during `build`. */
  private readonly cursor: Int32Array;

  /** Covers a world of `worldW` × `worldH` with square buckets of edge `size`; positions outside clamp. */
  constructor(worldW: number, worldH: number, size: number, capacity: number) {
    this.size = size;
    this.cols = Math.max(1, Math.ceil(worldW / size));
    this.rows = Math.max(1, Math.ceil(worldH / size));
    this.start = new Int32Array(this.cols * this.rows + 1);
    this.items = new Int32Array(capacity);
    this.bucketOf = new Int32Array(capacity);
    this.cursor = new Int32Array(this.start.length);
  }

  /** The bucket column for a world x (clamped to the grid). */
  col(x: number): number {
    const c = Math.floor(x / this.size);
    return c < 0 ? 0 : c >= this.cols ? this.cols - 1 : c;
  }

  /** The bucket row for a world y (clamped to the grid). */
  row(y: number): number {
    const r = Math.floor(y / this.size);
    return r < 0 ? 0 : r >= this.rows ? this.rows - 1 : r;
  }

  /** Sorts entities 0..count-1 into buckets by position. */
  build(xs: Float32Array, ys: Float32Array, count: number): void {
    if (count > this.items.length) {
      this.items = new Int32Array(count);
      this.bucketOf = new Int32Array(count);
    }
    const { start, items, bucketOf, cols } = this;
    const n = start.length - 1;
    start.fill(0);
    for (let i = 0; i < count; i++) {
      const b = this.row(ys[i]) * cols + this.col(xs[i]);
      bucketOf[i] = b;
      start[b + 1]++;
    }
    for (let b = 0; b < n; b++) start[b + 1] += start[b];
    const cursor = this.cursor;
    cursor.set(start);
    for (let i = 0; i < count; i++) items[cursor[bucketOf[i]]++] = i;
  }

  /**
   * Calls `visit(j)` for every entity in the buckets overlapping the square of half-size `r` around
   * (x, y). Callers still check the real distance. Allocation-free if `visit` is not a new closure.
   */
  query(x: number, y: number, r: number, visit: (j: number) => void): void {
    const c0 = this.col(x - r);
    const c1 = this.col(x + r);
    const r0 = this.row(y - r);
    const r1 = this.row(y + r);
    const { start, items, cols } = this;
    for (let row = r0; row <= r1; row++) {
      for (let col = c0; col <= c1; col++) {
        const b = row * cols + col;
        for (let k = start[b]; k < start[b + 1]; k++) visit(items[k]);
      }
    }
  }
}
