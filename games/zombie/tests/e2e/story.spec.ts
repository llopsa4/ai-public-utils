import { expect, type Page, test } from '@playwright/test';

// Z100, H3: the story flow after Base 1 (DESIGN §18, §25, §28). Base 1's win talk, debrief and "why they go" lead into
// Mission 2; Base 2 keeps its wave checkpoint in the save (reload + Continue resumes there); Base 2's win leads
// through Ray's hut card into the hut, which a reload resumes. The sim is driven with dw.step.

const SAVE_KEY = 'deadwoods.save';

type Game = { scene: { isActive(key: string): boolean } };
type Saved = { stage: string; ammo: number; scrap: number; checkpoint: { waves?: { n: number } } | null } | null;

function watchErrors(page: Page): string[] {
  const errors: string[] = [];
  page.on('pageerror', (e) => errors.push(`pageerror: ${e.message}`));
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(`console: ${m.text()}`);
  });
  return errors;
}

const active = (page: Page, key: string) => page.evaluate((k) => (window as unknown as { dwGame: Game }).dwGame.scene.isActive(k), key);
const saved = (page: Page): Promise<Saved> => page.evaluate((key) => JSON.parse(localStorage.getItem(key) ?? 'null') as Saved, SAVE_KEY);

/** Seeds the slot (when given), opens the title and clicks Continue (the centre button) until a scene installs `dw`. */
async function continueFrom(page: Page, save?: object): Promise<void> {
  if (save) {
    await page.goto('/');
    await page.evaluate(([key, text]) => localStorage.setItem(key!, text!), [SAVE_KEY, JSON.stringify(save)]);
  }
  await page.goto('/?debug');
  const canvas = page.locator('canvas').first();
  await expect(canvas).toBeVisible();
  const box = (await canvas.boundingBox())!;
  for (let i = 0; i < 30 && !(await page.evaluate(() => typeof window.dw !== 'undefined')); i++) {
    await page.mouse.click(box.x + box.width / 2, box.y + box.height / 2);
    await page.waitForTimeout(500);
  }
  await page.waitForFunction(() => typeof window.dw !== 'undefined', null, { timeout: 15_000 });
}

/** Presses Enter until neither a dialogue nor the debrief is open (the debrief takes keys after a short guard). */
async function closeOverlays(page: Page): Promise<void> {
  for (let i = 0; i < 120; i++) {
    if (!(await active(page, 'Dialogue')) && !(await active(page, 'Debrief'))) return;
    await page.keyboard.press('Enter');
    await page.waitForTimeout(250);
  }
  throw new Error('an overlay would not close');
}

/** Steps Base 2 until wave `n` (0-based) is being prepared for, felling each raider as it comes. */
async function beatWavesTo(page: Page, n: number): Promise<void> {
  for (let guard = 0; guard < 400; guard++) {
    const w = await page.evaluate(() => {
      const s = window.dw!.state as unknown as { status: string; waves: { n: number; stage: string }; enemies: { kind: string; hp: number }[] };
      for (const e of s.enemies) if (e.kind === 'human') e.hp = 0;
      window.dw!.step(50);
      return { n: s.waves.n, stage: s.waves.stage, status: s.status };
    });
    if (w.status !== 'playing' || (w.n >= n && w.stage === 'prep')) return;
  }
  throw new Error(`could not reach wave ${n + 1}`);
}

const base = { version: 3, food: 0, cassGun: true, checkpoint: null, start: null };
/** The map size of the scene `dw` is driving. */
const mapSize = (page: Page) => page.evaluate(() => (window.dw?.state as { grid?: { size: number } } | undefined)?.grid?.size ?? 0);

