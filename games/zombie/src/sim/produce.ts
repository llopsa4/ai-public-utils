// What Ray's hut's buildings make (DESIGN §28 *Resources*, *Buildings*): each worker standing at a finished building
// adds to its output (half as fast while hungry); every `everySec` seconds of work it makes `makes`, taking `uses`.
// Hunting lodges and gardens make food, woodcutters wood (felling the tree nearest the camp's middle every few wood,
// which grows the buildable area), the workshop turns wood into the pooled arrows. Storehouses raise the caps.
// Meals and night heat are in sim/upkeep.ts. Pure TypeScript, no Phaser.
import data from '../data/buildings.json';
import { type Builder, type Building, type BuildingType, typeOf } from './build';
import { FLOOR, TREE, getTile, setTile } from './grid';
import { lawWork } from './laws';
import { type LeadSpec, leadBonus } from './leads';
import type { Pt } from './path';
import { type Amounts, type Resource, RESOURCES, amount, gain, spend } from './stock';
import { TICK_HZ } from './time';
import { atWork, workRate } from './town';

/** What production needs: a camp with the pooled arrows (H11's guards fire them). */
export interface Producer extends Builder {
  arrows: number;
}

/** The caps with every finished storehouse's share added to `base`. */
export function capsOf(camp: Builder['camp'], base: Amounts): Amounts {
  const caps = { ...base };
  for (const b of camp.buildings) {
    if (!b.done) continue;
    const add = typeOf(b).caps;
    if (add) for (const r of RESOURCES) caps[r] += add[r] ?? 0;
  }
  return caps;
}

/** An event's slow on this building type (sim/events.ts), or 1. */
function slowOf(s: Builder, type: string): number {
  let k = 1;
  for (const w of s.incidents?.slows ?? []) if (w.type === type) k *= w.factor;
  return k;
}

/** How much work a building's workers put in this tick (slowed while an event's choice says so). */
function effort(s: Builder, b: Building): number {
  let n = 0;
  for (const id of b.workers) {
    const p = s.town.people.find((q) => q.id === id);
    if (p && atWork(p)) n += workRate(p, s.morale, lawWork(s));
  }
  return n * slowOf(s, b.type);
}

/** Whether all of `makes` would fit and `uses` is there. */
function canMake(s: Producer, t: BuildingType): boolean {
  if ((t.uses?.wood ?? 0) > amount(s, 'wood')) return false;
  for (const [r, n] of Object.entries(t.makes!)) {
    if (r === 'arrows') continue;
    if (n > 0 && amount(s, r as Resource) >= s.stock.caps[r as Resource]) return false;
  }
  return true;
}

/**
 * The tree the woodcutters fell next: the nearest to the buildable area's middle (ties: smaller y, then x), searched
 * ring by ring out to `reach` tiles.
 */
export function nextTree(s: Pick<Builder, 'grid' | 'camp'>, reach = 64): Pt | null {
  const cx = Math.round(s.camp.area.x);
  const cy = Math.round(s.camp.area.y);
  let best: Pt | null = null;
  let bestD = Infinity;
  for (let r = 0; r <= reach; r++) {
    for (let y = cy - r; y <= cy + r; y++) {
      for (let x = cx - r; x <= cx + r; x++) {
        if (Math.max(Math.abs(x - cx), Math.abs(y - cy)) !== r || getTile(s.grid, x, y) !== TREE) continue;
        const d = Math.hypot(x - s.camp.area.x, y - s.camp.area.y);
        if (d < bestD - 1e-9 || (Math.abs(d - bestD) < 1e-9 && best && (y < best[1] || (y === best[1] && x < best[0])))) {
          best = [x, y];
          bestD = d;
        }
      }
    }
    // a tree found on ring r can only be beaten by one within r * sqrt(2): stop once the rings are past that
    if (best && r >= Math.ceil(bestD)) break;
  }
  return best;
}

/** Fells the next tree and grows the buildable area a little. */
function fell(s: Builder): void {
  const t = nextTree(s);
  if (!t) return;
  setTile(s.grid, t[0], t[1], FLOOR);
  s.camp.felled.push(t);
  s.camp.area.r = Math.min(data.area.max, s.camp.area.r + data.area.growPerTree);
}

/** One sim tick of production at every finished, staffed building; caps follow the storehouses. */
export function stepProduce(s: Producer, baseCaps: Amounts): void {
  s.stock.caps = capsOf(s.camp, baseCaps);
  for (const b of s.camp.buildings) {
    const t = typeOf(b);
    if (!b.done || !t.makes || !t.everySec) continue;
    const need = Math.round(t.everySec * TICK_HZ);
    const lead = leadBonus(s, b.id);
    if (b.output < need) b.output += effort(s, b) * (lead?.work ?? 1);
    if (b.output < need || !canMake(s, t)) continue; // a full store or no wood: the work waits, done
    b.output -= need;
    if (t.uses?.wood) spend(s, 'wood', t.uses.wood);
    for (const [r, base] of Object.entries(t.makes)) {
      const n = base + (lead?.makes?.[r as 'food' | 'wood' | 'arrows'] ?? 0);
      if (r === 'arrows') s.arrows += n;
      else gain(s, r as Resource, n);
    }
    if (t.fells && t.makes.wood) {
      s.camp.cut += t.makes.wood;
      while (s.camp.cut >= t.fells) {
        s.camp.cut -= t.fells;
        fell(s);
      }
    }
  }
}

/** About how much a building makes in a day at its present staff and lead (the panel's line); null when it makes nothing. */
export function perDay(b: Building, workSec: number, lead: LeadSpec | null = null): { what: string; n: number } | null {
  const t = typeOf(b);
  if (!t.makes || !t.everySec) return null;
  const [what, base] = Object.entries(t.makes)[0]!;
  const n = base + (lead?.makes?.[what as 'food' | 'wood' | 'arrows'] ?? 0);
  return { what, n: Math.floor((b.workers.length * workSec * (lead?.work ?? 1) * n) / t.everySec) };
}
