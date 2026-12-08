import { TICK_HZ } from '../config';
import type { BuildWorld } from '../sim/build';
import type { Clock } from '../sim/clock';
import type { Unlocks } from '../sim/unlocks';
import type { Waves } from '../sim/waves';

const STYLE = `
#clockbar{position:fixed;right:10px;top:8px;width:300px;font:13px system-ui,sans-serif;color:#d8d9d6;text-align:right;}
#clockbar .row{display:flex;justify-content:flex-end;align-items:center;gap:6px;}
#clockbar .when{padding:4px 10px;background:#26292bcc;border:1px solid #5b5d5a;border-radius:3px;white-space:nowrap;}
#clockbar .when.night{background:#161b2bcc;border-color:#4a5578;}
#clockbar button{font:inherit;color:inherit;background:#26292bcc;border:1px solid #5b5d5a;border-radius:3px;padding:4px 8px;cursor:pointer;}
#clockbar button.on{background:#4a4d49;border-color:#9a9c98;}
#clockbar .warn{margin-top:6px;padding:6px 10px;background:#3a1f1ccc;border:1px solid #9a4a40;border-radius:3px;line-height:1.4;}
#clockbar .warn[hidden]{display:none;}
#clockbar .unlock{margin-top:6px;padding:6px 10px;background:#2b2a1bcc;border:1px solid #9a9440;border-radius:3px;line-height:1.4;}
#clockbar .unlock[hidden]{display:none;}
`;

const mmss = (s: number) => `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}`;

/** "north", "north and east". */
export function edgeNames(edges: readonly string[]): string {
  return edges.join(' and ');
}

/** Game seconds the "Unlocked: …" banner stays after a dawn. */
const UNLOCK_BANNER_SECONDS = 15;

/** The clock at the top right: day or night, time left, pause and 1x/2x/3x buttons, and the dusk warning naming the edges. */
export class ClockBar {
  readonly root: HTMLDivElement;
  private readonly style: HTMLStyleElement;
  private readonly when: HTMLDivElement;
  private readonly warn: HTMLDivElement;
  private readonly unlock: HTMLDivElement;
  private readonly buttons: HTMLButtonElement[] = [];
  private lastKey = '';

  constructor(
    private readonly clock: Clock,
    private readonly waves: Waves,
    private readonly unlocks: Unlocks,
    private readonly world: BuildWorld,
  ) {
    this.style = document.createElement('style');
    this.style.textContent = STYLE;
    this.root = document.createElement('div');
    this.root.id = 'clockbar';
    this.root.innerHTML = '<div class="row"><div class="when"></div></div><div class="warn" hidden></div><div class="unlock" hidden></div>';
    const row = this.root.querySelector('.row')!;
    this.when = this.root.querySelector('.when')!;
    this.warn = this.root.querySelector('.warn')!;
    this.unlock = this.root.querySelector('.unlock')!;
    const labels = ['⏸', ...clock.data.speeds.map((s) => `${s}×`)];
    labels.forEach((label, level) => {
      const b = document.createElement('button');
      b.textContent = label;
      b.dataset.speed = String(level);
      b.title = level === 0 ? 'Pause (Space)' : `Speed ${label} (− and + change speed)`;
      b.addEventListener('click', () => clock.setSpeedLevel(level));
      row.appendChild(b);
      this.buttons.push(b);
    });
    document.head.appendChild(this.style);
    document.body.appendChild(this.root);
    this.update();
  }

  /** Refreshes the text when something changed; cheap to call every frame. */
  update(): void {
    const c = this.clock;
    const a = this.waves.announced;
    const secs = Math.ceil(c.phaseSecondsLeft);
    const n = this.unlocks.notice;
    const showNotice = n !== null && (c.tick - n.tick) / TICK_HZ < UNLOCK_BANNER_SECONDS;
    const key = `${c.day}|${c.phase}|${secs}|${c.speedLevel}|${a?.night}|${a?.edges.join()}|${c.warning}|${showNotice ? n!.dawn : ''}`;
    if (key === this.lastKey) return;
    this.lastKey = key;
    const night = c.phase === 'night';
    this.when.className = `when${night ? ' night' : ''}`;
    this.when.dataset.phase = c.phase;
    this.when.textContent = night
      ? `Night ${c.day} of ${c.data.nights} · ${mmss(secs)} to dawn`
      : `Day ${c.day} · ${mmss(secs)} to dusk`;
    this.buttons.forEach((b, level) => b.classList.toggle('on', level === c.speedLevel));
    if (a) {
      this.warn.hidden = false;
      this.warn.textContent = c.phase === 'day' ? `Dusk is coming: night ${a.night} comes from the ${edgeNames(a.edges)}.` : `Night ${a.night}: zombies from the ${edgeNames(a.edges)}.`;
    } else this.warn.hidden = true;
    this.unlock.hidden = !showNotice;
    if (showNotice) this.unlock.textContent = `Unlocked: ${n!.ids.map((id) => this.world.defs.get(id)?.name ?? id).join(', ')}`;
  }

  destroy(): void {
    this.root.remove();
    this.style.remove();
  }
}
