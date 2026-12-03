import Phaser from 'phaser';
import { endText, type RunStats } from '../sim/run';

const STYLE = `
#endscreen{position:fixed;inset:0;display:flex;align-items:center;justify-content:center;background:#0a0b0cc0;font:14px system-ui,sans-serif;color:#d8d9d6;z-index:20;}
#endscreen .panel{min-width:320px;padding:22px 30px;background:#1b1d1ef5;border:1px solid #5b5d5a;border-radius:4px;text-align:center;}
#endscreen h1{margin:0 0 6px;font-size:26px;font-weight:600;}
#endscreen.won h1{color:#b8d8a8;}
#endscreen.lost h1{color:#e0a098;}
#endscreen p{margin:4px 0;line-height:1.5;}
#endscreen .stats{margin:14px 0;color:#b8b9b5;}
#endscreen button{font:inherit;font-size:15px;color:inherit;background:#4a4d49;border:1px solid #9a9c98;border-radius:3px;padding:8px 22px;cursor:pointer;}
#endscreen button:hover{background:#5a5d59;}
`;

const mmss = (s: number) => `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}`;

/** Shown over the Game scene when the run ends (DESIGN §3): result, a few numbers and Restart. */
export class End extends Phaser.Scene {
  private root?: HTMLDivElement;
  private style?: HTMLStyleElement;

  constructor() {
    super('End');
  }

  create(stats: RunStats): void {
    const { title, line } = endText(stats);
    this.style = document.createElement('style');
    this.style.textContent = STYLE;
    this.root = document.createElement('div');
    this.root.id = 'endscreen';
    this.root.className = stats.outcome;
    this.root.innerHTML =
      `<div class="panel"><h1></h1><p class="line"></p>` +
      `<p class="stats">Time played ${mmss(stats.seconds)} · zombies killed ${stats.kills}</p>` +
      `<button type="button" data-restart>Restart (R)</button></div>`;
    this.root.querySelector('h1')!.textContent = title;
    this.root.querySelector('.line')!.textContent = line;
    this.root.querySelector('[data-restart]')!.addEventListener('click', () => this.restart());
    document.head.appendChild(this.style);
    document.body.appendChild(this.root);
    this.input.keyboard!.on('keydown-R', () => this.restart());
    this.events.once('shutdown', () => {
      this.root?.remove();
      this.style?.remove();
    });
  }

  /** Closes this overlay and starts Game again from scratch (a running Game is shut down first). */
  private restart(): void {
    this.scene.start('Game');
  }
}
