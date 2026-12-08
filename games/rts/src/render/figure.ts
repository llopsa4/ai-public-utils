/**
 * Procedural figure maths (DESIGN §10): pose of each body part from state, gait phase and facing, the
 * level of detail, and culling. Pure functions without Phaser, so they are unit-tested; the drawing
 * lives in `figures.ts`.
 *
 * Seen straight from above. Facing is an angle in radians, 0 = east, measured like `Math.atan2(dy, dx)`
 * with screen y pointing down. Parts are posed in a local frame (u = forward, v = to the figure's
 * right) and then turned into world coordinates. Part images face north, so a part's world rotation
 * is `facing + PI/2 + its local turn`.
 */

/** Figure states. Crawl comes later (DESIGN §10). */
export const FigState = { idle: 0, walk: 1, run: 2, attack: 3, stagger: 4, die: 5 } as const;
export type FigState = (typeof FigState)[keyof typeof FigState];

/** Part slots in the pose buffer, in drawing order (bottom first). */
export const Part = { shadow: 0, footL: 1, footR: 2, armL: 3, armR: 4, torso: 5, head: 6 } as const;
export type Part = (typeof Part)[keyof typeof Part];
export const PART_COUNT = 7;
/** Floats per part in the pose buffer: world x, world y, rotation, scale across, scale along facing. */
export const POSE_STRIDE = 5;
export const POSE_SIZE = PART_COUNT * POSE_STRIDE;

/** Level of detail: full multipart, simpler multipart (no arms), one sprite, not drawn. */
export const Lod = { full: 0, mid: 1, far: 2, off: 3 } as const;
export type Lod = (typeof Lod)[keyof typeof Lod];

export interface FigureSize {
  head: number;
  shoulderW: number;
  shoulderD: number;
  armLen: number;
  armW: number;
  footLen: number;
  footW: number;
  footSpread: number;
}

export interface Gait {
  /** Speed (px/s) at which the walk looks natural; amplitudes scale from it. */
  walkSpeed: number;
  /** Speeds above walkSpeed × runRatio use the run gait. */
  runRatio: number;
  /** World px travelled per full gait cycle (two steps). */
  stride: number;
  /** Run stride multiplier. */
  runStride: number;
  footSwing: number;
  armSwing: number;
  /** 0 = arms hang (short from above), 1 = arms held straight forward. */
  armReach: number;
  /** Radians each arm turns toward the middle. */
  armInward: number;
  sway: number;
  twist: number;
  headForward: number;
  /** 0..1: limp (uneven steps) and drooping arm. */
  irregularity: number;
  /** Idle breathing cycles per second (in radians of phase per second / 2π). */
  idleRate: number;
}

export interface Variant {
  name: string;
  size: FigureSize;
  tone: { skin: number; body: number; feet: number };
  gait: Gait;
}

export interface LodConfig {
  /** At or above this zoom: full figures. */
  fullZoom: number;
  /** At or above this zoom (and below fullZoom): mid figures; below: one sprite. */
  midZoom: number;
  /** World px beyond the view edge that still count as on screen. */
  cullMargin: number;
}

export interface FigureData {
  lod: LodConfig;
  variants: Variant[];
}

/** What one figure needs for a pose. Callers reuse one object to avoid allocation. */
export interface PoseInput {
  x: number;
  y: number;
  facing: number;
  state: FigState;
  /** Gait phase in radians, [0, 2π). */
  phase: number;
  /** Progress through attack, stagger or die, 0..1. Ignored by the other states. */
  t: number;
  /** Current speed in px/s (walk and run amplitude). */
  speed: number;
  /** Per-figure 0..1 value for irregularity. */
  seed: number;
}

const TAU = Math.PI * 2;
/** Run gait amplitude relative to walk. */
const RUN_AMP = 1.5;

function num(v: unknown, where: string): number {
  if (typeof v !== 'number' || !Number.isFinite(v)) throw new Error(`figures: ${where} must be a number`);
  return v;
}

function positive(v: unknown, where: string): number {
  const n = num(v, where);
  if (!(n > 0)) throw new Error(`figures: ${where} must be positive`);
  return n;
}

