import Phaser from 'phaser';
import type { BuildWorld } from '../sim/build';

/** Flat grey stand-ins per building id (Codex replaces them with real art later). */
const FILL: Record<string, number> = {
  headquarters: 0x9a9c98,
  sawmill: 0x7d7f7b,
  scavenging_post: 0x7d7f7b,
  foragers_hut: 0x7d7f7b,
  wall: 0x5b5d5a,
  watchtower: 0x8d8f8b,
};
const RIM = 0x3b3c3a;
const GOOD = 0xb9d6b0;
const BAD = 0xd6a0a0;
const CLAIM = 0xe8e8e8;
const IDLE = 0xd6a0a0;
/** Damage tint: fills shift toward this as HP falls (stand-in until Codex's damage art). */
const HURT = 0x6e2a24;
const BAR_BACK = 0x1c1d1c;
const BAR_HP = 0xc9c27a;

/** Mixes two 0xRRGGBB colours; t = 0 gives a, 1 gives b. */
function mix(a: number, b: number, t: number): number {
  const ch = (s: number) => Math.round(((a >> s) & 255) + (((b >> s) & 255) - ((a >> s) & 255)) * t) << s;
  return ch(16) | ch(8) | ch(0);
}

/**
 * Draws the buildings, the territory overlay and the placement preview as flat shapes seen from above.
 * Each layer is one `Graphics` that is cleared and redrawn only when something changes.
 */
export class BuildView {
  private readonly world: BuildWorld;
  private readonly buildings: Phaser.GameObjects.Graphics;
  private readonly claim: Phaser.GameObjects.Graphics;
  private readonly preview: Phaser.GameObjects.Graphics;
  private builtVersion = -1;
  private builtHp = -1;
  private builtIdle = false;
  private claimVersion = -1;
  private claimShown = false;

  constructor(scene: Phaser.Scene, world: BuildWorld) {
    this.world = world;
    this.claim = scene.add.graphics().setDepth(4);
    this.buildings = scene.add.graphics().setDepth(5);
    this.preview = scene.add.graphics().setDepth(6);
  }

  /**
   * Redraws the buildings if they changed, and the territory overlay when shown. Idle towers (no food)
   * draw dim with a cross; damaged buildings tint toward red and show an HP bar.
   */
  update(showTerritory: boolean, towersIdle = false): void {
    const w = this.world;
    const cell = w.grid.cell;
    if (this.builtVersion !== w.version || this.builtIdle !== towersIdle || this.builtHp !== w.hpVersion) {
      this.builtVersion = w.version;
      this.builtHp = w.hpVersion;
      this.builtIdle = towersIdle;
      const g = this.buildings;
      g.clear();
      for (const b of w.buildings) {
        if (b.hp < 0) continue;
        const px = b.cx * cell;
        const py = b.cy * cell;
        const size = b.def.size * cell;
        const inset = b.def.id === 'wall' ? 2 : 3;
        g.fillStyle(RIM, 1).fillRect(px + inset - 1, py + inset - 1, size - 2 * inset + 2, size - 2 * inset + 2);
        const idle = b.def.id === 'watchtower' && towersIdle;
        const hurt = 1 - b.hp / b.def.hp;
        const base = idle ? 0x4a4c49 : (FILL[b.def.id] ?? 0x7d7f7b);
        g.fillStyle(mix(base, HURT, hurt * 0.85), 1).fillRect(px + inset + 1, py + inset + 1, size - 2 * inset - 2, size - 2 * inset - 2);
        if (b.def.id === 'watchtower') g.fillStyle(RIM, 1).fillCircle(px + size / 2, py + size / 2, size * 0.18);
        if (idle) {
          // Idle: a cross over the roof, the stand-in for "not firing".
          const m = size * 0.3;
          g.lineStyle(3, IDLE, 1).lineBetween(px + m, py + m, px + size - m, py + size - m).lineBetween(px + size - m, py + m, px + m, py + size - m);
        }
        if (b.def.id === 'headquarters') g.lineStyle(2, RIM, 1).strokeRect(px + size * 0.3, py + size * 0.3, size * 0.4, size * 0.4);
        if (hurt > 0) {
          // HP bar along the top edge of the footprint.
          const bw = size - 2 * inset;
          g.fillStyle(BAR_BACK, 0.9).fillRect(px + inset, py + inset - 1, bw, 4);
          g.fillStyle(BAR_HP, 1).fillRect(px + inset, py + inset - 1, Math.max(1, bw * (1 - hurt)), 4);
        }
      }
    }
    if (showTerritory !== this.claimShown || (showTerritory && this.claimVersion !== w.territory.version)) {
      this.claimShown = showTerritory;
      this.claimVersion = w.territory.version;
      const g = this.claim;
      g.clear();
      if (showTerritory) {
        const t = w.territory;
        g.fillStyle(CLAIM, 0.1);
        for (let y = 0; y < t.height; y++) {
          for (let x = 0; x < t.width; x++) {
            if (!t.mask[y * t.width + x]) continue;
            g.fillRect(x * cell, y * cell, cell, cell);
            // An edge where the neighbour is unclaimed makes the border readable.
            g.fillStyle(CLAIM, 0.35);
            if (!t.contains(x + 1, y)) g.fillRect((x + 1) * cell - 2, y * cell, 2, cell);
            if (!t.contains(x - 1, y)) g.fillRect(x * cell, y * cell, 2, cell);
            if (!t.contains(x, y + 1)) g.fillRect(x * cell, (y + 1) * cell - 2, cell, 2);
            if (!t.contains(x, y - 1)) g.fillRect(x * cell, y * cell, cell, 2);
            g.fillStyle(CLAIM, 0.1);
          }
        }
      }
    }
  }

  /** Shows footprints (top-left cells and edge size) tinted valid or invalid; `null` hides the preview. */
  showPreview(items: ReadonlyArray<{ cx: number; cy: number; size: number; ok: boolean }> | null): void {
    const g = this.preview;
    g.clear();
    if (!items) return;
    const cell = this.world.grid.cell;
    for (const it of items) {
      const color = it.ok ? GOOD : BAD;
      g.fillStyle(color, 0.45).fillRect(it.cx * cell, it.cy * cell, it.size * cell, it.size * cell);
      g.lineStyle(2, color, 0.9).strokeRect(it.cx * cell, it.cy * cell, it.size * cell, it.size * cell);
    }
  }
}
