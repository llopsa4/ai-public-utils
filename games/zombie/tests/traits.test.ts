import assert from 'node:assert/strict';
import { test } from 'node:test';
import chars from '../src/data/characters.json';
import m01 from '../src/data/missions/m01.json';
import { type MissionState, createMission, orderMove, stepMission } from '../src/sim/mission';
import { moveNoiseOf, traitLine } from '../src/sim/traits';

const open = Array.from({ length: 30 }, () => '.'.repeat(30));
const both = { survivors: [{ id: 'c', kind: 'fighter' as const, x: 2, y: 2 }, { id: 'e', kind: 'scout' as const, x: 2, y: 6 }], enemies: [] };
const mission = (): MissionState => createMission({ map: open, extract: { x: 0, y: 0, w: 1, h: 1 }, ...both });

test('Cass is silent: no noise in any movement mode; Eli keeps the shared noise', () => {
  for (const mode of ['run', 'walk', 'crouch', 'crawl'] as const) assert.equal(moveNoiseOf('fighter', mode), 0, mode);
  assert.equal(moveNoiseOf('scout', 'run'), chars.moveNoise.run);
  assert.equal(moveNoiseOf('scout', 'walk'), chars.moveNoise.walk);
  assert.equal(moveNoiseOf('scout', 'crouch'), 0);
});

test('Cass is the fastest crouched (2.5 tiles/s) and crawling (1.2)', () => {
  assert.equal(chars.fighter.speed.crouch, 2.5);
  assert.equal(chars.fighter.speed.crawl, 1.2);
  for (const k of ['scout', 'hunter', 'archer', 'tinkerer'] as const) {
    assert.ok(chars.fighter.speed.crouch > chars[k].speed.crouch, `crouch ${k}`);
    assert.ok(chars.fighter.speed.crawl > chars[k].speed.crawl, `crawl ${k}`);
  }
});

test('Eli runs at 6.5 tiles/s, faster than Cass (5); other speeds are unchanged', () => {
  assert.equal(chars.scout.speed.run, 6.5);
  assert.equal(chars.fighter.speed.run, 5);
  assert.ok(chars.scout.speed.run > chars.fighter.speed.run);
});

test('in play: walking Cass makes no step noise, walking Eli does', () => {
  const s = mission();
  assert.ok(orderMove(s, ['c'], [20, 2], false).length);
  assert.ok(orderMove(s, ['e'], [20, 6], false).length);
  const from = new Set<string>();
  for (let i = 0; i < 20; i++) {
    stepMission(s);
    for (const n of s.noises) if (n.kind === 'step') from.add(n.from);
  }
  assert.deepEqual([...from], ['e']);
});

test('in play: running Cass makes no step noise, running Eli does, and Eli covers more ground', () => {
  const s = mission();
  assert.ok(orderMove(s, ['c'], [20, 2], true).length);
  assert.ok(orderMove(s, ['e'], [20, 6], true).length);
  const noises: { from: string; radius: number }[] = [];
  for (let i = 0; i < 20; i++) {
    stepMission(s);
    for (const n of s.noises) if (n.kind === 'step') noises.push({ from: n.from, radius: n.radius });
  }
  assert.ok(noises.some((n) => n.from === 'e' && n.radius === chars.moveNoise.run));
  assert.ok(!noises.some((n) => n.from === 'c'));
  const x = (id: string): number => s.survivors.find((u) => u.id === id)!.x;
  assert.ok(x('e') - 2 > x('c') - 2, 'Eli ran further');
});

test('the trait lines name both survivors with their numbers; others have none', () => {
  assert.match(traitLine('Cass'), /silent.*no noise.*fastest crouched and crawling/);
  assert.match(traitLine('Eli'), /6\.5/);
  assert.equal(traitLine('Narrator'), '');
  assert.ok(m01.hints.some((h) => h.includes('Cass is silent') && h.includes(String(chars.scout.speed.run))));
});
