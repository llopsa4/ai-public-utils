import Phaser from 'phaser';
import type { Building, BuildingDef, BuildWorld } from '../sim/build';
import { buildingSprite } from './buildingSprite';

/** Flat grey stand-ins per building id; a building with a `building.<id>.roof` image in the art manifest draws that instead. */
const FILL: Record<string, number> = {
  headquarters: 0x9a9c98,
  sawmill: 0x7d7f7b,
  scavenging_post: 0x7d7f7b,
  foragers_hut: 0x7d7f7b,
  wall: 0x5b5d5a,
  palisade: 0x6b5a40,
  scrap_wall: 0x7a6e66,
  watchtower: 0x8d8f8b,
  spike_trap: 0x4f4a44,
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
 * Draws building cutouts above their ground footprints, with territory and placement overlays.
 * Building and territory layers update when their simulation versions change.
 */
export class BuildView {
  private readonly world: BuildWorld;
  private readonly buildings: Phaser.GameObjects.Graphics;
  /** Sprites are keyed by building instance so upgrading a wall can change its texture in place. */
  private readonly roofs = new Map<Building, Phaser.GameObjects.Image>();
  private readonly ghosts: Phaser.GameObjects.Image[] = [];
  private readonly scene: Phaser.Scene;
  private readonly claim: Phaser.GameObjects.Graphics;
  private readonly preview: Phaser.GameObjects.Graphics;
  private builtVersion = -1;
  private builtHp = -1;
  private builtIdle = false;
  private claimVersion = -1;
  private claimShown = false;

  constructor(scene: Phaser.Scene, world: BuildWorld) {
    this.world = world;
    this.scene = scene;
    this.claim = scene.add.graphics().setDepth(4);
    this.buildings = scene.add.graphics().setDepth(7);
    this.preview = scene.add.graphics().setDepth(10);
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
      const standing = new Set<Building>();
      for (const b of w.buildings) {
        if (b.hp < 0) continue;
        const px = b.cx * cell;
        const py = b.cy * cell;
        const size = b.def.size * cell;
        const inset = b.def.family === 'wall' ? 2 : 3;
        const hurt = 1 - b.hp / b.def.hp;
        const idle = b.def.id === 'watchtower' && towersIdle;
        const roof = buildingSprite(this.scene, w.grid, b.def, b.cx, b.cy, this.roofs.get(b));
        if (roof) {
          standing.add(b);
          this.roofs.set(b, roof);
          roof.setTint(mix(idle ? 0x888888 : 0xffffff, HURT, hurt * 0.85));
        } else {
          const base = idle ? 0x4a4c49 : (FILL[b.def.id] ?? 0x7d7f7b);
          g.fillStyle(RIM, 1).fillRect(px + inset - 1, py + inset - 1, size - 2 * inset + 2, size - 2 * inset + 2);
          g.fillStyle(mix(base, HURT, hurt * 0.85), 1).fillRect(px + inset + 1, py + inset + 1, size - 2 * inset - 2, size - 2 * inset - 2);
          if (b.def.walkable) {
            g.fillStyle(0xb8b4ac, 1);
            for (let sy = 1; sy <= 3; sy++) for (let sx = 1; sx <= 3; sx++) g.fillRect(px + (size * sx) / 4 - 1.5, py + (size * sy) / 4 - 1.5, 3, 3);
          }
          if (b.def.id === 'watchtower') g.fillStyle(RIM, 1).fillCircle(px + size / 2, py + size / 2, size * 0.18);
          if (b.def.id === 'headquarters') g.lineStyle(2, RIM, 1).strokeRect(px + size * 0.3, py + size * 0.3, size * 0.4, size * 0.4);
        }
        if (idle) {
          // Idle: a cross over the roof, the stand-in for "not firing".
          const m = size * 0.3;
          g.lineStyle(3, IDLE, 1).lineBetween(px + m, py + m, px + size - m, py + size - m).lineBetween(px + size - m, py + m, px + m, py + size - m);
        }
        if (hurt > 0) {
          const top = roof ? roof.y - roof.displayHeight : py;
          this.hpBar(g, px + inset, top + inset, size - 2 * inset, 1 - hurt);
        }
      }
      for (const [b, roof] of this.roofs) {
        if (standing.has(b)) continue;
        roof.destroy();
        this.roofs.delete(b);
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

  /** Mark the upper edge of the building art with the remaining fraction of HP. */
  private hpBar(g: Phaser.GameObjects.Graphics, left: number, top: number, width: number, frac: number): void {
    g.fillStyle(BAR_BACK, 0.9).fillRect(left, top - 1, width, 4);
    g.fillStyle(BAR_HP, 1).fillRect(left, top - 1, Math.max(1, width * frac), 4);
  }

  /** Draw the prospective building and its actual valid/invalid ground footprint. */
  showPreview(
    def: BuildingDef | null,
    cells: ReadonlyArray<{ cx: number; cy: number; ok: boolean }> = [],
  ): void {
    this.preview.clear();
    let used = 0;
    if (def) {
      const grid = this.world.grid;
      const size = def.size * grid.cell;
      for (const { cx, cy, ok } of cells) {
        const color = ok ? GOOD : BAD;
        const ghost = buildingSprite(this.scene, grid, def, cx, cy, this.ghosts[used], true);
        if (ghost) {
          this.ghosts[used++] = ghost;
          ghost.setVisible(true).setAlpha(0.6).setTint(color);
        }
        const px = cx * grid.cell;
        const py = cy * grid.cell;
        this.preview.fillStyle(color, ghost ? 0.15 : 0.45).fillRect(px, py, size, size);
        this.preview.lineStyle(2, color, 0.9).strokeRect(px, py, size, size);
      }
    }
    for (let i = used; i < this.ghosts.length; i++) this.ghosts[i].setVisible(false);
  }
}
