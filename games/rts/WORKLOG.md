# Last Perimeter current status

Updated 2026-12-03 (C1 art approved). Shared procedure: [WORKFLOW.md](../WORKFLOW.md). Per-agent activity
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
- **Left for later units:** zombies left at dawn keep attacking by day (nothing removes them). Zombies are drawn
  under the night tint, so they are dim in the dark; the lighting pass is art work. All combat numbers are first guesses.
- **Gate 1 passed 2026-12-03:** the user played and judged pressure and pacing "ok"; combat, wave and clock
  numbers stay as they are, and the R6 forest grove stays.
- R10/C1: Headquarters roof, six walker parts and six terrain tiles approved by the user and
  registered as `final`. [Review sheet](art/inbox/C1/preview.png) and [provenance](art/PROVENANCE.md).
  Asset checks passed (PNG integrity, dimensions, alpha, pivots, terrain seams). Renderer integration
  and in-game appearance are pending. C1 is local and uncommitted on `main` at `4511764e`.
- Pre-C1 checks: typecheck, 89 unit tests and 9 e2e passed. C1 had no gameplay code changes or
  published build. Run the suites one at a
  time: `run.test.ts` steps full runs, and overlapping runs slow it to minutes.

## Next action
- **Claude:** wire the approved C1 art into the renderer. Verify its in-game appearance after wiring.
- Grill Phase 2 one question at a time.
