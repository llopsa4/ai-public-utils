import assert from 'node:assert/strict';
import { test } from 'node:test';
import figuresJson from '../src/data/figures.json';
import {
  type PoseInput,
  FigState,
  Lod,
  Part,
  POSE_SIZE,
  POSE_STRIDE,
  advancePhase,
  chooseLod,
  figureAlpha,
  gaitState,
  inView,
  loadFigures,
  pose,
} from '../src/render/figure';

const data = loadFigures(figuresJson);
const walker = data.variants[0];
const TAU = Math.PI * 2;

function input(over: Partial<PoseInput> = {}): PoseInput {
  return { x: 100, y: 200, facing: 0, state: FigState.walk, phase: 0, t: 0, speed: walker.gait.walkSpeed, seed: 0.5, ...over };
}

function posed(over: Partial<PoseInput> = {}, v = walker): Float32Array {
  const out = new Float32Array(POSE_SIZE);
  pose(v, input(over), out);
  return out;
}

/** Part position in the figure's own frame (u forward, v right), undoing position and facing. */
function local(out: Float32Array, part: Part, p: PoseInput): { u: number; v: number } {
  const dx = out[part * POSE_STRIDE] - p.x;
  const dy = out[part * POSE_STRIDE + 1] - p.y;
  const c = Math.cos(p.facing);
  const s = Math.sin(p.facing);
  return { u: dx * c + dy * s, v: -dx * s + dy * c };
}

test('figures.json loads with every variant', () => {
  assert.ok(data.variants.length >= 3);
  for (const v of data.variants) assert.ok(v.gait.stride > 0 && v.size.head > 0, v.name);
  assert.ok(data.lod.midZoom <= data.lod.fullZoom);
});

test('loadFigures rejects malformed data with a readable error', () => {
  assert.throws(() => loadFigures({}), /needs lod and variants/);
  const bad = structuredClone(figuresJson) as { variants: { gait: { stride: number } }[] };
  bad.variants[0].gait.stride = 0;
  assert.throws(() => loadFigures(bad), /walker gait.stride must be positive/);
  const badTone = structuredClone(figuresJson) as { variants: { tone: { skin: string } }[] };
  badTone.variants[1].tone.skin = 'grey';
  assert.throws(() => loadFigures(badTone), /shambler tone.skin/);
});

test('gait state follows speed', () => {
  const g = walker.gait;
  assert.equal(gaitState(0, g), FigState.idle);
  assert.equal(gaitState(g.walkSpeed, g), FigState.walk);
  assert.equal(gaitState(g.walkSpeed * g.runRatio + 1, g), FigState.run);
});

test('phase advances by distance, so one stride is one full cycle', () => {
  const g = walker.gait;
  // Covering exactly one stride brings the phase back to the start.
  const p = advancePhase(1, FigState.walk, g.stride, 1, g);
  assert.ok(Math.abs(p - 1) < 1e-9);
  const half = advancePhase(0, FigState.walk, g.stride / 2, 1, g);
  assert.ok(Math.abs(half - Math.PI) < 1e-9);
  // Running uses a longer stride; attack holds the phase; the result stays in [0, 2π).
  assert.ok(advancePhase(0, FigState.run, 10, 1, g) < advancePhase(0, FigState.walk, 10, 1, g));
  assert.equal(advancePhase(2, FigState.attack, 50, 1, g), 2);
  const wrapped = advancePhase(6, FigState.walk, 1000, 1, g);
  assert.ok(wrapped >= 0 && wrapped < TAU);
});

test('walking feet alternate and arms swing against the foot on their side', () => {
  const p = input({ phase: Math.PI / 2 });
  const out = posed(p);
  const fl = local(out, Part.footL, p);
  const fr = local(out, Part.footR, p);
  assert.ok(fl.u > 1, 'left foot ahead');
  assert.ok(fr.u < -1, 'right foot behind');
  assert.ok(Math.abs(fl.u + fr.u) < 1e-4);
  assert.ok(fl.v < 0 && fr.v > 0, 'left foot on the left');
  const al = local(out, Part.armL, p);
  const ar = local(out, Part.armR, p);
  assert.ok(al.u < ar.u, 'left arm back while left foot is forward');

  const q = input({ phase: Math.PI * 1.5 });
  const out2 = posed(q);
  assert.ok(local(out2, Part.footL, q).u < -1, 'half a cycle later the left foot is behind');
});

test('the foot swinging forward is lifted (drawn larger)', () => {
  const out = posed({ phase: 0, seed: 0.5 });
  // At phase 0 the left foot moves forward (its offset grows with sin).
  assert.ok(out[Part.footL * POSE_STRIDE + 3] > out[Part.footR * POSE_STRIDE + 3]);
});

