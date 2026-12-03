# Last Perimeter task plan

Written by Claude (Opus) on 2026-12-03 from the grilling session with the user. Decisions:
[DESIGN.md](DESIGN.md). Every open unit names its model, exact reads, exact writes and a checkable
"done when", so each session spends as little usage as possible.

**To continue in a new session:** say `BUILD task Rn from PLAN.md` (or `continue` for handoff
requests). The agent reads WORKLOG.md, both handoff files, this unit's row and only the files it lists.

## Rules for every unit

- Read only the listed files (DESIGN by section). Do not widen the unit; list follow-ups instead.
- `src/sim/` never imports Phaser; numbers live in `src/data/*.json`; scenes draw and send orders.
- Grey code-drawn stand-ins only; Claude never draws real art.
- Finish with `npm run typecheck && npm test`, then update WORKLOG.md *Next action* (≤ 3 lines), mark
  the row `done (date)` here and update `handoff/from-claude.md`. No commit or push unless asked.

## Fixed technical shape

Proposed by Claude with this plan; R1 sets it up. Change it only with the user's agreement.

- `src/sim/`: pure TS, **fixed 20 Hz tick**, seeded RNG (`rng.ts`), plain serialisable state.
  Zombies are stored as **structure-of-arrays** (typed arrays for x, y, velocity, HP, state, phase),
  not one object each, so 2,500+ stay cheap. Planned files: `rng`, `grid`, `world`, `clock`, `stock`,
  `build`, `territory`, `produce`, `flow` (flow fields), `spatial` (spatial hash), `horde`, `waves`,
  `combat`, `repair`, `run` (win/lose).
- `src/data/`: `map01.json`, `buildings.json`, `resources.json`, `zombies.json`, `waves.json`,
  `clock.json`, `figures.json` (part sizes, gait numbers per variant).
- `src/render/`: pure maths (camera, figure pose from gait, LOD choice) plus Phaser drawing
  (`figures.ts` with pooled sprites, `terrain.ts` baked once into render textures).
- `src/scenes/`: `Boot`, `Game` (map + HUD), `Bench` (`?bench`), `End`.
- `?debug` sets `window.lp = { state, step(n) }` for tests and automation.
- Dev server port 5176, e2e port 5186.

## Task units (Phase 0 → Phase 1)

