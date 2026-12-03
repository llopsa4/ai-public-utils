import type Phaser from 'phaser';
import { GAME_FONT } from '../render/font';
import { tileToWorld } from '../render/iso';
import { addSprite, isFinalKey } from '../render/placeholders';
import {
  type Building,
  CATEGORIES,
  TYPES,
  affordable,
  buildingAt,
  canPlace,
  costOf,
  currentJob,
  demolish,
  idleCount,
  jobProgress,
  menuOf,
  placeSite,
  refundOf,
  setBuilders,
  setGuards,
  setWorkers,
  standAt,
  startUpgrade,
  typeOf,
} from '../sim/build';
import { WORK_TICKS } from '../sim/clock';
import { TENT_SITE, tentMark } from '../sim/guide';
import { LAWS, type LawId, LAW, canSign, nextSignDay, rivalOf, signLaw, signedOn } from '../sim/laws';
import type { HutState } from '../sim/hut';
import { BUILDERS, LEADS, assignLead, assignedTo, candidateFor, leadBonus, removeLead } from '../sim/leads';
import { SURVIVOR_NAME, orderMove } from '../sim/mission';
import { type CareReport, bedsOf } from '../sim/morale';
import { type NamedRow, type TownRow, namedRows, townRows } from '../sim/people';
import { perDay } from '../sim/produce';
import { TICK_HZ } from '../sim/time';
import { type UpkeepReport, cookFor } from '../sim/upkeep';

// The Base scene's building controls at Ray's hut (DESIGN §28 *Buildings*, *Builders*, *Screen*): the buildings and
// sites on the map (grey stand-ins), the placement ghost, and the model the BuildMenu scene draws. The menu talks back
// with BUILD_EVENT.

export const BUILD_EVENT = 'dw-build';
export const BUILD_MODEL = 'h_build';

export type BuildCommand =
  | { kind: 'pick'; type: string }
  | { kind: 'builders'; delta: number }
  | { kind: 'guards'; delta: number }
  | { kind: 'workers'; delta: number }
  | { kind: 'upgrade' }
  | { kind: 'demolish' }
  | { kind: 'lead'; post: 'panel' | 'builders' }
  | { kind: 'people' }
  | { kind: 'laws' }
  | { kind: 'sign'; id: LawId }
  | { kind: 'close' };

export interface MenuItem {
  id: string;
  label: string;
  ok: boolean;
}

export interface PanelModel {
  title: string;
  status: string;
  workers: { n: number; max: number } | null;
  upgrade: { label: string; ok: boolean } | null;
  demolish: string;
  /** The lead slot, when one of the named fits this building. */
  lead: { line: string; button: string } | null;
}

export interface BuildModel {
  categories: { name: string; items: MenuItem[] }[];
  builders: number;
  /** Townsfolk on guard on the walls (sim/defense.ts). */
  guards: number;
  idle: number;
  placing: string | null;
  panel: PanelModel | null;
  /** The builders' lead toggle (Theo). */
  builderLead: { label: string; on: boolean } | null;
  /** The People panel's rows while it is open. */
  people: { named: NamedRow[]; town: TownRow[] } | null;
  /** The Laws panel while it is open. */
  laws: LawsModel | null;
}

/** One law in the Laws panel: `state` says whether it can be signed now. */
export interface LawRow {
  id: LawId;
  name: string;
  text: string;
  state: 'signed' | 'ready' | 'locked' | 'wait';
  /** Beside the name when it cannot be signed: when it was signed, what rules it out, or nothing. */
  tag: string;
}

export interface LawsModel {
  /** Whether a law can be signed today, or the next day one can. */
  status: string;
  rows: LawRow[];
}

const WHY: Record<string, string> = {
  outside: 'Outside the buildable area',
  blocked: 'Something is in the way',
  wood: 'Not enough wood',
  scrap: 'Not enough scrap',
  none: 'It has no upgrade',
};

const costCaps = (c: Partial<Record<string, number>>): string =>
  Object.entries(c)
    .filter(([, n]) => n)
    .map(([r, n]) => `${n} ${r}`)
    .join(', ');

export const costText = (c: { wood?: number; scrap?: number }): string =>
  [c.wood ? `${c.wood} wood` : '', c.scrap ? `${c.scrap} scrap` : ''].filter(Boolean).join(', ') || 'free';

