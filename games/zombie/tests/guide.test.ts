// H13 (DESIGN §28 *Teaching*): the hut's guided objective line, its Help paragraph and the marked tent site.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { HUT } from '../src/scenes/baseKind';
import { canPlace, complete, placeSite, setBuilders, setWorkers } from '../src/sim/build';
import { DAY_TICKS } from '../src/sim/clock';
import { GUIDE_STEPS, TENT_SITE, advanceGuide, guideAt, guideHelp, guideLine, tentMark } from '../src/sim/guide';
import { helpTabs } from '../src/sim/help';
import { signLaw } from '../src/sim/laws';
import { type HutState, createHut, restoreHut, stepHut } from '../src/sim/hut';

/** Places a `type` with its top corner on (x, y) and finishes it at once. */
function raise(s: HutState, type: string, x: number, y: number): string {
  s.stock.wood = 100;
  const id = placeSite(s, type, x, y);
  assert.match(id, /^b\d+$/, `${type} at ${x},${y}: ${id}`);
  complete(s, s.camp.buildings.find((b) => b.id === id)!);
  return id;
}

test('the marked tent site is free ground a tent can go on, until a home is placed', () => {
  const s = createHut({ quiet: true });
  assert.equal(canPlace(s, 'tent', TENT_SITE.x, TENT_SITE.y), 'ok');
  assert.equal(tentMark(s)!.length, 4);
  placeSite(s, 'tent', TENT_SITE.x, TENT_SITE.y);
  assert.equal(tentMark(s), null);
});

test('the objective line goes builders, tent, woodcutters, fire pit, a first law, then the goal and the next herd', () => {
  const s = createHut({ quiet: true });
  assert.deepEqual(GUIDE_STEPS.map((g) => g.id), ['builders', 'tent', 'woodcutters', 'fire', 'law']);
  assert.equal(HUT.objective(s), GUIDE_STEPS[0]!.line);
  setBuilders(s, 1);
  assert.equal(HUT.objective(s), GUIDE_STEPS[0]!.line); // the line asks for two
  setBuilders(s, 2);
  assert.equal(HUT.objective(s), GUIDE_STEPS[1]!.line);
  raise(s, 'tent', TENT_SITE.x, TENT_SITE.y);
  assert.equal(HUT.objective(s), GUIDE_STEPS[2]!.line);
  const cutters = raise(s, 'woodcutter', 70, 68);
  assert.equal(HUT.objective(s), GUIDE_STEPS[2]!.alt);
  setWorkers(s, cutters, 1);
  assert.equal(HUT.objective(s), GUIDE_STEPS[3]!.line);
  raise(s, 'fire_pit', 58, 70);
  assert.equal(HUT.objective(s), GUIDE_STEPS[4]!.alt); // day 16: the law waits for tomorrow
  s.tick = DAY_TICKS;
  assert.equal(HUT.objective(s), GUIDE_STEPS[4]!.line);
  signLaw(s, 'curfew');
  assert.match(HUT.objective(s), /radio mast.*night 19/);
});

test('a step once met never comes back, and a save keeps it', () => {
  const s = createHut({ quiet: true });
  setBuilders(s, 2);
  stepHut(s);
  setBuilders(s, 0);
  assert.equal(s.guide, 1);
  assert.equal(guideLine(s), GUIDE_STEPS[1]!.line);
  assert.equal(restoreHut(JSON.parse(JSON.stringify(s)))!.guide, 1);
  assert.equal(restoreHut(JSON.parse(JSON.stringify({ ...s, guide: 99 }))), null);
});

test('after day 17 the line is the goal, whatever is left, and the mark is gone', () => {
  const s = createHut({ quiet: true });
  s.tick = DAY_TICKS * 2 - 1;
  assert.equal(guideAt(s), 0);
  s.tick = DAY_TICKS * 2; // day 18
  advanceGuide(s);
  assert.equal(s.guide, GUIDE_STEPS.length);
  assert.match(guideLine(s), /night 19/);
  assert.deepEqual(guideHelp(s), []);
  assert.equal(tentMark(s), null);
});

test('Help This scene has the hut goal and the current step, and no rule of another scene', () => {
  const s = createHut({ quiet: true });
  const tabs = helpTabs('hut', s.survivors.map((u) => u.kind), HUT.hints(s));
  const scene = tabs.find((t) => t.id === 'scene')!.entries.map((e) => e.text);
  assert.equal(scene.length, 3);
  assert.match(scene[0]!, /^Goal: keep the camp alive/);
  assert.equal(scene[2], GUIDE_STEPS[0]!.help);
  const all = tabs.flatMap((t) => t.entries.map((e) => e.text)).join('\n');
  assert.doesNotMatch(all, /scene is lost|re-arm|1 scrap for each piece|Fix \(/);
});
