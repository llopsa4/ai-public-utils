// The named survivors' camp leads (DESIGN §28 *Leads*): each may lead one post, a building of their kind or the
// builders, and the bonus counts only while they are in camp and not badly wounded. They are still ordered directly:
// leading is a standing job, not a spot they must stand on. Pure TypeScript, no Phaser. Numbers in `data/leads.json`.
import data from '../data/leads.json';
import type { SurvivorKind } from './mission';

export interface LeadSpec {
  /** A building type, or `BUILDERS`. */
  post: string;
  title: string;
  /** What the bonus is, for the panel. */
  bonus: string;
  work?: number;
  makes?: Partial<Record<'food' | 'wood' | 'arrows', number>>;
  cost?: number;
}

export const LEADS = data.leads as unknown as Partial<Record<SurvivorKind, LeadSpec>>;
export const BUILDERS = 'builders';

export interface Named {
  id: string;
  kind: SurvivorKind;
  x: number;
  y: number;
  hp: number;
}

/** What leads need of a camp: the named, who leads what, and the buildings. */
export interface Led {
  survivors: Named[];
  camp: {
    /** Survivor id to the post they lead: a building's id or `BUILDERS`. */
    leads: Record<string, string>;
    area: { x: number; y: number; r: number };
    buildings: { id: string; type: string; done: boolean }[];
  };
}

/** The named survivor who may lead `post`, or none (no lead fits it, or it is not finished). */
export function candidateFor(s: Led, post: string): Named | undefined {
  const type = post === BUILDERS ? BUILDERS : s.camp.buildings.find((b) => b.id === post && b.done)?.type;
  return type === undefined ? undefined : s.survivors.find((u) => LEADS[u.kind]?.post === type);
}

/** The survivor assigned to `post`, in camp or not. */
export const assignedTo = (s: Led, post: string): Named | undefined => s.survivors.find((u) => s.camp.leads[u.id] === post);

export const inCamp = (s: Led, u: Named): boolean => Math.hypot(u.x - s.camp.area.x, u.y - s.camp.area.y) <= s.camp.area.r + data.reach;

/** Badly wounded (down): no bonus. How the named get there comes with H11. */
export const badlyWounded = (u: Named): boolean => u.hp <= 0;

/** Takes the lead off `post`. */
export function removeLead(s: { camp: { leads: Record<string, string> } }, post: string): void {
  for (const [id, p] of Object.entries(s.camp.leads)) if (p === post) delete s.camp.leads[id];
}

/** Assigns the post's survivor to it, taking them off any other post. */
export function assignLead(s: Led, post: string): Named | undefined {
  const u = candidateFor(s, post);
  if (!u) return undefined;
  removeLead(s, post);
  s.camp.leads[u.id] = post;
  return u;
}

/** The bonus working at `post` right now, or null: nobody assigned, or the lead is away or badly wounded. */
export function leadBonus(s: Led, post: string): LeadSpec | null {
  const u = assignedTo(s, post);
  return u && inCamp(s, u) && !badlyWounded(u) ? LEADS[u.kind]! : null;
}
