/** Solid structures and actors share one layer ordered by their ground-contact row. */
export function depthAtRow(row: number, rowCount: number): number {
  return 5 + row / rowCount;
}

/** Shadow, feet, arms, torso and head occupy five slots inside one actor row. */
export function figurePartOffset(partOrder: number, rowCount: number): number {
  return (partOrder + 1) / (8 * rowCount);
}

/** Walkable fixtures are painted below even the first row of actors. */
export const GROUND_FIXTURE_DEPTH = 4.5;
