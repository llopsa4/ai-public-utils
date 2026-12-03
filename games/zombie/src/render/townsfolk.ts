import type Phaser from 'phaser';
import manifest from '../../art/manifest.json';
import type { Town } from '../sim/town';
import { hasFigure } from './atlas';
import { FIGURES, type Facing, atlasScale, drawnFacing, frameName, phaseOf, screenFacing, townPick, townTint } from './figure';
import { tileToWorld } from './iso';
import { addSprite } from './placeholders';

// The townsfolk at Ray's hut (DESIGN §28 *People*): one shared figure, `townsfolk`, with a same-frame cloth layer,
// `townsfolk_cloth`, drawn on top in light greys and tinted per person (`Townsperson.tint`), so skin and hair are never
// tinted (H21, PLAN). Both layers share one frame number and one contact shadow (as every figure, src/render/units.ts).
// Until the atlas loads, a grey capsule stands in.
export { TOWN_TINTS } from './figure';
const [AX, AY] = manifest.figures.anchor;
const SHADOW_W = 34;
const SHADOW_H = 17;
const SHADOW_ALPHA = 0.32;
const SHADOW_DEPTH = 0.55;

interface Drawn {
  body: Phaser.GameObjects.Image;
  /** The tinted cloth over the body; absent while the figure is the capsule. */
  cloth: Phaser.GameObjects.Image | null;
  shadow: Phaser.GameObjects.Ellipse;
  facing: Facing;
  shown: string;
  phase: number;
}

/** How the sick are drawn: pale, by code (both layers). */
const SICK_ALPHA = 0.55;
const GROUP = FIGURES.townsfolk!.atlas;

export class TownView {
  private readonly drawn = new Map<string, Drawn>();
  private readonly prev = new Map<string, [number, number]>();
  private readonly scale = 1 / atlasScale(GROUP);

  constructor(private readonly scene: Phaser.Scene) {}

  /** Call before each sim tick: where everyone stood, for drawing between ticks. */
  remember(town: Town): void {
    for (const p of town.people) this.prev.set(p.id, [p.x, p.y]);
  }

  /**
   * Puts every townsperson `frac` of the way from the last tick to this one on a map of side `n`, in the frame their
   * task calls for at `tick`; the sick are drawn pale, and anyone who died or left is taken off the map.
   */
  sync(town: Town, frac: number, n: number, tick = 0): void {
    const here = new Set(town.people.map((p) => p.id));
    for (const [id, d] of this.drawn) {
      if (here.has(id)) continue;
      d.body.destroy();
      d.cloth?.destroy();
      d.shadow.destroy();
      this.drawn.delete(id);
      this.prev.delete(id);
    }
    const atlas = hasFigure(this.scene, GROUP, 'townsfolk') && hasFigure(this.scene, GROUP, 'townsfolk_cloth');
    for (const p of town.people) {
      let d = this.drawn.get(p.id);
      if (!d) {
        const shadow = this.scene.add.ellipse(0, 0, SHADOW_W, SHADOW_H, 0x000000, SHADOW_ALPHA).setDepth(SHADOW_DEPTH);
        if (atlas) {
          const first = frameName('townsfolk', 'idle', 'se', 0);
          const body = this.scene.add.image(0, 0, GROUP, first).setOrigin(AX, AY).setScale(this.scale);
          const cloth = this.scene.add.image(0, 0, GROUP, frameName('townsfolk_cloth', 'idle', 'se', 0)).setOrigin(AX, AY).setScale(this.scale).setTint(townTint(p.tint));
          d = { body, cloth, shadow, facing: 'se', shown: '', phase: phaseOf(p.id) };
        } else {
          d = { body: addSprite(this.scene, 'townsfolk', 0, 0).setTint(townTint(p.tint)), cloth: null, shadow, facing: 'se', shown: '', phase: 0 };
        }

        this.drawn.set(p.id, d);
      }
      const [px, py] = this.prev.get(p.id) ?? [p.x, p.y];
      const w = tileToWorld(px + (p.x - px) * frac, py + (p.y - py) * frac, n);
      const alpha = p.sick ? SICK_ALPHA : 1;
      d.body.setPosition(w.x, w.y).setDepth(w.y).setAlpha(alpha);
      if (d.cloth) {
        d.facing = screenFacing(p.facing, d.facing);
        const { facing, flip } = drawnFacing(d.facing);
        const pick = townPick(p, FIGURES.townsfolk!.anims, tick, frac, d.phase);
        const body = frameName('townsfolk', pick.anim, facing, pick.frame);
        if (body !== d.shown) {
          d.body.setFrame(body);
          d.cloth.setFrame(frameName('townsfolk_cloth', pick.anim, facing, pick.frame));
          d.shown = body;
        }
        d.body.setFlipX(flip);
        d.cloth.setFlipX(flip).setPosition(w.x, w.y).setDepth(w.y + 0.01).setAlpha(alpha);
      }
      d.shadow.setPosition(w.x, w.y);
    }
  }
}
