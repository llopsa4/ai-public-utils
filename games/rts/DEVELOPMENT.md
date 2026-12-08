# Last Perimeter development

How to run, test and extend the game. Fixed technical shape and task units: [PLAN.md](PLAN.md).
Needs Node >= 22.12. Project set up by PLAN unit R1 (2026-12-03); folders not yet created describe the target.

## Commands

| Command | What it does |
|---|---|
| `npm install` | install dependencies (once) |
| `npm run dev` | dev server at http://127.0.0.1:5176/ (add `?debug` for the `window.lp` hook; `?bench` for the horde benchmark: it measures 100/500/1,000/2,500 zombies on load, keys 1–4 pick a count, R reruns, WASD and wheel move the camera) |
| in the game | WASD / edge / middle-drag pan, wheel zoom, 1–5 pick a building, Space pause, − and + slower/faster, `?debug&seed=N` fixes the wave RNG; the End screen (run won or lost) has Restart (button or R) |
| `npm run typecheck` | `tsc --noEmit` |
| `npm test` | unit tests (`tests/**/*.test.ts`, Node's test runner via tsx) |
| `npm run build` | Vite build into `dist/` (git-ignored) |
| `npm run publish` | build, then write `index.html` and `build/` here, which GitHub Pages serves (commit them only when the user asks) |
| `npm run e2e` | Playwright tests on their own dev server (port 5186); see [TESTING.md](TESTING.md) |

Run `npm run typecheck && npm test` before finishing a task.

## Layout

- `src/sim/`: game rules, pure TypeScript, **no Phaser import**. Fixed 20 Hz tick, seeded RNG. Hordes
  live in typed arrays (structure of arrays), moved by shared flow fields and a spatial hash.
- `src/data/`: every number and every content definition (buildings, resources, zombies, waves,
  clock, figures, maps). Typed and validated at load.
- `src/render/`: pure maths (camera, figure poses, LOD) and Phaser drawing helpers. Drawing
  interpolates between sim ticks.
- `src/scenes/`: Phaser scenes. They draw the sim state and send the player's orders; they never hold
  game rules.
- `scripts/`: `publish.mjs` (and later art tooling).
- `tests/`: unit tests (`*.test.ts`) and Playwright specs (`e2e/*.spec.ts`).

## Conventions

- Size a building sprite to its ground footprint width, preserve its aspect ratio, and align its
  bottom centre to the middle of the footprint's south edge. Use grid coordinates for placement,
  picking and pathfinding. Terrain and figures use the overhead view (DESIGN §1).
- **Art loads from the manifest:** `render/art.ts` loads every `art/manifest.json` image that is not a
  `placeholder` (texture key = manifest key). To show new art, install the file, set its status, and draw it
  from that key; an image whose key is missing falls back to the grey stand-in only where the code keeps one.
  Zombie parts are drawn far smaller than their art, so keep them power-of-two or let `prepareArt` pad them
  (WebGL 1 mipmaps only power-of-two textures).
- **No allocation in hot loops** (sim tick, figure update); reuse typed arrays and pooled sprites.
- **Content is data:** adding a building means a `buildings.json` entry, its stand-in and only the
  code its new behaviour needs.
- **Diagnostics:** `?debug` and `?bench` show FPS, frame time, sim time and entity counts.
