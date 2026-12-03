/**
 * Daylight repair (DESIGN §6; PLAN R8): by day every damaged building heals on its own, paying wood or
 * scrap from stock as it heals; no repair button. A full heal costs `costRatio` × the building's build
 * cost, or `repairCost` where the data names one (the Headquarters is free to build). Fractions are
 * owed and paid in whole units; a building whose next unit cannot be paid waits. Pure TS, no Phaser.
 */

import { TICK_HZ } from '../config';
import type { Building, BuildWorld } from './build';
import type { Clock } from './clock';
import type { CombatData } from './combat';
import { type Cost, RESOURCES } from './stock';

const DT = 1 / TICK_HZ;

export class Repair {
  /** Buildings that wanted to heal last tick but could not pay. */
  starved = 0;
  private readonly world: BuildWorld;
  private readonly clock: Clock;
  private readonly data: CombatData['repair'];
  /** Resources owed but not yet paid (fractions of a unit). */
  private readonly owed: Record<string, number> = { wood: 0, scrap: 0, food: 0 };

  constructor(world: BuildWorld, data: CombatData['repair'], clock: Clock) {
    this.world = world;
    this.data = data;
    this.clock = clock;
  }

  /** The price of healing a building from 0 to full. */
  fullCost(b: Building): Cost {
    const fixed = this.data.repairCost[b.def.id];
    if (fixed) return fixed;
    const out: Cost = {};
    for (const r of RESOURCES) {
      const c = b.def.cost[r];
      if (c) out[r] = c * this.data.costRatio;
    }
    return out;
  }

  /** Advances one sim tick: heals damaged buildings in daylight and pays for it. */
  step(): void {
    this.starved = 0;
    if (this.clock.phase !== 'day') return;
    const { world } = this;
    const stock = world.stock;
    for (const b of world.buildings) {
      if (b.hp <= 0 || b.hp >= b.def.hp) continue;
      const heal = Math.min(this.data.hpPerSecond * DT, b.def.hp - b.hp);
      const cost = this.fullCost(b);
      // Work out what is owed after this heal, and whether the whole units due can be paid.
      let ok = true;
      for (const r of RESOURCES) {
        const add = ((cost[r] ?? 0) * heal) / b.def.hp;
        if (Math.floor(this.owed[r] + add) > stock[r]) ok = false;
      }
      if (!ok) {
        this.starved++;
        continue;
      }
      for (const r of RESOURCES) {
        this.owed[r] += ((cost[r] ?? 0) * heal) / b.def.hp;
        const whole = Math.floor(this.owed[r]);
        if (whole > 0) {
          stock[r] -= whole;
          this.owed[r] -= whole;
        }
      }
      world.setHp(b, b.hp + heal);
    }
  }
}
