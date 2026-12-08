import Phaser from 'phaser';
import type { AttackResult } from '../sim/combat';
import type { Grid, Point, TileKind } from '../sim/grid';
import type { MissionState, Unit } from '../sim/units';

/** The one tile-size constant (art/STYLE.md): 64 px tiles on the 1920 × 1080 reference canvas. */
export const TILE_SIZE = 64;
export const CANVAS_W = 1920;
export const CANVAS_H = 1080;

const TILE_COLOURS: Record<TileKind, number> = {
  wall: 0x2b302d,
  floor: 0x56594f,
  pump: 0x4d5a52,
  cover: 0x7a6a4f,
  walkway: 0x3f4a50,
  entry: 0x4f6a5a,
  cell: 0x6a5a5a,
  exit: 0x5a6a8a,
};

const TILE_LABELS: Partial<Record<TileKind, string>> = {
  entry: 'IN',
  cell: 'CELL',
  exit: 'OUT',
  cover: 'cover',
};

/** Each turtle's shell-emblem colour (DESIGN.md, The squad), also used for its placeholder. */
const TURTLE_COLOURS: Record<string, number> = {
  tide: 0x1fa392,
  brick: 0xb86a32,
  cog: 0xc03a8c,
  flip: 0xc9a227,
};

const TURTLE_TAGS: Record<string, string> = { tide: 'TID', brick: 'BRK', cog: 'COG', flip: 'FLP' };

const GUARD_FILL = 0x2a2a30;
const GUARD_ACCENT = 0xc43030;
const TRACER_COLOUR = 0xffe8c8;

export const LABEL_STYLE = { fontFamily: 'system-ui, sans-serif', color: '#e8e8e0' };

/** Top-left of the board, centred on the reference canvas. */
export function boardOrigin(grid: Grid): { x: number; y: number } {
  return { x: (CANVAS_W - grid.width * TILE_SIZE) / 2, y: (CANVAS_H - grid.height * TILE_SIZE) / 2 };
}

/** Centre of a tile in canvas pixels. */
export function tileCentre(grid: Grid, tx: number, ty: number): { x: number; y: number } {
  const o = boardOrigin(grid);
  return { x: o.x + (tx + 0.5) * TILE_SIZE, y: o.y + (ty + 0.5) * TILE_SIZE };
}

/** The tile under a canvas point, or null off the board. */
export function tileFromPoint(grid: Grid, px: number, py: number): Point | null {
  const o = boardOrigin(grid);
  const x = Math.floor((px - o.x) / TILE_SIZE);
  const y = Math.floor((py - o.y) / TILE_SIZE);
  return x >= 0 && y >= 0 && x < grid.width && y < grid.height ? { x, y } : null;
}

/** Draws the static tiles. */
export function drawTiles(scene: Phaser.Scene, grid: Grid): void {
  const o = boardOrigin(grid);
  const g = scene.add.graphics().setDepth(0);
  for (let y = 0; y < grid.height; y++) {
    for (let x = 0; x < grid.width; x++) {
      const kind = grid.tiles[y][x];
      g.fillStyle(TILE_COLOURS[kind], 1);
      g.fillRect(o.x + x * TILE_SIZE, o.y + y * TILE_SIZE, TILE_SIZE, TILE_SIZE);
      g.lineStyle(1, 0x000000, 0.25);
      g.strokeRect(o.x + x * TILE_SIZE, o.y + y * TILE_SIZE, TILE_SIZE, TILE_SIZE);
      const label = TILE_LABELS[kind];
      if (label) {
        const c = tileCentre(grid, x, y);
        scene.add.text(c.x, c.y, label, { ...LABEL_STYLE, fontSize: '14px' }).setOrigin(0.5).setAlpha(0.8).setDepth(0);
      }
    }
  }
}

