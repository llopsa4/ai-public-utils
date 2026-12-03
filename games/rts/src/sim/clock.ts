/**
 * The day/night clock (DESIGN §3; PLAN R7). Counts fixed sim ticks: day `d` runs `dayLength` seconds and
 * is followed by night `d` of `nightLength` seconds. The last `duskWarning` seconds of the day are the
 * dusk warning (the edges are announced then). The clock only counts ticks; pausing and the 1x/2x/3x
 * speed are state here that the scene reads to decide how many ticks to run per frame. Pure TS.
 */

import { TICK_HZ } from '../config';

export interface ClockData {
  dayLength: number;
  nightLength: number;
  duskWarning: number;
  dawnFade: number;
  /** Nights to survive (R9 uses it for the win). */
  nights: number;
  speeds: number[];
}

export type Phase = 'day' | 'night';
/** `dusk-warning` and `night` carry the night number about to start; `dawn` carries the new day number. */
export type ClockEvent = 'dusk-warning' | 'night' | 'dawn';
export type ClockListener = (event: ClockEvent, n: number) => void;

/** Validates the data file and returns it typed; throws a readable error. */
export function loadClock(data: ClockData): ClockData {
  if (!(data.dayLength > 0) || !(data.nightLength > 0)) throw new Error('clock: dayLength and nightLength must be positive');
  if (!(data.duskWarning > 0) || data.duskWarning >= data.dayLength) throw new Error('clock: duskWarning must be positive and shorter than the day');
  if (!(data.dawnFade >= 0) || data.dawnFade > data.nightLength) throw new Error('clock: dawnFade must fit inside the night');
  if (!Number.isInteger(data.nights) || data.nights < 1) throw new Error('clock: nights must be an integer >= 1');
  if (data.speeds.length === 0 || data.speeds.some((s) => !(s > 0))) throw new Error('clock: speeds must be positive numbers');
  return data;
}

export class Clock {
  readonly data: ClockData;
  /** Sim ticks since the run began (day 1, dawn). */
  tick = 0;
  /** 0 = paused, else 1-based index into `data.speeds`. */
  speedLevel = 1;
  readonly dayTicks: number;
  readonly nightTicks: number;
  readonly cycleTicks: number;
  private readonly warnTicks: number;
  private readonly fadeTicks: number;
  private readonly listeners: ClockListener[] = [];

  constructor(data: ClockData) {
    this.data = loadClock(data);
    this.dayTicks = Math.round(data.dayLength * TICK_HZ);
    this.nightTicks = Math.round(data.nightLength * TICK_HZ);
    this.cycleTicks = this.dayTicks + this.nightTicks;
    this.warnTicks = Math.round(data.duskWarning * TICK_HZ);
    this.fadeTicks = Math.round(data.dawnFade * TICK_HZ);
  }

  /** Seconds of one day plus its night (what "per day" means for production and upkeep). */
  get cycleSeconds(): number {
    return this.cycleTicks / TICK_HZ;
  }

  /** Calls `fn` when dusk warning, nightfall or dawn is reached. */
  on(fn: ClockListener): void {
    this.listeners.push(fn);
  }

  private get inCycle(): number {
    return this.tick % this.cycleTicks;
  }

  /** The day number, 1-based; night `n` follows day `n`. */
  get day(): number {
    return Math.floor(this.tick / this.cycleTicks) + 1;
  }

  get phase(): Phase {
    return this.inCycle < this.dayTicks ? 'day' : 'night';
  }

  /** True during the last `duskWarning` seconds of the day. */
  get warning(): boolean {
    const t = this.inCycle;
    return t >= this.dayTicks - this.warnTicks && t < this.dayTicks;
  }

  /** Seconds of game time left in the current phase. */
  get phaseSecondsLeft(): number {
    const t = this.inCycle;
    return (t < this.dayTicks ? this.dayTicks - t : this.cycleTicks - t) / TICK_HZ;
  }

  /** How dark the screen is, 0 (full day) to 1 (full night): ramps up through the warning, down at dawn. */
  get darkness(): number {
    const t = this.inCycle;
    if (t < this.dayTicks) {
      const into = t - (this.dayTicks - this.warnTicks);
      return into <= 0 ? 0 : into / this.warnTicks;
    }
    const left = this.cycleTicks - t;
    return left < this.fadeTicks ? left / this.fadeTicks : 1;
  }

  /** Game seconds per real second now: 0 while paused. */
  get speed(): number {
    return this.speedLevel === 0 ? 0 : this.data.speeds[this.speedLevel - 1];
  }

  get paused(): boolean {
    return this.speedLevel === 0;
  }

  setSpeedLevel(level: number): void {
    this.speedLevel = Math.max(0, Math.min(this.data.speeds.length, Math.round(level)));
  }

  /** Pauses, or resumes at 1x. */
  togglePause(): void {
    this.setSpeedLevel(this.paused ? 1 : 0);
  }

  /** Advances one tick and announces any boundary it crosses. */
  step(): void {
    this.tick++;
    const t = this.inCycle;
    if (t === this.dayTicks - this.warnTicks) this.emit('dusk-warning', this.day);
    else if (t === this.dayTicks) this.emit('night', this.day);
    else if (t === 0) this.emit('dawn', this.day);
  }

  private emit(event: ClockEvent, n: number): void {
    for (const fn of this.listeners) fn(event, n);
  }
}
