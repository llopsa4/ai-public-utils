/**
 * The whole simulation behind one `step()` (PLAN R7, R8): the clock, research, the economy, the waves, combat and
 * repair tick together, in that order, then the flow field is rebuilt if damage made it stale. The scene decides how many ticks to run per frame (pause, 1x/2x/3x); tests and
 * `lp.step(n)` call `runTicks(n)` directly. Pure TS, no Phaser.
 */

import { BuildWorld, type BuildingsData } from './build';
import { Clock, type ClockData } from './clock';
import { Combat, type CombatData, breachFor, loadCombat } from './combat';
import type { Grid } from './grid';
import { Economy, type ResourcesData } from './produce';
import { Repair } from './repair';
import { Research, type ResearchData, loadResearch } from './research';
import { Run } from './run';
import { Unlocks, type UnlocksData } from './unlocks';
import type { VariantSpeed } from './benchSetup';
import { Waves, type WavesData } from './waves';

export interface SimData {
  buildings: BuildingsData;
  resources: ResourcesData;
  clock: ClockData;
  waves: WavesData;
  combat: CombatData;
  /** What can be built when (R13); omit and everything is unlocked. */
  unlocks?: UnlocksData;
  /** Workshop research items (R14); omit for none. */
  research?: ResearchData;
  /** Walk speed per figures.json variant. */
  speeds: VariantSpeed[];
}

export class Sim {
  readonly world: BuildWorld;
  readonly clock: Clock;
  readonly economy: Economy;
  readonly waves: Waves;
  readonly combat: Combat;
  readonly repair: Repair;
  readonly run: Run;
  readonly unlocks: Unlocks;
  readonly research: Research;

  constructor(grid: Grid, data: SimData, seed: number) {
    const combat = loadCombat(data.combat, data.speeds.length, data.buildings.buildings.map((b) => b.id));
    this.world = new BuildWorld(grid, data.buildings, breachFor(combat));
    this.clock = new Clock(data.clock);
    this.unlocks = new Unlocks(data.unlocks ?? null, this.clock);
    this.world.isUnlocked = (id) => this.unlocks.has(id);
    this.research = new Research(this.world, loadResearch(data.research ?? { items: [] }, data.unlocks?.research), this.unlocks);
    this.economy = new Economy(this.world, data.resources, this.clock.cycleSeconds);
    this.combat = new Combat(this.world, combat, [], () => this.economy.towersIdle);
    this.waves = new Waves(this.world, data.waves, this.clock, data.speeds, seed, combat.zombies.hp);
    this.combat.hordes.push(this.waves.horde, this.waves.wanderers);
    this.repair = new Repair(this.world, combat.repair, this.clock);
    this.run = new Run(this.clock, this.combat);
  }

  /** Advances one fixed tick; does nothing once the run is won or lost (R9). */
  step(): void {
    if (this.run.over) return;
    this.clock.step();
    this.research.step();
    this.economy.step();
    this.waves.step();
    this.combat.step();
    this.repair.step();
    this.world.refreshFlow();
    this.run.step();
  }

  /** Runs `n` ticks (fewer if the run ends). */
  runTicks(n: number): void {
    for (let i = 0; i < n && !this.run.over; i++) this.step();
  }
}
