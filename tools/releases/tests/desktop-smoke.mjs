import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdtemp, readFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { _electron } from '../../../games/adventure/node_modules/playwright/index.mjs';

for (const argument of process.argv.slice(2)) {
  const release = resolve(argument);
  const manifest = JSON.parse(await readFile(join(release, 'manifest.json'), 'utf8'));
  const fresh = await mkdtemp(join(tmpdir(), 'game-library-desktop-'));
  try {
    execFileSync('tar.exe', ['-xf', join(release, 'win-x64.zip'), '-C', fresh]);
    for (const phase of ['write', 'read']) {
      const app = await _electron.launch({
        executablePath: join(fresh, manifest.executable),
        env: { ...process.env, LOCALAPPDATA: join(fresh, 'profile') }
      });
      try {
        const page = await app.firstWindow();
        await page.context().setOffline(true);
        const errors = [];
        page.on('pageerror', error => errors.push(error.message));
        await page.reload();
        await page.locator('canvas').first().waitFor({ state: 'attached', timeout: 30000 });
        assert.equal(page.url(), 'game://local/index.html');
        if (phase === 'write') await page.evaluate(() => localStorage.setItem('desktop-smoke', 'persisted'));
        else assert.equal(await page.evaluate(() => localStorage.getItem('desktop-smoke')), 'persisted');
        assert.deepEqual(errors, []);
      } finally {
        await app.close();
      }
    }
    console.log(`${manifest.id}: freshly extracted, offline canvas startup and storage across restarts passed.`);
  } finally {
    await rm(fresh, { recursive: true, force: true, maxRetries: 5, retryDelay: 500 });
  }
}
