import assert from 'node:assert/strict';
import { readFile, writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { chromium } from '../../../../../rts/node_modules/playwright/index.mjs';

const output = new URL('../', import.meta.url);
const boardUrl = process.env.TURTLE_PREVIEW_URL ?? 'http://127.0.0.1:5177/?seed=1';
const png = async (name) => (await readFile(new URL(name, output))).toString('base64');
const art = { cog: await png('cog.png'), strike: await png('mallet-strike.png') };
const browser = await chromium.launch({ channel: 'msedge' });
const page = await browser.newPage({ viewport: { width: 1920, height: 1080 }, deviceScaleFactor: 1 });
const pageErrors = [];
page.on('pageerror', (error) => pageErrors.push(error.message));

try {
  // Preview-only instrumentation. Nothing under src is modified.
  await page.route(/\/main\.ts(?:\?.*)?$/, async (route) => {
    const response = await route.fetch();
    const source = await response.text();
    assert(source.includes('new Phaser.Game('));
    const body = source.replace('new Phaser.Game(', 'window.previewGame = new Phaser.Game(')
      .replace('type: Phaser.AUTO', 'type: Phaser.CANVAS');
    await route.fulfill({ contentType: 'application/javascript', body });
  });
  await page.goto(boardUrl);
  await page.waitForFunction(() => window.previewGame?.scene.getScene('Mission')?.views?.views?.has('cog'));
  assert.deepEqual(await page.locator('canvas').boundingBox(), { x: 0, y: 0, width: 1920, height: 1080 });

  const setup = await page.evaluate(async ({ cog, strike }) => {
    const scene = window.previewGame.scene.getScene('Mission');
    const { TILE_SIZE, tileCentre } = await import('/render/board.ts');
    const { moveOptions } = await import('/sim/turn.ts');
    const loadTexture = async (key, data, frameOffset = 0) => {
      const image = new Image();
      image.src = 'data:image/png;base64,' + data;
      await image.decode();
      const texture = scene.textures.createCanvas(key, 160, 160);
      texture.context.drawImage(image, frameOffset, 0, 160, 160, 0, 0, 160, 160);
      texture.refresh();
    };
    await loadTexture('a1-cog', cog);
    await loadTexture('a1-impact', strike, 160);

    const unit = scene.state.units.find(({ id }) => id === 'cog');
    const view = scene.views.views.get(unit.id);
    const [body, label] = view.container.list;
    body.setVisible(false);
    label.setVisible(false);
    const sprite = scene.add.image(0, 0, 'a1-cog').setDisplaySize(80, 80);
    view.container.addAt(sprite, 0);

    const grid = scene.state.grid;
    const copies = [[4, 2, 45], [7, 3, 90], [12, 2, 180], [12, 6, 225]].map(([x, y, angle]) => {
      if (!['floor', 'pump'].includes(grid.tiles[y][x])) throw Error('Expected an open copy tile');
      if (scene.state.units.some((other) => other.x === x && other.y === y)) throw Error('Copy tile is occupied');
      const point = tileCentre(grid, x, y);
      return scene.add.image(point.x, point.y, 'a1-cog').setDisplaySize(80, 80).setAngle(angle).setDepth(3);
    });

    const dashes = Array.from(moveOptions(scene.state, unit.id)).filter(([, option]) => option.cost === 2);
    const destination = dashes.find(([point]) => point === '4,4') ?? dashes[0];
    const [x, y] = destination[0].split(',').map(Number);
    const start = tileCentre(grid, unit.x, unit.y);
    const dash = tileCentre(grid, x, y);
    window.a1 = { scene, unit, view, sprite, copies, tileCentre };
    return { start, dash, tileSize: TILE_SIZE, spriteSize: sprite.displayWidth };
  }, art);
  assert.equal(setup.tileSize, 64);
  assert.equal(setup.spriteSize, 80);

  await page.mouse.click(setup.start.x, setup.start.y);
  await page.mouse.move(setup.dash.x, setup.dash.y);
  assert.equal(await page.evaluate(() => {
    const { scene } = window.a1;
    return scene.selectedId === 'cog' && scene.mode === 'move' && scene.overlay.labels.some((label) => label.text === 'DASH');
  }), true, 'Expected Cog selected and an actual hover dash path');
  const movement = await page.screenshot();

  const melee = await page.evaluate(() => {
    const { scene, unit, view, sprite, copies, tileCentre } = window.a1;
    copies.forEach((copy) => copy.destroy());
    const grid = scene.state.grid;
    const blade = scene.state.units.find(({ id }) => id === 'blade-a2');
    Object.assign(unit, { x: blade.x - 1, y: blade.y });
    const position = tileCentre(grid, unit.x, unit.y);
    const target = tileCentre(grid, blade.x, blade.y);
    view.container.setPosition(position.x, position.y);
    sprite.setAngle(90);
    scene.command({ type: 'mode', mode: 'melee' });
    scene.add.image(target.x, target.y, 'a1-impact').setDisplaySize(80, 80).setAngle(90).setDepth(4);
    return {
      target,
      chances: scene.overlay.labels.map((label) => label.text),
      clip: { x: position.x - 48, y: position.y - 62, width: 162, height: 114 },
    };
  });
  assert(melee.chances.includes('70%'), 'Expected the B3 blade hit preview');
  await page.mouse.move(melee.target.x, melee.target.y);
  const attack = await page.screenshot({ clip: melee.clip });
  const preview = await page.evaluate(async ({ movement, attack, clip }) => {
    const decode = async (data) => {
      const image = new Image();
      image.src = 'data:image/png;base64,' + data;
      await image.decode();
      return image;
    };
    const [board, strike] = await Promise.all([decode(movement), decode(attack)]);
    const canvas = document.createElement('canvas');
    canvas.width = board.width;
    canvas.height = board.height;
    const ctx = canvas.getContext('2d');
    ctx.drawImage(board, 0, 0);
    ctx.font = '20px system-ui, sans-serif';
    ctx.fillStyle = '#e8e8e0';
    ctx.fillText('Melee preview · impact frame', 1500, 650);
    ctx.drawImage(strike, 1500, 664);
    const full = canvas.toDataURL('image/png').split(',')[1];
    canvas.width = clip.width * 2;
    canvas.height = clip.height * 2;
    ctx.imageSmoothingEnabled = false;
    ctx.drawImage(strike, 0, 0, canvas.width, canvas.height);
    return { full, detail: canvas.toDataURL('image/png').split(',')[1] };
  }, { movement: movement.toString('base64'), attack: attack.toString('base64'), clip: melee.clip });
  assert.deepEqual(pageErrors, []);
  await writeFile(fileURLToPath(new URL('preview.png', output)), Buffer.from(preview.full, 'base64'));
  await writeFile(fileURLToPath(new URL('preview-2x.png', output)), Buffer.from(preview.detail, 'base64'));
  console.log('Verified 1920 × 1080 canvas, 64 px tiles, 80 px sprites, dash hover and 70% melee preview.');
} finally {
  await browser.close();
}
