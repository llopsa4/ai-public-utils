import Phaser from 'phaser';
import { GAME_FONT } from '../render/font';
import type { HelpTab } from '../sim/help';
import { KitButton } from './kit';
import { ui } from './uiScale';

// The Help page (DESIGN §27), drawn by the pause menu for the "?" button, the help key and the menu's Help
// entry: the scene's tabs in a column on the left, the chosen tab's paragraphs scrolling on the right. Like the
// Bios page, the caller draws the panel (1240 wide, 24 px from the top and bottom) and clears its children when
// it leaves; the page keeps its own tab and scroll state and hands back what the scene's keys and wheel need.

export const HELP_PANEL_W = 1240;

const FONT = GAME_FONT;
const PAD = 24; // from the panel's edge to its content
const TAB_W = 300;
const TAB_GAP = 8;
const TOP = 112; // the tab column and the text start here
const GAP = 30; // between the tab column and the text
const SCROLL_W = 8;

export interface HelpPage {
  /** Next (1) or previous (-1) tab, wrapping. */
  step(dir: -1 | 1): void;
  /** Scrolls the text by `px` (positive = down). */
  scroll(px: number): void;
}

/** Draws the Help page for `tabs` centred on `cx`; `onClose` runs from the X button (Esc is the scene's own). */
export function drawHelpPage(scene: Phaser.Scene, cx: number, tabs: readonly HelpTab[], onClose: () => void, first = 0): HelpPage {
  const { height } = scene.scale;
  const left = Math.round(cx - HELP_PANEL_W / 2);
  const bottom = height - 62; // the key line sits below
  let tab = Math.min(Math.max(0, first), tabs.length - 1);
  let scrollY = 0;
  let maxScroll = 0;
  let objects: Phaser.GameObjects.GameObject[] = [];
  let body: Phaser.GameObjects.Container | null = null;
  let thumb: Phaser.GameObjects.Rectangle | null = null;
  const viewTop = TOP;
  const viewH = Math.max(40, bottom - TOP);

  const keep = <T extends Phaser.GameObjects.GameObject>(o: T): T => {
    objects.push(o);
    return o;
  };
  const text = (x: number, y: number, s: string, px: number, color: string, wrap = 0): Phaser.GameObjects.Text =>
    scene.add.text(x, y, s, { fontFamily: FONT, fontSize: `${px}px`, color, lineSpacing: 4, wordWrap: wrap > 0 ? { width: wrap } : undefined });

  const select = (i: number): void => {
    tab = i;
    scrollY = 0;
    build();
  };

  const place = (): void => {
    body?.setY(viewTop - scrollY);
    if (thumb && maxScroll > 0) thumb.setY(viewTop + (scrollY / maxScroll) * (viewH - thumb.height));
  };

  const build = (): void => {
    for (const o of objects) o.destroy();
    objects = [];
    body = null;
    thumb = null;

    keep(text(cx, 66, 'Help', 48, '#d6d4cc').setOrigin(0.5));
    const close = new KitButton(scene, { x: left + HELP_PANEL_W - PAD - 56, y: 40, w: 56, h: 52, label: 'X', fontFamily: FONT, fontPx: 26, color: '#c8c6be', fireOn: 'up', onClick: onClose });
    close.parts().forEach(keep);

    // The tab column: buttons as tall as their text needs at the current text size, so 150% still fits.
    const tabPx = ui(18);
    const tabH = Math.max(44, tabPx + 22);
    tabs.forEach((t, i) => {
      const b = new KitButton(scene, { x: left + PAD, y: TOP + i * (tabH + TAB_GAP), w: TAB_W, h: tabH, label: t.title, fontFamily: FONT, fontPx: tabPx, fireOn: 'up', onClick: () => select(i) });
      b.active = i === tab;
      b.refresh();
      b.parts().forEach(keep);
    });

    const x0 = left + PAD + TAB_W + GAP;
    const w = left + HELP_PANEL_W - PAD - x0;
    const wrap = w - SCROLL_W - 16;
    const box = scene.add.container(x0, viewTop);
    body = box;
    let y = 0;
    const t = tabs[tab];
    for (const e of t?.entries ?? []) {
      if (e.heading) {
        const hd = text(0, y, e.heading, ui(22), '#e8c46a');
        box.add(hd);
        y += hd.height + 2;
      }
      if (e.trait) {
        const tr = text(0, y, e.trait, ui(18), '#9bc79b', wrap);
        box.add(tr);
        y += tr.height + 2;
      }
      const indent = e.heading ? 0 : ui(18);
      const tx = text(indent, y, e.text, ui(19), '#d6d4cc', wrap - indent);
      if (!e.heading) box.add(text(0, y, '-', ui(19), '#a8a69e'));
      box.add(tx);
      y += tx.height + (e.heading ? 18 : 10);
    }
    maxScroll = Math.max(0, Math.round(y - 10 - viewH));
    const g = scene.make.graphics({}, false);
    g.fillStyle(0xffffff).fillRect(x0, viewTop, w, viewH);
    const mask = g.createGeometryMask();
    box.setMask(mask);
    box.once(Phaser.GameObjects.Events.DESTROY, () => {
      mask.destroy();
      g.destroy();
    });
    keep(box);
    if (maxScroll > 0) {
      const sx = x0 + w - SCROLL_W;
      keep(scene.add.rectangle(sx, viewTop, SCROLL_W, viewH, 0x000000, 0.45).setOrigin(0, 0));
      const th = Math.max(30, Math.round((viewH * viewH) / (viewH + maxScroll)));
      thumb = keep(scene.add.rectangle(sx, viewTop, SCROLL_W, th, 0xe8c46a, 0.8).setOrigin(0, 0));
    }
    place();
    keep(text(cx, height - 40, 'Left / Right: tab     Wheel or Up / Down: scroll     Esc: close', 16, '#a8a69e').setOrigin(0.5));
  };

  build();
  return {
    step: (dir) => {
      if (tabs.length > 1) select((tab + dir + tabs.length) % tabs.length);
    },
    scroll: (px) => {
      scrollY = Math.max(0, Math.min(maxScroll, scrollY + px));
      place();
    },
  };
}
