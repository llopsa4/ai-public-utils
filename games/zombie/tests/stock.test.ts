// H5 (DESIGN §28 *Resources*, *Screen*): the hut's five stocks, their caps and trends, and the top bar's texts.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { homeBurn } from '../src/sim/upkeep';
import { uiItem } from '../src/render/ui';
import { layoutCounters, stockText, waveText } from '../src/render/uiview';
import { HUT } from '../src/scenes/baseKind';
import { newCampaign, toBase1, toBase2, toHut, toMission1, toMission2 } from '../src/sim/campaign';
import { DAY_TICKS, LIGHT_TICKS, nextWave } from '../src/sim/clock';
import { HUT_SPEC, createHut, stepHut } from '../src/sim/hut';
import { RESOURCES, amount, amounts, gain, spend, trend } from '../src/sim/stock';

test('carry-over arrives: the scrap and ammo from Base 2 and the food hidden since Mission 1, plus the hut stock', () => {
  const b1 = toBase1(toMission1(newCampaign(), 2), { food: 7, scrap: 4, ammo: 6 }); // Mission 1's crates held 7 food
  const m2 = toMission2(b1, { food: b1.food, scrap: 2, ammo: 3 });
  const c = toHut(toBase2(m2, { food: m2.food, scrap: 8, ammo: 5 }), { scrap: 21, ammo: 13 });
  assert.deepEqual(amounts(createHut({ food: c.food, scrap: c.scrap, ammo: c.ammo })), { food: 27, wood: 30, scrap: 21, ammo: 13, medicine: 1 });
  assert.deepEqual(amounts(createHut()), { food: 20, wood: 30, scrap: 0, ammo: 0, medicine: 1 });
});

test('caps hold: a gain stops at the cap, and a carry-over above it is kept but cannot grow', () => {
  const s = createHut();
  for (const r of RESOURCES) {
    gain(s, r, 1000);
    assert.equal(amount(s, r), HUT_SPEC.caps[r], r);
    assert.equal(gain(s, r, 1), 0, r);
  }
  const rich = createHut({ ammo: HUT_SPEC.caps.ammo + 5 });
  assert.equal(gain(rich, 'ammo', 3), 0);
  assert.equal(rich.ammo, HUT_SPEC.caps.ammo + 5);
});

test('spending is all or nothing', () => {
  const s = createHut();
  assert.equal(spend(s, 'wood', 31), false);
  assert.equal(s.stock.wood, 30);
  assert.equal(spend(s, 'wood', 30), true);
  assert.equal(s.stock.wood, 0);
});

test('the trend counts from the last dawn', () => {
  const s = createHut({ scrap: 10 });
  assert.deepEqual(RESOURCES.map((r) => trend(s, r)), [0, 0, 0, 0, 0]);
  gain(s, 'wood', 5);
  spend(s, 'scrap', 2);
  assert.deepEqual([trend(s, 'wood'), trend(s, 'scrap')], [5, -2]);
  while (s.tick < DAY_TICKS - 1) stepHut(s);
  assert.equal(trend(s, 'wood'), 5 - homeBurn(LIGHT_TICKS), "Ray's hut burned the night's wood (H8)");
  stepHut(s); // dawn
  assert.deepEqual([trend(s, 'wood'), trend(s, 'scrap'), s.stock.wood], [0, 0, 35 - homeBurn(LIGHT_TICKS)]);
});

test('wave nights 19, 23, 27 and 30, a night belonging to the day before it', () => {
  const on = (day: number) => nextWave((day - 16) * DAY_TICKS);
  assert.deepEqual([on(16), on(19), on(20), on(28), on(30)], [
    { night: 19, inDays: 3 },
    { night: 19, inDays: 0 },
    { night: 23, inDays: 3 },
    { night: 30, inDays: 2 },
    { night: 30, inDays: 0 },
  ]);
  assert.deepEqual(nextWave(3 * DAY_TICKS + LIGHT_TICKS), { night: 19, inDays: 0 });
  assert.deepEqual([waveText(3, false), waveText(1, true), waveText(0, false), waveText(0, true)], ['Wave night in 3 days', 'Wave night tomorrow', 'Wave tonight', 'Wave night']);
});

test('the top bar: five resources with icons and trends, morale, the day line and the next wave', () => {
  const s = createHut({ scrap: 6, ammo: 9 });
  spend(s, 'scrap', 2);
  const bar = HUT.topBar!(s, 2);
  assert.deepEqual(bar.map((c) => c.text), ['20', '30', '4 −2', '9', '1', 'Morale 70', 'Day 16  ·  Daylight  ·  8 °C  ·  2×', 'Wave night in 3 days']);
  assert.deepEqual(bar.slice(0, 5).map((c) => c.icon), ['icon_hud_food', 'icon_hud_wood', 'icon_hud_scrap', 'icon_hud_ammo', 'icon_hud_medicine']);
  for (const c of bar.slice(0, 5)) assert.ok(uiItem(c.icon!), c.icon!);
  assert.equal(stockText(23, 3), '23 +3');
  // Z141: every counter has a hover tip; a resource's third line is its stock, cap and change
  assert.ok(bar.every((c) => c.tip));
  assert.match(bar[2].tip!, /^Scrap\n.+\n4 of \d+ {2}· {2}−2 since this morning$/);
  assert.match(bar[5].tip!, /\n70 of 100$/);
});

test('a bar too wide for its room wraps onto more rows', () => {
  const c = { icon: null, text: 'abcde' };
  const row = layoutCounters([c, c, c], (t) => t.length * 10, 24, 30, 6, 20, 120, 4);
  assert.deepEqual(row.items.map((i) => i.text), [{ x: 0, y: 0 }, { x: 70, y: 0 }, { x: 0, y: 34 }]);
  assert.deepEqual([row.width, row.height], [120, 64]);
});
