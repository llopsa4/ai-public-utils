import type Phaser from 'phaser';
import type { Town } from '../sim/town';
import { tileToWorld } from './iso';
import { addSprite } from './placeholders';

// The townsfolk at Ray's hut (DESIGN §28 *People*): one shared figure, `townsfolk`, worn in a few tints, with the same
// contact shadow as every other figure (src/render/units.ts). A grey capsule until Codex draws the figure.
/** Muted cloth tints over the grey figure, by `Townsperson.tint`. */
export const TOWN_TINTS = [0xe4d2b4, 0xb9c9d4, 0xc8d4b0, 0xd8bcc0, 0xd0c8e0, 0xe0e0d4] as const;
const SHADOW_W = 34;
const SHADOW_H = 17;
const SHADOW_ALPHA = 0.32;
const SHADOW_DEPTH = 0.55;

interface Drawn {
  body: Phaser.GameObjects.Image;
  shadow: Phaser.GameObjects.Ellipse;
}

/** How the sick are drawn (stand-in). */
const SICK_ALPHA = 0.55;

export class TownView {
  private readonly drawn = new Map<string, Drawn>();
  private readonly prev = new Map<string, [number, number]>();

  constructor(private readonly scene: Phaser.Scene) {}

  /** Call before each sim tick: where everyone stood, for drawing between ticks. */
  remember(town: Town): void {
    for (const p of town.people) this.prev.set(p.id, [p.x, p.y]);
  }

  /**
   * Puts every townsperson `frac` of the way from the last tick to this one on a map of side `n`; the sick are drawn
   * pale (a stand-in until H13), and anyone who died or left is taken off the map.
   */
  sync(town: Town, frac: number, n: number): void {
    const here = new Set(town.people.map((p) => p.id));
    for (const [id, d] of this.drawn) {
      if (here.has(id)) continue;
      d.body.destroy();
      d.shadow.destroy();
      this.drawn.delete(id);
      this.prev.delete(id);
    }
    for (const p of town.people) {
      let d = this.drawn.get(p.id);
      if (!d) {
        d = {
          body: addSprite(this.scene, 'townsfolk', 0, 0).setTint(TOWN_TINTS[p.tint % TOWN_TINTS.length]!),
          shadow: this.scene.add.ellipse(0, 0, SHADOW_W, SHADOW_H, 0x000000, SHADOW_ALPHA).setDepth(SHADOW_DEPTH),
        };
        this.drawn.set(p.id, d);
      }
      const [px, py] = this.prev.get(p.id) ?? [p.x, p.y];
      const w = tileToWorld(px + (p.x - px) * frac, py + (p.y - py) * frac, n);
      d.body.setPosition(w.x, w.y).setDepth(w.y).setAlpha(p.sick ? SICK_ALPHA : 1);
      d.shadow.setPosition(w.x, w.y);
    }
  }
}
