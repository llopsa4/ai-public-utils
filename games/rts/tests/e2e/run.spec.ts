import { expect, test } from '@playwright/test';

function watch(page: import('@playwright/test').Page): string[] {
  const errors: string[] = [];
  page.on('pageerror', (e) => errors.push(`pageerror: ${e.message}`));
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(`console: ${m.text()}`);
  });
  return errors;
}


type Page = import('@playwright/test').Page;

/** Remembers the finished run's clock so a restart can be told apart from it. */
async function markOld(page: Page): Promise<void> {
  await page.evaluate(() => {
    (window as unknown as { oldClock: unknown }).oldClock = window.lp!.state!.clock;
  });
}

/** A restart is a new Sim (new clock object), playing and only just begun (the clock runs at 1x at once). */
async function waitFresh(page: Page): Promise<void> {
  await page.waitForFunction(() => {
    const st = window.lp!.state!;
    return st.clock !== (window as unknown as { oldClock: unknown }).oldClock && st.run.outcome === 'playing' && st.clock.tick < 20 * 20;
  });
}

// R9: when the Headquarters falls the run is lost; the End screen shows, and Restart gives a fresh run.
test('losing: the Headquarters falls, the End screen shows and Restart starts a fresh run', async ({ page }) => {
  const errors = watch(page);
  await page.goto('/?debug&seed=5');
  await page.waitForFunction(() => window.lp?.state !== undefined);
  await page.evaluate(() => {
    const { combat } = window.lp!.state!;
    combat.hqDestroyed = true; // the Headquarters falls (combat.test.ts covers how it falls)
    window.lp!.step!(1);
  });
  expect(await page.evaluate(() => window.lp!.state!.run.outcome)).toBe('lost');
  await expect(page.locator('#endscreen')).toContainText('The Headquarters fell');
  await expect(page.locator('#endscreen')).toContainText('of 10 nights');

  // The sim no longer advances.
  const t = await page.evaluate(() => window.lp!.state!.clock.tick);
  await page.evaluate(() => window.lp!.step!(100));
  expect(await page.evaluate(() => window.lp!.state!.clock.tick)).toBe(t);

  await markOld(page);
  await page.click('#endscreen [data-restart]');
  await expect(page.locator('#endscreen')).toHaveCount(0);
  await waitFresh(page);
  expect(await page.evaluate(() => window.lp!.state!.world.buildings.length)).toBe(1);
  expect(await page.evaluate(() => window.lp!.state!.combat.hqDestroyed)).toBe(false);
  expect(errors).toEqual([]);
});

// R9: reaching the dawn after night 10 wins; R restarts. The clock jumps to the last tick of night 10
// (run.test.ts steps the whole run; a real run's difficulty is judged by playing).
test('winning: surviving night 10 shows the win screen and R restarts', async ({ page }) => {
  const errors = watch(page);
  await page.goto('/?debug&seed=5');
  await page.waitForFunction(() => window.lp?.state !== undefined);
  await page.evaluate(() => {
    const { clock } = window.lp!.state!;
    clock.tick = clock.data.nights * clock.cycleTicks - 1;
    window.lp!.step!(1);
  });
  expect(await page.evaluate(() => window.lp!.state!.run.outcome)).toBe('won');
  await expect(page.locator('#endscreen')).toContainText('The perimeter held');
  await expect(page.locator('#endscreen')).toContainText('all 10 nights');
  await markOld(page);
  await page.keyboard.press('r');
  await expect(page.locator('#endscreen')).toHaveCount(0);
  await waitFresh(page);
  expect(errors).toEqual([]);
});
