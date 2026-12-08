import type { BuildWorld, BuildingDef, PlaceFail, UpgradeFail } from '../sim/build';
import type { Research, ResearchFail } from '../sim/research';
import { type Cost, RESOURCES } from '../sim/stock';
import type { Unlocks } from '../sim/unlocks';
import { artUrl } from '../render/art';

const REASON: Record<PlaceFail, string> = {
  unknown: 'Unknown building',
  'start-only': 'Cannot be built',
  locked: 'Not unlocked yet',
  bounds: 'Off the map',
  terrain: 'Cannot build on this ground',
  occupied: 'Something is already here',
  territory: 'Outside your territory',
  limit: 'Only one can stand',
  cost: 'Not enough resources',
};

export function reasonText(fail: PlaceFail): string {
  return REASON[fail];
}

function costText(def: { cost: Cost }): string {
  const parts = RESOURCES.filter((r) => (def.cost[r] ?? 0) > 0).map((r) => `${def.cost[r]} ${r}`);
  return parts.length > 0 ? parts.join(', ') : 'free';
}

/** The pseudo building id of the Upgrade tool in the bar and in the Game scene. */
export const UPGRADE = 'upgrade';

const UPGRADE_REASON: Record<UpgradeFail, string> = {
  none: 'Nothing to upgrade here',
  fixed: 'This cannot be upgraded',
  best: 'Already the best tier researched',
  cost: 'Not enough resources',
};

export function upgradeText(fail: UpgradeFail): string {
  return UPGRADE_REASON[fail];
}

const RESEARCH_REASON: Record<ResearchFail, string> = {
  unknown: 'Unknown research',
  done: 'Already researched',
  busy: 'Another research is running',
  'no-workshop': 'Needs a Workshop',
  cost: 'Not enough resources',
};

const BTN_CSS = 'background:#26292b;color:#d8d9d6;border:1px solid #5b5d5a;border-radius:3px;padding:6px 10px;cursor:pointer;text-align:left;font:inherit;';

