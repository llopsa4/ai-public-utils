import type Phaser from 'phaser';
import type { BuildingDef } from '../sim/build';
import type { Grid } from '../sim/grid';
import { artAnchor, artFrame, hasArt } from './art';
import { depthAtRow, GROUND_FIXTURE_DEPTH } from './depth';

/** Fit a high-angle cutout to its square ground footprint using its south edge as the baseline. */
export function buildingSprite(
  scene: Phaser.Scene, grid: Pick<Grid, 'cell' | 'height'>,
  def: Pick<BuildingDef, 'id' | 'size' | 'walkable'>, cx: number, cy: number,
  existing?: Phaser.GameObjects.Image, preview = false,
): Phaser.GameObjects.Image | undefined {
  const key = `building.${def.id}.roof`;
  if (!hasArt(scene, key)) return undefined;

  const frame = artFrame(scene, key);
  const sprite = existing ?? scene.add.image(0, 0, key, frame.name);
  if (sprite.texture.key !== key || sprite.frame !== frame) sprite.setTexture(key, frame.name);
  const width = def.size * grid.cell;
  const south = cy + def.size;
  const [originX, originY] = artAnchor(key);
  sprite.setOrigin(originX, originY).setPosition(cx * grid.cell + width / 2, south * grid.cell);
  sprite.setScale(width / frame.realWidth);
  // A southern building covers the roof behind it. Ground traps sit underneath all buildings.
  let depth = depthAtRow(south, grid.height);
  if (preview) depth += 3;
  else if (def.walkable) depth = GROUND_FIXTURE_DEPTH;
  if (sprite.depth !== depth) sprite.setDepth(depth);
  return sprite;
}
