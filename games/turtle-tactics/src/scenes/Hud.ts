import Phaser from 'phaser';
import { CANVAS_H } from '../render/board';

export type Mode = 'move' | 'melee' | 'shuriken';

/** What the Mission scene tells the HUD to show. The HUD holds no rules. */
export interface HudModel {
  title: string;
  turn: number;
  /** Concealed, spotted or alarm. */
  status: string;
  selected: { name: string; hp: number; maxHp: number; actions: number; maxActions: number; shuriken: number; downed: boolean } | null;
  mode: Mode;
  /** The hit-chance or reason line for the attack under the pointer. */
  hint: string;
  log: string[];
}

export type HudCommand = { type: 'mode'; mode: Mode } | { type: 'end' } | { type: 'next' };

export const HUD_STATE = 'tt:state';
export const HUD_COMMAND = 'tt:command';

const FONT = 'system-ui, sans-serif';

/** Side panels and the hint line. Runs on top of the Mission scene. */
export class Hud extends Phaser.Scene {
  private info!: Phaser.GameObjects.Text;
  private hint!: Phaser.GameObjects.Text;
  private log!: Phaser.GameObjects.Text;
  private readonly buttons = new Map<Mode, Phaser.GameObjects.Text>();

  constructor() {
    super('Hud');
  }

  create(): void {
    const text = (x: number, y: number, size: number, colour = '#e8e8e0') =>
      this.add.text(x, y, '', { fontFamily: FONT, fontSize: `${size}px`, color: colour, lineSpacing: 6 });

    this.info = text(24, 70, 24);
    this.add.text(24, CANVAS_H - 150, 'Blue: a move (1 action)\nYellow: a dash (both actions)\nOrange eye: a guard would see you\nRed: attack reach', { fontFamily: FONT, fontSize: '18px', color: '#a8aca0', lineSpacing: 4 });
    this.hint = text(448, 944, 26, '#ffe08a');

    const emit = (cmd: HudCommand) => this.game.events.emit(HUD_COMMAND, cmd);
    const button = (y: number, label: string, onClick: () => void) =>
      this.add
        .text(1500, y, label, { fontFamily: FONT, fontSize: '24px', color: '#e8e8e0', backgroundColor: '#2e3a40', padding: { x: 14, y: 8 }, fixedWidth: 380 })
        .setInteractive({ useHandCursor: true })
        .on('pointerdown', onClick);
    this.buttons.set('move', button(180, 'Move  [1]', () => emit({ type: 'mode', mode: 'move' })));
    this.buttons.set('melee', button(240, 'Melee  [2]', () => emit({ type: 'mode', mode: 'melee' })));
    this.buttons.set('shuriken', button(300, 'Shuriken  [3]', () => emit({ type: 'mode', mode: 'shuriken' })));
    button(380, 'Next turtle  [Tab]', () => emit({ type: 'next' }));
    button(440, 'End turn  [E]', () => emit({ type: 'end' }));

    this.add.text(1500, 530, 'Log', { fontFamily: FONT, fontSize: '20px', color: '#a8aca0' });
    this.log = text(1500, 560, 18, '#d0d4c8').setWordWrapWidth(390);

    this.game.events.on(HUD_STATE, this.render, this);
    this.events.once('shutdown', () => this.game.events.off(HUD_STATE, this.render, this));
    this.game.events.emit('tt:hud-ready');
  }

  private render(m: HudModel): void {
    const s = m.selected;
    const lines = [`${m.title}`, `Turn ${m.turn}`, m.status, ''];
    if (s) {
      lines.push(
        s.name,
        s.downed ? 'Downed' : `HP ${s.hp} / ${s.maxHp}`,
        `Actions ${'● '.repeat(s.actions)}${'○ '.repeat(s.maxActions - s.actions)}`,
        `Shuriken ${s.shuriken}`,
      );
    } else {
      lines.push('Click a turtle to select.');
    }
    this.info.setText(lines.join('\n'));
    this.hint.setText(m.hint);
    this.log.setText(m.log.join('\n'));
    for (const [mode, btn] of this.buttons) btn.setBackgroundColor(mode === m.mode ? '#3d6f93' : '#2e3a40');
  }
}
