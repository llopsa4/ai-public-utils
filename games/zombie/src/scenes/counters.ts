import type Phaser from 'phaser';
import { uiFactor } from '../render/cues';
import { type Box, type Counter, layoutCounters } from '../render/uiview';
import { options } from '../sim/options';
import { Tooltip, kitSlice, resizeSlice, uiImage } from './kit';
import { ui } from './uiScale';

// The HUD's number row (Z54): a small icon beside each number on a kit panel, in the top-left corner. The
// scenes publish `Counter[]` (render/uiview.ts `lootCounters`, or the hut's top bar); this draws them, follows the
// text size and wraps a row wider than the room given.

const ICON = 24; // display px at 100% (art/STYLE.md *UI art*)
const FONT_PX = 20;
const PAD = 6; // icon to number
const GAP = 22; // between counters
const INSET_X = 14; // inside the panel's rim
const INSET_Y = 5;
const ROW_GAP = 6; // between wrapped rows
const TIP_DEPTH = 9000; // the hover text draws over the world and the other HUD

export class CounterRow {
  private readonly panel: Phaser.GameObjects.NineSlice;
  private icons: (Phaser.GameObjects.Image | null)[] = [];
  private texts: Phaser.GameObjects.Text[] = [];
  private signature = '';
  private readonly tip: Tooltip;
  private hits: { box: Box; tip: string }[] = [];

  constructor(
    private readonly scene: Phaser.Scene,
    private readonly font: string,
  ) {
    this.panel = kitSlice(scene, 'kit_panel', 0, 0, 40, 40).setAlpha(0.94).setVisible(false);
    this.tip = new Tooltip(scene, font);
    for (const o of this.tip.parts()) (o as Phaser.GameObjects.Text).setDepth(TIP_DEPTH);
  }

  /**
   * Draws `counters` with the panel's top-left at (x, baseY at the current text size); an empty list hides the row.
   * A panel that would reach past the screen x `maxRight` wraps onto more rows.
   */
  update(counters: readonly Counter[], x: number, baseY: number, maxRight = Infinity): void {
    const f = uiFactor(options().textSize);
    if (counters.length === 0) {
      this.panel.setVisible(false);
      this.clear();
      this.hits = [];
      this.tip.hide();
      return;
    }
    const sig = counters.map((c) => c.icon ?? '-').join(',');
    if (sig !== this.signature) {
      this.clear();
      this.signature = sig;
      this.icons = counters.map((c) => (c.icon ? uiImage(this.scene, c.icon, 0, 0, ui(ICON)) : null));
      this.texts = counters.map(() => this.scene.add.text(0, 0, '', { fontFamily: this.font, fontSize: '20px', color: '#e8e6de' }));
    }
    const px = ui(FONT_PX);
    const widths = new Map<string, number>();
    counters.forEach((c, i) => {
      const t = this.texts[i];
      if (t.style.fontSize !== `${px}px`) t.setFontSize(px);
      t.setText(c.text);
      widths.set(c.text, t.width);
    });
    const rowH = ui(ICON);
    const row = layoutCounters(counters, (text) => widths.get(text) ?? 0, ui(ICON), rowH, ui(PAD), ui(GAP), maxRight - x - 2 * ui(INSET_X), ui(ROW_GAP));
    const ix = ui(INSET_X);
    const iy = ui(INSET_Y);
    const y = ui(baseY);
    this.panel.setPosition(x, y).setVisible(true);
    resizeSlice(this.panel, row.width + 2 * ix, row.height + 2 * iy + Math.round(4 * f));
    this.hits = [];
    counters.forEach((c, i) => {
      const place = row.items[i];
      const t = this.texts[i];
      const icon = this.icons[i];
      if (icon && place.icon) {
        icon.setDisplaySize(place.icon.w, place.icon.h).setPosition(x + ix + place.icon.x, y + iy + place.icon.y + Math.round(2 * f));
      }
      t.setPosition(x + ix + place.text.x, y + iy + place.text.y + Math.round((rowH - t.height) / 2) + Math.round(2 * f));
      if (c.tip) {
        // the counter's own area: its icon (if any) through the end of its text, the height of its row
        const left = x + ix + (place.icon ? place.icon.x : place.text.x);
        this.hits.push({ box: { x: left, y: y + iy + place.text.y, w: x + ix + place.text.x + t.width - left, h: rowH }, tip: c.tip });
      }
    });
    this.hover();
  }

  /** Shows the tooltip of the counter under the pointer (Z141), or none. */
  private hover(): void {
    const p = this.scene.input.activePointer;
    const hit = this.hits.find((h) => p.x >= h.box.x && p.x <= h.box.x + h.box.w && p.y >= h.box.y && p.y <= h.box.y + h.box.h);
    if (hit) this.tip.show(hit.tip, hit.box, this.scene.scale.width, uiFactor(options().textSize));
    else this.tip.hide();
  }

  /** The row's right edge in screen px (so a scene can place something after it), 0 when it is hidden. */
  get right(): number {
    return this.panel.visible ? this.panel.x + this.panel.width * this.panel.scaleX : 0;
  }

  /** The row's lower edge in screen px, 0 when it is hidden. */
  get bottom(): number {
    return this.panel.visible ? this.panel.y + this.panel.height * this.panel.scaleY : 0;
  }

  private clear(): void {
    for (const i of this.icons) i?.destroy();
    for (const t of this.texts) t.destroy();
    this.icons = [];
    this.texts = [];
    this.signature = '';
  }
}
