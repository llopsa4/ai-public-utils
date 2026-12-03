import Phaser from 'phaser';
import { GAME_FONT } from '../render/font';
import { options } from '../sim/options';
import { barH } from './ActionBar';
import { KitButton, kitSlice, resizeSlice } from './kit';
import { BUILD_EVENT, BUILD_MODEL, type BuildCommand, type BuildModel, type LawsModel } from './hutBuild';
import { ui } from './uiScale';

// Ray's hut's build controls (DESIGN §28 *Screen*): bottom left the Build button, the builders' and guards' counts and, open, the
// menu by category, with the builders' lead under it;
// bottom right Laws and People with their lists; on the right the panel of the building clicked. Drawn from the Base scene's BUILD_MODEL;
// commands go back as BUILD_EVENT. The world under these boxes ignores the pointer (`overBuild`).

const FONT = GAME_FONT;
const RECTS = 'h_build_rects';

interface Rect {
  x: number;
  y: number;
  w: number;
  h: number;
}

/** True when a screen point is over the build controls, so the world below ignores it. */
export function overBuild(r: Phaser.Data.DataManager, x: number, y: number): boolean {
  const rects = r.get(RECTS) as Rect[] | undefined;
  return !!rects?.some((b) => x >= b.x && x <= b.x + b.w && y >= b.y && y <= b.y + b.h);
}

export class BuildMenuScene extends Phaser.Scene {
  private open = false;
  /** The Laws panel was open at the last layout. */
  private lawsShown = false;
  private category = 0;
  private signature = '';
  private parts: Phaser.GameObjects.GameObject[] = [];
  private buttons: KitButton[] = [];

  constructor() {
    super('BuildMenu');
  }

  create(): void {
    this.open = false;
    this.lawsShown = false;
    this.category = 0;
    this.signature = '';
    this.parts = [];
    this.buttons = [];
    this.events.once(Phaser.Scenes.Events.SHUTDOWN, () => this.registry.set(RECTS, []));
  }

  private send(c: BuildCommand): void {
    this.game.events.emit(BUILD_EVENT, c);
  }

  private clear(): void {
    for (const b of this.buttons) b.destroy();
    for (const p of this.parts) p.destroy();
    this.buttons = [];
    this.parts = [];
  }

  private button(x: number, y: number, w: number, h: number, label: string, onClick: () => void, enabled = true, active = false): KitButton {
    const b = new KitButton(this, { x, y, w, h, label, fontFamily: FONT, fontPx: ui(15), onClick });
    b.enabled = enabled;
    b.active = active;
    b.refresh();
    this.buttons.push(b);
    return b;
  }

  private text(x: number, y: number, s: string, px: number, color = '#e8e6de'): Phaser.GameObjects.Text {
    const t = this.add.text(x, y, s, { fontFamily: FONT, fontSize: `${ui(px)}px`, color });
    this.parts.push(t);
    return t;
  }

  private panelBox(x: number, y: number, w: number, h: number): void {
    const p = kitSlice(this, 'kit_panel', x, y, w, h);
    resizeSlice(p, w, h);
    this.parts.push(p);
  }

