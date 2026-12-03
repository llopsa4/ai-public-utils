import assert from 'node:assert/strict';
import { readdirSync, readFileSync, statSync } from 'node:fs';
import { join } from 'node:path';
import { test } from 'node:test';
import { TICK_HZ, TICK_MS } from '../src/config';

test('the sim tick is a fixed 20 Hz', () => {
  assert.equal(TICK_HZ, 20);
  assert.equal(TICK_MS, 50);
});

function tsFiles(dir: string): string[] {
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name);
    return statSync(path).isDirectory() ? tsFiles(path) : path.endsWith('.ts') ? [path] : [];
  });
}

test('src/sim never imports Phaser', () => {
  for (const file of tsFiles('src/sim')) {
    assert.doesNotMatch(readFileSync(file, 'utf8'), /from\s+['"]phaser['"]|require\(['"]phaser['"]\)/, file);
  }
});