/** The note after a meal: who ate, and at dusk the night's wood (stand-in wording, not yet approved). */
export function upkeepNote(r: UpkeepReport): string {
  const meal = r.kind === 'dawn' ? 'Breakfast' : 'Supper';
  const cooked = r.cooked > 0 ? ` (${r.cooked} cooked)` : '';
  const parts = [`${meal}: ${r.fed} fed${cooked}, ${r.food} food`];
  if (r.hungry > 0) parts.push(`${r.hungry} went hungry`);
  if (r.kind === 'dusk') {
    parts.push(`${r.wood} wood for the night`);
    if (r.coldHomes > 0) parts.push(`${r.coldHomes} ${r.coldHomes === 1 ? 'home' : 'homes'} without heat`);
    if (r.pitsOut > 0) parts.push(`${r.pitsOut} fire ${r.pitsOut === 1 ? 'pit' : 'pits'} unlit`);
  }
  return parts.join(' · ');
}

const count = (n: number, one: string, many: string): string => `${n} ${n === 1 ? one : many}`;

/** What a dawn or meal did to the people and morale, for the note after the meal (stand-in wording, not yet approved). */
export function careNote(r: CareReport): string {
  const parts: string[] = [];
  if (r.left > 0) parts.push(`${count(r.left, 'person', 'people')} left in the night`);
  if (r.died > 0) parts.push(`${r.died} died of sickness`);
  if (r.killed > 0) parts.push(`${count(r.killed, 'person', 'people')} killed by zombies`);
  if (r.turned > 0) parts.push(`${count(r.turned, 'Bitten person', 'Bitten people')} turned`);
  if (r.fellSick > 0) parts.push(`${r.fellSick} fell sick`);
  if (r.recovered > 0) parts.push(`${r.recovered} recovered`);
  if (r.medicine > 0) parts.push(`${count(r.medicine, 'medicine', 'medicines')} used`);
  if (r.delta !== 0) parts.push(`morale ${r.delta > 0 ? '+' : '−'}${Math.abs(r.delta)}`);
  return parts.join(' · ');
}

/** A day's working time: dawn to dusk less the walk out (the panel's "about n a day"). */
const WORK_SEC = WORK_TICKS / TICK_HZ - 20;

const GHOST_OK = 0x9fd08a;
const GHOST_NO = 0xe0806a;
const SITE_ALPHA = 0.45;

interface Drawn {
  /** The art key drawn (a gate shut at night has its own, K6). */
  key: string;
  img: Phaser.GameObjects.Image;
  label: Phaser.GameObjects.Text;
}

export class HutBuild {
  /** The type being placed, or null. */
  placing: string | null = null;
  /** The building whose panel is open, or null. */
  panel: string | null = null;
  /** The People panel is open. */
  people = false;
  /** The Laws panel is open. */
  laws = false;
  private readonly drawn = new Map<string, Drawn>();
  private readonly ghost: Phaser.GameObjects.Graphics;
  /** The marked tent site of the guided days (DESIGN §28 *Resources*): a stand-in outline and label. */
  private readonly mark: Phaser.GameObjects.Graphics;
  private readonly markLabel: Phaser.GameObjects.Text;
  private readonly onCommand: (c: BuildCommand) => void;

  constructor(
    private readonly scene: Phaser.Scene,
    private readonly state: () => HutState,
    private readonly n: () => number,
    private readonly toast: (msg: string) => void,
  ) {
    this.ghost = scene.add.graphics().setDepth(0.6);
    this.mark = scene.add.graphics().setDepth(0.45);
    this.markLabel = scene.add.text(0, 0, 'Tent site', { fontFamily: GAME_FONT, fontSize: '14px', color: '#f0dc8a', stroke: '#141614', strokeThickness: 3 }).setOrigin(0.5).setDepth(880).setVisible(false);
    this.onCommand = (c) => this.command(c);
    scene.game.events.on(BUILD_EVENT, this.onCommand);
    scene.events.once('shutdown', () => scene.game.events.off(BUILD_EVENT, this.onCommand));
  }

  /** Arms placing `type` (the same type again disarms it); closes the panel. */
  arm(type: string): void {
    this.placing = this.placing === type ? null : type;
    this.panel = null;
    this.people = false;
    this.laws = false;
  }

  /** Right-click or Esc: stop placing, then close the panel. Returns whether there was anything to cancel. */
  cancel(): boolean {
    if (this.placing) {
      this.placing = null;
      return true;
    }
    if (this.panel || this.people || this.laws) {
      this.panel = null;
      this.people = false;
      this.laws = false;
      return true;
    }
    return false;
  }

