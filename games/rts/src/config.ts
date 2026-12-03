/** Fixed numbers shared by the sim and the scenes (PLAN.md "Fixed technical shape"). */

/** The sim runs at a fixed 20 ticks per second, independent of the frame rate. */
export const TICK_HZ = 20;
/** Milliseconds of game time per sim tick. */
export const TICK_MS = 1000 / TICK_HZ;

/** Logical canvas size; Phaser scales it to fit the window. */
export const VIEW_W = 1280;
export const VIEW_H = 720;

/** Canvas clear colour: a dark, near-black grey (DESIGN §2 look). */
export const BACKGROUND = '#101112';
