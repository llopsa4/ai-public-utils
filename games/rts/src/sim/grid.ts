/** The map grid: one terrain kind per cell, parsed from `src/data/map01.json`. Pure TS, no Phaser. */

export const CELL_KINDS = ['grass', 'forest', 'field', 'ruin', 'road', 'water'] as const;
export type CellKind = (typeof CELL_KINDS)[number];

/** Shape of a map file: `rows` are strings of legend characters, one character per cell. */
export interface MapData {
  /** Cell edge length in world units (pixels at zoom 1). */
  cell: number;
  legend: Record<string, string>;
  rows: string[];
}

export class Grid {
  readonly width: number;
  readonly height: number;
  readonly cell: number;
  /** Index into `CELL_KINDS` per cell, row-major. */
  readonly kinds: Uint8Array;

  private constructor(width: number, height: number, cell: number, kinds: Uint8Array) {
    this.width = width;
    this.height = height;
    this.cell = cell;
    this.kinds = kinds;
  }

  /** Parses and validates map data; throws a readable error on malformed input. */
  static fromData(data: MapData): Grid {
    const { cell, legend, rows } = data;
    if (!(cell > 0)) throw new Error('map: cell size must be positive');
    if (rows.length === 0) throw new Error('map: no rows');
    const width = rows[0].length;
    if (width === 0) throw new Error('map: empty row');
    const lookup = new Map<string, number>();
    for (const [ch, kind] of Object.entries(legend)) {
      const index = (CELL_KINDS as readonly string[]).indexOf(kind);
      if (index < 0) throw new Error(`map: legend "${ch}" names unknown kind "${kind}"`);
      lookup.set(ch, index);
    }
    const kinds = new Uint8Array(width * rows.length);
    rows.forEach((row, y) => {
      if (row.length !== width) throw new Error(`map: row ${y} has ${row.length} cells, expected ${width}`);
      for (let x = 0; x < width; x++) {
        const index = lookup.get(row[x]);
        if (index === undefined) throw new Error(`map: row ${y}, column ${x}: "${row[x]}" is not in the legend`);
        kinds[y * width + x] = index;
      }
    });
    return new Grid(width, rows.length, cell, kinds);
  }

  get worldWidth(): number {
    return this.width * this.cell;
  }

  get worldHeight(): number {
    return this.height * this.cell;
  }

  inBounds(cx: number, cy: number): boolean {
    return cx >= 0 && cy >= 0 && cx < this.width && cy < this.height;
  }

  /** The kind at a cell, or `undefined` outside the map. */
  kindAt(cx: number, cy: number): CellKind | undefined {
    return this.inBounds(cx, cy) ? CELL_KINDS[this.kinds[cy * this.width + cx]] : undefined;
  }

  /** The cell column/row containing a world position (may be outside the map). */
  cellAt(wx: number, wy: number): { cx: number; cy: number } {
    return { cx: Math.floor(wx / this.cell), cy: Math.floor(wy / this.cell) };
  }
}