function buildingIcon(id: string): HTMLImageElement {
  const image = document.createElement('img');
  image.alt = '';
  image.style.cssText = 'display:block;width:34px;height:30px;object-fit:contain;object-position:center bottom;margin-bottom:3px;';
  const url = artUrl(`building.${id}.roof`);
  if (url) image.src = url;
  else image.style.display = 'none';
  return image;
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
  private readonly researchBtn: HTMLButtonElement;
  private readonly researchBar: HTMLDivElement;
  private readonly panel: HTMLDivElement;
  private readonly rows = new Map<string, { row: HTMLDivElement; status: HTMLSpanElement; start: HTMLButtonElement }>();
  private researchKey = '';

  constructor(
    private readonly world: BuildWorld,
    private readonly unlocks: Unlocks,
    private readonly research: Research,
    private readonly onPick: (id: string | null) => void,
  ) {
    // Higher wall tiers have no button: the wall button builds the best researched tier.
    this.defs = world.data.buildings.filter((d) => !d.startOnly && (d.tier ?? 1) === 1);
    const root = document.createElement('div');
    root.id = 'buildmenu';
    root.style.cssText = 'position:fixed;left:0;right:0;bottom:0;display:flex;flex-direction:column;align-items:center;gap:6px;padding:8px;pointer-events:none;font:13px system-ui,sans-serif;color:#d8d9d6;';
    this.message = document.createElement('div');
    this.message.style.cssText = 'min-height:18px;color:#e0b0a8;text-shadow:0 1px 2px #000;';
    const bar = document.createElement('div');
    bar.style.cssText = 'display:flex;flex-wrap:wrap;justify-content:center;max-width:100%;gap:6px;pointer-events:auto;';
    this.defs.forEach((def, i) => {
      const btn = document.createElement('button');
      btn.dataset.building = def.id;
      btn.style.cssText = BTN_CSS;
      btn.dataset.key = String(i + 1);
      btn.innerHTML = `<b>${i + 1}</b> <span>${def.name}</span><br><small></small>`;
      btn.prepend(buildingIcon(def.id));
      btn.addEventListener('click', () => this.onPick(def.id));
      bar.appendChild(btn);
      this.buttons.set(def.id, btn);
    });
    // Upgrade tool: picks "upgrade" instead of a building; the next key after the buildings.
    const ubtn = document.createElement('button');
    ubtn.dataset.building = UPGRADE;
    ubtn.dataset.key = String(this.defs.length + 1);
    ubtn.style.cssText = BTN_CSS;
    ubtn.innerHTML = `<b>${this.defs.length + 1}</b> Upgrade<br><small></small>`;
    ubtn.addEventListener('click', () => this.onPick(UPGRADE));
    bar.appendChild(ubtn);
    this.buttons.set(UPGRADE, ubtn);
    // Research: a button (with a progress bar) at the end of the bar, shown once a Workshop stands, and its panel.
    const rbtn = document.createElement('button');
    rbtn.dataset.research = 'button';
    rbtn.style.cssText = `${BTN_CSS}position:relative;overflow:hidden;display:none;`;
    rbtn.innerHTML = '<b>Research</b><br><small></small>';
    const rbar = document.createElement('div');
    rbar.style.cssText = 'position:absolute;left:0;bottom:0;height:3px;width:0;background:#c9b27a;';
    rbtn.append(rbar);
    rbtn.addEventListener('click', () => {
      this.panel.style.display = this.panel.style.display === 'none' ? 'block' : 'none';
    });
    bar.appendChild(rbtn);
    this.researchBtn = rbtn;
    this.researchBar = rbar;
    this.panel = document.createElement('div');
    this.panel.dataset.research = 'panel';
    this.panel.style.cssText = 'display:none;pointer-events:auto;background:#1d2022ee;border:1px solid #5b5d5a;border-radius:3px;padding:8px;min-width:300px;';
    for (const it of research.items) {
      const row = document.createElement('div');
      row.dataset.item = it.id;
      row.style.cssText = 'display:flex;align-items:center;gap:10px;padding:3px 0;';
      const label = document.createElement('span');
      label.style.cssText = 'flex:1;';
      label.innerHTML = `<b>${it.name}</b><br><small style="color:#9a9c98">${costText(it)}, ${it.seconds} s</small>`;
      const status = document.createElement('span');
      status.style.cssText = 'color:#c9b27a;';
      const start = document.createElement('button');
      start.textContent = 'Start';
      start.style.cssText = BTN_CSS;
      start.addEventListener('click', () => {
        const fail = this.research.start(it.id);
        if (fail) this.say(RESEARCH_REASON[fail]);
        this.updateResearch();
      });
      row.append(buildingIcon(it.id), label, status, start);
      this.panel.appendChild(row);
      this.rows.set(it.id, { row, status, start });
    }
    root.append(this.message, this.panel, bar);
    document.body.append(root);
    this.root = root;
    this.refresh(null);
    this.updateResearch();
  }

  /** Redraws the Research button and panel; call every frame (it only touches the DOM when something changed). */
  updateResearch(): void {
    const r = this.research;
    const stands = r.workshopStands;
    const s = this.world.stock;
    const active = r.active;
    const key = [stands, r.version, active ? Math.floor(r.progress * 100) : -1, s.wood, s.scrap, s.food].join('|');
    if (key === this.researchKey) return;
    this.researchKey = key;
    this.researchBtn.style.display = stands || active ? '' : 'none';
    if (!stands && !active) this.panel.style.display = 'none';
    const note = active ? `${r.items.find((i) => i.id === active.id)!.name} ${Math.floor(r.progress * 100)}%${r.paused ? ' (paused)' : ''}` : 'none running';
    this.researchBtn.querySelector('small')!.textContent = note;
    this.researchBar.style.width = `${Math.floor(r.progress * 100)}%`;
    for (const it of r.items) {
      const row = this.rows.get(it.id)!;
      const done = r.isDone(it.id);
      const running = active?.id === it.id;
      row.status.textContent = done ? 'Researched' : running ? `${Math.floor(r.progress * 100)}%${r.paused ? ' (paused)' : ''}` : '';
      row.start.style.display = done || running ? 'none' : '';
      row.start.dataset.fail = r.check(it.id) ?? '';
      row.start.style.opacity = r.check(it.id) ? '0.55' : '1';
    }
  }

  /** Why `id` cannot be picked yet, as a message. */
  lockText(id: string): string {
    if (id === UPGRADE) return 'Research a better wall tier at the Workshop first';
    const lock = this.unlocks.lockLabel(id);
    return lock === 'Research' ? 'Unlocked by research at the Workshop' : lock ? `Unlocks at ${lock.toLowerCase()}` : reasonText('locked');
  }

  /** Building id for number key `n` (1-based), or null. */
  idForKey(n: number): string | null {
    if (n === this.defs.length + 1) return UPGRADE;
    return this.defs[n - 1]?.id ?? null;
  }

  refresh(selected: string | null): void {
    const s = this.world.stock;
    for (const [id, btn] of this.buttons) {
      btn.style.borderColor = id === selected ? '#e8e8e8' : '#5b5d5a';
      const small = btn.querySelector('small')!;
      if (id === UPGRADE) {
        const open = this.upgradeOpen();
        btn.dataset.locked = open ? '' : 'Research';
        btn.style.opacity = open ? '1' : '0.4';
        small.textContent = open ? 'walls: click or drag' : 'Research';
        small.style.color = open ? '#9a9c98' : '#c9b27a';
        continue;
      }
      const base = this.world.defs.get(id)!;
      const def = this.world.bestDef(id) ?? base; // a wall shows the tier it would build
      if (base.family && btn.dataset.tier !== def.id) {
        btn.querySelector('img')!.replaceWith(buildingIcon(def.id));
        btn.dataset.tier = def.id;
      }
      const lock = this.unlocks.lockLabel(id);
      btn.dataset.locked = lock ?? '';
      btn.style.opacity = lock ? '0.4' : s.canAfford(def.cost) ? '1' : '0.55';
      btn.querySelector('span')!.textContent = def.name;
      small.textContent = lock ?? costText(def);
      small.style.color = lock ? '#c9b27a' : '#9a9c98';
    }
  }

  /** A better wall tier than the wooden wall is researched. */
  upgradeOpen(): boolean {
    return (this.world.bestOfFamily('wall')?.tier ?? 1) > 1;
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
