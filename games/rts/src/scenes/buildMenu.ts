import type { BuildWorld, BuildingDef, PlaceFail } from '../sim/build';
import { RESOURCES } from '../sim/stock';

const REASON: Record<PlaceFail, string> = {
  unknown: 'Unknown building',
  'start-only': 'Cannot be built',
  bounds: 'Off the map',
  terrain: 'Cannot build on this ground',
  occupied: 'Something is already here',
  territory: 'Outside your territory',
  cost: 'Not enough resources',
};

export function reasonText(fail: PlaceFail): string {
  return REASON[fail];
}

function costText(def: BuildingDef): string {
  const parts = RESOURCES.filter((r) => (def.cost[r] ?? 0) > 0).map((r) => `${def.cost[r]} ${r}`);
  return parts.length > 0 ? parts.join(', ') : 'free';
}

/**
 * The build bar, as a DOM overlay (the camera zoom would otherwise scale a Phaser UI).
 * Number keys 1..n pick a building; the owner handles Esc and right-click.
 */
export class BuildMenu {
  readonly root: HTMLDivElement;
  private readonly message: HTMLDivElement;
  private readonly buttons = new Map<string, HTMLButtonElement>();
  private readonly defs: BuildingDef[];
  private messageTimer = 0;

  constructor(private readonly world: BuildWorld, private readonly onPick: (id: string | null) => void) {
    this.defs = world.data.buildings.filter((d) => !d.startOnly);
    const root = document.createElement('div');
    root.id = 'buildmenu';
    root.style.cssText = 'position:fixed;left:0;right:0;bottom:0;display:flex;flex-direction:column;align-items:center;gap:6px;padding:8px;pointer-events:none;font:13px system-ui,sans-serif;color:#d8d9d6;';
    this.message = document.createElement('div');
    this.message.style.cssText = 'min-height:18px;color:#e0b0a8;text-shadow:0 1px 2px #000;';
    const bar = document.createElement('div');
    bar.style.cssText = 'display:flex;gap:6px;pointer-events:auto;';
    this.defs.forEach((def, i) => {
      const btn = document.createElement('button');
      btn.dataset.building = def.id;
      btn.style.cssText = 'background:#26292b;color:#d8d9d6;border:1px solid #5b5d5a;border-radius:3px;padding:6px 10px;cursor:pointer;text-align:left;font:inherit;';
      btn.innerHTML = `<b>${i + 1}</b> ${def.name}<br><small style="color:#9a9c98">${costText(def)}</small>`;
      btn.addEventListener('click', () => this.onPick(def.id));
      bar.appendChild(btn);
      this.buttons.set(def.id, btn);
    });
    root.append(this.message, bar);
    document.body.append(root);
    this.root = root;
    this.refresh(null);
  }

  /** Building id for number key `n` (1-based), or null. */
  idForKey(n: number): string | null {
    return this.defs[n - 1]?.id ?? null;
  }

  refresh(selected: string | null): void {
    const s = this.world.stock;
    for (const [id, btn] of this.buttons) {
      const def = this.world.defs.get(id)!;
      btn.style.borderColor = id === selected ? '#e8e8e8' : '#5b5d5a';
      btn.style.opacity = s.canAfford(def.cost) ? '1' : '0.55';
    }
  }

  say(text: string): void {
    this.message.textContent = text;
    window.clearTimeout(this.messageTimer);
    this.messageTimer = window.setTimeout(() => (this.message.textContent = ''), 2200);
  }

  destroy(): void {
    window.clearTimeout(this.messageTimer);
    this.root.remove();
  }
}
