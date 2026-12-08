import { expect, test } from '@playwright/test';

// R1: the page loads a canvas, the debug hook exists and nothing logs an error.
test('opens /?debug with a canvas and no console errors', async ({ page }) => {
  const errors: string[] = [];
  page.on('pageerror', (e) => errors.push(`pageerror: ${e.message}`));
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(`console: ${m.text()}`);
  });
  await page.goto('/?debug');
  await expect(page.locator('canvas').first()).toBeVisible();
  await page.waitForFunction(() => typeof window.lp !== 'undefined');
  expect(errors).toEqual([]);
});

// R2: the map shows, the camera pans with WASD and zooms with the wheel, always inside the map.
test('camera pans, zooms and stays inside the map', async ({ page }) => {
  const errors: string[] = [];
  page.on('pageerror', (e) => errors.push(e.message));
  await page.goto('/?debug');
  await page.waitForFunction(() => window.lp!.game.scene.isActive('Game'));
  const cam = () =>
    page.evaluate(() => {
      const c = window.lp!.game.scene.getScene('Game').cameras.main;
      return { x: c.scrollX + c.width / 2, y: c.scrollY + c.height / 2, zoom: c.zoom };
    });

  const start = await cam();
  expect(start.zoom).toBe(1);

  await page.mouse.move(640, 360);
  await page.keyboard.down('d');
  await page.waitForTimeout(400);
  await page.keyboard.up('d');
  const panned = await cam();
  expect(panned.x).toBeGreaterThan(start.x + 100);

  await page.mouse.wheel(0, -300);
  await page.waitForTimeout(100);
  expect((await cam()).zoom).toBeGreaterThan(1);

  for (let i = 0; i < 40; i++) await page.mouse.wheel(0, 300);
  await page.waitForTimeout(100);
  const far = await cam();
  expect(far.zoom).toBeGreaterThanOrEqual(0.4);
  expect(far.zoom).toBeLessThan(1);

  await page.keyboard.down('a');
  await page.waitForTimeout(6000);
  await page.keyboard.up('a');
  const left = await cam();
  expect(left.x - 640 / left.zoom).toBeGreaterThanOrEqual(-0.5); // view never leaves the map
  expect(errors).toEqual([]);
});

// R4: ?bench opens the horde benchmark, shows its overlay and survives every count.
test('?bench runs the horde at each count without errors', async ({ page }) => {
  const errors: string[] = [];
  page.on('pageerror', (e) => errors.push(`pageerror: ${e.message}`));
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(`console: ${m.text()}`);
  });
  await page.goto('/?bench');
  await page.waitForFunction(() => window.lp?.bench !== undefined);
  await expect(page.locator('#bench')).toContainText('zombies 100');
  for (const n of [500, 1000, 2500]) {
    await page.evaluate((count) => window.lp!.bench!.setCount(count), n);
    await page.waitForTimeout(300);
    expect(await page.evaluate(() => window.lp!.bench!.scene.count)).toBe(n);
  }
  await expect(page.locator('#bench')).toContainText('zombies 2500');
  expect(errors).toEqual([]);
});

// R5: pick a building from the menu, click inside the territory to place it, and see the stock drop;
// a click far outside the territory places nothing.
test('build menu places a sawmill inside the territory only', async ({ page }) => {
  const errors: string[] = [];
  page.on('pageerror', (e) => errors.push(`pageerror: ${e.message}`));
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(`console: ${m.text()}`);
  });
  await page.goto('/?debug');
  await page.waitForFunction(() => window.lp?.game.scene.isActive('Game'));
  const info = () =>
    page.evaluate(() => {
      const s = window.lp!.game.scene.getScene('Game') as unknown as { world: { buildings: unknown[]; stock: { wood: number } } };
      return { n: s.world.buildings.length, wood: s.world.stock.wood };
    });
  const before = await info();
  expect(before.n).toBe(1); // the Headquarters

  // The camera starts centred on the Headquarters: the canvas centre is its centre.
  const box = (await page.locator('canvas').first().boundingBox())!;
  const scale = box.width / 1280;
  const at = (dxCells: number, dyCells: number) => ({ x: box.x + box.width / 2 + dxCells * 32 * scale, y: box.y + box.height / 2 + dyCells * 32 * scale });

  await page.click('[data-building="sawmill"]');
  const near = at(-8, 0);
  await page.mouse.move(near.x, near.y);
  await page.mouse.click(near.x, near.y);
  const placed = await info();
  expect(placed.n).toBe(2);
  expect(placed.wood).toBe(before.wood - 30);

  const far = at(-20, -3);
  await page.mouse.click(far.x, far.y);
  expect((await info()).n).toBe(2);

  await page.keyboard.press('Escape');
  expect(errors).toEqual([]);
});

