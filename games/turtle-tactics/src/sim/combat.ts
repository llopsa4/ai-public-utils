/** Hit chances and attacks. Pure TypeScript: no Phaser import. */
import { tileAt } from './grid';
import { getUnit, TUNING, type MissionState, type Unit } from './units';

/** The squad strikes (melee) and throws shuriken; blade guards strike; lookouts shoot. */
export type AttackKind = 'melee' | 'shuriken' | 'shot';

export interface AttackPreview {
  kind: AttackKind;
  attackerId: string;
  targetId: string;
  allowed: boolean;
  /** Why the attack is not allowed. */
  reason?: string;
  /** Percent chance to hit (0 when not allowed). */
  chance: number;
  damage: number;
}

export interface AttackResult {
  preview: AttackPreview;
  roll: number;
  hit: boolean;
  /** Hit points the target lost. */
  dealt: number;
  targetDowned: boolean;
}

const clamp = (v: number, lo: number, hi: number): number => Math.min(hi, Math.max(lo, v));

/** Chebyshev distance: a straight or diagonal line of tiles. */
export function distance(a: { x: number; y: number }, b: { x: number; y: number }): number {
  return Math.max(Math.abs(a.x - b.x), Math.abs(a.y - b.y));
}

/** Walls and cover block a shot. The tiles of the shooter and the target do not. */
export function hasLineOfSight(state: MissionState, a: { x: number; y: number }, b: { x: number; y: number }): boolean {
  const n = distance(a, b);
  for (let i = 1; i < n; i++) {
    const x = Math.round(a.x + ((b.x - a.x) * i) / n);
    const y = Math.round(a.y + ((b.y - a.y) * i) / n);
    const kind = tileAt(state.grid, x, y);
    if (kind === 'wall' || kind === 'cover') return false;
  }
  return true;
}

function denied(kind: AttackKind, attacker: Unit, target: Unit, reason: string): AttackPreview {
  return { kind, attackerId: attacker.id, targetId: target.id, allowed: false, reason, chance: 0, damage: 0 };
}

/** Which attacks each kind of unit has. */
const ATTACKS: Record<Unit['kind'], AttackKind[]> = {
  turtle: ['melee', 'shuriken'],
  blade: ['melee'],
  lookout: ['shot'],
};

const adjacent = (a: { x: number; y: number }, b: { x: number; y: number }): boolean => Math.abs(a.x - b.x) + Math.abs(a.y - b.y) === 1;

/** The one function both the hit-chance display and the resolution use, for the squad and the guards. */
export function previewAttack(state: MissionState, attackerId: string, targetId: string, kind: AttackKind): AttackPreview {
  const attacker = getUnit(state, attackerId);
  const target = getUnit(state, targetId);
  if (attacker.downed) return denied(kind, attacker, target, 'Attacker cannot act.');
  if (!ATTACKS[attacker.kind].includes(kind)) return denied(kind, attacker, target, 'Attacker has no such attack.');
  if (attacker.actions < 1) return denied(kind, attacker, target, 'No actions left.');
  if (target.side === attacker.side || target.downed) return denied(kind, attacker, target, 'Not a valid target.');
  const d = distance(attacker, target);
  const defense = TUNING.units[target.kind].defense;
  let base: number;
  let damage: number;
  if (kind === 'melee') {
    if (!adjacent(attacker, target)) return denied(kind, attacker, target, 'Target is not adjacent.');
    const melee = attacker.kind === 'blade' ? TUNING.bladeMelee : TUNING.melee;
    base = melee.baseChance;
    damage = melee.damage;
  } else {
    const ranged = kind === 'shuriken' ? TUNING.shuriken : TUNING.lookoutShot;
    if (kind === 'shuriken' && attacker.shuriken < 1) return denied(kind, attacker, target, 'Out of shuriken.');
    if (d > ranged.range) return denied(kind, attacker, target, 'Out of range.');
    if (!hasLineOfSight(state, attacker, target)) return denied(kind, attacker, target, 'No line of sight.');
    base = ranged.baseChance - ranged.falloffPerTile * (d - 1);
    damage = ranged.damage;
  }
  const chance = clamp(base - defense, TUNING.minChance, TUNING.maxChance);
  return { kind, attackerId, targetId, allowed: true, chance, damage };
}

/**
 * Resolves an attack with a roll in [0, 1). It hits when `roll * 100 < chance`, using the
 * previewed chance. Any attack ends the attacker's turn, and a shuriken throw spends ammunition.
 * A guard the squad attacks, hit or missed, is alerted unless downed (DESIGN.md §3).
 */
export function resolveAttack(state: MissionState, attackerId: string, targetId: string, kind: AttackKind, roll: number): AttackResult {
  const preview = previewAttack(state, attackerId, targetId, kind);
  if (!preview.allowed) throw new Error(`Attack not allowed: ${preview.reason}`);
  const attacker = getUnit(state, attackerId);
  const target = getUnit(state, targetId);
  const hit = roll * 100 < preview.chance;
  attacker.actions = 0;
  if (kind === 'shuriken') attacker.shuriken -= 1;
  let dealt = 0;
  if (hit) {
    dealt = Math.min(target.hp, preview.damage);
    target.hp -= dealt;
    if (target.hp <= 0) target.downed = true;
  }
  if (attacker.side === 'squad' && !target.downed) target.alerted = true;
  return { preview, roll, hit, dealt, targetDowned: target.downed };
}