  /** The top corner for a footprint centred under the hovered tile. */
  private corner(type: string, t: { x: number; y: number }): [number, number] {
    // a tent aimed anywhere on the marked site lands on it
    if (type === 'tent' && tentMark(this.state())?.some(([x, y]) => x === t.x && y === t.y)) return [TENT_SITE.x, TENT_SITE.y];
    const off = Math.floor((TYPES[type]!.size - 1) / 2);
    return [t.x - off, t.y - off];
  }

  /**
   * A left click on tile `t`: places a site while placing, or opens the panel of the building there. Returns false
   * when the click is not for the build controls.
   */
  click(t: { x: number; y: number }): boolean {
    const s = this.state();
    if (this.placing) {
      const r = placeSite(s, this.placing, ...this.corner(this.placing, t));
      if (!/^b\d+$/.test(r)) this.toast(WHY[r] ?? r);
      else if (!TYPES[this.placing]!.line) this.placing = null;
      return true;
    }
    const b = buildingAt(s.camp, t.x, t.y);
    if (!b) {
      this.panel = null;
      return false;
    }
    this.panel = b.id;
    this.people = false;
    this.laws = false;
    return true;
  }

  private command(c: BuildCommand): void {
    const s = this.state();
    const b = s.camp.buildings.find((x) => x.id === this.panel);
    switch (c.kind) {
      case 'pick':
        return this.arm(c.type);
      case 'builders':
        return setBuilders(s, s.camp.builders.length + c.delta);
      case 'guards':
        return setGuards(s, s.camp.guards.length + c.delta);
      case 'workers':
        if (b) setWorkers(s, b.id, b.workers.length + c.delta);
        return;
      case 'upgrade':
        if (b) {
          const r = startUpgrade(s, b.id);
          if (r !== 'ok') this.toast(WHY[r] ?? r);
        }
        return;
      case 'demolish':
        if (b) demolish(s, b.id);
        this.panel = null;
        return;
      case 'lead':
        return this.toggleLead(c.post === 'builders' ? BUILDERS : this.panel);
      case 'people':
        this.people = !this.people;
        this.laws = false;
        this.panel = null;
        return;
      case 'laws':
        this.laws = !this.laws;
        this.people = false;
        this.panel = null;
        return;
      case 'sign':
        if (signLaw(s, c.id) === 'ok') this.toast(`Signed: ${LAW[c.id].name}`);
        return;
      case 'close':
        this.panel = null;
        this.people = false;
        this.laws = false;
    }
  }

  /** Gives `post` its lead, who walks over to it, or takes the lead off it. */
  private toggleLead(post: string | null): void {
    if (post === null) return;
    const s = this.state();
    if (assignedTo(s, post)) return removeLead(s, post);
    const u = assignLead(s, post);
    if (!u) return;
    const b = post === BUILDERS ? currentJob(s.camp) : s.camp.buildings.find((x) => x.id === post);
    const spot = b ? standAt(s, b, b.workers.length) : null;
    if (spot && u.hp > 0) orderMove(s, [u.id], spot);
    this.toast(`${SURVIVOR_NAME[u.kind]}, ${LEADS[u.kind]!.title.toLowerCase()}: ${LEADS[u.kind]!.bonus}`);
  }

  /** The line under the HUD while placing. */
  hint(): string {
    if (!this.placing) return '';
    const t = TYPES[this.placing]!;
    const again = t.line ? '; click again for the next tile' : '';
    return `Click to place a ${t.name.toLowerCase()} (${costText(costOf(this.state(), this.placing))})${again} (right-click cancels)`;
  }

  /** Draws the ghost footprint under the pointer tile `t` while placing; `inside` is false off the map or over the HUD. */
  hover(t: { x: number; y: number }, inside: boolean): void {
    this.ghost.clear();
    if (!this.placing || !inside) return;
    const s = this.state();
    const [x0, y0] = this.corner(this.placing, t);
    const ok = canPlace(s, this.placing, x0, y0) === 'ok';
    const size = TYPES[this.placing]!.size;
    const n = this.n();
    for (let dy = 0; dy < size; dy++) {
      for (let dx = 0; dx < size; dx++) {
        const pts = this.diamond(x0 + dx, y0 + dy, n);
        this.ghost.fillStyle(ok ? GHOST_OK : GHOST_NO, 0.35).fillPoints(pts, true);
        this.ghost.lineStyle(1, ok ? GHOST_OK : GHOST_NO, 0.9).strokePoints(pts, true);
      }
    }
  }

