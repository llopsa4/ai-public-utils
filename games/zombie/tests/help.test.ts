import assert from 'node:assert/strict';
import { test } from 'node:test';
import help from '../src/data/help.json';
import base1 from '../src/data/base1.json';
import keyData from '../src/data/keys.json';
import m01 from '../src/data/missions/m01.json';
import { helpTabs } from '../src/sim/help';
import { traitLine } from '../src/sim/traits';

// Help (DESIGN §27): the approved text in data/help.json, filtered per scene by `helpTabs`.

const ids = (tabs: ReturnType<typeof helpTabs>): string[] => tabs.map((t) => t.id);
const all = (tabs: ReturnType<typeof helpTabs>): string => tabs.flatMap((t) => t.entries.map((e) => e.text)).join('\n');

test('a tab shows only what the scene uses: no traps in Mission 1, no Finish without squatters', () => {
  const m1 = helpTabs('m01', ['fighter', 'scout'], m01.hints);
  assert.ok(!ids(m1).includes('traps'));
  assert.doesNotMatch(all(m1), /Finish/);
  const b2 = helpTabs('base2', ['fighter', 'scout', 'hunter', 'archer', 'tinkerer'], []);
  assert.ok(ids(b2).includes('traps'));
  assert.match(all(b2), /Finish/);
  assert.deepEqual(ids(helpTabs('intro', ['fighter', 'scout'], [])), ['controls', 'survivors', 'actions', 'stealth', 'combat', 'scene']);
});

test('the combat tab names Finish only where the scene has it', () => {
  const title = (scene: Parameters<typeof helpTabs>[0]) => helpTabs(scene, [], []).find((t) => t.id === 'combat')!.title;
  for (const scene of ['intro', 'm01', 'base1'] as const) assert.equal(title(scene), 'Combat', scene);
  for (const scene of ['m02', 'base2'] as const) assert.equal(title(scene), 'Combat and Finish', scene);
});

test('the Base 1 Hold hint names the bows', () => {
  assert.match(base1.hints.find((h) => h.startsWith('{hold}'))!, /\bbow\b/);
});

test('the Survivors tab lists only those in the scene, each headed by name and trait line', () => {
  const tab = helpTabs('m01', ['fighter', 'scout'], [])!.find((t) => t.id === 'survivors')!;
  assert.deepEqual(tab.entries.map((e) => e.heading), ['Cass', 'Eli']);
  assert.equal(tab.entries[0]!.trait, traitLine('Cass'));
  const lone = helpTabs('m01', ['scout'], []).find((t) => t.id === 'survivors')!;
  assert.deepEqual(lone.entries.map((e) => e.heading), ['Eli']);
});

test('This scene is the goal entry plus the scene start hints, filled with live keys', () => {
  const tab = helpTabs('m01', ['fighter', 'scout'], m01.hints, (t) => t.replace(/\{(\w+)\}/g, '<$1>')).find((t) => t.id === 'scene')!;
  assert.equal(tab.entries.length, 1 + m01.hints.length);
  assert.match(tab.entries[0]!.text, /^Goal:/);
  assert.match(tab.entries[2]!.text, /^<crouch>/);
});

test('every {placeholder} in help.json names an action in keys.json', () => {
  const actions = new Set(keyData.actions.map((a) => a.id));
  for (const t of help.tabs) for (const e of t.entries) for (const m of e.text.matchAll(/\{(\w+)\}/g)) assert.ok(actions.has(m[1]!), `${t.id}: {${m[1]}}`);
  assert.equal(keyData.actions.find((a) => a.id === 'help')?.key, 'H');
});