  /** Lays everything out again: only when the model, the open state or the text size changed. */
  private rebuild(m: BuildModel): void {
    this.clear();
    const { width, height } = this.scale;
    const rects: Rect[] = [];
    const pad = ui(8);
    const bh = ui(30);
    // the bottom row: Build and the builders' count
    const y0 = height - 16 - bh;
    const buildW = ui(90);
    this.button(16, y0, buildW, bh, this.open ? 'Close' : 'Build', () => {
      this.open = !this.open;
      this.signature = '';
    }, true, this.open);
    let x = 16 + buildW + pad;
    const t = this.text(x, y0 + bh / 2, `Builders ${m.builders} · idle ${m.idle}`, 15);
    t.setOrigin(0, 0.5).setStroke('#141614', 3);
    x += t.width + pad;
    const sq = bh;
    this.button(x, y0, sq, bh, '−', () => this.send({ kind: 'builders', delta: -1 }), m.builders > 0);
    this.button(x + sq + 4, y0, sq, bh, '+', () => this.send({ kind: 'builders', delta: 1 }), m.idle > 0);
    x += 2 * sq + 4 + 2 * pad;
    // the wall guards' count beside it (DESIGN §28 *Wave nights*)
    const g = this.text(x, y0 + bh / 2, `Guards ${m.guards}`, 15);
    g.setOrigin(0, 0.5).setStroke('#141614', 3);
    x += g.width + pad;
    this.button(x, y0, sq, bh, '−', () => this.send({ kind: 'guards', delta: -1 }), m.guards > 0);
    this.button(x + sq + 4, y0, sq, bh, '+', () => this.send({ kind: 'guards', delta: 1 }), m.idle > 0);
    rects.push({ x: 16, y: y0, w: x + 2 * sq + 4 - 16, h: bh });
    const peopleW = ui(90);
    const peopleX = width - 16 - peopleW;
    this.button(peopleX, y0, peopleW, bh, 'People', () => this.send({ kind: 'people' }), true, m.people !== null);
    // Laws beside People (DESIGN §28 *Screen*); the map board joins them with Milestone 3
    const lawsX = peopleX - pad - peopleW;
    this.button(lawsX, y0, peopleW, bh, 'Laws', () => this.send({ kind: 'laws' }), true, m.laws !== null);
    rects.push({ x: lawsX, y: y0, w: width - 16 - lawsX, h: bh });
    // the wide Laws panel opens over the squad panel and the action bar (scenes above this one): brought to the top once
    if (m.laws && !this.lawsShown) this.scene.bringToTop();
    this.lawsShown = m.laws !== null;
    if (m.laws) this.lawsList(m.laws, Math.min(y0, this.registry.get('m_bar') != null ? height - barH() : y0) - pad, rects);
    // the list ends above the action bar while that shows
    if (m.people) this.peopleList(m.people, Math.min(y0, this.registry.get('m_bar') != null ? height - barH() : y0) - pad, rects);

    if (this.open) {
      const catW = ui(96);
      const itemW = ui(230);
      const cat = m.categories[this.category]!;
      const rows = Math.max(m.categories.length, cat.items.length);
      const boxH = (rows + (m.builderLead ? 1 : 0)) * (bh + 4) - 4 + 2 * pad;
      const boxW = catW + itemW + 3 * pad;
      const top = y0 - pad - boxH;
      this.panelBox(16, top, boxW, boxH);
      m.categories.forEach((c, i) =>
        this.button(16 + pad, top + pad + i * (bh + 4), catW, bh, c.name, () => {
          this.category = i;
          this.signature = '';
        }, true, i === this.category),
      );
      cat.items.forEach((it, i) => this.button(16 + 2 * pad + catW, top + pad + i * (bh + 4), itemW, bh, it.label, () => this.send({ kind: 'pick', type: it.id }), it.ok, m.placing === it.id));
      if (m.builderLead) this.button(16 + pad, top + pad + rows * (bh + 4), boxW - 2 * pad, bh, m.builderLead.label, () => this.send({ kind: 'lead', post: 'builders' }), true, m.builderLead.on);
      rects.push({ x: 16, y: top, w: boxW, h: boxH });
    }

    if (m.panel) {
      const p = m.panel;
      const w = ui(300);
      const lines = 3 + (p.workers ? 1 : 0) + (p.upgrade ? 1 : 0) + (p.lead ? 2 : 0); // title, status, demolish and the optional rows
      // the status line wraps (an output line can be long); it is drawn over the box, which is made after it
      const status = this.text(0, 0, p.status, 15).setWordWrapWidth(w - 2 * pad).setDepth(1);
      const statusH = Math.max(bh, status.height + ui(4));
      const lead = p.lead ? this.text(0, 0, p.lead.line, 15).setWordWrapWidth(w - 2 * pad).setDepth(1) : null;
      const leadH = lead ? Math.max(bh, lead.height + ui(4)) : 0;
      const h = lines * (bh + 6) - 6 + 2 * pad + statusH - bh + (lead ? leadH - bh : 0);
      const px = width - 16 - w;
      const py = Math.round(height / 2 - h / 2);
      this.panelBox(px, py, w, h);
      let y = py + pad;
      this.text(px + pad, y, p.title, 18, '#f0dc8a');
      this.button(px + w - pad - sq, y, sq, bh, '×', () => this.send({ kind: 'close' }));
      y += bh + 6;
      status.setPosition(px + pad, y + ui(4));
      y += statusH + 6;
      if (p.workers) {
        const wt = this.text(px + pad, y + bh / 2, `Workers ${p.workers.n} / ${p.workers.max}`, 15).setOrigin(0, 0.5);
        const bx = px + pad + wt.width + pad;
        this.button(bx, y, sq, bh, '−', () => this.send({ kind: 'workers', delta: -1 }), p.workers.n > 0);
        this.button(bx + sq + 4, y, sq, bh, '+', () => this.send({ kind: 'workers', delta: 1 }), p.workers.n < p.workers.max && m.idle > 0);
        y += bh + 6;
      }
      if (p.lead && lead) {
        lead.setPosition(px + pad, y + ui(4));
        y += leadH + 6;
        this.button(px + pad, y, w - 2 * pad, bh, p.lead.button, () => this.send({ kind: 'lead', post: 'panel' }));
        y += bh + 6;
      }
      if (p.upgrade) {
        const u = p.upgrade;
        this.button(px + pad, y, w - 2 * pad, bh, u.label, () => this.send({ kind: 'upgrade' }), u.ok);
        y += bh + 6;
      }
      this.button(px + pad, y, w - 2 * pad, bh, p.demolish, () => this.send({ kind: 'demolish' }), true);
      rects.push({ x: px, y: py, w, h });
    }
    this.registry.set(RECTS, rects);
  }