test('turning the figure turns every part with it', () => {
  const a = input({ phase: 1.1, facing: 0 });
  const b = input({ phase: 1.1, facing: 2.2 });
  const oa = posed(a);
  const ob = posed(b);
  for (const part of [Part.footL, Part.footR, Part.armL, Part.armR, Part.torso, Part.head]) {
    const la = local(oa, part, a);
    const lb = local(ob, part, b);
    assert.ok(Math.abs(la.u - lb.u) < 1e-3 && Math.abs(la.v - lb.v) < 1e-3, `part ${part}`);
    const turn = ob[part * POSE_STRIDE + 2] - oa[part * POSE_STRIDE + 2];
    assert.ok(Math.abs(turn - 2.2) < 1e-4, `part ${part} rotation`);
  }
  // Part images face north, so facing east (0) is a quarter turn clockwise.
  assert.ok(Math.abs(oa[Part.torso * POSE_STRIDE + 2] - Math.PI / 2) < 0.2);
});

test('idle stands still with feet side by side; walking faster swings further', () => {
  const p = input({ state: FigState.idle, speed: 0, phase: 1 });
  const out = posed(p);
  assert.ok(Math.abs(local(out, Part.footL, p).u) < 1e-4);
  assert.ok(Math.abs(local(out, Part.footR, p).u) < 1e-4);
  const slow = input({ phase: Math.PI / 2, speed: walker.gait.walkSpeed * 0.5 });
  const fast = input({ phase: Math.PI / 2, speed: walker.gait.walkSpeed * 1.2 });
  assert.ok(local(posed(fast), Part.footL, fast).u > local(posed(slow), Part.footL, slow).u);
});

test('attack lunges the arms forward and recovers', () => {
  const at = (t: number): number => {
    const p = input({ state: FigState.attack, t, speed: 0 });
    return local(posed(p), Part.armL, p).u;
  };
  assert.ok(at(0.3) > at(0) + 2);
  assert.ok(Math.abs(at(1) - at(0)) < 1e-4);
});

test('a dying figure falls forward, lies long and fades out', () => {
  const p0 = input({ state: FigState.die, t: 0, speed: 0 });
  const p1 = input({ state: FigState.die, t: 1, speed: 0 });
  const o0 = posed(p0);
  const o1 = posed(p1);
  assert.ok(local(o1, Part.head, p1).u > local(o0, Part.head, p0).u + 10);
  assert.ok(o1[Part.torso * POSE_STRIDE + 4] > 2);
  assert.equal(figureAlpha(FigState.die, 0.5), 1);
  assert.equal(figureAlpha(FigState.die, 1), 0);
  assert.equal(figureAlpha(FigState.walk, 1), 1);
});

test('stagger knocks the body back and settles', () => {
  const p = input({ state: FigState.stagger, t: 0.4, speed: 0 });
  assert.ok(local(posed(p), Part.torso, p).u < -1);
  const end = input({ state: FigState.stagger, t: 1, speed: 0 });
  assert.ok(Math.abs(local(posed(end), Part.torso, end).u) < 1e-4);
});

test('variants keep their own proportions and irregularity changes the step', () => {
  const shambler = data.variants[1];
  const a = posed({ phase: 1 }, walker);
  const b = posed({ phase: 1, speed: shambler.gait.walkSpeed }, shambler);
  assert.notDeepEqual(Array.from(a), Array.from(b));
  // With a limp, two phases half a cycle apart are not mirror images.
  const p = input({ phase: 1, speed: shambler.gait.walkSpeed });
  const q = input({ phase: 1 + Math.PI, speed: shambler.gait.walkSpeed });
  const l1 = local(posed(p, shambler), Part.footL, p).u;
  const l2 = local(posed(q, shambler), Part.footL, q).u;
  assert.ok(Math.abs(l1 + l2) > 0.1);
});

test('level of detail comes from zoom; culling from the view rectangle', () => {
  assert.equal(chooseLod(1.5, data.lod), Lod.full);
  assert.equal(chooseLod(data.lod.fullZoom, data.lod), Lod.full);
  assert.equal(chooseLod((data.lod.fullZoom + data.lod.midZoom) / 2, data.lod), Lod.mid);
  assert.equal(chooseLod(0.4, data.lod), Lod.far);
  assert.ok(inView(50, 50, 0, 0, 100, 100, 0));
  assert.ok(inView(110, 50, 0, 0, 100, 100, 20));
  assert.ok(!inView(130, 50, 0, 0, 100, 100, 20));
  assert.ok(!inView(50, -30, 0, 0, 100, 100, 20));
});
