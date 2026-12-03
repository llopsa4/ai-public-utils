// Recovery sweep (DESIGN §29 *Cooldowns*): a dark wedge over a button, the share of the wait still left. It starts
// as the whole button and shrinks clockwise from 12 o'clock until the button is ready. Any timed button can use it.

export type Pt = [number, number];

/** The point where a ray from the rectangle's centre, `t` degrees clockwise from straight up, leaves the rectangle. */
function hit(w: number, h: number, t: number): Pt {
  const r = (t * Math.PI) / 180;
  const dx = Math.sin(r);
  const dy = -Math.cos(r);
  const sx = Math.abs(dx) > 1e-9 ? w / 2 / Math.abs(dx) : Infinity;
  const sy = Math.abs(dy) > 1e-9 ? h / 2 / Math.abs(dy) : Infinity;
  const k = Math.min(sx, sy);
  return [w / 2 + dx * k, h / 2 + dy * k];
}

/**
 * The corners of the dark wedge over a `w` × `h` button, in the button's own pixels (origin top-left).
 * `remaining` is 1 when the wait has just begun (all dark) and 0 when ready (nothing, an empty list).
 * The wedge runs clockwise from the lit edge to 12 o'clock, so the lit part grows clockwise from the top.
 */
export function sweepPolygon(w: number, h: number, remaining: number): Pt[] {
  const left = Math.max(0, Math.min(1, remaining));
  if (left <= 0) return [];
  const start = (1 - left) * 360;
  const a = (Math.atan2(w / 2, h / 2) * 180) / Math.PI; // the top-right corner's angle from straight up
  const corners: [number, Pt][] = [
    [a, [w, 0]],
    [180 - a, [w, h]],
    [180 + a, [0, h]],
    [360 - a, [0, 0]],
  ];
  const pts: Pt[] = [[w / 2, h / 2], hit(w, h, start)];
  for (const [t, p] of corners) if (t > start + 1e-9) pts.push(p);
  pts.push([w / 2, 0]);
  return pts;
}
