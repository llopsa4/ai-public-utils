/**
 * The zombie horde as structure-of-arrays (PLAN "Fixed technical shape", DESIGN §9): typed arrays per
 * field instead of one object per zombie, so thousands stay cheap. Each fixed tick a zombie reads the
 * shared flow field for its way, pushes off its neighbours from the spatial hash and slides along
 * blocked cells. Pure TS, no Phaser; the scenes draw `px/py → x/y` interpolated.
 *
 * Staggered updates: steering (flow, separation, push-apart) runs for one group in `stagger` per
 * tick; moving and wall collision run for everyone every tick.
 */

import { type FlowField, UNREACHABLE } from './flow';
import { SpatialHash } from './spatial';

/**
 * What a zombie is doing. `attack` covers both waiting on the flow's target cell and hitting a building
 * (then `target` holds the building cell it presses into).
 */
export const ZState = { move: 0, attack: 1, idle: 2 } as const;
export type ZState = (typeof ZState)[keyof typeof ZState];

export interface HordeConfig {
  /** Body radius in world px; two zombies closer than 2 × radius overlap. */
  radius: number;
  /** Neighbours closer than this (centre to centre, px) push each other away. */
  separation: number;
  /** Strength of the separation push relative to the flow pull (1 = equal at full overlap). */
  push: number;
  /** Fraction of the remaining overlap removed per steering update (0..1). */
  relax: number;
  /** How much a body right ahead cuts the flow pull (0..1); stops crowds compressing. */
  brake: number;
  /** Velocity response per second (higher = snappier turns). */
  response: number;
  /** Max turning speed of the facing, radians per second. */
  turnRate: number;
  /** Steering groups: each zombie steers every `stagger` ticks. */
  stagger: number;
}

/** Weight of the pull toward the next cell's centre against the cell's step direction. */
const CENTRE_PULL = 0.6;

export const HORDE_DEFAULTS: HordeConfig = {
  radius: 7,
  separation: 16,
  push: 1.6,
  relax: 0.8,
  brake: 0.9,
  response: 6,
  turnRate: 6,
  stagger: 2,
};

/** The terrain the horde walks on: cell size and the blocked mask of the flow field's grid. */
export interface HordeWorld {
  cell: number;
  width: number;
  height: number;
  /** Non-zero = zombies cannot enter. */
  blocked: Uint8Array;
  /**
   * Building id per cell, or -1 (PLAN R8). When given, a zombie whose next flow step (or own cell) is a
   * building stops and attacks it instead of walking.
   */
  occupancy?: Int32Array;
}

export class Horde {
  count = 0;
  capacity: number;
  tick = 0;
  readonly cfg: HordeConfig;
  readonly world: HordeWorld;
  readonly hash: SpatialHash;

  /** Position now and at the previous tick (for interpolated drawing). */
  x: Float32Array;
  y: Float32Array;
  px: Float32Array;
  py: Float32Array;
  vx: Float32Array;
  vy: Float32Array;
  /** Desired velocity from the last steering update. */
  dvx: Float32Array;
  dvy: Float32Array;
  /** Push-apart correction from the last steering update, applied once on the next move. */
  ox: Float32Array;
  oy: Float32Array;
  facing: Float32Array;
  /** Top speed in px/s. */
  speed: Float32Array;
  hp: Float32Array;
  /** Seconds in the current state. */
  timer: Float32Array;
  /** Gait phase for drawing; the scene advances it (it does not affect the sim). */
  phase: Float32Array;
  /** Per-zombie 0..1, for looks (limp side, irregularity). */
  seed: Float32Array;
  state: Uint8Array;
  variant: Uint8Array;
  /** Seconds until a spike trap may hit this zombie again (`sim/combat.ts`). */
  trapCd: Float32Array;
  /** Building cell a zombie is attacking, or -1. */
  target: Int32Array;
  /** Starting HP per variant (combat.json); a variant without one starts at 1. */
  hpByVariant: number[] = [];

