import { createHash } from 'node:crypto';
import { createReadStream } from 'node:fs';
import { copyFile, cp, lstat, mkdir, readFile, stat, writeFile } from 'node:fs/promises';
import { dirname, resolve, join, relative, isAbsolute } from 'node:path';
import { fileURLToPath } from 'node:url';
import { execFileSync, spawnSync } from 'node:child_process';

const tools = fileURLToPath(new URL('.', import.meta.url));
const root = resolve(tools, '../..');
const [id, version, ...args] = process.argv.slice(2);
const prebuilt = args[0] === '--runtime';
const [runtimeInput, runtimeExe, runtimeCover] = prebuilt ? args.slice(1) : [];
const coverPath = prebuilt ? runtimeCover : args[0];
const catalog = JSON.parse(await readFile(join(tools, 'catalog.json'), 'utf8'));
const game = catalog.find(entry => entry.id === id);
if ((!game && id !== 'launcher') || !/^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$/.test(version) ||
    (prebuilt && (!game || !runtimeInput || !/^[A-Za-z0-9_-]+\.exe$/.test(runtimeExe))))
  throw new Error('Usage: node package.mjs <catalog ID or launcher> <version> [cover.png] or [--runtime <export folder> <executable> [cover.png]]');
// The launcher parses tags with System.Version, whose components are signed 32-bit integers.
const maxVersionComponent = 2_147_483_647;
if (version.split('.').some(component => Number(component) > maxVersionComponent))
  throw new Error(`Each version component must be at most ${maxVersionComponent}.`);

function run(command, args, cwd, windowsBatch = false) {
  const result = windowsBatch
    ? spawnSync('cmd.exe', ['/d', '/c', command, ...args], { cwd, stdio: 'inherit' })
    : spawnSync(command, args, { cwd, stdio: 'inherit' });
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error(`${command} exited with status ${result.status}`);
}

const release = join(tools, 'out', `${id}-v${version}`);
await mkdir(join(tools, 'out'), { recursive: true });
await mkdir(release);
let runtime;
let executable;
if (game && prebuilt) {
  runtime = resolve(runtimeInput);
  executable = runtimeExe;
  const nested = relative(runtime, release);
  if (!isAbsolute(nested) && !nested.startsWith('..'))
    throw new Error('Use a dedicated export folder outside the release output.');
} else if (game) {
  const project = join(root, 'games', game.folder);
  if (game.entry === 'dist') {
    if (id === 'the-rift') {
      run('node', ['scripts/kc-css.mjs'], project);
      run('node', ['node_modules/vite/bin/vite.js', 'build', '--logLevel', 'warn'], project);
    } else run('npm', ['run', 'build'], project, true);
  }
  const stage = join(release, 'app');
  await mkdir(stage);
  const gameStage = join(stage, 'game');
  if (game.entry === 'game') {
    const source = join(project, game.entry);
    const tracked = execFileSync('git', ['ls-files', '--cached', '--deduplicate', '-z', '--', '.'],
      { cwd: source, encoding: 'utf8' }).split('\0').filter(Boolean);
    if (!tracked.includes('index.html')) throw new Error('The static runtime needs a tracked index.html.');
    for (const file of tracked) {
      const input = join(source, file);
      if (!(await lstat(input)).isFile()) throw new Error(`The tracked runtime entry is not a regular file: ${file}`);
      const output = join(gameStage, file);
      await mkdir(dirname(output), { recursive: true });
      await copyFile(input, output);
    }
  } else {
    await cp(join(project, game.entry), gameStage, { recursive: true });
  }
  await cp(join(tools, 'electron.cjs'), join(stage, 'main.cjs'));
  await writeFile(join(stage, 'package.json'), JSON.stringify({
    name: id, version, productName: game.title, gameId: id, main: 'main.cjs'
  }));
  const { packager } = await import('@electron/packager');
  const electronVersion = JSON.parse(await readFile(join(tools, 'package.json'), 'utf8')).dependencies.electron;
  [runtime] = await packager({ dir: stage, out: join(release, 'runtime'), name: id, platform: 'win32',
    arch: 'x64', electronVersion, asar: true, prune: false });
  executable = `${id}.exe`;
} else {
  runtime = join(release, 'runtime');
  run('dotnet', ['publish', 'launcher', '-c', 'Release', '-r', 'win-x64', '--self-contained',
    '-p:PublishSingleFile=true', '-p:IncludeNativeLibrariesForSelfExtract=true',
    `-p:Version=${version}`, '-o', runtime], root);
  executable = 'GameLibrary.exe';
}
await stat(join(runtime, executable));
const zip = join(release, 'win-x64.zip');
run('tar.exe', ['-a', '-c', '-f', zip, '-C', runtime, '.'], root);
const hash = createHash('sha256');
for await (const chunk of createReadStream(zip)) hash.update(chunk);
await writeFile(join(release, 'manifest.json'), JSON.stringify({
  id, version, architecture: 'win-x64', executable,
  size: (await stat(zip)).size, sha256: hash.digest('hex')
}, null, 2) + '\n');
if (coverPath) await cp(resolve(coverPath), join(release, 'cover.png'));
console.log(release);
