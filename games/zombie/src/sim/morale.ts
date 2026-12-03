// Morale, cold and sickness at Ray's hut (DESIGN §28 *Morale*, *Sick and Bitten*, *Winter*). One meter, 0 to 100:
// meals move it (fed, cooked, hungry), each dawn the night just past moves it (cold sleepers, lit fire pits, the sick),
// and deaths and people leaving cost it; low morale slows the work and makes townsfolk leave in the night, and 0 loses
// the game. Townsfolk fall sick from two days without food or a cold night; the sick cannot work and rest in a staffed
// infirmary's beds (faster with a medicine) or at home, where they can die. The named feel hunger and cold through
// morale only for now; bites are in sim/bitten.ts. Signed laws (sim/laws.ts) change what a death costs, whether the
// hidden Bitten dead rise and how long the sick stay in bed. Pure TypeScript, no Phaser. Numbers in `data/morale.json`.
import data from '../data/morale.json';
import { type Building, standAt, typeOf } from './build';
import { tuning } from './difficulty';
import { deadRise, lawDeath, lawSickDays } from './laws';
import { amount, spend } from './stock';
import type { Townsperson } from './town';
import type { Keeper, UpkeepReport } from './upkeep';

/** What one dawn or meal did, for the scene's note (merged when both fall on one tick). */
export interface CareReport {
  tick: number;
  /** Morale gained or lost. */
  delta: number;
  fellSick: number;
  recovered: number;
  died: number;
  /** Townsfolk killed by zombies (sim/defense.ts). */
  killed: number;
  /** Bitten townsfolk who turned into zombies (sim/bitten.ts). */
  turned: number;
  left: number;
  /** Medicines used. */
  medicine: number;
}

export interface Care {
  last: CareReport | null;
  /** Morale at the start of the day (the top bar's trend). */
  morning: number;
  /** The part of a morale loss, scaled by the level, not yet taken off (under 1 point). */
  carry: number;
}

export interface Carer extends Keeper {
  morale: number;
  care: Care;
  status: 'playing' | 'success' | 'failed';
}

export const MORALE_MAX = data.max;

export const createCare = (morale: number): Care => ({ last: null, morning: morale, carry: 0 });

/** This tick's report, started fresh unless one was already begun on the same tick. */
function reportAt(s: Carer, tick: number): CareReport {
  if (s.care.last?.tick !== tick) s.care.last = { tick, delta: 0, fellSick: 0, recovered: 0, died: 0, killed: 0, turned: 0, left: 0, medicine: 0 };
  return s.care.last;
}

/**
 * A change as the level takes it: gains are the same on every level, losses are scaled, with the fraction carried to the
 * next loss so that small ones still add up.
 */
function scaled(s: Carer, n: number): number {
  if (n >= 0) return n;
  const raw = n * tuning(s.difficulty).hut.moraleLoss + s.care.carry;
  const whole = Math.trunc(raw - 1e-9);
  s.care.carry = Math.min(0, raw - whole);
  return whole;
}

/** Moves morale by `n` (kept within 0 and the max); at 0 the game is lost (DESIGN §28 *Losing*). */
export function addMorale(s: Carer, n: number, tick: number): void {
  const was = s.morale;
  n = scaled(s, n);
  s.morale = Math.max(0, Math.min(MORALE_MAX, Math.round(s.morale + n)));
  if (s.morale !== was) reportAt(s, tick).delta += s.morale - was;
  if (s.morale <= 0) s.status = 'failed';
}

/** Whether the camp was lost through morale. */
export const lostToMorale = (s: { morale: number; status: string }): boolean => s.status === 'failed' && s.morale <= 0;

/** A townsperson gone for good (died or left): out of the town, the builders and every building's workers. */
export function removePerson(s: Keeper, id: string): void {
  s.town.people = s.town.people.filter((p) => p.id !== id);
  s.camp.builders = s.camp.builders.filter((x) => x !== id);
  s.camp.guards = s.camp.guards.filter((x) => x !== id);
  for (const b of s.camp.buildings) b.workers = b.workers.filter((x) => x !== id);
}

/** What a death costs in morale, after the laws (Burn the dead, Burial ground). */
export const deathCost = (s: Carer): number => lawDeath(s, data.death);

/**
 * A townsperson died (killed or of sickness): gone, morale pays, and one with a hidden bite leaves a grave that rises
 * when night falls (sim/lawDays.ts) unless the dead are burnt.
 */
function personDied(s: Carer, id: string, tick: number): void {
  const p = s.town.people.find((q) => q.id === id);
  if (p?.bitten && !p.bitten.found && s.laws && deadRise(s)) s.laws.graves.push([Math.round(p.x), Math.round(p.y)]);
  removePerson(s, id);
  addMorale(s, deathCost(s), tick);
}

/** A townsperson killed (sim/defense.ts): gone, and morale pays for it. */
export function personKilled(s: Carer, id: string, tick: number): void {
  reportAt(s, tick).killed++;
  personDied(s, id, tick);
}