  constructor(world: HordeWorld, capacity: number, cfg: Partial<HordeConfig> = {}) {
    this.world = world;
    this.cfg = { ...HORDE_DEFAULTS, ...cfg };
    this.capacity = 0;
    this.x = this.y = this.px = this.py = this.vx = this.vy = new Float32Array(0);
    this.dvx = this.dvy = this.ox = this.oy = this.facing = this.speed = new Float32Array(0);
    this.hp = this.timer = this.phase = this.seed = this.trapCd = new Float32Array(0);
    this.state = this.variant = new Uint8Array(0);
    this.target = new Int32Array(0);
    this.grow(Math.max(16, capacity));
    this.hash = new SpatialHash(world.width * world.cell, world.height * world.cell, this.cfg.separation, this.capacity);
  }

  /** Adds a zombie and returns its index. Indices change when others are removed (swap-remove). */
  spawn(x: number, y: number, variant: number, speed: number, seed: number, facing = 0): number {
    if (this.count === this.capacity) this.grow(this.capacity * 2);
    const i = this.count++;
    this.x[i] = this.px[i] = x;
    this.y[i] = this.py[i] = y;
    this.vx[i] = this.vy[i] = this.dvx[i] = this.dvy[i] = this.ox[i] = this.oy[i] = 0;
    this.facing[i] = facing;
    this.speed[i] = speed;
    this.hp[i] = this.hpByVariant[variant] ?? 1;
    this.timer[i] = 0;
    this.trapCd[i] = 0;
    this.phase[i] = seed * Math.PI * 2;
    this.seed[i] = seed;
    this.state[i] = ZState.move;
    this.variant[i] = variant;
    this.target[i] = -1;
    return i;
  }

  /** Removes zombie `i` by moving the last one into its slot. */
  remove(i: number): void {
    const last = --this.count;
    if (i === last) return;
    for (const a of this.arrays()) a[i] = a[last];
    this.target[i] = this.target[last];
  }

  /** Puts zombie `i` somewhere new without interpolating the jump. */
  teleport(i: number, x: number, y: number): void {
    this.x[i] = this.px[i] = x;
    this.y[i] = this.py[i] = y;
    this.vx[i] = this.vy[i] = this.dvx[i] = this.dvy[i] = this.ox[i] = this.oy[i] = 0;
    this.state[i] = ZState.move;
    this.target[i] = -1;
    this.timer[i] = 0;
  }

  /** True if world (x, y) is outside the map or in a blocked cell. */
  blockedAt(x: number, y: number): boolean {
    const w = this.world;
    const cx = Math.floor(x / w.cell);
    const cy = Math.floor(y / w.cell);
    if (cx < 0 || cy < 0 || cx >= w.width || cy >= w.height) return true;
    return w.blocked[cy * w.width + cx] !== 0;
  }

  /** Advances the horde by one fixed tick of `dt` seconds, following `flow`. */
  step(flow: FlowField, dt: number): void {
    const n = this.count;
    const { x, y, px, py } = this;
    px.set(x.subarray(0, n));
    py.set(y.subarray(0, n));
    this.hash.build(x, y, n);
    const groups = this.cfg.stagger;
    const group = this.tick % groups;
    for (let i = group; i < n; i += groups) this.steer(i, flow);
    for (let i = 0; i < n; i++) this.move(i, dt);
    this.tick++;
  }