test('Base 1 won: the talk, the debrief and "why they go", then Mission 2 with the stock left', async ({ page }) => {
  test.setTimeout(120_000);
  const errors = watchErrors(page);
  await continueFrom(page, { ...base, stage: 'base1', scrap: 4, ammo: 5 });
  await page.evaluate(() => {
    const s = window.dw!.state as unknown as { status: string; events: { tick: number; kind: string }[]; tick: number };
    s.status = 'success'; // the herd is beaten
    s.events.push({ tick: s.tick, kind: 'win' });
    window.dw!.step(1);
  });
  await page.waitForFunction(() => (window as unknown as { dwGame: Game }).dwGame.scene.isActive('Dialogue'), null, { timeout: 15_000 });
  expect(await saved(page)).toMatchObject({ stage: 'mission2', scrap: 4, ammo: 5 }); // saved at the win
  await closeOverlays(page);
  await page.waitForFunction(() => (window.dw?.state as { mission?: string } | undefined)?.mission === 'm02', null, { timeout: 15_000 });
  expect(await active(page, 'Mission')).toBe(true);
  expect(await page.evaluate(() => window.dw!.state.ammo)).toBeGreaterThanOrEqual(5);
  expect(errors).toEqual([]);
});

test('Base 2: the wave checkpoint survives a reload; the win goes through the hut card into the hut, which a reload resumes', async ({ page }) => {
  test.setTimeout(180_000);
  const errors = watchErrors(page);
  const start = [{ id: 'tinkerer', x: 40, y: 40, facing: [0, 1] }];
  await continueFrom(page, { ...base, stage: 'base2', scrap: 21, ammo: 13, start });
  expect(await active(page, 'Base')).toBe(true);
  expect(await page.evaluate(() => (window.dw!.state as unknown as { scrap: number }).scrap)).toBe(21);
  const theo = await page.evaluate(() => (window.dw!.state.survivors as { id: string; x: number; y: number }[]).find((u) => u.id === 'tinkerer'));
  expect([theo!.x, theo!.y]).toEqual([40, 40]); // Mission 2's end tile

  await beatWavesTo(page, 1);
  await expect.poll(async () => (await saved(page))?.checkpoint?.waves?.n).toBe(1);

  // Reload and Continue: back before wave 2
  await continueFrom(page);
  expect(await page.evaluate(() => (window.dw!.state as unknown as { waves: { n: number; stage: string } }).waves)).toMatchObject({ n: 1, stage: 'prep' });

  await beatWavesTo(page, 3);
  expect(await page.evaluate(() => window.dw!.state.status)).toBe('success');
  await page.waitForFunction(() => (window as unknown as { dwGame: Game }).dwGame.scene.isActive('Dialogue'), null, { timeout: 15_000 });
  expect(await saved(page)).toMatchObject({ version: 3, stage: 'hut', scrap: 21, ammo: 13, checkpoint: null });
  await closeOverlays(page);

  // Ray's hut card, then the hut: the 128 x 128 camp map with the five named (DESIGN §28)
  await page.waitForFunction(() => (window.dw?.state as { grid?: { size: number } } | undefined)?.grid?.size === 128, null, { timeout: 15_000 });
  expect(await active(page, 'Base')).toBe(true);
  const hut = () => page.evaluate(() => ({ who: (window.dw!.state.survivors as { id: string }[]).map((u) => u.id), ammo: window.dw!.state.ammo, enemies: (window.dw!.state.enemies as unknown[]).length }));
  expect(await hut()).toEqual({ who: ['fighter', 'scout', 'hunter', 'archer', 'tinkerer'], ammo: 13, enemies: 0 });
  await page.waitForTimeout(3500); // the card and the fade-in
  await page.evaluate(() => window.dw!.step(100));
  expect(await page.evaluate(() => window.dw!.state.status)).toBe('playing');

  // Reload and Continue: back in the hut
  await continueFrom(page);
  expect(await mapSize(page)).toBe(128);
  expect(await saved(page)).toMatchObject({ stage: 'hut', scrap: 21, ammo: 13 });
  expect(errors).toEqual([]);
});

