/** Map loading and grid queries. Pure TypeScript: no Phaser import. */

export type TileKind = 'wall' | 'floor' | 'pump' | 'cover' | 'walkway' | 'entry' | 'cell' | 'exit';

export type GuardKind = 'blade' | 'lookout';

export interface Point {
  x: number;
  y: number;
}

export interface TurtleStart extends Point {
  id: string;
}

export interface GuardStart extends Point {
  id: string;
  kind: GuardKind;
  /** Patrol waypoints, walked in order and looped. Empty for a guard who holds a post. */
  route: Point[];
  /** The tile the guard holds once the alarm sounds. Defaults to the start tile. */
  post: Point;
}

/** A guard as written in a mission file: route waypoints are `[x, y]` pairs. */
export interface GuardData extends Point {
  id: string;
  kind: GuardKind;
  route?: [number, number][];
  /** The `[x, y]` tile held after the alarm. */
  post?: [number, number];
}

/** The shape of a mission file such as `data/rescue.json`. */
export interface MapData {
  name: string;
  legend: Record<string, TileKind>;
  rows: string[];
  turtles: TurtleStart[];
  guards: GuardData[];
}

export interface Grid {
  name: string;
  width: number;
  height: number;
  /** `tiles[y][x]` */
  tiles: TileKind[][];
  turtles: TurtleStart[];
  guards: GuardStart[];
}

export function parseMap(data: MapData): Grid {
  const height = data.rows.length;
  const width = data.rows[0]?.length ?? 0;
  const tiles = data.rows.map((row, y) => {
    if (row.length !== width) throw new Error(`Map row ${y} is ${row.length} wide, expected ${width}.`);
    return [...row].map((ch, x) => {
      const kind = data.legend[ch];
      if (!kind) throw new Error(`Unknown map symbol "${ch}" at ${x},${y}.`);
      return kind;
    });
  });
  const guards: GuardStart[] = data.guards.map((g) => ({ id: g.id, kind: g.kind, x: g.x, y: g.y, route: (g.route ?? []).map(([x, y]) => ({ x, y })), post: g.post ? { x: g.post[0], y: g.post[1] } : { x: g.x, y: g.y } }));
  const grid: Grid = { name: data.name, width, height, tiles, turtles: data.turtles, guards };
  for (const unit of [...data.turtles, ...guards]) {
    if (!inBounds(grid, unit.x, unit.y)) throw new Error(`Unit ${unit.id} starts off the map.`);
  }
  for (const g of guards) {
    for (const p of g.route) {
      if (!isWalkable(grid, p.x, p.y)) throw new Error(`Guard ${g.id} has a route waypoint on a blocked tile at ${p.x},${p.y}.`);
    }
    if (g.kind === 'blade' && !isWalkable(grid, g.post.x, g.post.y)) throw new Error(`Guard ${g.id} has its alarm post on a blocked tile.`);
  }
  return grid;
}

export function inBounds(grid: Grid, x: number, y: number): boolean {
  return x >= 0 && y >= 0 && x < grid.width && y < grid.height;
}

export function tileAt(grid: Grid, x: number, y: number): TileKind | undefined {
  return inBounds(grid, x, y) ? grid.tiles[y][x] : undefined;
}

/** Tiles that block movement for the squad. Cover and walkways are not walked on. */
export function isWalkable(grid: Grid, x: number, y: number): boolean {
  const kind = tileAt(grid, x, y);
  return kind !== undefined && kind !== 'wall' && kind !== 'cover' && kind !== 'walkway';
}

export function countTiles(grid: Grid, kind: TileKind): number {
  return grid.tiles.reduce((sum, row) => sum + row.filter((k) => k === kind).length, 0);
}