  /** Steering for zombie i: desired velocity from the flow field plus separation, and push-apart. */
  private steer(i: number, flow: FlowField): void {
    const { x, y, cfg, world } = this;
    const xi = x[i];
    const yi = y[i];
    const cell = world.cell;
    const cx = Math.floor(xi / cell);
    const cy = Math.floor(yi / cell);
    let fx = 0;
    let fy = 0;
    let st: ZState = ZState.idle;
    let target = -1;
    if (cx >= 0 && cy >= 0 && cx < world.width && cy < world.height) {
      const c = cy * world.width + cx;
      const d = flow.dist[c];
      const occ = world.occupancy;
      if (occ && occ[c] >= 0) {
        // Shut inside a building (it was placed on top of it): it breaks out.
        st = ZState.attack;
        target = c;
      } else if (d === 0) st = ZState.attack;
      else if (d !== UNREACHABLE) {
        const nc = flow.next[c];
        const ncx = nc % world.width;
        const ncy = (nc - ncx) / world.width;
        // The cell's own step direction keeps streams parallel; a weaker pull toward the next
        // cell's centre keeps bodies off wall corners. Pure centre-seeking would make single files.
        const tl = (ncx - cx) * (ncx - cx) + (ncy - cy) * (ncy - cy) === 2 ? Math.SQRT1_2 : 1;
        fx = (ncx - cx) * tl + (((ncx + 0.5) * cell - xi) / cell) * CENTRE_PULL;
        fy = (ncy - cy) * tl + (((ncy + 0.5) * cell - yi) / cell) * CENTRE_PULL;
        const len = Math.hypot(fx, fy);
        if (len > 1e-3) {
          fx /= len;
          fy /= len;
        }
        st = ZState.move;
        // The way on leads into a building: press against it and hit it.
        if (occ && nc >= 0 && occ[nc] >= 0) {
          st = ZState.attack;
          target = nc;
        }
      }
    }
    this.target[i] = target;
    if (st !== this.state[i]) {
      this.state[i] = st;
      this.timer[i] = 0;
    }

    // Separation and push-apart from neighbours in the 3×3 buckets around (bucket edge = separation).
    const sep = cfg.separation;
    const minD = cfg.radius * 2;
    let sx = 0;
    let sy = 0;
    let ox = 0;
    // Congestion: how much a touching body blocks the way ahead (0 = clear, 1 = fully).
    let jam = 0;
    let oy = 0;
    const h = this.hash;
    const c0 = h.col(xi - sep);
    const c1 = h.col(xi + sep);
    const r0 = h.row(yi - sep);
    const r1 = h.row(yi + sep);
    const start = h.start;
    const items = h.items;
    for (let r = r0; r <= r1; r++) {
      for (let col = c0; col <= c1; col++) {
        const b = r * h.cols + col;
        for (let k = start[b]; k < start[b + 1]; k++) {
          const j = items[k];
          if (j === i) continue;
          let dx = xi - x[j];
          let dy = yi - y[j];
          let d2 = dx * dx + dy * dy;
          if (d2 >= sep * sep) continue;
          if (d2 < 1e-6) {
            // Exactly on top: split them by index, deterministically.
            dx = j < i ? 0.01 : -0.01;
            dy = 0;
            d2 = 1e-4;
          }
          const d = Math.sqrt(d2);
          const w = (sep - d) / sep;
          sx += (dx / d) * w;
          sy += (dy / d) * w;
          // Neighbour in front along the flow, closer than touching + a little: brake.
          const ahead = -(dx * fx + dy * fy) / d;
          if (ahead > 0.3 && d < minD * 1.25) {
            const b = ahead * (1 - d / (minD * 1.25)) * 4;
            if (b > jam) jam = b > 1 ? 1 : b;
          }
          if (d < minD) {
            const o = ((minD - d) * 0.5 * cfg.relax) / d;
            ox += dx * o;
            oy += dy * o;
          }
        }
      }
    }
    const spd = this.speed[i];
    const pull = 1 - jam * cfg.brake;
    let dvx = (fx * pull + sx * cfg.push) * spd;
    let dvy = (fy * pull + sy * cfg.push) * spd;
    // Waiting zombies only drift apart; they do not walk off. Attackers keep pressing into their target.
    if (st !== ZState.move && target < 0) {
      dvx = sx * cfg.push * spd * 0.5;
      dvy = sy * cfg.push * spd * 0.5;
    }
    const dl = Math.hypot(dvx, dvy);
    if (dl > spd) {
      dvx *= spd / dl;
      dvy *= spd / dl;
    }
    this.dvx[i] = dvx;
    this.dvy[i] = dvy;
    // Cap the push-apart so a dense crowd cannot fling a zombie.
    const ol = Math.hypot(ox, oy);
    const omax = cfg.radius;
    if (ol > omax) {
      ox *= omax / ol;
      oy *= omax / ol;
    }
    this.ox[i] = ox;
    this.oy[i] = oy;
  }

