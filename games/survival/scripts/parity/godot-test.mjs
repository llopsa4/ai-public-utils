// npm run godot:test [-- <filter>] (GP2): the Godot port's checks, headless.
// 1. godot:check (the data and art copies are current); 2. the golden calls and traces exist (else godot:golden runs);
// 2b. the render fixtures exist (else scripts/parity/render-ref.ts and stores-ref.ts run); 3. dotnet build of godot/CampFire.sln; 4. godot/tests/RunTests.tscn in the Godot 4.6.3 Mono console build.
// The Godot executable: $GODOT_MONO, else the WinGet path in tools/releases/README.md *Godot .NET*.
import { spawnSync } from 'node:child_process';
import { existsSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
const filter = process.argv.slice(2);

function run(label, cmd, args, opts = {}) {
  const r = spawnSync(cmd, args, { cwd: ROOT, stdio: 'inherit', ...opts });
  if (r.error) throw new Error(`${label}: ${r.error.message}`);
  if (r.status !== 0) {
    console.error(`godot:test: ${label} failed (exit ${r.status})`);
    process.exit(r.status ?? 1);
  }
}

function godotExe() {
  if (process.env.GODOT_MONO) return process.env.GODOT_MONO;
  const dir = join(process.env.LOCALAPPDATA ?? '', 'Microsoft/WinGet/Packages/GodotEngine.GodotEngine.Mono_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.6.3-stable_mono_win64');
  const exe = join(dir, 'Godot_v4.6.3-stable_mono_win64_console.exe');
  if (!existsSync(exe)) throw new Error(`Godot 4.6.3 Mono not found at ${exe}; set GODOT_MONO`);
  return exe;
}

run('godot:check', process.execPath, ['scripts/parity/sync.mjs', '--check']);
if (!existsSync(join(ROOT, 'godot/tests/golden/index.json'))) {
  console.log('godot:test: no golden files yet, recording them (npm run godot:golden)');
  run('godot:golden', process.execPath, ['--import', 'tsx', 'scripts/parity/record.ts']);
}
if (!existsSync(join(ROOT, 'godot/tests/fixtures/render-iso.jsonl.gz')) || !existsSync(join(ROOT, 'godot/tests/fixtures/render-stores.txt'))) {
  console.log('godot:test: no render fixtures yet, writing them (npm run godot:fixtures)');
  run('godot:fixtures', process.execPath, ['--import', 'tsx', 'scripts/parity/render-ref.ts']);
  run('godot:fixtures', process.execPath, ['--import', 'tsx', 'scripts/parity/stores-ref.ts', 'godot/tests/fixtures/render-stores.txt']);
}
run('dotnet build', 'dotnet', ['build', 'godot/CampFire.sln', '-nologo', '-v', 'q', '-clp:ErrorsOnly']);
run('Godot', godotExe(), ['--headless', '--path', 'godot', 'res://tests/RunTests.tscn', '--', ...filter], { timeout: 30 * 60 * 1000 });
