import Phaser from 'phaser';
import type { Shot } from '../sim/combat';

/** How long a tracer and its hit flash stay, in seconds of game time. */
const TRACER_S = 0.14;
const FLASH_S = 0.18;
const TRACER = 0xf2e6b0;
const FLASH = 0xfff4d0;
const KILL = 0xe8a070;
/** Above the night tint (800), so shots read in the dark. */
const DEPTH = 850;

interface Live extends Shot {
  age: number;
}

/**
 * Shot effects drawn in code (PLAN R8): a thin tracer from the shooter to the zombie that fades fast,
 * and a small flash where it hit (larger and warmer on a kill). One Graphics, redrawn each frame while
 * any effect is alive. Stand-ins until Codex's art pass.
 */
export class CombatView {
  private readonly g: Phaser.GameObjects.Graphics;
  private live: Live[] = [];

  constructor(scene: Phaser.Scene) {
    this.g = scene.add.graphics().setDepth(DEPTH);
  }

  /** Adds new shots and ages the old ones by `dt` game seconds (0 while paused keeps them frozen). */
  update(shots: readonly Shot[], dt: number): void {
    for (const s of shots) this.live.push({ ...s, age: 0 });
    if (this.live.length === 0) return;
    const g = this.g;
    g.clear();
    const keep: Live[] = [];
    for (const s of this.live) {
      s.age += dt;
      if (s.age < TRACER_S) {
        const a = 1 - s.age / TRACER_S;
        g.lineStyle(1.5, TRACER, 0.9 * a).lineBetween(s.x0, s.y0, s.x1, s.y1);
      }
      if (s.age < FLASH_S) {
        const a = 1 - s.age / FLASH_S;
        g.fillStyle(s.kill ? KILL : FLASH, 0.85 * a).fillCircle(s.x1, s.y1, (s.kill ? 7 : 4) * (0.6 + 0.4 * a));
        keep.push(s);
      }
    }
    this.live = keep;
    if (keep.length === 0) g.clear();
  }

  destroy(): void {
    this.g.destroy();
  }
}