  /** Moves zombie i: velocity eases toward the desired one, then slides along blocked cells. */
  private move(i: number, dt: number): void {
    const { cfg } = this;
    const k = Math.min(1, cfg.response * dt);
    let vx = this.vx[i] + (this.dvx[i] - this.vx[i]) * k;
    let vy = this.vy[i] + (this.dvy[i] - this.vy[i]) * k;
    this.vx[i] = vx;
    this.vy[i] = vy;
    const mx = vx * dt + this.ox[i];
    const my = vy * dt + this.oy[i];
    this.ox[i] = 0;
    this.oy[i] = 0;
    const r = cfg.radius;
    let xi = this.x[i];
    let yi = this.y[i];
    // Axis by axis, testing the leading edge of the body, so zombies slide along walls.
    if (mx !== 0) {
      const nx = xi + mx;
      const edge = nx + (mx > 0 ? r : -r);
      if (!this.blockedAt(edge, yi - r * 0.7) && !this.blockedAt(edge, yi + r * 0.7)) xi = nx;
      else this.vx[i] = vx = 0;
    }
    if (my !== 0) {
      const ny = yi + my;
      const edge = ny + (my > 0 ? r : -r);
      if (!this.blockedAt(xi - r * 0.7, edge) && !this.blockedAt(xi + r * 0.7, edge)) yi = ny;
      else this.vy[i] = vy = 0;
    }
    this.x[i] = xi;
    this.y[i] = yi;
    this.timer[i] += dt;

    // Face the way it walks; turn at most turnRate per second.
    const sp2 = vx * vx + vy * vy;
    if (sp2 > 4) {
      const want = Math.atan2(vy, vx);
      let diff = want - this.facing[i];
      diff -= Math.PI * 2 * Math.round(diff / (Math.PI * 2));
      const maxTurn = cfg.turnRate * dt;
      this.facing[i] += diff > maxTurn ? maxTurn : diff < -maxTurn ? -maxTurn : diff;
    }
  }

  private arrays(): (Float32Array | Uint8Array)[] {
    return [
      this.x, this.y, this.px, this.py, this.vx, this.vy, this.dvx, this.dvy, this.ox, this.oy,
      this.facing, this.speed, this.hp, this.timer, this.phase, this.seed, this.trapCd, this.state, this.variant,
    ];
  }

  private grow(capacity: number): void {
    const f = (a: Float32Array) => {
      const b = new Float32Array(capacity);
      b.set(a.subarray(0, Math.min(a.length, capacity)));
      return b;
    };
    const u = (a: Uint8Array) => {
      const b = new Uint8Array(capacity);
      b.set(a.subarray(0, Math.min(a.length, capacity)));
      return b;
    };
    this.x = f(this.x);
    this.y = f(this.y);
    this.px = f(this.px);
    this.py = f(this.py);
    this.vx = f(this.vx);
    this.vy = f(this.vy);
    this.dvx = f(this.dvx);
    this.dvy = f(this.dvy);
    this.ox = f(this.ox);
    this.oy = f(this.oy);
    this.facing = f(this.facing);
    this.speed = f(this.speed);
    this.hp = f(this.hp);
    this.timer = f(this.timer);
    this.phase = f(this.phase);
    this.seed = f(this.seed);
    this.trapCd = f(this.trapCd);
    this.state = u(this.state);
    this.variant = u(this.variant);
    const t = new Int32Array(capacity).fill(-1);
    t.set(this.target.subarray(0, Math.min(this.target.length, capacity)));
    this.target = t;
    this.capacity = capacity;
  }
}
