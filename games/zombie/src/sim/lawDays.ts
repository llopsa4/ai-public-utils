// What the signed laws do at dawn and dusk at Ray's hut (DESIGN §28 *Laws*): the morale Rationing and Rest days move,
// the overwork sickness of Long shifts, Open gate's newcomers, Armed watch's extra food for the guards, Fireside
// stories at the lit fire pits, and the hidden Bitten dead rising when night falls. The rest of the laws act where the
// sim already works (sim/laws.ts says which). Pure TypeScript, no Phaser. Numbers in `data/laws.json`.
import { addZombie } from './base';
import { addNewcomer } from './bitten';
import { dayOf } from './clock';
import type { HutState } from './hut';
import { LAW, lawDawnMorale, lawOn, signedOn } from './laws';
import { addMorale, fallSick } from './morale';
import { nearestFree } from './path';
import { rngNext } from './rng';
import { amount, spend } from './stock';

/** Dawn, after the night's care (sim/morale.ts `atDawn`): the laws' morale, overwork, newcomers and guards' food. */
export function dawnLaws(s: HutState): void {
  const n = lawDawnMorale(s);
  if (n !== 0) addMorale(s, n, s.tick);
  const overwork = lawOn(s, 'long_shifts') ? (LAW.long_shifts.overworkSick ?? 0) : 0;
  if (overwork > 0) {
    for (const p of s.town.people) if (p.post !== null && !p.sick && rngNext(s.rng) < overwork) fallSick(s, p, 'overwork', s.tick);
  }
  const gate = signedOn(s, 'open_gate');
  const every = LAW.open_gate.newcomerDays ?? 2;
  if (gate !== null && dayOf(s.tick) > gate && (dayOf(s.tick) - gate) % every === 0) {
    addNewcomer(s, { bitten: rngNext(s.rng) < (LAW.open_gate.bitten ?? 0) });
    s.events.push({ tick: s.tick, kind: 'newcomer' });
  }
  if (lawOn(s, 'armed_watch')) {
    const guards = s.town.people.filter((p) => p.guard).length * (LAW.armed_watch.guardFood ?? 0);
    spend(s, 'food', Math.min(guards, amount(s, 'food')));
  }
}

/** Dusk, after the night's wood is burnt (sim/upkeep.ts): Fireside stories at the lit pits; the hidden Bitten dead rise. */
export function duskLaws(s: HutState): void {
  if (lawOn(s, 'fireside')) {
    const law = LAW.fireside;
    const lit = Math.min(law.pits ?? Infinity, s.camp.buildings.filter((b) => b.lit).length);
    if (lit > 0) addMorale(s, lit * (law.pitMorale ?? 0), s.tick);
  }
  if (s.laws.graves.length === 0) return;
  const taken = new Set<number>();
  s.laws.graves.forEach((g, i) => {
    const at = nearestFree(s.grid, g, taken) ?? g;
    taken.add(at[1] * s.grid.size + at[0]);
    addZombie(s, at[0], at[1], [0, 1], `g${s.tick}_${i}`);
  });
  s.laws.graves = [];
  s.events.push({ tick: s.tick, kind: 'risen' });
}