  /** The corners of tile (x, y)'s diamond. */
  private diamond(x: number, y: number, n: number): { x: number; y: number }[] {
    const w = tileToWorld(x, y, n);
    return [
      { x: w.x, y: w.y - 16 },
      { x: w.x + 32, y: w.y },
      { x: w.x, y: w.y + 16 },
      { x: w.x - 32, y: w.y },
    ];
  }

  private drawMark(n: number): void {
    const tiles = tentMark(this.state());
    this.mark.clear();
    this.markLabel.setVisible(tiles !== null);
    if (!tiles) return;
    for (const [x, y] of tiles) {
      const pts = this.diamond(x, y, n);
      this.mark.fillStyle(0xf0dc8a, 0.18).fillPoints(pts, true);
      this.mark.lineStyle(2, 0xf0dc8a, 0.9).strokePoints(pts, true);
    }
    const mid = tileToWorld(TENT_SITE.x + 0.5, TENT_SITE.y + 0.5, n);
    this.markLabel.setPosition(mid.x, mid.y);
  }

  /** Puts every building and site on the map and publishes the menu model. */
  sync(): void {
    const s = this.state();
    const n = this.n();
    const seen = new Set<string>();
    this.drawMark(n);
    for (const b of s.camp.buildings) {
      seen.add(b.id);
      this.drawBuilding(b, n);
    }
    for (const [id, d] of this.drawn) {
      if (seen.has(id)) continue;
      d.img.destroy();
      d.label.destroy();
      this.drawn.delete(id);
    }
    if (this.panel && !s.camp.buildings.some((b) => b.id === this.panel)) this.panel = null;
    this.scene.registry.set(BUILD_MODEL, this.model());
  }

  private drawBuilding(b: Building, n: number): void {
    const t = typeOf(b);
    // a finished trap is drawn by the scene's trap sprites; its site by the trap key
    const key = t.trap ? (t.trap === 'spike' ? 'spike_armed' : 'noise_can') : b.shut ? `bld_${b.type}_shut` : `bld_${b.type}`;
    let d = this.drawn.get(b.id);
    if (d && d.key !== key) {
      d.img.destroy();
      d.label.destroy();
      d = undefined;
    }
    if (!d) {
      const label = this.scene.add.text(0, 0, '', { fontFamily: GAME_FONT, fontSize: '14px', color: '#e8e6de', stroke: '#141614', strokeThickness: 3, align: 'center' }).setOrigin(0.5, 1);
      d = { key, img: addSprite(this.scene, key, 0, 0), label };
      this.drawn.set(b.id, d);
    }
    const c = (t.size - 1) / 2;
    const foot = tileToWorld(b.x + c, b.y + c, n);
    const front = tileToWorld(b.x + t.size - 1, b.y + t.size - 1, n);
    d.img.setPosition(foot.x, foot.y).setDepth(t.flat ? 0.4 : front.y).setAlpha(b.done ? 1 : SITE_ALPHA).setVisible(!(b.done && t.trap));
    d.img.setTint(b.id === this.panel ? 0xf0dc8a : 0xffffff);
    const job = !b.done || b.upgrading ? jobProgress(b) : null;
    const name = isFinalKey(key) ? '' : t.name;
    const text = job ? `${TYPES[job.type]!.name} ${Math.floor(job.frac * 100)}%` : name;
    d.label.setText(text).setPosition(foot.x, foot.y - d.img.displayHeight * d.img.originY - 4).setDepth(880).setVisible(text !== '' && !(b.done && t.trap));
  }

  private model(): BuildModel {
    const s = this.state();
    const categories = CATEGORIES.map((name) => ({
      name,
      items: menuOf(name).map((id) => {
        const cost = costOf(s, id);
        return { id, label: `${TYPES[id]!.name} · ${costText(cost)}`, ok: affordable(s, cost) === 'ok' };
      }),
    }));
    const b = s.camp.buildings.find((x) => x.id === this.panel);
    return {
      categories,
      builders: s.camp.builders.length,
      guards: s.camp.guards.length,
      idle: idleCount(s.town),
      placing: this.placing,
      panel: b ? this.panelOf(b) : null,
      builderLead: this.builderLead(),
      people: this.people ? { named: namedRows(s), town: townRows(s) } : null,
      laws: this.laws ? this.lawsModel() : null,
    };
  }

