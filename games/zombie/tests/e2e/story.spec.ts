import { expect, type Page, test } from '@playwright/test';

// Z100: the story flow after Base 1 (DESIGN §18, §25). Base 1's win talk, debrief and "why they go" lead into
// Mission 2; Base 2 keeps its wave checkpoint in the save (reload + Continue resumes there); Base 2's win leads
// through Ray's hut card to the end page, whose Replay Base 2 starts Base 2 again. The sim is driven with dw.step.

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

const base = { version: 2, food: 0, cassGun: true, checkpoint: null, start: null };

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

test('an old "Base 1 held" save continues into Mission 2', async ({ page }) => {
  const errors = watchErrors(page);
  await continueFrom(page, { ...base, stage: 'done', scrap: 2, ammo: 0 });
  await page.waitForFunction(() => (window.dw?.state as { mission?: string } | undefined)?.mission === 'm02', null, { timeout: 15_000 });
  expect(await page.evaluate(() => window.dw!.state.ammo)).toBeGreaterThanOrEqual(3); // at least 3 rounds
  expect(errors).toEqual([]);
});

test('Base 2: the wave checkpoint survives a reload; the win goes through the hut card to the end page and Replay', async ({ page }) => {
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
  expect(await saved(page)).toMatchObject({ stage: 'end', scrap: 21, ammo: 13, checkpoint: null });
  await closeOverlays(page);
  await page.waitForFunction(() => (window as unknown as { dwGame: Game }).dwGame.scene.isActive('Menu'), null, { timeout: 15_000 });

  // The end page: Enter is Replay Base 2, from the same stock and with no checkpoint
  await page.waitForTimeout(2500); // the hut card
  await page.evaluate(() => delete (window as unknown as { dw?: unknown }).dw);
  await page.keyboard.press('Enter');
  await page.waitForFunction(() => typeof window.dw !== 'undefined', null, { timeout: 15_000 });
  expect(await active(page, 'Base')).toBe(true);
  expect(await saved(page)).toMatchObject({ stage: 'base2', scrap: 21, ammo: 13, checkpoint: null });
  expect(await page.evaluate(() => (window.dw!.state as unknown as { waves: { n: number } }).waves.n)).toBe(0);
  expect(errors).toEqual([]);
});
