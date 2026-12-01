# Dead Woods development

How to run, test and extend the game. Fixed technical shape and task units: [PLAN.md](PLAN.md).
Needs Node >= 22.12.

## Commands

| Command | What it does |
|---|---|
| `npm install` | install dependencies (once) |
| `npm run dev` | dev server at http://127.0.0.1:5175/ (add `?debug` for the `window.dw` hook) |
| `npm run typecheck` | `tsc --noEmit` |
| `npm test` | unit tests (`tests/**/*.test.ts`, Node's test runner via tsx) |
| `npm run build` | Vite build into `dist/` (git-ignored) |
| `npm run publish` | build, then write `index.html` and `build/` here, which GitHub Pages serves (commit them only when the user asks) |
| `npm run e2e` | Playwright smoke test on its own dev server (port 5185); see [TESTING.md](TESTING.md) |
| `npm run art:standins` | writes a grey numbered stand-in for every figure frame still missing in `art/frames/`, (and every UI item in the manifest `ui`) then rebuilds `art/atlas/` (never overwrites real art) |
| `npm run art:pack -- <batch>` | validates `art/inbox/<batch>/` (git-ignored, local only), installs it into `art/frames/` (a `ui/` folder inside the batch holds UI items, an `env/` folder the environment kit: `<key>.png` at the key's 2x source size, installed as `art/frames/env/<key>.png`), rebuilds the atlases incl. `ui`; any bad file fails the whole batch with its name; palette checked against `art/palette.json` once Codex delivers it |

Both art commands rewrite shared files (`art/frames/standins.json`, `art/atlas/*`). They stop with exit code 2 while the other agent's *Working on* (handoff file) names the manifest, the stand-in list or the atlases, when the line claims them or says it is installing, packing or rebuilding them (and does not say "no claims held", "released" or "done"). Write such claims as `Claimed: <files>`. Claude is detected by `CLAUDECODE`; anyone else is checked against Claude's claims. Claim these files in your own handoff while you run them; `--force` only for a claim confirmed stale.

Run `npm run typecheck && npm test` before finishing a task.

## Layout

- `src/sim/`: game rules, pure TypeScript, **no Phaser import** (`rng`, `grid`, `path` A*, `campaign`, `base`, `mission`, `traps`, `dialogue`, `options`, and more).
- `src/render/`: `iso.ts` (tile ↔ world projection) and `camera.ts` (pan / zoom maths), both pure and
  unit-tested; `placeholders.ts` draws a grey texture for every manifest key that has a
  `placeholder` block. Figures (survivors, zombies): `figure.ts` (pure, tested: facing, which anim and
  frame from the sim state, zombie variant; rates in `data/anims.json`), `atlas.ts` (loads
  `art/atlas/*` in Boot, nearest-neighbour filter) and `units.ts` (`UnitSprite`, used by Mission,
  Intro and Base; a figure without an atlas, such as the human guard, stays a grey capsule).
  `cues.ts` is the pure side of the text-size and shape-cue options (scale factor, `!`/`?` choice, dash
  styles per noise kind, hunger words, action-bar and squad-panel sizes); `scenes/uiScale.ts` applies it to Phaser text
  (`ui(px)`, `scaleText`): write every HUD length as a 100% length and scale it, never as a fixed pixel size.
- `src/audio/`: all sound, made in code with WebAudio (no sound files). `events.ts` (pure, tested: what
  the sim changed → sound events, `SoundId`, reach per sound), `space.ts` (pure, tested: pan and fade from
  the camera centre, the `Throttle` that keeps a crowd of zombies from machine-gunning one sound), `sfx.ts`
  (one recipe per `SoundId` plus its `LEVEL`; add a sound to `SoundId`, `REACH`, `RECIPES` and `LEVEL`) and
  `engine.ts` (the one `audio` instance: starts on the first click or key, master / effects / ambience buses
  from the options; `audio.play(id, { gain, pan, variant })`, `audio.ui()`). Scenes never build audio nodes:
  `scenes/feelFx.ts` feeds each frame's sim state to `soundEvents` and places the result. Phaser's own sound
  manager is off (`noAudio` in `main.ts`).
- `src/scenes/`: `Boot.ts` (loads atlases, makes placeholder textures, starts Menu), `Menu.ts` (title,
  Continue, New Game), `Intro.ts`, `Mission.ts`, `Base.ts` and their HUD, action bar and dialogue scenes. Scenes draw and send orders; they never hold game rules.
  `input.ts` is the one input and camera controller (`ViewInput`) the three play scenes share: pan keys
  (live key map), edge scroll, wheel zoom, click-or-box-select gesture; scenes pass it hooks.
  Keys are rebindable: `data/keys.json` lists every action with its default key, `sim/keymap.ts` (pure) binds,
  refuses conflicts and resolves them, `sim/options.ts` stores the overrides (`liveKeys()`, `rebindKey`, `resetKeys`) and
  `scenes/actionKeys.ts` turns a key press into an action (`bindActionKeys`) and fills `{action}` placeholders in help and
  hint texts (`fillHelp`). Never write a literal key letter in a scene or in `data/*.json` text: use `{action}`.
  Hit feedback: `render/fx.ts` (pure) compares the sim with the last frame (`observe`) and returns events (white
  flash on a figure that lost hit points, shake on a shot or a hit survivor, text pops for a crate's loot, a silent
  kill and the last bullet, alerts for an attacked survivor, fixed opening or barricade) and places off-screen
  alert arrows on the free screen edge (`edgeArrow`); `scenes/feelFx.ts` (`Feel`) is what each play scene calls once a
  frame after its sync (it also owns the jump key and the herd's arrival flash and pan), and `scenes/Feel.ts` is the
  overlay that draws the arrows and the flash from the registry (`fx_alerts`, `fx_flash`).
  Speed: `sim/path.ts` `findPath` uses a binary heap and reused typed arrays, and refuses a goal in another open
  area at once from an area map cached per grid (rebuilt when any tile changes); `scenes/ground.ts` `bakeGround`
  draws a scene's whole ground once into render textures of at most 1024 × 1024 (`render/pieces.ts`; pieces lost in
  the mist are not made, H3), so the hut's 128 × 128 map stays inside any GPU limit (do not add per-tile ground
  images back).
- `src/data/hut.json` (Ray's hut, 128 × 128): its `map`, `roof`, `frontDoor` and `clearing` are written by
  `node scripts/hut-map.mjs` (deterministic; every other key in the file is kept). `w` in a map row is water
  (`WATER`: blocks walking, not sight).
- `src/sim/clock.ts` (pure, numbers in `src/data/clock.json`): the hut's day clock, read from the sim tick: day
  number, phase, `turnAt` (the tick dawn or dusk falls), darkness for the tint and temperature in °C. Speed only
  changes how many ticks a frame runs (`frameTicks`, used by every base); only a `BaseKind` with `clock` has speeds.
- `src/sim/stock.ts` (pure): the hut's five resources. Food, scrap and ammo stay in the Base state's own fields; wood,
  medicine, caps and the morning's amounts are `state.stock`. Change them with `gain` (stops at the cap) and `spend`.
  Start stock, caps and starting morale are in `hut.json`; a `BaseKind` with `topBar` shows its own counters.
- `src/sim/town.ts` (pure, numbers in `src/data/town.json`): the hut's townsfolk, `state.town`. Each has a home, a job
  and a task; `stepTown` (run by `stepHut`) sends them to work when the day starts and home when dusk begins (a
  per-id stagger), and to the nearest free shelter tile when they see a zombie. Day 16's four, their stand-in jobs and
  the shelter tiles are in `hut.json` (`townsfolk`, `shelters`; defaults in `scripts/hut-map.mjs`). Drawn by
  `render/townsfolk.ts`: the `townsfolk` key with a tint per person.
- `src/sim/leads.ts` (pure, numbers in `src/data/leads.json`): the named survivors' camp leads, `state.camp.leads`
  (survivor id to a building id or `builders`). Read a bonus with `leadBonus`, which is null while the lead is out of
  camp or down. `sim/people.ts` makes the People panel's rows.
- `src/sim/build.ts` (pure, types in `src/data/buildings.json`): the hut's buildings, `state.camp`. `placeSite`
  reserves the cost; builders (`setBuilders`) work the oldest site or upgrade; `setWorkers`, `startUpgrade`,
  `demolish`; `stepBuild` (run by `stepHut` before `stepTown`) gives each townsperson today's `job` spot from their
  `post` and a home in housing. A finished solid building turns its tiles to `WALL`; a wall (`hp` in the data) turns
  them to `COVER` and adds a Base barricade, so zombies chew it. On screen: `scenes/hutBuild.ts`
  (buildings, sites, the placement ghost and the model in the registry) and the `BuildMenu` scene (menu, builders,
  building panel; commands back as `dw-build`). Stand-in keys `bld_<type>`.
- `src/sim/produce.ts` (pure, rates in `buildings.json`: `makes`, `uses`, `everySec`, `fells`, `caps`): what
  finished, staffed buildings make; `stepProduce` (run by `stepHut` after `stepBuild`) adds each worker at their spot
  (half while hungry, `workRate` in `town.ts`), sets the caps from the storehouses, fells the tree nearest the camp's
  middle (`camp.felled`, the scene takes the sprite away) and grows `camp.area`. Arrows are `state.arrows`.
- `src/sim/upkeep.ts` (pure, numbers in `src/data/upkeep.json`): meals at dawn and dusk (`serveMeal`, cookhouse
  `cookFor`), hunger (`missed` on each townsperson and in `state.upkeep.named`), and the night's wood (`heatNight`:
  homes, then fire pits; `cold` flags). `upkeep.last` is the report the scene shows as a note.
- `src/sim/morale.ts` (pure, numbers in `src/data/morale.json`): the morale meter (`state.morale`, `addMorale`; 0 sets
  `status` failed, `lostToMorale`), `afterMeal` and `atDawn` (cold, lit pits, sickness, deaths, leaving), the sick
  (`sick` and `bed` on each townsperson; `stepCare` gives the staffed infirmaries' `beds`), and `removePerson`.
  `care.last` joins the meal note; `care.morning` is the top bar's trend. `workRate(p, morale)` in `town.ts` folds in
  sickness, hunger and low morale.
- `src/sim/guide.ts` (pure, lines in `src/data/guide.json`): the hut's guided objective line, its Help *This scene*
  paragraph and the marked tent site; `state.guide` counts the steps behind and is saved.
- `src/sim/defense.ts` (pure, numbers in `src/data/defense.json`): the hut's threats and defense, `state.defense`.
  `stepDefense` (run by `stepHut` after `stepTown`) repairs chewed walls (back to sites), shuts gates at dusk, marks
  and posts the guards (`camp.guards`, `setGuards` in `build.ts`, and watchtower workers), spawns roamers (`r…`) and
  the wave-night herd (`h<night>-…`, marched and chewing as in `base.ts`), lets zombies bite townsfolk outdoors,
  fires guards' pooled arrows (`state.arrows`), marks the named at 0 HP badly wounded (`state.downOk` keeps them from
  failing the scene) and sets the loss. `dawnDefense` gathers arrows back, heals townsfolk and tends the wounded.
- Hut saves and difficulty (H12): `campaign.checkpoint` is the latest dawn (day 16's first tick before that),
  `campaign.resume` the save-and-quit state, spent when Continue reads it; `restoreHut` (`hut.ts`) validates both,
  so a new `HutState` field needs no work there but breaks older saves. Hut multipliers are `hut` in
  `src/data/difficulty.json`, read live from `state.difficulty` (the Base scene copies it from Options each frame).
- `src/data/*.json`: numbers and content. `art/manifest.json`: every sprite key.
- `src/index.html` is the source page; `index.html` + `build/` at the game root are the published
  output written by `scripts/publish.mjs`. `dist/` and `node_modules/` are git-ignored.

## Conventions

- Fixed simulation tick of 10 per second, seeded RNG, plain-object JSON-serialisable state.
  Rendering reads state and never mutates it.
- Map: tile (x, y) → world pixels with `tileToWorld(x, y, size)`; tiles are 64 × 32 diamonds;
  upright sprites are depth-sorted by the world y of their anchor.
- Camera: WASD / arrows or the mouse within 16 px of the window edge pans (not once the pointer has
  left the canvas); the wheel zooms at the cursor in fixed stops 1 / 1.5 / 2 / 3, touchpad deltas adding
  up to one step per 100 px; pixel rounding is on. Numbers in `src/data/view.json`, keys in `src/data/keys.json`.
- One fixed view: no camera rotation.

## Art placeholders

`art/manifest.json` lists every key: `size` [w, h] in px, `anchor` [x, y] (0-1), `frames`, `status`
(`placeholder` | `final`) and, for code stand-ins, a `placeholder` block `{ shape, color }` where
`shape` is `diamond`, `capsule`, `box`, `ring` or `ellipse`. `src/render/placeholders.ts` turns each block into a
texture of that key at Boot. Only grey tones, plus functional colours for vision cones (red / yellow
/ green) and blood (dark red). Codex replaces keys with final art; scenes use the key and
`anchorOf(key)`, never hard-coded sizes.

**Environment kit (Z63).** Manifest keys with `group: env` and `scale: 2` are the environment keys
(ground, trees, bushes, walls, doors, windows, floor, roof top, props, blood). Their `size` is the
double-size source px and the game draws them at half (`drawScale`); scenes add them with
`addSprite(scene, key, x, y, depth)`, never `add.image` + `setOrigin`. The `cube` shape is an
isometric block (`h` = block height, `mark` = door or window on its `face`). Final art is one PNG per key
in `art/frames/env/`; a key with a file there uses it, otherwise the stand-in shows. When Codex sets a key's
`status` to `final`, the world text label for it goes (`isFinalKey`). Which key a tile gets is
`src/render/terrain.ts` (moss or path; `,` in a `m01.json` map row, or `path` in
`intro.json`, marks a path tile). The same file hashes the patch decals and scatter pieces (`patch_*`, `scatter_*`),
`src/render/dressing.ts` says where each map keeps them clear, and `bakeGround` draws them into the ground texture; `mapTreeKey` picks a tall or small tree for a `T` tile (looks only)
and `forestBorder` lays out the forest outside the map: `bakeGround` bakes its ground, mist and far-side trees, and
`addForestFront` adds the near-side trees as sprites. `src/render/occlude.ts` fades walls and trees in front of survivors and
`src/render/outline.ts` draws the hover outline and the see-through survivor. `src/render/highlight.ts` draws Theo's
enemy highlight (`src/sim/highlight.ts` says when it exists). `src/render/spread.ts` (pure, tested) draws raiders sharing a
spot apart in `Base.ts`, for looks and click picking only.