  /** The Laws panel: every law with whether it can be signed now (stand-in wording, not yet approved). */
  private lawsModel(): LawsModel {
    const s = this.state();
    const rows = LAWS.map((l): LawRow => {
      const state = canSign(s, l.id);
      const day = signedOn(s, l.id);
      const rival = rivalOf(l.id);
      const tag = state === 'signed' ? `Signed, day ${day}` : state === 'locked' ? `Ruled out by ${LAW[rival!].name}` : '';
      return { id: l.id, name: l.name, text: l.text, state: state === 'ok' ? 'ready' : state, tag };
    });
    const ready = rows.some((r) => r.state === 'ready');
    const left = rows.some((r) => r.state === 'ready' || r.state === 'wait');
    const status = !left ? 'Every law the camp can have is signed.' : ready ? 'You can sign one law today. Laws are for good.' : `Next law: day ${nextSignDay(s)}.`;
    return { status, rows };
  }

  private builderLead(): BuildModel['builderLead'] {
    const s = this.state();
    const u = candidateFor(s, BUILDERS);
    if (!u) return null;
    const on = assignedTo(s, BUILDERS) !== undefined;
    const who = SURVIVOR_NAME[u.kind];
    return { on, label: !on ? `Set ${who} to lead builders` : leadBonus(s, BUILDERS) ? `${who} leads the builders` : `${who} leads (away: no bonus)` };
  }

  private leadSlot(b: Building): PanelModel['lead'] {
    const s = this.state();
    const u = candidateFor(s, b.id);
    if (!u) return null;
    const who = SURVIVOR_NAME[u.kind];
    const bonus = LEADS[u.kind]!.bonus;
    if (!assignedTo(s, b.id)) return { line: `No lead. ${who}: ${bonus}`, button: `Set ${who} as lead` };
    return { line: leadBonus(s, b.id) ? `Lead: ${who}, ${bonus}` : `Lead: ${who} is away: no bonus`, button: 'Remove lead' };
  }

  /** What a finished building does, for its panel. */
  private output(b: Building): string {
    const s = this.state();
    const t = typeOf(b);
    if (t.houses) return `Sleeps ${t.houses} · burns wood at night`;
    if (t.caps) return `Storage +${costCaps(t.caps)}`;
    if (t.burns) return `Burns ${t.burns} wood a night${b.lit ? ' · lit' : ''}`;
    if (t.beds) {
      const bed = bedsOf(s, b);
      return bed.open ? `Beds ${bed.used} / ${bed.beds} · ${s.stock.medicine} medicine` : `${bed.beds} beds: needs a worker`;
    }
    if (t.serves) return `Cooks for ${b.workers.length * t.serves} a meal (${cookFor(s)} in all)`;
    const day = perDay(b, WORK_SEC, leadBonus(s, b.id));
    if (day) {
      const uses = t.uses?.wood ? `, from ${Math.floor((day.n / Object.values(t.makes!)[0]!) * t.uses.wood)} wood` : '';
      return b.workers.length === 0 ? `Makes ${day.what}: no workers` : `About ${day.n} ${day.what} a day${uses}`;
    }
    return 'Standing';
  }

  private panelOf(b: Building): PanelModel {
    const s = this.state();
    const t = typeOf(b);
    const job = !b.done || b.upgrading ? jobProgress(b) : null;
    const status = !b.done ? `Site: ${Math.floor(job!.frac * 100)}% built` : job ? `Upgrading to ${TYPES[job.type]!.name}: ${Math.floor(job.frac * 100)}%` : this.output(b);
    const up = b.done && !b.upgrading && t.upgrade ? TYPES[t.upgrade]! : null;
    const upCost = up ? costOf(s, t.upgrade!) : null;
    const back = refundOf(b);
    return {
      title: t.name,
      status,
      workers: b.done && t.workers > 0 ? { n: b.workers.length, max: t.workers } : null,
      upgrade: up ? { label: `Upgrade to ${up.name} · ${costText(upCost!)}`, ok: affordable(s, upCost!) === 'ok' } : null,
      lead: this.leadSlot(b),
      demolish: `${b.done ? 'Demolish' : 'Cancel site'} (back: ${costText(back)})`,
    };
  }
}
