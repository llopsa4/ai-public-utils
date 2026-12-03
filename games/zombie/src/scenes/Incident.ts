import Phaser from 'phaser';
import { GAME_FONT } from '../render/font';
import { uiFactor } from '../render/cues';
import { options } from '../sim/options';
import { CARD_SCENE } from './Card';
import { KitButton, kitSlice } from './kit';
import { ui } from './uiScale';

// The event panel at Ray's hut (DESIGN §28 *Events*): a box in the middle of the screen with the event's title and text
// and one button per choice, each with its sure costs under it ('−10 food'); a choice the stores cannot pay is greyed.
// Opening it pauses every other running scene (the sim stands still too, sim/events.ts); a choice closes it and resumes
// exactly those scenes. Keys 1–3 pick a choice. There is no way out without choosing.

export const INCIDENT_SCENE = 'Incident';

export interface IncidentData {
  title: string;
  text: string;
  choices: { label: string; cost: string; ok: boolean }[];
  /** Makes choice `i`; returns false when it cannot be made (the panel stays). */
  choose: (i: number) => boolean;
}

/** Opens the event panel over `from` unless it is already open. */
export function openIncident(from: Phaser.Scene, data: IncidentData): void {
  if (from.scene.isActive(INCIDENT_SCENE)) return;
  from.scene.launch(INCIDENT_SCENE, data);
}

export class IncidentScene extends Phaser.Scene {
  private data_!: IncidentData;
  private paused: string[] = [];
  private closed = false;

  constructor() {
    super(INCIDENT_SCENE);
  }

  init(data: IncidentData): void {
    this.data_ = data;
    this.closed = false;
  }

  create(): void {
    this.paused = this.scene.manager
      .getScenes(true)
      .map((s) => s.scene.key)
      .filter((k) => k !== INCIDENT_SCENE && k !== CARD_SCENE);
    for (const k of this.paused) this.scene.pause(k);
    this.events.once(Phaser.Scenes.Events.SHUTDOWN, () => {
      for (const k of this.paused) if (this.scene.isPaused(k)) this.scene.resume(k);
    });

    const d = this.data_;
    const { width, height } = this.scale;
    const w = Math.min(width - 32, ui(640));
    const pad = ui(16);
    const inner = w - 2 * pad;
    const x0 = Math.round((width - w) / 2);
    // a catcher: the world under the panel takes no clicks
    this.add.rectangle(0, 0, width, height, 0x000000, 0.35).setOrigin(0, 0).setInteractive();
    const style = (px: number, color: string, wrap: number): Phaser.Types.GameObjects.Text.TextStyle => ({ fontFamily: GAME_FONT, fontSize: `${ui(px)}px`, color, wordWrap: { width: wrap }, lineSpacing: 2 });
    const title = this.add.text(0, 0, d.title, style(22, '#f0dc8a', inner)).setDepth(2);
    const body = this.add.text(0, 0, d.text, style(17, '#e8e6de', inner)).setDepth(2);
    const btnPad = ui(10);
    const rows = d.choices.map((c, i) => {
      const label = this.add.text(0, 0, `${i + 1}. ${c.label}`, style(16, c.ok ? '#e8e6de' : '#8a877d', inner - 2 * btnPad)).setDepth(2);
      const cost = c.cost ? this.add.text(0, 0, c.cost, style(14, c.ok ? '#c9b98a' : '#8a877d', inner - 2 * btnPad)).setDepth(2) : null;
      return { c, i, label, cost, h: label.height + (cost ? cost.height + 2 : 0) + 2 * btnPad };
    });
    const gap = ui(8);
    const h = pad + title.height + gap + body.height + 2 * gap + rows.reduce((n, r) => n + r.h + gap, 0) - gap + pad;
    const y0 = Math.max(8, Math.round((height - h) / 2));
    kitSlice(this, 'kit_panel', x0, y0, w, h, uiFactor(options().textSize));
    let y = y0 + pad;
    title.setPosition(x0 + pad, y);
    y += title.height + gap;
    body.setPosition(x0 + pad, y);
    y += body.height + 2 * gap;
    for (const r of rows) {
      const b = new KitButton(this, { x: x0 + pad, y, w: inner, h: r.h, fontFamily: GAME_FONT, onClick: () => this.pick(r.i) });
      b.enabled = r.c.ok;
      b.refresh();
      r.label.setPosition(x0 + pad + btnPad, y + btnPad);
      r.cost?.setPosition(x0 + pad + btnPad, y + btnPad + r.label.height + 2);
      y += r.h + gap;
    }
    const kb = this.input.keyboard!;
    for (const [i, key] of ['ONE', 'TWO', 'THREE'].entries()) kb.on(`keydown-${key}`, () => this.pick(i));
  }

  private pick(i: number): void {
    if (this.closed || !this.data_.choices[i]?.ok) return;
    if (!this.data_.choose(i)) return;
    this.closed = true;
    this.scene.stop();
  }
}
