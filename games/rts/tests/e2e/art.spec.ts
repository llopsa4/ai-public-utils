import { expect, test } from '@playwright/test';
import type Phaser from 'phaser';

test('loads the terrain, walker and building art and anchors the HQ to its ground footprint', async ({ page }) => {
  const errors: string[] = [];
  page.on('pageerror', (e) => errors.push(`pageerror: ${e.message}`));
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(`console: ${m.text()}`);
  });
  await page.goto('/?debug&seed=1');
  await page.waitForFunction(() => window.lp?.state?.world.headquarters &&
    window.lp.game.scene.getScene('Game').children.list.some(o =>
      (o as Phaser.GameObjects.Image).texture?.key === 'building.headquarters.roof'));
  const info = await page.evaluate(() => {
    const { game, state } = window.lp!;
    const scene = game.scene.getScene('Game');
    const world = state!.world;
    const keys = ['grass', 'forest', 'field', 'road', 'ruin', 'water'].map(k => `terrain.${k}`);
    for (const p of ['head', 'torso', 'arm_l', 'arm_r', 'foot_l', 'foot_r']) keys.push(`zombie.walker.${p}`);
    for (const id of world.defs.keys()) keys.push(`building.${id}.roof`);
    const sprites = scene.children.list.filter(o =>
      (o as Phaser.GameObjects.Image).texture?.key === 'building.headquarters.roof') as Phaser.GameObjects.Image[];
    const sprite = sprites[0];
    const hq = world.headquarters;
    const cell = world.grid.cell;
    return {
      missing: keys.filter(k => !game.textures.exists(k)), whole: game.textures.exists('fig-whole'),
      count: sprites.length, origin: [sprite.originX, sprite.originY],
      position: [sprite.x, sprite.y], expected: [(hq.cx + hq.def.size / 2) * cell, (hq.cy + hq.def.size) * cell],
      width: sprite.displayWidth, footprint: hq.def.size * cell, aspectPreserved: sprite.scaleX === sprite.scaleY,
    };
  });
  expect(info.missing).toEqual([]);
  expect(info.whole).toBe(true);
  expect(info.count).toBe(1);
  expect(info.origin).toEqual([0.5, 1]);
  expect(info.position).toEqual(info.expected);
  expect(info.width).toBeCloseTo(info.footprint);
  expect(info.aspectPreserved).toBe(true);

  await page.locator('[data-building="sawmill"]').click();
  await page.mouse.move(600, 360);
  const visibleGhosts = () => page.evaluate(() => window.lp!.game.scene.getScene('Game').children.list.filter(o => {
    const sprite = o as Phaser.GameObjects.Image;
    return sprite.texture?.key === 'building.sawmill.roof' && sprite.visible && sprite.alpha > 0 && sprite.alpha < 1;
  }).length);
  await expect.poll(visibleGhosts).toBe(1);
  await page.keyboard.press('Escape');
  await expect.poll(visibleGhosts).toBe(0);
  expect(errors).toEqual([]);
});
