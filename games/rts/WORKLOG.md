# Last Perimeter current status

Updated 2026-12-21 (LP3D5 ready for play). Shared procedure: [WORKFLOW.md](../WORKFLOW.md). Per-agent activity
and requests: [from Claude](handoff/from-claude.md), [from Codex](handoff/from-codex.md).
Per-unit history lives in git log and the PLAN.md rows, not here.

## Mode
- **Codex + Claude** since 2026-12-03 (default): Claude builds code and grey stand-ins; Codex
  generates and installs all art ([modes](../WORKFLOW.md#modes-and-ownership)).

## Current state
- R1–R9 built. R1–R4: grey `map01` with the overhead camera. `?bench` runs the horde (SoA store, shared
  flow field, spatial hash, separation with congestion braking, 2-group staggered steering) from the
  map edges through a wall ring to a stand-in Headquarters, measures 100/500/1,000/2,500 on load and
  shows the table. Sim cost per tick (Node): about 0.25 ms at 500, 0.75 ms at 2,500. Gate 0 passed
  2026-12-03: the user approved the look and speed.
- R5: `src/data/buildings.json`, `sim/build.ts` (BuildWorld: placement checks, wall lines, flow rebuild),
  `sim/stock.ts`, `sim/territory.ts`, `render/buildView.ts`, `scenes/buildMenu.ts` (DOM bar; keys 1–5,
  Esc/right-click cancel; walls drag a line). Game starts centred on the Headquarters at map 45,47.
- R6: `src/data/resources.json` (rates per day, upkeep, `dayLength` 180 s until R7's clock), `sim/produce.ts`
  (`Economy`: gathering from cells in range, daily food upkeep, `towersIdle` at 0 food), `scenes/resourceBar.ts`
  (top bar with tooltips). The Game scene runs a fixed 20 Hz loop; `?debug` gives `lp.state` and `lp.step(n)`.
  The stock cap now comes from the Headquarters (`stockCap` in `buildings.json`). **Map change:** a forest
  grove of 35 cells added north-east of the Headquarters (about x 49–57, y 37–43), because the nearest
  forest was 17 cells away and no sawmill could be placed in starting territory.
- R7: `src/data/clock.json` (day 120 s, night 60 s, dusk warning 15 s, 10 nights), `src/data/waves.json` (per-night
  count, 1 or 2 edges, variant mix; wanderers per day), `sim/clock.ts` (ticks, phase, darkness, pause/speed state),
  `sim/waves.ts` (`Waves`: edges picked and announced at dusk, wave trickles in over 70% of the night; wanderers roam
  on their own flow field and join the attack at dusk), `sim/sim.ts` (`Sim.step` = clock, economy, waves; `lp.step`
  runs it), `scenes/clockBar.ts` (top right: day/night, time left, ⏸ 1× 2× 3×, dusk banner), `render/edgeView.ts`
  (red edge band), `render/hordeDraw.ts` (shared with Bench). Space pauses, − and + change speed. A night tint
  (rectangle over the map) follows `clock.darkness`. The economy's "day" is now the clock cycle (180 s), so
  `resources.json` lost `dayLength` and `new Economy(world, data, cycleSeconds)` takes it. `?seed=N` fixes the run's RNG.
- R8: `src/data/combat.json` (zombie HP and damage per variant, breach cost, shooters, repair), `sim/combat.ts`
  (`Combat`: zombies touching their target building hit it; buildings at 0 HP are removed; the Headquarters stays at 0
  and sets `hqDestroyed`; Watchtowers and the Headquarters shoot the nearest zombie in range, towers hold fire with
  no food; shots kept for the view), `sim/repair.ts` (`Repair`: by day damaged buildings heal, paying half their
  build cost for a full heal, or `repairCost` for the Headquarters; waits when stock cannot pay). **Weak-point rule
  settled with the user: breach cost** (DESIGN §7): `FlowField.build` takes an optional entry cost per cell;
  `BuildWorld` keeps `terrain` (flow mask) and `breach` (cost per building cell, from HP in 10-HP bands), targets the
  Headquarters' own cells, and `refreshFlow()` rebuilds at most once a second after HP changes. The horde's zombies
  whose next cell is a building go into `attack` with `target` set (`HordeWorld.occupancy`). View: damage tint and
  HP bar in `render/buildView.ts`, tracers and hit flashes in `render/combatView.ts` (above the night tint).
  `lp.state` gains `combat` and `repair`.
- R9: `sim/run.ts` (`Run`: **won** at the dawn after night `clock.nights`, **lost** when `combat.hqDestroyed`; a loss
  beats a win on the same tick; once over, `Sim.step` does nothing so the final state stays put; `stats()` for the
  End screen), `scenes/End.ts` (DOM overlay launched over Game: title, nights, time played, kills, Restart button
  or R starts Game afresh). `lp.state` gains `run`. Unit tests step whole quiet runs (36,000 ticks) and one
  undefended run that falls to the real waves; e2e reaches both endings and restarts.
- **Left for later units:** Zombies are drawn
  under the night tint, so they are dim in the dark; the lighting pass is art work. All combat numbers are first guesses.
- **Gate 1 passed 2026-12-03:** the user played and judged pressure and pacing "ok"; combat, wave and clock
  numbers stay as they are, and the R6 forest grove stays.
- R10/C1: Headquarters roof, six walker parts and six terrain tiles approved by the user and
  registered as `final`. [Review sheet](art/inbox/C1/preview.png) and [provenance](art/PROVENANCE.md).
  Asset checks passed (PNG integrity, dimensions, alpha, pivots, terrain seams).
- R11: C1 art is wired in. `src/render/art.ts` loads every non-placeholder `art/manifest.json` image (Vite
  `import.meta.glob`, so later batches load with no code change; `Boot` preloads, then `prepareArt` pads the
  non-power-of-two zombie parts, the arms, so WebGL 1 mipmaps them). `main.ts` sets `mipmapFilter`. Terrain:
  `render/terrain.ts` stamps the six tiles into render-texture chunks baked at 2x (sharp at max zoom) and
  regenerates their mip levels (Phaser's POT render textures otherwise vanish when zoomed out). Zombies:
  `render/figures.ts` draws the walker's six parts (separate left and right), tinted per variant relative to the
  walker's tones (`relativeTint`); the far sprite is baked from the part art; the shadow blob stays code. HQ:
  `render/buildView.ts` draws `building.<id>.roof` images (damage tint, HP bar and a code shadow); other
  buildings stay grey. `?bench` shows the same art. Checked by eye in Chromium at zoom 0.4 to 2.5: no seams, parts
  on their anchors. The user approved the look. Left: the night tint dims the art (lighting is art work).
- R11 remains local on `main` at `00b4081a` (renderer, tests and docs). On the current tree,
  typecheck and the targeted Chromium art test passed. The full unit run reported 86 passes before
  `waves.test.ts` stalled and was stopped. Its full-run loops wait for the clock even after a loss
  can stop the sim. The published build was not rebuilt.

- R12: `storage_shed` in `buildings.json` (2×2, 40 wood, territory 3, `stockCap` 200). `BuildWorld.updateCap()` (on add and remove) sets the cap to the sum of standing buildings' `stockCap`; `Stock.setCap` trims stock above it. Unit-tested in `tests/build.test.ts`. The shed is placeable now; R13 gates it to dawn 3. Local only, not committed.
- R13: `src/data/unlocks.json` (start set, dawn 1-4 lists, research list), `sim/unlocks.ts` (`Unlocks`: `has`, `unlock`, `dawn`,
  `lockLabel`, `notice` for the banner, `version`), `Sim.unlocks` (optional `SimData.unlocks`; omitted = everything open, so the
  existing unit tests are unchanged). `BuildWorld.isUnlocked` hook; `check` returns `'locked'` and `placeLine` places nothing for
  locked buildings. Build bar greys locked buttons and shows "Dawn n" or "Research" in place of the cost; picking one says why
  (`Game.select` guards both clicks and number keys). Clock bar shows "Unlocked: …" for 15 game seconds after a dawn. **Reading of
  "dawn n":** the dawn after night n (clock `dawn` event that begins day n+1), so the wall and Scavenging post open only after night 1
  is survived; it is one data key if the user wants it earlier. Existing e2e specs that place a Watchtower call `unlocks.dawn(2)` first.
  `lp.state` gains `unlocks`. 99 unit tests, typecheck and the smoke/run e2e specs pass. Local only, not committed.
- R14: `workshop` in `buildings.json` (2×2, 40 wood + 30 scrap, `max: 1`; `BuildDef.max`, `BuildWorld.count`, placement fails with
  `'limit'`). `src/data/research.json` (Spike trap 60 s, Palisade 90 s, Scrap-plated wall 120 s; costs and times are tune),
  `sim/research.ts` (`Research`: `start` pays up front, one at a time, progress only while a Workshop stands, completion calls
  `unlocks.unlock`), `Sim.research` (steps after the clock). Build bar: a Research button (progress bar and percent) appears once a
  Workshop stands; its panel lists items with cost, time and Start; a message says "Researched: …". `lp.state` gains `research`.
  105 unit tests and the typecheck pass. An e2e spec was added to `smoke.spec.ts` but **not run** (TESTING.md: e2e on request only).
  The three researched ids have no building yet (R15, R16). Local only, not committed.
- R15: `palisade` (tier 2, 140 HP, 5 wood) and `scrap_wall` (tier 3, 300 HP, 4 wood + 4 scrap) in `buildings.json`, with `family: "wall"`
  and `tier` on all three walls (all numbers tune). `BuildWorld.bestDef/bestOfFamily`: the Wall button (the only tier-1 button; higher
  tiers have none) builds the best unlocked tier, and the build bar shows that tier's name and cost. `checkUpgrade/upgrade/upgradeLine`
  + `upgradeCost`: the Upgrade tool (bar button, next number key) takes a click or a drag over walls, pays the per-resource cost
  difference per segment, swaps the building's def and adds the gain in max HP to its current HP (current HP keeps its damage);
  breach cost follows and the flow field is rebuilt once per upgrade. The tool is greyed ("Research") until a better tier is researched.
  View: palisade and scrap-wall stand-in tones (grey wall stays). Tests without unlock data now use a `plainWalls` helper, because with
  every tier open `wall` builds the scrap wall. 109 unit tests and the typecheck pass; e2e not run. Local only, not committed.
- R16: `spike_trap` in `buildings.json` (1 cell, 30 HP, 6 wood + 2 scrap, `line`, new `walkable` flag) and `combat.json` `traps`
  (`damage` 1, `interval` 1 s, `wear` 2; all tune). `BuildWorld.solid` = `occupancy` without walkable buildings; walkable ones take a
  cell for placement and `buildingAt` but get no `blocked`, no breach cost and no flow rebuild on place or remove. The horde
  (`waves.ts`) and melee use `solid`, so zombies walk over traps and never attack them. `Horde.trapCd` (per zombie): the first hit
  lands on entry, then once per `interval` while on the trap. `Combat.traps()` runs between melee and shooting; each hit costs the
  trap `wear`; at 0 it is removed (`trapsWorn`, not `destroyed`); trap kills count in `kills` (and `trapKills`). Repair heals traps
  like any building. View: dark plate with a 3×3 point grid (grey stand-in), drawn under the zombies. Shamblers (4 HP) cross a
  line; walkers (2 HP) usually die on it. 112 unit tests and the typecheck pass; e2e not run. Local only, not committed.
- R17: art request C2 written (handoff/from-claude.md) with five `placeholder` keys in `art/manifest.json`
  (`building.<id>.roof` for storage_shed, workshop, palisade, scrap_wall, spike_trap; the loader skips
  placeholders, so nothing changes in the game until Codex installs and the user approves). The wall
  and trap images are one cell, drawn unrotated, so they must join in any direction. Local only.
- Dawn retreat (2026-12-04, DESIGN §7): by day `Waves` steps the night horde on an exit flow field (map
  edges, buildings costed by breach like the attack field, rebuilt when `world.flow` changes) and removes
  zombies on an edge cell; at night the horde follows `world.flow` again. Combat tests that put zombies
  against buildings now run at night (`nightSim`). 114 unit tests and the typecheck pass; e2e not run.
  Local only, not committed. No PLAN row yet (PLAN.md is claimed by Codex).
- **Phase 2 grilled 2026-12-03:** lean start, dawn unlocks, Workshop research (DESIGN §12); units
  R11–R17 and Gate 2 in PLAN.md.

- R18 (2026-12-04). The user chose View B for buildings. All eleven now use high oblique cutouts
  anchored at the south edge of square footprints. Preview, build menu and benchmark reuse the
  art. Buildings and actors share ground-row draw order. The chosen Shed and Workshop are final.
  The other nine are installed samples. [Review sheet](art/inbox/buildings-view-b/review.png).
- Main at 00b4081a, with local art, rendering, tests and guide changes. Typecheck, 115 unit tests
  and Vite build passed. Chromium displayed all eleven at 1× and 0.4×, loaded the icons and
  verified placement and preview cancellation. Benchmark loaded the art. Pages output was not regenerated.

- **LP3D1 (2026-12-21):** Godot project opens on HQ in a 3D blockout of the 96×96 map01 layout.
  The north-up orthographic camera pans and zooms. Untimed preparation gives one barricade with
  grid snapping, move, cancel, and undo. On `v3` at `d98c3371`, local changes in `godot/` and the
  Last Perimeter guides. No active claims. Godot 4.6.3 headless placement and camera checks passed,
  and a Windows Compatibility run verified clicking the placement button and snapping on the UHD 620.
  Phaser typecheck and all 115 unit tests also passed. Pages output was not regenerated.
- **LP3D2 (2026-12-21):** Wave 1 spawns 12 zombies from one edge, revealed by Start Wave 1.
  Weighted shared routing uses short open routes or attacks the barricade when it is cheaper.
  HQ fires automatically, and survival or defeat ends the wave with a retry option. Godot placement
  and Wave 1 tests passed. Windows Compatibility smoke on UHD 620 verified Start, View approach,
  rendered combat, outcome, and Retry. Phaser typecheck and all 115 unit tests passed. Local on
  `v3` at `d98c3371`, with changes under `godot/` and the Last Perimeter guides. No active claims
  or rebuilt Pages output.

- **LP3D3 (2026-12-21):** Standalone Windows benchmark with 100 and 500 animated zombies,
  batched shamble and scratch poses from Quaternius UAL2, base cover and four towers. The UHD 620
  runs and export procedure are in [Godot testing](godot/TESTING.md). Godot placement and Wave 1
  regression checks, Phaser typecheck and all 115 Phaser unit tests passed. Local on `v3` at
  `d98c3371`, with changes under `godot/` and the Last Perimeter guides. No rebuilt Pages output.

- **LP3D4 (2026-12-21):** Watchtower, reserve pieces, Wave 2 reward choice and a milestone for
  future runs. The prototype stops after Wave 3. Godot placement, Wave 1 and reward checks
  passed. The Windows build is local. Source and guide changes are local on `v3` at `d98c3371`.
  The player tried it and authorized LP3D5.

- **LP3D5 (2026-12-21):** Wave 4 unlocks Watchtower focus fire and ends at the playtest checkpoint.
  Placement, Wave 1, rewards, and the four-wave Godot checks passed. The rendered Compatibility
  regression on UHD 620 exercised mouse and keyboard targeting, defeat and replay. The playtest
  export and source changes are local on `v3` at `d98c3371`. No active claims or rebuilt Pages output.

## Next action
- **Godot remake:** wait for the user's Wave 4 and focus-fire playtest.
- **Phaser release:** Gate 2 pacing and View B artwork feedback remain pending.