interface UnitView {
  container: Phaser.GameObjects.Container;
  hpBar: Phaser.GameObjects.Graphics;
  body: Phaser.GameObjects.Shape;
  /** The "!" over a guard who has seen the squad. */
  alertMark: Phaser.GameObjects.Text;
  side: Unit['side'];
  maxHp: number;
  /** What the view shows, which trails the sim while a guard turn plays back. */
  shownHp: number;
  shownDowned: boolean;
}

/** Labelled placeholder shapes for the squad and the guards. They follow the sim's unit state. */
export class UnitViews {
  private readonly views = new Map<string, UnitView>();
  private readonly ring: Phaser.GameObjects.Graphics;

  constructor(
    private readonly scene: Phaser.Scene,
    private readonly grid: Grid,
    state: MissionState,
  ) {
    this.ring = scene.add.graphics().setDepth(2);
    for (const unit of state.units) this.views.set(unit.id, this.create(unit));
  }

  private create(unit: Unit): UnitView {
    const scene = this.scene;
    const c = tileCentre(this.grid, unit.x, unit.y);
    const container = scene.add.container(c.x, c.y).setDepth(3);
    const r = TILE_SIZE * 0.34;
    let body: Phaser.GameObjects.Shape;
    let tag: string;
    if (unit.kind === 'turtle') {
      body = scene.add.circle(0, 0, TILE_SIZE * 0.36, TURTLE_COLOURS[unit.id] ?? 0x3f9a4a).setStrokeStyle(3, 0x101410);
      tag = TURTLE_TAGS[unit.id] ?? unit.id.slice(0, 3).toUpperCase();
    } else if (unit.kind === 'blade') {
      body = scene.add.rectangle(0, 0, r * 2, r * 2, GUARD_FILL).setStrokeStyle(3, GUARD_ACCENT);
      tag = 'BLD';
    } else {
      body = scene.add.triangle(0, 4, 0, r * 2, r * 2, r * 2, r, 0, GUARD_FILL).setStrokeStyle(3, GUARD_ACCENT);
      tag = 'LKO';
    }
    const label = scene.add.text(0, unit.kind === 'lookout' ? 6 : 0, tag, { ...LABEL_STYLE, fontSize: unit.kind === 'turtle' ? '16px' : '14px', fontStyle: 'bold' }).setOrigin(0.5);
    const hpBar = scene.add.graphics();
    const alertMark = scene.add
      .text(TILE_SIZE * 0.3, -TILE_SIZE * 0.34, '!', { ...LABEL_STYLE, fontSize: '22px', fontStyle: 'bold', color: '#ffffff', backgroundColor: '#c43030', padding: { x: 6, y: 0 } })
      .setOrigin(0.5)
      .setVisible(false);
    container.add([body, label, hpBar, alertMark]);
    return { container, hpBar, body, alertMark, side: unit.side, maxHp: unit.maxHp, shownHp: unit.hp, shownDowned: unit.downed };
  }

  private drawBar(view: UnitView): void {
    view.hpBar.clear();
    const w = TILE_SIZE * 0.7;
    const x0 = -w / 2;
    const y0 = TILE_SIZE / 2 - 8;
    view.hpBar.fillStyle(0x000000, 0.7).fillRect(x0 - 1, y0 - 1, w + 2, 7);
    view.hpBar.fillStyle(view.side === 'squad' ? 0x4ad06a : 0xe0503a, 1).fillRect(x0, y0, w * (view.shownHp / view.maxHp), 5);
  }

  /** Redraws hit-point bars, dimming and the selection ring from the sim state. */
  sync(state: MissionState, selectedId: string | null): void {
    this.ring.clear();
    for (const unit of state.units) {
      const view = this.views.get(unit.id)!;
      view.shownHp = unit.hp;
      view.shownDowned = unit.downed;
      this.drawBar(view);
      const spent = unit.side === 'squad' && !unit.downed && unit.actions === 0;
      view.container.setAlpha(unit.downed ? 0.35 : spent ? 0.6 : 1);
      view.container.setDepth(unit.downed ? 2.5 : 3);
      view.body.setAngle(unit.downed ? 90 : 0);
      view.alertMark.setVisible(unit.alerted && !unit.downed);
      if (unit.id === selectedId && !unit.downed) {
        this.ring.lineStyle(4, 0xffffff, 1).strokeCircle(view.container.x, view.container.y, TILE_SIZE * 0.5);
      }
    }
  }

