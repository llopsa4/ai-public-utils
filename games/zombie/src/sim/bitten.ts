// Bitten townsfolk and newcomers at Ray's hut (DESIGN §28 *Sick and Bitten*, *People*). A zombie's bite that a
// townsperson survives may leave them Bitten; a Bitten turns into a zombie where they stand a day later unless the
// infirmary finds the bite first (it finds it in anyone it gives a bed); a found bite never turns. Named survivors are
// never bitten. Newcomers (the gate event, Open gate, Bite check, rescues) join through `addNewcomer`, some with a
// hidden bite. Pure TypeScript, no Phaser. Numbers in `data/bitten.json`.
import data from '../data/bitten.json';
import { addZombie } from './base';
import { DAY_TICKS } from './clock';
import type { HutState } from './hut';
import { biteCheckTicks } from './laws';
import { personTurned } from './morale';
import { nearestFree } from './path';
import { rngNext } from './rng';
import { type Townsperson, newTownsperson } from './town';

/** How long after the bite a Bitten turns. */
export const TURN_TICKS = Math.round(data.turnAfterDays * DAY_TICKS);

/** A townsperson survived a bite (sim/defense.ts): they may now be Bitten (one roll a bite; once Bitten, no more). */
export function afterBite(s: HutState, p: Townsperson): void {
  if (p.bitten || p.hp <= 0) return;
  if (rngNext(s.rng) < data.chance) p.bitten = { since: s.tick, found: false };
}

/** Bitten, not found, and still to turn. */
export const hiddenBite = (p: Townsperson): boolean => !!p.bitten && !p.bitten.found;

/** The tick this Bitten turns, or null (not bitten, or found). */
export const turnsAt = (p: Townsperson): number | null => (hiddenBite(p) ? p.bitten!.since + TURN_TICKS : null);

/**
 * Every tick, after the infirmary has given out its beds (sim/morale.ts `stepCare`): a Bitten in a bed has the bite
 * found; one whose day is up turns into a zombie where they stand, a death for morale.
 */
export function stepBitten(s: HutState): void {
  for (const p of [...s.town.people]) {
    if (!hiddenBite(p)) continue;
    if (p.bed) {
      p.bitten!.found = true;
      continue;
    }
    if (s.tick < turnsAt(p)!) continue;
    const at = nearestFree(s.grid, [Math.round(p.x), Math.round(p.y)], new Set()) ?? [Math.round(p.x), Math.round(p.y)];
    addZombie(s, at[0], at[1], p.facing, `x${p.id}`);
    personTurned(s, p.id, s.tick);
    s.events.push({ tick: s.tick, kind: 'turned' });
  }
}

/** A fresh id for a newcomer: `n1`, `n2`… never one already in the camp or used by a zombie. */
function newcomerId(s: HutState): string {
  const used = new Set([...s.town.people.map((p) => p.id), ...s.enemies.map((e) => e.id.replace(/^x/, ''))]);
  let n = 1;
  while (used.has(`n${n}`)) n++;
  return `n${n}`;
}

/**
 * A newcomer joins the camp (DESIGN §28 *People*): from an event, a law or a rescue. They arrive at Ray's hut, take a
 * free housing bed when the builders' next tick finds one (or sleep in the hut), and start idle. `bitten`: a hidden
 * bite, counted from now; `found`: it is known at once. Under Bite check every newcomer waits a day apart (no work,
 * no meals) and any bite is found.
 */
export function addNewcomer(s: HutState, opts: { bitten?: boolean; found?: boolean } = {}): Townsperson {
  const id = newcomerId(s);
  const bed = s.town.shelters[s.town.people.length % Math.max(1, s.town.shelters.length)] ?? s.town.people[0]?.hutHome ?? [s.camp.area.x, s.camp.area.y];
  const p = newTownsperson({ id, home: [bed[0], bed[1]], tint: s.town.people.length });
  const wait = biteCheckTicks(s);
  if (opts.bitten) p.bitten = { since: s.tick, found: !!opts.found || wait > 0 };
  if (wait > 0) p.waitUntil = s.tick + wait;
  s.town.people.push(p);
  return p;
}

/** How many townsfolk have a found bite (the People panel). Hidden bites are never shown. */
export const foundBites = (s: HutState): number => s.town.people.filter((p) => p.bitten?.found).length;
