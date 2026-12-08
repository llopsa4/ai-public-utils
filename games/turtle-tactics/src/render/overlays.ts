import Phaser from 'phaser';
import type { AttackPreview } from '../sim/combat';
import type { Grid, Point } from '../sim/grid';
import type { MoveOption } from '../sim/turn';
import { boardOrigin, LABEL_STYLE, TILE_SIZE, tileCentre } from './board';

const MOVE_COLOUR = 0x4aa3ff;
const DASH_COLOUR = 0xffd24a;
const ATTACK_COLOUR = 0xff5a4a;
/** Detection risk: tiles a guard would see. Orange, apart from the move, dash and attack colours. */
const SIGHT_COLOUR = 0xff7a1a;

/** Movement, detection-risk, range, path and hit-chance overlays. */
export class Overlay {
  private readonly g: Phaser.GameObjects.Graphics;
  private readonly labels: Phaser.GameObjects.Text[] = [];

  constructor(
    private readonly scene: Phaser.Scene,
    private readonly grid: Grid,
  ) {
    this.g = scene.add.graphics().setDepth(1);
  }

  clear(): void {
    this.g.clear();
    for (const t of this.labels) t.destroy();
    this.labels.length = 0;
  }

  private tile(p: Point, colour: number, alpha: number): void {
    const o = boardOrigin(this.grid);
    this.g.fillStyle(colour, alpha).fillRect(o.x + p.x * TILE_SIZE + 2, o.y + p.y * TILE_SIZE + 2, TILE_SIZE - 4, TILE_SIZE - 4);
  }

  private text(p: Point, text: string, colour: string, dy = 0): void {
    const c = tileCentre(this.grid, p.x, p.y);
    const t = this.scene.add
      .text(c.x, c.y + dy, text, { ...LABEL_STYLE, fontSize: '18px', fontStyle: 'bold', color: colour, backgroundColor: '#000000cc', padding: { x: 4, y: 2 } })
      .setOrigin(0.5)
      .setDepth(5);
    this.labels.push(t);
  }

  /** Blue tiles for a standard move, yellow for a dash. */
  showMoves(options: Map<string, MoveOption>): void {
    for (const [k, option] of options) {
      const [x, y] = k.split(',').map(Number);
      this.tile({ x, y }, option.cost === 1 ? MOVE_COLOUR : DASH_COLOUR, 0.32);
    }
  }

  /**
   * Reachable tiles a guard would see: an orange frame and an eye mark over the move colour, so the
   * risk shows before the move (DESIGN.md §3).
   */
  showRisk(options: Map<string, MoveOption>, risky: Set<string>): void {
    const o = boardOrigin(this.grid);
    for (const k of options.keys()) {
      if (!risky.has(k)) continue;
      const [x, y] = k.split(',').map(Number);
      this.tile({ x, y }, SIGHT_COLOUR, 0.22);
      this.g.lineStyle(3, SIGHT_COLOUR, 0.95).strokeRect(o.x + x * TILE_SIZE + 5, o.y + y * TILE_SIZE + 5, TILE_SIZE - 10, TILE_SIZE - 10);
      const c = tileCentre(this.grid, x, y);
      this.g.lineStyle(2, SIGHT_COLOUR, 0.95).strokeEllipse(c.x, c.y, 18, 10).fillStyle(SIGHT_COLOUR, 0.95).fillCircle(c.x, c.y, 3);
    }
  }

  /**
   * The path under the pointer, ending in its cost (of the tiles actually walked). When a guard would see a tile on the way, the
   * line stops there with SEEN: the move would end on that tile.
   */
  showPath(from: Point, path: Point[], cost: 1 | 2, seenAt = -1): void {
    const walked = seenAt < 0 ? path : path.slice(0, seenAt + 1);
    const colour = cost === 1 ? MOVE_COLOUR : DASH_COLOUR;
    const pts = [from, ...walked].map((p) => tileCentre(this.grid, p.x, p.y));
    this.g.lineStyle(5, colour, 0.95).beginPath().moveTo(pts[0].x, pts[0].y);
    for (const p of pts.slice(1)) this.g.lineTo(p.x, p.y);
    this.g.strokePath();
    if (seenAt >= 0 && seenAt < path.length - 1) {
      // The rest of the planned path, faint: the move will not get there.
      const rest = [walked[walked.length - 1], ...path.slice(seenAt + 1)].map((p) => tileCentre(this.grid, p.x, p.y));
      this.g.lineStyle(3, colour, 0.3).beginPath().moveTo(rest[0].x, rest[0].y);
      for (const p of rest.slice(1)) this.g.lineTo(p.x, p.y);
      this.g.strokePath();
    }
    const end = walked[walked.length - 1];
    if (seenAt >= 0) this.text(end, 'SEEN', '#ffb070', -TILE_SIZE * 0.62);
    else this.text(end, cost === 1 ? 'MOVE' : 'DASH', cost === 1 ? '#8cc4ff' : '#ffe08a', -TILE_SIZE * 0.62);
  }

  /** Tiles the attack could reach. */
  showAttackRange(tiles: Point[]): void {
    for (const p of tiles) this.tile(p, ATTACK_COLOUR, 0.16);
  }

  /** A red outline and the hit chance over every valid target. */
  showTargets(previews: { preview: AttackPreview; at: Point }[]): void {
    const o = boardOrigin(this.grid);
    for (const { preview, at } of previews) {
      this.g.lineStyle(4, ATTACK_COLOUR, 1).strokeRect(o.x + at.x * TILE_SIZE + 3, o.y + at.y * TILE_SIZE + 3, TILE_SIZE - 6, TILE_SIZE - 6);
      this.text(at, `${preview.chance}%`, '#ff9a8a', -TILE_SIZE * 0.62);
    }
  }
}
