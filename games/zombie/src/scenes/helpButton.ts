import type Phaser from 'phaser';
import { GAME_FONT } from '../render/font';
import { keyOf } from './actionKeys';
import { KitButton, Tooltip, resizeSlice, uiImage } from './kit';
import { HELP_EVENT } from './Pause';
import { ui } from './uiScale';

// The "?" button at the top right of every playable scene (DESIGN §27): a kit button with the `icon_hud_help`
// icon (a grey stand-in until Codex's A20 is installed). A click asks the scene below to open Help; the world
// ignores clicks over it through `overHelp`, the same way it ignores the action bar.

const SIZE = 44; // at 100% text
const MARGIN = 16;
const ICON = 32;
const BOX = 'help_box';

export class HelpButton {
  private readonly btn: KitButton;
  private readonly icon: Phaser.GameObjects.Image;
  private readonly tip: Tooltip;

  constructor(private readonly scene: Phaser.Scene) {
    this.btn = new KitButton(scene, {
      x: 0,
      y: 0,
      w: SIZE,
      h: SIZE,
      fireOn: 'up',
      onClick: () => scene.game.events.emit(HELP_EVENT),
      onHover: (over) => this.hover(over),
    });
    this.icon = uiImage(scene, 'icon_hud_help', 0, 0, ICON);
    this.tip = new Tooltip(scene, GAME_FONT);
    scene.events.once('shutdown', () => scene.registry.set(BOX, null));
    this.layout();
  }

  private box(): { x: number; y: number; w: number; h: number } {
    const s = ui(SIZE);
    return { x: this.scene.scale.width - MARGIN - s, y: 12, w: s, h: s };
  }

  private hover(over: boolean): void {
    if (over) this.tip.show(`Help (${keyOf('help')})`, this.box(), this.scene.scale.width, ui(100) / 100);
    else this.tip.hide();
  }

  /** Follows the text size; call each frame. */
  layout(): void {
    const b = this.box();
    this.btn.slice.setPosition(b.x, b.y);
    resizeSlice(this.btn.slice, b.w, b.h);
    const i = ui(ICON);
    this.icon.setDisplaySize(i, i).setPosition(b.x + (b.w - i) / 2, b.y + (b.h - i) / 2);
    this.scene.registry.set(BOX, b);
  }
}

/** True when a screen point is over the "?" button, so the world underneath must ignore the click. */
export function overHelp(r: Phaser.Data.DataManager, x: number, y: number): boolean {
  const b = r.get(BOX) as { x: number; y: number; w: number; h: number } | null | undefined;
  return !!b && x >= b.x && x <= b.x + b.w && y >= b.y && y <= b.y + b.h;
}
