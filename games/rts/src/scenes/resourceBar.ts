import type { Economy } from '../sim/produce';
import { RESOURCES, type Resource } from '../sim/stock';

const STYLE = `
#resbar{position:fixed;left:10px;top:8px;display:flex;gap:6px;font:13px system-ui,sans-serif;color:#d8d9d6;}
#resbar .res{position:relative;padding:4px 10px;background:#26292bcc;border:1px solid #5b5d5a;border-radius:3px;min-width:96px;cursor:default;}
#resbar .res b{font-weight:600;}
#resbar .res small{color:#9a9c98;margin-left:6px;}
#resbar .res.low b{color:#e0b0a8;}
#resbar .tip{display:none;position:absolute;left:0;top:100%;margin-top:4px;width:250px;padding:8px 10px;background:#1b1d1ef2;border:1px solid #5b5d5a;border-radius:3px;line-height:1.45;z-index:2;}
#resbar .res:hover .tip{display:block;}
#resbar .tip .dim{color:#9a9c98;}
`;

const fmt = (n: number) => (Math.round(n * 10) / 10).toString();
const signed = (n: number) => `${n >= 0 ? '+' : '−'}${fmt(Math.abs(n))}`;

/** The resource bar at the top of the screen: one box per resource with its stock, daily net change and a tooltip. */
export class ResourceBar {
  readonly root: HTMLDivElement;
  private readonly style: HTMLStyleElement;
  private readonly boxes = new Map<Resource, { box: HTMLDivElement; value: HTMLElement; net: HTMLElement; tip: HTMLDivElement }>();
  private lastKey = '';

  constructor(private readonly economy: Economy) {
    this.style = document.createElement('style');
    this.style.textContent = STYLE;
    this.root = document.createElement('div');
    this.root.id = 'resbar';
    for (const r of RESOURCES) {
      const box = document.createElement('div');
      box.className = 'res';
      box.dataset.resource = r;
      const info = economy.data.resources.find((i) => i.id === r)!;
      box.innerHTML = `${info.name} <b></b><small></small><div class="tip"></div>`;
      this.boxes.set(r, {
        box,
        value: box.querySelector('b')!,
        net: box.querySelector('small')!,
        tip: box.querySelector('.tip')!,
      });
      this.root.appendChild(box);
    }
    document.head.appendChild(this.style);
    document.body.appendChild(this.root);
    this.update();
  }

  /** Refreshes the numbers when something changed; cheap to call every frame. */
  update(): void {
    const s = this.economy.stock();
    const e = this.economy;
    const key = `${s.wood}|${s.scrap}|${s.food}|${s.cap}|${RESOURCES.map((r) => e.net(r).toFixed(2)).join('|')}|${e.towersIdle}`;
    if (key === this.lastKey) return;
    this.lastKey = key;
    for (const r of RESOURCES) {
      const b = this.boxes.get(r)!;
      const net = e.net(r);
      b.value.textContent = `${Math.floor(s[r])}`;
      b.net.textContent = `${signed(net)}/day`;
      b.box.classList.toggle('low', r === 'food' && e.towersIdle);
      const info = e.data.resources.find((i) => i.id === r)!;
      b.tip.innerHTML =
        `${info.about}<br><span class="dim">Stock ${Math.floor(s[r])} of ${s.cap} (Headquarters and Storage sheds set the cap)<br>` +
        `Gathered ${fmt(e.production[r])}/day · eaten ${fmt(e.upkeep[r])}/day</span>` +
        (r === 'food' && e.towersIdle ? '<br>No food: Watchtowers are idle.' : '');
    }
  }

  destroy(): void {
    this.root.remove();
    this.style.remove();
  }
}