  /**
   * Plays one attack: a lunge for a strike, a tracer for a ranged attack, then the damage or a miss
   * over the target, whose bar and downed pose update then.
   */
  playAttack(result: AttackResult, onDone: () => void): void {
    this.ring.clear();
    const attacker = this.views.get(result.preview.attackerId)!;
    const target = this.views.get(result.preview.targetId)!;
    const from = { x: attacker.container.x, y: attacker.container.y };
    const to = { x: target.container.x, y: target.container.y };
    let landed = false;
    const land = () => {
      // A tween of x and y fires onYoyo once per property: land only once.
      if (landed) return;
      landed = true;
      if (result.hit) {
        target.shownHp = Math.max(0, target.shownHp - result.dealt);
        target.shownDowned = result.targetDowned;
        this.drawBar(target);
        if (target.shownDowned) {
          target.body.setAngle(90);
          target.container.setAlpha(0.35).setDepth(2.5);
        }
      }
      this.floatText(to, result.hit ? `-${result.dealt}${result.targetDowned ? ' DOWN' : ''}` : 'MISS', result.hit ? '#ff9a8a' : '#d0d4c8');
      this.scene.time.delayedCall(380, onDone);
    };
    if (result.preview.kind === 'melee') {
      this.scene.tweens.add({
        targets: attacker.container,
        x: from.x + (to.x - from.x) * 0.35,
        y: from.y + (to.y - from.y) * 0.35,
        duration: 110,
        yoyo: true,
        ease: 'Quad.easeOut',
        onYoyo: land,
      });
    } else {
      const tracer = this.scene.add.graphics().setDepth(4);
      tracer.lineStyle(3, TRACER_COLOUR, 1).lineBetween(from.x, from.y, to.x, to.y);
      this.scene.tweens.add({ targets: tracer, alpha: 0, duration: 260, onComplete: () => tracer.destroy() });
      this.scene.time.delayedCall(120, land);
    }
  }

  private floatText(at: { x: number; y: number }, text: string, colour: string): void {
    const t = this.scene.add
      .text(at.x, at.y - TILE_SIZE * 0.3, text, { ...LABEL_STYLE, fontSize: '22px', fontStyle: 'bold', color: colour, backgroundColor: '#000000aa', padding: { x: 4, y: 2 } })
      .setOrigin(0.5)
      .setDepth(6);
    this.scene.tweens.add({ targets: t, y: at.y - TILE_SIZE * 0.85, alpha: 0, delay: 350, duration: 500, onComplete: () => t.destroy() });
  }

  /** Shows a guard's "!" as an event plays back, with a popped label over them. */
  showAlert(id: string, text: string, onDone: () => void): void {
    const view = this.views.get(id)!;
    view.alertMark.setVisible(true);
    this.floatText({ x: view.container.x, y: view.container.y }, text, '#ffb070');
    this.scene.time.delayedCall(650, onDone);
  }

  /** Slides a unit along a path, one tile at a time. */
  moveAlong(id: string, path: Point[], onDone: () => void): void {
    const view = this.views.get(id)!;
    const tweens = path.map((p) => {
      const c = tileCentre(this.grid, p.x, p.y);
      return { x: c.x, y: c.y, duration: 90, ease: 'Sine.easeInOut' };
    });
    this.scene.tweens.chain({
      targets: view.container,
      tweens,
      onUpdate: () => this.ring.clear(),
      onComplete: onDone,
    });
  }

  /** Snaps every unit to its sim position. */
  place(state: MissionState): void {
    for (const unit of state.units) {
      const c = tileCentre(this.grid, unit.x, unit.y);
      this.views.get(unit.id)!.container.setPosition(c.x, c.y);
    }
  }
}