// R6: the top bar shows the stock; a placed sawmill raises wood as the sim runs; with no food a Watchtower is idle.
test('resource bar follows the economy and towers idle without food', async ({ page }) => {
  const errors: string[] = [];
  page.on('pageerror', (e) => errors.push(`pageerror: ${e.message}`));
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(`console: ${m.text()}`);
  });
  await page.goto('/?debug');
  await page.waitForFunction(() => window.lp?.state !== undefined);
  await expect(page.locator('#resbar [data-resource="wood"]')).toContainText('120');
  await expect(page.locator('#resbar [data-resource="food"]')).toContainText('60');

  const result = await page.evaluate(() => {
    const { world, economy } = window.lp!.state!;
    const hq = world.headquarters;
    // The grove north-east of the Headquarters: a sawmill beside it.
    const b = world.place('sawmill', hq.cx + 2, hq.cy - 7);
    const placed = typeof b === 'object';
    const wood0 = world.stock.wood;
    window.lp!.step!(180 * 20);
    const wood1 = world.stock.wood;
    window.lp!.state!.unlocks.dawn(2); // the Watchtower opens at dawn 2 (R13)
    world.place('watchtower', hq.cx - 4, hq.cy + 5);
    world.stock.food = 0;
    window.lp!.step!(1);
    return { placed, wood0, wood1, idle: economy.towersIdle, rate: economy.production.wood };
  });
  expect(result.placed).toBe(true);
  expect(result.rate).toBeGreaterThan(0);
  expect(result.wood1).toBeGreaterThan(result.wood0);
  expect(result.idle).toBe(true);
  await page.waitForTimeout(200);
  await expect(page.locator('#resbar [data-resource="food"]')).toHaveClass(/low/);
  await page.locator('#resbar [data-resource="food"]').hover();
  await expect(page.locator('#resbar [data-resource="food"] .tip')).toContainText('Watchtowers are idle');
  expect(errors).toEqual([]);
});

// R7: the clock bar counts the day, pause stops game time, the dusk warning names the edges, zombies enter at night.
test('clock bar, pause, dusk warning and a night wave', async ({ page }) => {
  const errors: string[] = [];
  page.on('pageerror', (e) => errors.push(`pageerror: ${e.message}`));
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(`console: ${m.text()}`);
  });
  await page.goto('/?debug&seed=5');
  await page.waitForFunction(() => window.lp?.state !== undefined);
  await expect(page.locator('#clockbar .when')).toContainText('Day 1');
  await expect(page.locator('#clockbar .warn')).toBeHidden();

  // Pause with Space: the tick count stays put; building still works.
  await page.keyboard.press('Space');
  const t0 = await page.evaluate(() => window.lp!.state!.clock.tick);
  await page.waitForTimeout(400);
  expect(await page.evaluate(() => window.lp!.state!.clock.tick)).toBe(t0);
  await expect(page.locator('#clockbar button[data-speed="0"]')).toHaveClass(/on/);
  await page.click('#clockbar button[data-speed="3"]');
  await page.waitForTimeout(400);
  expect(await page.evaluate(() => window.lp!.state!.clock.tick)).toBeGreaterThan(t0);

  // Jump to the dusk warning (105 s): the banner names the edge(s) and a band marks them.
  await page.evaluate(() => {
    const { clock } = window.lp!.state!;
    window.lp!.step!(105 * 20 - clock.tick);
  });
  await expect(page.locator('#clockbar .warn')).toContainText(/night 1 comes from the (north|east|south|west)/);

  // Through nightfall: the banner switches to the night text and zombies are in the field.
  await page.evaluate(() => window.lp!.step!(25 * 20));
  await expect(page.locator('#clockbar .when')).toContainText('Night 1 of 10');
  const zombies = await page.evaluate(() => window.lp!.state!.waves.horde.count);
  expect(zombies).toBeGreaterThan(0);
  expect(errors).toEqual([]);
});