/** A Bitten townsperson turned into a zombie (sim/bitten.ts): gone, and morale pays for it as for a death. */
export function personTurned(s: Carer, id: string, tick: number): void {
  removePerson(s, id);
  reportAt(s, tick).turned++;
  addMorale(s, deathCost(s), tick);
}

/** A townsperson falls sick (cold, hunger, overwork under Long shifts, or an event's choice). */
export function fallSick(s: Carer, p: Townsperson, cause: NonNullable<Townsperson['sick']>['cause'], tick: number): void {
  p.sick = { since: tick, cause, bedDays: 0, untreated: 0, medicine: false };
  reportAt(s, tick).fellSick++;
}

/** After each meal: everyone fed and cooked meals lift morale, each hungry person lowers it; two days unfed is sickness. */
export function afterMeal(s: Carer, r: UpkeepReport): void {
  let n = r.hungry * data.meal.hungryEach;
  if (r.hungry === 0 && r.fed > 0) n += data.meal.fed;
  if (r.cooked > 0) n += data.meal.cooked;
  for (const p of s.town.people) if (!p.sick && p.missed >= data.sick.hungerMeals) fallSick(s, p, 'hunger', r.tick);
  addMorale(s, n, r.tick);
}

/** The infirmaries that take patients: finished, with at least one well worker. */
export function openInfirmaries(s: Keeper): Building[] {
  const well = new Set(s.town.people.filter((p) => !p.sick).map((p) => p.id));
  return s.camp.buildings.filter((b) => b.done && typeOf(b).beds && b.workers.some((id) => well.has(id)));
}

/** Every tick: the sick get the open infirmaries' beds, the first to fall sick first; the rest rest at home. */
export function stepCare(s: Keeper): void {
  const sick = s.town.people.filter((p) => p.sick).sort((a, b) => a.sick!.since - b.sick!.since);
  for (const p of s.town.people) if (!p.sick) p.bed = null;
  let i = 0;
  for (const b of openInfirmaries(s)) {
    for (let n = 0; n < typeOf(b).beds! && i < sick.length; n++, i++) sick[i]!.bed = standAt(s, b, b.workers.length + n);
  }
  for (; i < sick.length; i++) sick[i]!.bed = null;
}

/**
 * Dawn, for the night just past: someone leaves if morale is low; the sick in bed get better (a medicine shortens it)
 * and the sick with none get worse and may die; the cold lower morale and some fall sick; lit fire pits lift it; each
 * person still sick lowers it. Runs before the dawn meal.
 */
export function atDawn(s: Carer, tick: number): CareReport {
  const r = reportAt(s, tick);
  if (s.morale < data.leave.below) {
    const who = [...s.town.people].reverse().find((p) => !p.sick);
    if (who) {
      removePerson(s, who.id);
      r.left++;
      addMorale(s, data.left, tick);
    }
  }
  for (const p of [...s.town.people]) {
    const ill = p.sick;
    if (!ill || ill.since >= tick) continue;
    if (p.bed) {
      ill.bedDays++;
      ill.untreated = 0;
      if (!ill.medicine && amount(s, 'medicine') > 0 && spend(s, 'medicine', 1)) {
        ill.medicine = true;
        r.medicine++;
      }
      if (ill.bedDays >= (ill.medicine ? data.sick.medicineDays : data.sick.bedDays) + lawSickDays(s)) {
        p.sick = null;
        p.bed = null;
        r.recovered++;
      }
    } else if (++ill.untreated >= data.sick.dieAfterDays) {
      r.died++;
      personDied(s, p.id, tick);
    }
  }
  for (const p of s.town.people) p.coldNights = p.cold ? p.coldNights + 1 : 0;
  const coldFolk = s.town.people.filter((p) => p.cold);
  const coldNamed = Object.values(s.upkeep.named).filter((u) => u.cold).length;
  const catching = coldFolk.filter((p) => !p.sick).sort((a, b) => b.coldNights - a.coldNights);
  const take = Math.ceil(catching.length * data.sick.coldShare - 1e-9);
  for (const p of catching.slice(0, take)) fallSick(s, p, 'cold', tick);
  const lit = Math.min(data.night.pits, s.camp.buildings.filter((b) => b.lit).length);
  const sick = s.town.people.filter((p) => p.sick).length;
  addMorale(s, (coldFolk.length + coldNamed) * data.night.coldEach + lit * data.night.pitLit + sick * data.sickEach, tick);
  return r;
}

/** How many townsfolk are sick right now. */
export const sickCount = (s: Keeper): number => s.town.people.filter((p) => p.sick).length;

/** The beds an infirmary has and how many are taken. */
export function bedsOf(s: Keeper, b: Building): { beds: number; used: number; open: boolean } {
  const beds = typeOf(b).beds ?? 0;
  const spots = new Set(Array.from({ length: beds }, (_, n) => standAt(s, b, b.workers.length + n)).filter(Boolean).map((p) => `${p![0]},${p![1]}`));
  const used = s.town.people.filter((p) => p.bed && spots.has(`${p.bed[0]},${p.bed[1]}`)).length;
  return { beds, used, open: openInfirmaries(s).includes(b) };
}