| ID | Unit | Model | Reads | Writes | Done when | Status |
|---|---|---|---|---|---|---|
| R1 | **Project setup:** package.json (Phaser 3.90, Vite, TS, tsx, Playwright, same versions as `../zombie/package.json`), vite/ts/playwright configs, `index.html`, `src/main.ts`, Boot scene, `scripts/publish.mjs` adapted from `../zombie/scripts/publish.mjs`, one sample test | Sonnet | DEVELOPMENT.md; `../zombie/package.json`, `vite.config.ts`, `tsconfig.json`, `playwright.config.ts`, `scripts/publish.mjs` | the listed config files, `src/main.ts`, `src/scenes/Boot.ts`, `tests/smoke.test.ts`, `tests/e2e/smoke.spec.ts` | `npm run dev` shows a dark canvas at :5176; typecheck, `npm test` and `npm run e2e` pass | done (2026-12-03) |
| R2 | **Map and overhead camera:** load `map01.json` (grid of cell kinds: grass, forest, field, ruin, road, water), bake terrain once in flat grey tones, pan (WASD, edge, middle-drag) and wheel zoom | Sonnet | DESIGN §1, §8; PLAN shape | `src/data/map01.json`, `src/sim/grid.ts`, `src/render/camera.ts`, `src/render/terrain.ts`, `src/scenes/Game.ts`, tests | the map shows top-down, camera pans and zooms within bounds; camera maths unit-tested | done (2026-12-03) |
| R3 | **Procedural zombie figure:** multipart grey figure (head, shoulders, arms, feet), gait from speed and phase, states idle/walk/attack/stagger/die, 3 LOD levels, pooled sprites | Opus — new animation system | DESIGN §10 | `src/data/figures.json`, `src/render/figure.ts`, `src/render/figures.ts`, tests | in `?debug`, 20 zombies walking in a circle look like walking from above; pose maths unit-tested | done (2026-12-03) |
| R4 | **Horde movement and bench:** SoA zombie store, flow field to a target, spatial hash, separation and local avoidance, staggered updates; `?bench` scene with counts 100–2,500 and an FPS/frame/sim-time overlay | Opus — performance architecture | DESIGN §9; R3's exports | `src/sim/horde.ts`, `src/sim/flow.ts`, `src/sim/spatial.ts`, `src/scenes/Bench.ts`, `tests/horde.test.ts`, `tests/perf.test.ts` | zombies flow around walls without stacking; bench reports numbers for each count; 500 holds 60 fps on the user's PC (user checks) | done (2026-12-03); passed Gate 0 |
| — | **Gate 0:** the user opens `?bench` and judges the look and speed before Phase 1 | user | — | — | user approves | passed (2026-12-03) |
| R5 | **Buildings, placement and territory:** `buildings.json`, grid placement with preview and valid/invalid tint, wall drag-line, territory radius per building with overlay, costs from stock, flow field rebuilt when the grid changes | Sonnet | DESIGN §5, §6 | `src/data/buildings.json`, `src/sim/build.ts`, `src/sim/territory.ts`, `src/sim/stock.ts`, scene build menu, tests | all six buildings can be placed only inside territory and paid for; zombies route around new walls | built (2026-12-03); awaiting the user's look |
| R6 | **Production, food upkeep and top bar:** gathering by cells in range, stock cap from the Headquarters, daily food upkeep, towers stop when food is 0; resource bar with tooltips | Sonnet | DESIGN §4 | `src/data/resources.json`, `src/sim/produce.ts`, HUD, tests | stock rises from placed gatherers; with 0 food a tower is shown as idle | built (2026-12-03); awaiting the user's look |
| R7 | **Clock, waves and wanderers:** day/night timing, pause and 1×/2×/3×, dusk warning naming the edges, growing waves from `waves.json`, day wanderers, night tint | Sonnet | DESIGN §3, §7 | `src/data/clock.json`, `src/data/waves.json`, `src/sim/clock.ts`, `src/sim/waves.ts`, HUD, tests | 10 nights run in order with growing waves from the announced edges | built (2026-12-03); awaiting the user's look |
| R8 | **Combat and repair:** zombies attack blocking buildings and the Headquarters; Watchtowers and the Headquarters shoot (tracer and hit flash in code); building HP and damage tint; daylight repair paid from stock | Opus — target choice and attacking walls with the flow field | DESIGN §5, §6, §7; R4/R5 exports | `src/sim/combat.ts`, `src/sim/repair.ts`, scene effects, tests | towers kill zombies, zombies break walls, damaged buildings heal by day and stock drops | built (2026-12-03); awaiting the user's look |
| R9 | **Win, lose and restart:** run ends on night 10 survived or Headquarters lost; End scene with restart; e2e that steps a full run with `lp.step` | Sonnet | DESIGN §3 | `src/sim/run.ts`, `src/scenes/End.ts`, `tests/e2e/run.spec.ts` | both endings reachable in e2e; restart gives a fresh run | built (2026-12-03); awaiting the user's look |
| — | **Gate 1:** the user plays a full run and judges pressure and pacing | user | — | — | user's verdict recorded in WORKLOG | passed (2026-12-03) |
| R10 | **Art style brief:** write the first art assignment (Headquarters roof, one zombie's parts, terrain tiles) for Codex, per `art/STYLE.md` | Opus — first prompts set the look | art/STYLE.md, DESIGN §1, §2, §10 | `art/manifest.json`, `handoff/from-claude.md` | Codex can generate a sample from the request | done (2026-12-03); C1 delivered and user-approved |

Implement with: Sonnet for R1 (Opus for R3, R4, R8 and R10 as marked).

## Known risks (watch, not decided)

- Phaser per-sprite overhead with 6-part figures × 2,500 zombies: R3/R4 must measure; far LOD falls
  back to one sprite per zombie.
- Flow fields need cheap rebuilds when walls are placed or broken (R5/R8).
- Food upkeep can spiral (no food → no towers → loss); the user judges by playing.
- "Zombies favour weak points": settled as breach cost (DESIGN §7, 2026-12-03); watch that the horde's
  choice reads clearly in play.