test('the hut saves at dawn; save and quit resumes once, exactly; a loss retries from this morning', async ({ page }) => {
  test.setTimeout(180_000);
  const errors = watchErrors(page);
  const tick = () => page.evaluate(() => (window.dw!.state as unknown as { tick: number }).tick);
  const ticks = () =>
    page.evaluate((key) => {
      const c = JSON.parse(localStorage.getItem(key) ?? 'null') as { checkpoint: { tick: number } | null; resume: { tick: number } | null };
      return { dawn: c.checkpoint?.tick ?? null, resume: c.resume?.tick ?? null };
    }, SAVE_KEY);
  await continueFrom(page, { ...base, stage: 'hut', scrap: 21, ammo: 13 });
  expect(await ticks()).toEqual({ dawn: 0, resume: null }); // the day 16 morning is the first retry point
  await page.waitForTimeout(3500); // the card and the fade-in
  await page.evaluate(() => window.dw!.step(6300));
  expect(await ticks()).toEqual({ dawn: 6000, resume: null });

  // Esc, "Save and quit" (the last button of the pause menu), Enter
  await page.keyboard.press('Escape');
  await page.waitForTimeout(400);
  const box = (await page.locator('canvas').first().boundingBox())!;
  const height = await page.evaluate(() => (window as unknown as { dwGame: { scale: { height: number } } }).dwGame.scale.height);
  await page.mouse.click(box.x + box.width / 2, box.y + (590 / height) * box.height);
  await page.waitForTimeout(400);
  await page.keyboard.press('Enter');
  await page.waitForFunction(() => (window as unknown as { dwGame: Game }).dwGame.scene.isActive('Menu'), null, { timeout: 15_000 });
  const quit = await ticks();
  expect(quit.dawn).toBe(6000);
  expect(quit.resume).toBeGreaterThanOrEqual(6300);

  // Continue: exactly there, and the one-time state is spent
  await continueFrom(page);
  expect(await tick()).toBeGreaterThanOrEqual(quit.resume!);
  expect(await ticks()).toEqual({ dawn: 6000, resume: null });
  // A reload without quitting is back at the morning
  await continueFrom(page);
  expect(await tick()).toBeLessThan(6300);
  expect(await tick()).toBeGreaterThanOrEqual(6000);

  await page.waitForTimeout(1500);
  await page.evaluate(() => {
    window.dw!.step(500);
    (window.dw!.state as unknown as { status: string }).status = 'failed';
  });
  // the loss screen ignores keys at first; the scene counts that in its own frame time, slow on this map when headless
  await page.waitForFunction(() => (window as unknown as { dwGame: { scene: { getScene(key: string): { endedAt: number } } } }).dwGame.scene.getScene('Base').endedAt > 700, null, { timeout: 60_000 });
  await page.keyboard.press('Enter');
  await page.waitForFunction(() => (window.dw?.state as { status?: string } | undefined)?.status === 'playing', null, { timeout: 15_000 });
  expect(await tick()).toBeLessThan(6300);
  expect(await tick()).toBeGreaterThanOrEqual(6000);
  expect(errors).toEqual([]);
});

test('the hut runs to the dawn after night 23, saves it, and ends on "To be continued" back at the menu', async ({ page }) => {
  test.setTimeout(600_000);
  const errors = watchErrors(page);
  await continueFrom(page, { ...base, stage: 'hut', scrap: 21, ammo: 13 });
  await page.waitForTimeout(3500); // the card and the fade-in
  const dawnAfterNight23 = 8 * 6000; // day 16 starts at tick 0; day 24 starts 8 days in (DESIGN §28 *Build order*)
  // a debug jump to late on night 23 (PLAN H15): an unattended camp would not live eight days
  // the jump lands past day 23's event time: that day's event is marked as done so it does not open (H18)
  await page.evaluate((t) => {
    window.dw!.state.tick = t;
    Object.assign((window.dw!.state as unknown as { incidents: object }).incidents, { day: 23, fired: true });
  }, dawnAfterNight23 - 600);
  await page.evaluate(() => window.dw!.step(599));
  expect(await page.evaluate(() => (window.dw!.state as { status?: string }).status)).toBe('playing');
  expect(await page.evaluate(() => window.dw!.state.tick)).toBe(dawnAfterNight23 - 1);
  expect(await active(page, 'Base')).toBe(true);
  await page.evaluate(() => window.dw!.step(1));
  await page.waitForFunction(() => (window as unknown as { dwGame: Game }).dwGame.scene.isActive('Menu'), null, { timeout: 30_000 });
  expect(await saved(page)).toMatchObject({ stage: 'hut', checkpoint: { tick: dawnAfterNight23 } }); // the dawn after night 23 is kept
  expect(errors).toEqual([]);
});