  /** Everyone, in a box ending at `bottom` on the right: the named one each, the townsfolk counted. */
  private peopleList(list: NonNullable<BuildModel['people']>, bottom: number, rects: Rect[]): void {
    const pad = ui(10);
    const w = ui(430);
    const x = this.scale.width - 16 - w;
    const lines: { s: string; px: number; color?: string }[] = [{ s: 'People', px: 18, color: '#f0dc8a' }];
    for (const r of list.named) lines.push({ s: `${r.name} · ${r.health}`, px: 15 }, { s: r.job, px: 13, color: '#b9b6aa' });
    const folk = list.town.reduce((n, r) => n + r.n, 0);
    lines.push({ s: `Townsfolk (${folk})`, px: 16, color: '#f0dc8a' });
    for (const r of list.town) lines.push({ s: `${r.n} × ${r.job} · ${r.health}`, px: 14 });
    const texts = lines.map((l) => this.text(x + pad, 0, l.s, l.px, l.color).setWordWrapWidth(w - 2 * pad).setDepth(1));
    const h = texts.reduce((n, t) => n + t.height + 1, 0) + 2 * pad;
    const top = Math.max(8, bottom - h);
    this.panelBox(x, top, w, h);
    let y = top + pad;
    for (const t of texts) {
      t.setY(y);
      y += t.height + 1;
    }
    const close = ui(30);
    this.button(x + w - pad - close, top + pad, close, close, '×', () => this.send({ kind: 'close' }));
    rects.push({ x, y: top, w, h });
  }

  /**
   * The Laws panel, centred above the bottom row and ending at `bottom`: every law in two columns, its name with a Sign
   * button while it can be signed (or when it was signed, or what rules it out), its effects below.
   */
  private lawsList(m: LawsModel, bottom: number, rects: Rect[]): void {
    const pad = ui(10);
    const gap = ui(6);
    const w = Math.min(this.scale.width - 32, ui(720));
    const colW = (w - 3 * pad) / 2;
    const x = Math.round((this.scale.width - w) / 2);
    const signW = ui(64);
    const signH = ui(26);
    const close = ui(30);
    const title = this.text(0, 0, 'Laws', 18, '#f0dc8a').setDepth(1);
    const status = this.text(0, 0, m.status, 15).setWordWrapWidth(w - 3 * pad - close).setDepth(1);
    const cells = m.rows.map((r) => {
      const color = r.state === 'signed' ? '#f0dc8a' : r.state === 'locked' ? '#8a877d' : '#e8e6de';
      const name = this.text(0, 0, r.name, 15, color).setDepth(1);
      const tag = r.tag ? this.text(0, 0, r.tag, 13, '#b9b6aa').setDepth(1).setWordWrapWidth(colW - name.width - 2 * pad) : null;
      const text = this.text(0, 0, r.text, 13, r.state === 'locked' ? '#8a877d' : '#c9c6ba').setWordWrapWidth(colW).setDepth(1);
      const head = Math.max(name.height, tag?.height ?? 0, r.state === 'ready' ? signH : 0);
      return { r, name, tag, text, h: head + 2 + text.height, head };
    });
    const half = Math.ceil(cells.length / 2);
    const colH = (from: number, to: number): number => cells.slice(from, to).reduce((n, c) => n + c.h + gap, 0) - gap;
    const top0 = title.height + 4 + status.height + pad;
    const h = top0 + Math.max(colH(0, half), colH(half, cells.length)) + 2 * pad;
    const top = Math.max(8, bottom - h);
    this.panelBox(x, top, w, h);
    title.setPosition(x + pad, top + pad);
    status.setPosition(x + pad, top + pad + title.height + 4);
    this.button(x + w - pad - close, top + pad, close, close, '×', () => this.send({ kind: 'close' }));
    cells.forEach((c, i) => {
      const col = i < half ? 0 : 1;
      const cx = x + pad + col * (colW + pad);
      let cy = top + pad + top0;
      for (const o of cells.slice(col === 0 ? 0 : half, i)) cy += o.h + gap;
      c.name.setPosition(cx, cy + (c.head - c.name.height) / 2);
      c.tag?.setPosition(cx + c.name.width + pad, cy + (c.head - c.tag.height) / 2);
      if (c.r.state === 'ready') this.button(cx + colW - signW, cy, signW, signH, 'Sign', () => this.send({ kind: 'sign', id: c.r.id }));
      c.text.setPosition(cx, cy + c.head + 2);
    });
    rects.push({ x, y: top, w, h });
  }

  update(): void {
    const m = this.registry.get(BUILD_MODEL) as BuildModel | undefined;
    if (!m) return;
    const sig = JSON.stringify([m, this.open, this.category, options().textSize, this.scale.width, this.scale.height, this.registry.get('m_bar') != null]);
    if (sig === this.signature) return;
    this.signature = sig;
    this.rebuild(m);
  }
}