// R8: through night 1 the defences shoot (tracers drawn without errors), zombies damage the base, and by
// day the damage is repaired from stock.
test('night 1: towers shoot, zombies hit, the base repairs by day', async ({ page }) => {
  const errors: string[] = [];
  page.on('pageerror', (e) => errors.push(`pageerror: ${e.message}`));
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(`console: ${m.text()}`);
  });
  await page.goto('/?debug&seed=5');
  await page.waitForFunction(() => window.lp?.state !== undefined);
  const night = await page.evaluate(() => {
    const { world, clock } = window.lp!.state!;
    const hq = world.headquarters;
    window.lp!.state!.unlocks.dawn(2); // the Watchtower opens at dawn 2 (R13)
    world.place('watchtower', hq.cx + 5, hq.cy - 1);
    window.lp!.step!(clock.dayTicks + clock.nightTicks - 20 - clock.tick); // to the end of night 1
    return { kills: window.lp!.state!.combat.kills, hp: world.headquarters.hp };
  });
  expect(night.kills).toBeGreaterThan(0);
  // Let a few frames draw the shot effects, then damage the Headquarters and run into day 2.
  await page.waitForTimeout(300);
  const day = await page.evaluate(() => {
    const { world } = window.lp!.state!;
    const hq = world.headquarters;
    world.setHp(hq, hq.hp - 50);
    const hp0 = hq.hp;
    const wood0 = world.stock.wood;
    window.lp!.step!(40 + 10 * 20);
    return { healed: hq.hp > hp0, wood0, wood1: world.stock.wood };
  });
  expect(day.healed).toBe(true);
  expect(day.wood1).toBeLessThan(day.wood0 + 50); // paid something (production also adds wood)
  expect(errors).toEqual([]);
});

// R13: the lean start greys the locked buttons with their unlock, a locked pick says why, and a dawn opens its list with a banner.
test('locked buildings are greyed with their unlock and open at dawn', async ({ page }) => {
  const errors: string[] = [];
  page.on('pageerror', (e) => errors.push(`pageerror: ${e.message}`));
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(`console: ${m.text()}`);
  });
  await page.goto('/?debug&seed=5');
  await page.waitForFunction(() => window.lp?.state !== undefined);
  const label = (id: string) => page.locator(`[data-building="${id}"] small`);
  await expect(label('sawmill')).toContainText('wood');
  await expect(label('foragers_hut')).toContainText('wood');
  await expect(label('wall')).toHaveText('Dawn 1');
  await expect(label('scavenging_post')).toHaveText('Dawn 1');
  await expect(label('watchtower')).toHaveText('Dawn 2');
  await expect(label('storage_shed')).toHaveText('Dawn 3');

  // Picking a locked building says why and selects nothing.
  await page.click('[data-building="watchtower"]');
  await expect(page.locator('#buildmenu')).toContainText('Unlocks at dawn 2');
  expect(await page.evaluate(() => (window.lp!.game.scene.getScene('Game') as unknown as { selected: string | null }).selected)).toBeNull();

  // Through night 1 to dawn 1: the wall and the Scavenging post open, with a banner.
  await expect(page.locator('#clockbar .unlock')).toBeHidden();
  await page.evaluate(() => {
    window.lp!.state!.world.stock.wood = 400;
    const { clock } = window.lp!.state!;
    window.lp!.step!(clock.cycleTicks - clock.tick);
  });
  await expect(page.locator('#clockbar .unlock')).toContainText('Unlocked: Wooden wall, Scavenging post');
  await page.waitForTimeout(150);
  await expect(label('wall')).toContainText('wood');
  await expect(label('watchtower')).toHaveText('Dawn 2');
  await page.click('[data-building="wall"]');
  expect(await page.evaluate(() => (window.lp!.game.scene.getScene('Game') as unknown as { selected: string | null }).selected)).toBe('wall');
  expect(errors).toEqual([]);
});

// R14: the Research button appears with a Workshop, its panel starts research, the button shows progress.
test('Workshop shows the Research button; the panel starts and finishes a research', async ({ page }) => {
  const errors: string[] = [];
  page.on('pageerror', (e) => errors.push(`pageerror: ${e.message}`));
  await page.goto('/?debug');
  await page.waitForFunction(() => window.lp?.state !== undefined);
  const button = page.locator('[data-research="button"]');
  await expect(button).toBeHidden();
  await page.evaluate(() => {
    const { world, unlocks } = window.lp!.state!;
    unlocks.dawn(4);
    world.stock.scrap = 300;
    const hq = world.headquarters;
    world.place('workshop', hq.cx + 4, hq.cy);
  });
  await expect(button).toBeVisible();
  await button.click();
  const start = page.locator('[data-research="panel"] [data-item="spike_trap"] button');
  await expect(start).toBeVisible();
  await start.click();
  await expect(button).toContainText('Spike trap 0%');
  await page.evaluate(() => window.lp!.step!(20 * 30));
  await expect(button).toContainText('Spike trap 5');
  await page.evaluate(() => window.lp!.step!(20 * 30));
  await expect(page.locator('[data-research="panel"] [data-item="spike_trap"]')).toContainText('Researched');
  expect(await page.evaluate(() => window.lp!.state!.unlocks.has('spike_trap'))).toBe(true);
  expect(errors).toEqual([]);
});
