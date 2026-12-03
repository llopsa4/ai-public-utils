import Phaser from 'phaser';
import type { Edge } from '../sim/waves';

const BAND = 36;
const COLOUR = 0xb0382c;

/** Stand-in marker for the announced map edges: a pulsing red band along each (Codex draws the real one later). */
export class EdgeView {
  private readonly g: Phaser.GameObjects.Graphics;

  constructor(
    scene: Phaser.Scene,
    private readonly worldW: number,
    private readonly worldH: number,
  ) {
    this.g = scene.add.graphics().setDepth(850).setAlpha(0.45);
    scene.tweens.add({ targets: this.g, alpha: { from: 0.25, to: 0.6 }, duration: 700, yoyo: true, repeat: -1 });
  }

  /** Shows a band along each edge in `edges`, or nothing. */
  show(edges: readonly Edge[]): void {
    const g = this.g.clear().fillStyle(COLOUR, 1);
    for (const e of edges) {
      if (e === 'north') g.fillRect(0, 0, this.worldW, BAND);
      else if (e === 'south') g.fillRect(0, this.worldH - BAND, this.worldW, BAND);
      else if (e === 'west') g.fillRect(0, 0, BAND, this.worldH);
      else g.fillRect(this.worldW - BAND, 0, BAND, this.worldH);
    }
  }
}
