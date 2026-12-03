/**
 * How a run ends (DESIGN §3; PLAN R9). **Won:** night `clock.data.nights` is survived, i.e. the clock
 * reaches the dawn after it. **Lost:** the Headquarters is destroyed (`combat.hqDestroyed`); a loss beats a
 * win on the same tick. Once the outcome is set the `Sim` stops stepping, so the final state stays put
 * for the End screen. Pure TS, no Phaser.
 */

import { TICK_HZ } from '../config';
import type { Clock } from './clock';
import type { Combat } from './combat';

export type Outcome = 'playing' | 'won' | 'lost';

/** What the End screen reports. */
export interface RunStats {
  outcome: Outcome;
  /** Nights fully survived (0 to `nights`). */
  nightsSurvived: number;
  nights: number;
  /** Day or night number the run ended in. */
  day: number;
  /** Game seconds played. */
  seconds: number;
  kills: number;
}

/** The text for a finished run. */
export function endText(s: RunStats): { title: string; line: string } {
  if (s.outcome === 'won') return { title: 'The perimeter held', line: `You survived all ${s.nights} nights.` };
  return { title: 'The Headquarters fell', line: `You lasted ${s.nightsSurvived} of ${s.nights} nights.` };
}

export class Run {
  outcome: Outcome = 'playing';
  /** Clock tick when the outcome was set. */
  endTick = 0;

  constructor(
    private readonly clock: Clock,
    private readonly combat: Combat,
  ) {}

  get over(): boolean {
    return this.outcome !== 'playing';
  }

  /** Checks the end conditions after the tick's other systems have run. */
  step(): void {
    if (this.over) return;
    if (this.combat.hqDestroyed) this.finish('lost');
    else if (this.clock.tick >= this.clock.data.nights * this.clock.cycleTicks) this.finish('won');
  }

  private finish(outcome: Outcome): void {
    this.outcome = outcome;
    this.endTick = this.clock.tick;
  }

  stats(): RunStats {
    const { clock, combat } = this;
    const nights = clock.data.nights;
    // Night n is survived once its dawn has come; a loss during day or night n leaves n - 1 survived (a loss on the winning tick leaves nights - 1).
    const nightsSurvived = this.outcome === 'won' ? nights : Math.min(nights - 1, Math.max(0, clock.day - 1));
    return {
      outcome: this.outcome,
      nightsSurvived,
      nights,
      day: Math.min(clock.day, nights),
      seconds: (this.over ? this.endTick : clock.tick) / TICK_HZ,
      kills: combat.kills,
    };
  }
}
