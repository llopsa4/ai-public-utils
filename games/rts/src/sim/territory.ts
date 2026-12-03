/**
 * Territory (DESIGN §6): the Headquarters claims a radius and each building extends it. Building is
 * allowed only inside it. A mask of cells, stamped with a circle per building. Pure TS.
 */

export class Territory {
  readonly width: number;
  readonly height: number;
  /** 1 where the cell is claimed. */
  readonly mask: Uint8Array;
  /** Bumped on every change, so the overlay knows when to redraw. */
  version = 0;

  constructor(width: number, height: number) {
    this.width = width;
    this.height = height;
    this.mask = new Uint8Array(width * height);
  }

  /** Claims every cell whose centre lies within `radius` cells of (`ccx`, `ccy`), a centre in cell units. */
  stamp(ccx: number, ccy: number, radius: number): void {
    if (radius <= 0) return;
    const r2 = radius * radius;
    const x0 = Math.max(0, Math.floor(ccx - radius));
    const x1 = Math.min(this.width - 1, Math.ceil(ccx + radius));
    const y0 = Math.max(0, Math.floor(ccy - radius));
    const y1 = Math.min(this.height - 1, Math.ceil(ccy + radius));
    for (let y = y0; y <= y1; y++) {
      for (let x = x0; x <= x1; x++) {
        const dx = x + 0.5 - ccx;
        const dy = y + 0.5 - ccy;
        if (dx * dx + dy * dy <= r2) this.mask[y * this.width + x] = 1;
      }
    }
    this.version++;
  }

  clear(): void {
    this.mask.fill(0);
    this.version++;
  }

  contains(cx: number, cy: number): boolean {
    return cx >= 0 && cy >= 0 && cx < this.width && cy < this.height && this.mask[cy * this.width + cx] === 1;
  }
}
