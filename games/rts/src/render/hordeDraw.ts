import { type FigureData, type PoseInput, FigState, advancePhase, gaitState } from './figure';
import type { FigureRenderer } from './figures';
import { type Horde, ZState } from '../sim/horde';

/** Attack loop length when drawing waiting zombies. */
const ATTACK_LOOP_S = 0.8;

/**
 * Draws every zombie of `horde` as a figure, interpolated between sim ticks by `alpha` (0..1). Call it
 * between `FigureRenderer.begin` and `end`, so several hordes can share one frame. `pin` is a scratch
 * pose reused across calls (no allocation per zombie).
 */
export function drawHorde(f: FigureRenderer, data: FigureData, h: Horde, pin: PoseInput, frameDt: number, alpha: number): void {
  const p = pin;
  for (let i = 0; i < h.count; i++) {
    const g = data.variants[h.variant[i]].gait;
    const speed = Math.hypot(h.vx[i], h.vy[i]);
    let state: FigState;
    if (h.state[i] === ZState.attack) {
      state = FigState.attack;
      p.t = (h.timer[i] % ATTACK_LOOP_S) / ATTACK_LOOP_S;
    } else {
      state = gaitState(speed, g);
      p.t = 0;
    }
    h.phase[i] = advancePhase(h.phase[i], state, speed, frameDt, g);
    p.x = h.px[i] + (h.x[i] - h.px[i]) * alpha;
    p.y = h.py[i] + (h.y[i] - h.py[i]) * alpha;
    p.facing = h.facing[i];
    p.state = state;
    p.phase = h.phase[i];
    p.speed = speed;
    p.seed = h.seed[i];
    f.draw(p, h.variant[i]);
  }
}
