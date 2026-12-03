// Ray's hut's clock (DESIGN §28 *Time*, *Winter*): days 16-30, 10 minutes each at 1x (7 of daylight, 3 of night),
// the light of day and night and the temperature. Everything is read from the sim's tick, so a faster speed only runs
// more ticks per second and dawn and dusk always fall on the same ticks. A night belongs to the day before it
// ("night 19" ends day 19). Pure: no Phaser. Numbers in `data/clock.json`.
import data from '../data/clock.json';
import { TICK_HZ } from './time';

export const FIRST_DAY = data.firstDay;
/** The last night played in Milestone 1 (DESIGN §28 *Build order*): the dawn after it ends play for now. */
export const LAST_NIGHT = data.lastNight;
export const LAST_DAY = data.lastDay;
export const DAY_TICKS = data.daySec * TICK_HZ;
/** The tick of the day on which night falls. */
export const LIGHT_TICKS = data.lightSec * TICK_HZ;
const DUSK_TICKS = data.duskFadeSec * TICK_HZ;
/** The working day: from dawn to the start of dusk, when the townsfolk walk home. */
export const WORK_TICKS = LIGHT_TICKS - DUSK_TICKS;
const DAWN_TICKS = data.dawnFadeSec * TICK_HZ;
export const SPEEDS = data.speeds;

/** `dusk` and `dawn` are the light changing, just before night falls and just before the next day starts. */
export type Phase = 'day' | 'dusk' | 'night' | 'dawn';

const ofDay = (tick: number): number => tick % DAY_TICKS;

/** The day number. The campaign ends on night 30 (Milestone 4); until then the count stops there. */
export function dayOf(tick: number): number {
  return Math.min(LAST_DAY, FIRST_DAY + Math.floor(tick / DAY_TICKS));
}

/** The first snow (user, 2026-12-01): from that day's dawn the camp's ground lies white (DESIGN §28 *Winter*). */
export const FIRST_SNOW_DAY = data.firstSnowDay;

/** True once the first snow has fallen. Looks only: it changes no rule. */
export function snowLies(tick: number): boolean {
  return dayOf(tick) >= FIRST_SNOW_DAY;
}

export function phaseOf(tick: number): Phase {
  const t = ofDay(tick);
  if (t < LIGHT_TICKS - DUSK_TICKS) return 'day';
  if (t < LIGHT_TICKS) return 'dusk';
  return t < DAY_TICKS - DAWN_TICKS ? 'night' : 'dawn';
}

/**
 * What this tick starts: `dawn` is the first tick of a new day, `dusk` the tick night falls (null on every other tick,
 * and on tick 0, the morning the hut starts). Meals, wood burning and the dawn save hang on these.
 */
export function turnAt(tick: number): 'dawn' | 'dusk' | null {
  const t = ofDay(tick);
  if (t === LIGHT_TICKS) return 'dusk';
  return t === 0 && tick > 0 ? 'dawn' : null;
}

const smooth = (t: number): number => t * t * (3 - 2 * t);

/** How dark it is, 0 (day) to 1 (night): it eases in over dusk and out over dawn (DESIGN §20, looks only). */
export function darkness(tick: number): number {
  const t = ofDay(tick);
  switch (phaseOf(tick)) {
    case 'day':
      return 0;
    case 'dusk':
      return smooth((t - (LIGHT_TICKS - DUSK_TICKS)) / DUSK_TICKS);
    case 'night':
      return 1;
    case 'dawn':
      return smooth((DAY_TICKS - t) / DAWN_TICKS);
  }
}

/** The temperature in °C: each day has one for daylight and a colder one for its night. */
export function temperatureAt(tick: number): number {
  const day = data.temperature[dayOf(tick) - FIRST_DAY]!;
  return ofDay(tick) < LIGHT_TICKS ? day.day : day.night;
}

/** The dawn that ends Milestone 1 play: the first tick of the day after `LAST_NIGHT`, and only that tick. */
export function playEnds(tick: number): boolean {
  return turnAt(tick) === 'dawn' && dayOf(tick) > LAST_NIGHT;
}

/** The next wave night, as in "night 19" (it ends day 19): how many days off, 0 on its own day and night. */
export function nextWave(tick: number): { night: number; inDays: number } | null {
  const day = dayOf(tick);
  const night = data.waveNights.find((n) => n >= day);
  return night === undefined ? null : { night, inDays: night - day };
}

const STEP_MS = 1000 / TICK_HZ;

/**
 * The sim ticks one frame of `dt` ms runs at `speed`, and the time carried to the next frame. A long frame counts as
 * 250 ms at most, so a stall never bursts the sim forward.
 */
export function frameTicks(acc: number, dt: number, speed: number): { ticks: number; acc: number } {
  let left = acc + Math.min(dt, 250) * speed;
  let ticks = 0;
  for (; ticks < 5 * speed && left >= STEP_MS; ticks++) left -= STEP_MS;
  return { ticks, acc: Math.min(left, STEP_MS) };
}