function tone(v: unknown, where: string): number {
  if (typeof v !== 'string' || !/^#[0-9a-fA-F]{6}$/.test(v)) throw new Error(`figures: ${where} must be "#rrggbb"`);
  return parseInt(v.slice(1), 16);
}

/** Validates `figures.json` and returns it typed; throws a readable error on malformed input. */
export function loadFigures(raw: unknown): FigureData {
  const d = raw as { lod?: Record<string, unknown>; variants?: unknown[] };
  if (!d || typeof d !== 'object' || !d.lod || !Array.isArray(d.variants)) throw new Error('figures: needs lod and variants');
  const lod: LodConfig = {
    fullZoom: positive(d.lod.fullZoom, 'lod.fullZoom'),
    midZoom: positive(d.lod.midZoom, 'lod.midZoom'),
    cullMargin: num(d.lod.cullMargin, 'lod.cullMargin'),
  };
  if (lod.midZoom > lod.fullZoom) throw new Error('figures: lod.midZoom must not exceed lod.fullZoom');
  if (d.variants.length === 0) throw new Error('figures: no variants');
  const variants = d.variants.map((rv, i): Variant => {
    const v = rv as { name?: unknown; size?: Record<string, unknown>; tone?: Record<string, unknown>; gait?: Record<string, unknown> };
    if (typeof v.name !== 'string' || !v.size || !v.tone || !v.gait) throw new Error(`figures: variant ${i} needs name, size, tone, gait`);
    const w = `variant ${v.name}`;
    const s = v.size;
    const g = v.gait;
    const size: FigureSize = {
      head: positive(s.head, `${w} size.head`),
      shoulderW: positive(s.shoulderW, `${w} size.shoulderW`),
      shoulderD: positive(s.shoulderD, `${w} size.shoulderD`),
      armLen: positive(s.armLen, `${w} size.armLen`),
      armW: positive(s.armW, `${w} size.armW`),
      footLen: positive(s.footLen, `${w} size.footLen`),
      footW: positive(s.footW, `${w} size.footW`),
      footSpread: num(s.footSpread, `${w} size.footSpread`),
    };
    const gait: Gait = {
      walkSpeed: positive(g.walkSpeed, `${w} gait.walkSpeed`),
      runRatio: positive(g.runRatio, `${w} gait.runRatio`),
      stride: positive(g.stride, `${w} gait.stride`),
      runStride: positive(g.runStride, `${w} gait.runStride`),
      footSwing: num(g.footSwing, `${w} gait.footSwing`),
      armSwing: num(g.armSwing, `${w} gait.armSwing`),
      armReach: num(g.armReach, `${w} gait.armReach`),
      armInward: num(g.armInward, `${w} gait.armInward`),
      sway: num(g.sway, `${w} gait.sway`),
      twist: num(g.twist, `${w} gait.twist`),
      headForward: num(g.headForward, `${w} gait.headForward`),
      irregularity: num(g.irregularity, `${w} gait.irregularity`),
      idleRate: positive(g.idleRate, `${w} gait.idleRate`),
    };
    if (gait.armReach < 0 || gait.armReach > 1) throw new Error(`figures: ${w} gait.armReach must be 0..1`);
    if (gait.irregularity < 0 || gait.irregularity > 1) throw new Error(`figures: ${w} gait.irregularity must be 0..1`);
    return {
      name: v.name,
      size,
      tone: { skin: tone(v.tone.skin, `${w} tone.skin`), body: tone(v.tone.body, `${w} tone.body`), feet: tone(v.tone.feet, `${w} tone.feet`) },
      gait,
    };
  });
  return { lod, variants };
}

/**
 * Tint that turns art painted in the `base` tone into the `tone` (per channel, 0xRRGGBB). Phaser tints
 * multiply, so a tone brighter than the base clamps at white; the base itself gives 0xffffff (no change).
 */
export function relativeTint(tone: number, base: number): number {
  let out = 0;
  for (const shift of [16, 8, 0]) {
    const t = (tone >> shift) & 255;
    const b = (base >> shift) & 255;
    out |= (b === 0 ? 255 : Math.min(255, Math.round((255 * t) / b))) << shift;
  }
  return out;
}

/** Moving state for a speed: idle when (nearly) still, run above walkSpeed × runRatio, else walk. */
export function gaitState(speed: number, g: Gait): FigState {
  if (speed < 1) return FigState.idle;
  return speed > g.walkSpeed * g.runRatio ? FigState.run : FigState.walk;
}

/**
 * Advances the gait phase: walking and running by distance covered (so feet never slide), idle by
 * time; attack, stagger and die hold it. Returns a value in [0, 2π).
 */
export function advancePhase(phase: number, state: FigState, speed: number, dt: number, g: Gait): number {
  let step = 0;
  if (state === FigState.walk) step = (TAU * speed * dt) / g.stride;
  else if (state === FigState.run) step = (TAU * speed * dt) / (g.stride * g.runStride);
  else if (state === FigState.idle) step = TAU * g.idleRate * dt;
  const p = (phase + step) % TAU;
  return p < 0 ? p + TAU : p;
}

/** Opacity of the whole figure: fades out over the last 15% of dying. */
export function figureAlpha(state: FigState, t: number): number {
  if (state !== FigState.die || t < 0.85) return 1;
  return Math.max(0, 1 - (t - 0.85) / 0.15);
}

/** Level of detail from the camera zoom alone; culling is `inView`. */
export function chooseLod(zoom: number, lod: LodConfig): Lod {
  if (zoom >= lod.fullZoom) return Lod.full;
  if (zoom >= lod.midZoom) return Lod.mid;
  return Lod.far;
}

/** True if (x, y) lies inside the view rectangle grown by `margin` world px. */
export function inView(x: number, y: number, left: number, top: number, width: number, height: number, margin: number): boolean {
  return x >= left - margin && x <= left + width + margin && y >= top - margin && y <= top + height + margin;
}

function clamp(v: number, lo: number, hi: number): number {
  return v < lo ? lo : v > hi ? hi : v;
}

function smooth(t: number): number {
  const c = clamp(t, 0, 1);
  return c * c * (3 - 2 * c);
}

/** Writes one part from local (u forward, v right) into the pose buffer. */
function put(out: Float32Array, p: PoseInput, ca: number, sa: number, baseRot: number, part: Part, u: number, v: number, rot: number, sx: number, sy: number): void {
  const o = part * POSE_STRIDE;
  out[o] = p.x + u * ca - v * sa;
  out[o + 1] = p.y + u * sa + v * ca;
  out[o + 2] = baseRot + rot;
  out[o + 3] = sx;
  out[o + 4] = sy;
}

/**
 * Writes the pose of every part into `out` (length ≥ POSE_SIZE, starting at 0): world x, world y,
 * rotation, scale across and scale along the facing, where scale 1 is the variant's own part size.
 * Allocates nothing.
 */
export function pose(v: Variant, p: PoseInput, out: Float32Array): void {
  const g = v.gait;
  const sz = v.size;
  const irr = g.irregularity * (0.5 + p.seed);
  // A limp: the phase runs faster through one step than the other.
  const pw = p.phase + irr * 0.5 * Math.sin(p.phase);
  const s = Math.sin(pw);
  const c = Math.cos(pw);

  let amp = 0;
  if (p.state === FigState.walk) amp = clamp(p.speed / g.walkSpeed, 0.4, 1.3);
  else if (p.state === FigState.run) amp = RUN_AMP * clamp(p.speed / (g.walkSpeed * g.runRatio), 0.6, 1.2);

  const shoulderV = sz.shoulderW / 2 - sz.armW / 2;
  // Defaults: the moving gait (idle is amp 0).
  let bodyU = 0;
  let bodyV = g.sway * amp * c;
  let bodyRot = g.twist * amp * s;
  let torsoSx = 1;
  let torsoSy = 1;
  let headU = g.headForward;
  let headV = bodyV * 1.3 + (p.seed - 0.5) * irr * 2;
  let headRot = 0;
  let footLU = g.footSwing * amp * s;
  let footRU = -footLU;
  // The foot moving forward is lifted, so it looks a little larger from above.
  let footLS = 1 + 0.12 * amp * Math.max(0, c);
  let footRS = 1 + 0.12 * amp * Math.max(0, -c);
  const reachLen = 0.35 + 0.65 * g.armReach;
  // Arms swing against the foot on the same side; one arm droops with irregularity.
  let armLU = -g.armSwing * amp * s;
  let armRU = -armLU;
  let armLRot = g.armInward;
  let armRRot = -g.armInward;
  let armLSy = reachLen * (p.seed < 0.5 ? 1 - irr * 0.4 : 1);
  let armRSy = reachLen * (p.seed >= 0.5 ? 1 - irr * 0.4 : 1);
  let shadowS = 1;

  switch (p.state) {
    case FigState.idle:
      torsoSx = 1 + 0.025 * Math.sin(p.phase);
      headRot = 0.25 * Math.sin(p.phase * 0.3 + p.seed * TAU);
      break;
    case FigState.attack: {
      // Fast lunge over the first 30%, slow recovery.
      const k = p.t < 0.3 ? p.t / 0.3 : 1 - (p.t - 0.3) / 0.7;
      bodyU = 2.5 * k;
      headU += 4 * k;
      armLU = armRU = 3 * k;
      armLSy = armRSy = reachLen + (1.3 - reachLen) * k;
      armLRot = g.armInward + 0.15 * k;
      armRRot = -armLRot;
      break;
    }
    case FigState.stagger: {
      const fade = 1 - clamp(p.t, 0, 1);
      bodyU = -6 * Math.sin(Math.PI * clamp(p.t, 0, 1)) * fade;
      bodyRot = 0.4 * Math.sin(p.t * Math.PI * 3) * fade;
      headU = g.headForward - 2 * fade;
      armLRot = g.armInward - 0.6 * Math.sin(p.t * Math.PI * 4) * fade;
      armRRot = -g.armInward + 0.6 * Math.sin(p.t * Math.PI * 4 + 1) * fade;
      break;
    }
    case FigState.die: {
      // Falls forward over the first 40%, then lies flat: the body shows its full length from above.
      const f = smooth(p.t / 0.4);
      bodyU = 6 * f;
      torsoSy = 1 + 1.6 * f;
      headU = g.headForward + (sz.shoulderD * 0.8 + sz.head * 0.6) * f;
      headV = 0;
      footLU = footRU = -2 * f;
      footLS = footRS = 1;
      armLU = armRU = 4 * f;
      armLRot = g.armInward + 0.9 * f;
      armRRot = -armLRot;
      armLSy = armRSy = reachLen + (1 - reachLen) * f;
      shadowS = 1 - 0.4 * f;
      break;
    }
  }

  const ca = Math.cos(p.facing);
  const sa = Math.sin(p.facing);
  const baseRot = p.facing + Math.PI / 2;
  put(out, p, ca, sa, baseRot, Part.footL, footLU, -sz.footSpread, 0, footLS, footLS);
  put(out, p, ca, sa, baseRot, Part.footR, footRU, sz.footSpread, 0, footRS, footRS);
  put(out, p, ca, sa, baseRot, Part.armL, bodyU + armLU, bodyV - shoulderV, bodyRot + armLRot, 1, armLSy);
  put(out, p, ca, sa, baseRot, Part.armR, bodyU + armRU, bodyV + shoulderV, bodyRot + armRRot, 1, armRSy);
  put(out, p, ca, sa, baseRot, Part.torso, bodyU, bodyV, bodyRot, torsoSx, torsoSy);
  put(out, p, ca, sa, baseRot, Part.head, bodyU + headU, headV, headRot + bodyRot * 0.5, 1, 1);
  // Light from the top left (art/STYLE.md): the shadow falls down-right, not turned with the facing.
  const sh = Part.shadow * POSE_STRIDE;
  out[sh] = p.x + bodyU * ca + 2;
  out[sh + 1] = p.y + bodyU * sa + 3;
  out[sh + 2] = baseRot;
  out[sh + 3] = shadowS;
  out[sh + 4] = shadowS * torsoSy;
}
