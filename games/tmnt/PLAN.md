# Turtle Tactics task plan

Recommended Claude model for the first design pass: **Opus**. Use **Sonnet** for a bounded prototype once its rules, tools and file boundaries are settled.

## Current units

| ID | Stage and unit | Model | Reads | Writes | Done when | Status |
| --- | --- | --- | --- | --- | --- | --- |
| T1 | DESIGN · Choose battlefield unit presentation | Opus | DESIGN.md §1, art/STYLE.md, WORKLOG.md | art/STYLE.md, PLAN.md, WORKLOG.md, handoff/from-codex.md | The battlefield and portrait presentation are chosen and recorded | Done (2026-12-03, Codex) |
| T2 | DESIGN · Specify the first stand-alone encounter | Opus | DESIGN.md §1–§5, art/STYLE.md, WORKLOG.md | DESIGN.md, PLAN.md, WORKLOG.md, handoff/from-codex.md | Splinter's rescue has a mission layout, extraction rule, squad abilities and melee-versus-ranged enemy mix | Done (2026-12-03, Codex) |
| T2b | DESIGN · Close the first mission's rule gaps | Opus | DESIGN.md §2–§5, TESTING.md, WORKLOG.md | DESIGN.md, TESTING.md, PLAN.md, WORKLOG.md, handoff/from-claude.md | DESIGN.md records: downed turtles and extraction, failure conditions, the cost of detection, the turtles' ranged option, each signature ability's action cost, range and limit, the carrier's ability and hand-off rules, spotted versus alarm, and the map size, guard counts and patrols | Done (2026-12-03, Claude) |
| T3 | DESIGN · Select the first playable target and engine | Opus | DESIGN.md §1, DEVELOPMENT.md, TESTING.md, WORKLOG.md | DEVELOPMENT.md, PLAN.md, WORKLOG.md, the active agent's handoff | The target platform and engine are recorded and the first implementation unit has exact files and a smoke check | Done (2026-12-03, Claude) |

These are recommended design units. The agent who carries out a unit writes only their own handoff.

## Build units

Desktop browsers only, mouse and keyboard; no touch. Phaser 3.90, TypeScript and Vite, laid out as in [DEVELOPMENT.md](DEVELOPMENT.md). Every unit is in a BUILD stage: do not start one until the user asks for it. Each unit finishes with `npm run typecheck && npm test` passing, plus its own check. Units build the Splinter rescue ([DESIGN.md §5](DESIGN.md#5-first-mission)) one system at a time, with placeholder shapes for all art.

| ID | Stage and unit | Model | Reads | Writes | Done when | Status |
| --- | --- | --- | --- | --- | --- | --- |
| B1 | BUILD · Project scaffold and the rescue map | Sonnet | DEVELOPMENT.md, DESIGN.md §5 (First-mission map), ../zombie/package.json, ../zombie/tsconfig.json, ../zombie/vite.config.ts, ../zombie/scripts/publish.mjs | package.json, package-lock.json, tsconfig.json, vite.config.ts, .gitignore, src/index.html, src/main.ts, src/scenes/Boot.ts, src/scenes/Mission.ts, src/render/board.ts, src/sim/grid.ts, src/data/rescue.json, scripts/publish.mjs, tests/grid.test.ts | `npm run dev` (port 5177) shows the 16 × 12 map with entry, cell, pump floor, exit and cover tiles, the four turtles and six guards as labelled placeholder shapes. `tests/grid.test.ts` checks the map loads at 16 × 12 with 4 turtle and 6 guard starts | Open |
| B2 | BUILD · Turns, movement and attacks with hit preview | Sonnet | DESIGN.md §2, TESTING.md (Turns and movement, Combat previews), B1 files | src/sim/rng.ts, src/sim/units.ts, src/sim/turn.ts, src/sim/combat.ts, src/sim/path.ts, src/scenes/Mission.ts, src/scenes/Hud.ts, src/render/board.ts, tests/turn.test.ts, tests/combat.test.ts | Two-action turns with move, dash, melee and shuriken (3 per turtle). Move and dash ranges show before committing. The hit chance shows before each attack and comes from the same function that resolves it. Guards stand still and can be downed. Tests cover an attack spent as the first action, a dash, shuriken ammunition and hit and miss with a seeded roll | Open |
| B3 | BUILD · Guard turn: patrols, lookouts and downed turtles | Opus | DESIGN.md §2, §4, §5, B2 files | src/sim/ai.ts, src/sim/turn.ts, src/sim/units.ts, src/data/rescue.json (patrol routes), src/scenes/Mission.ts, src/render/board.ts, tests/ai.test.ts | After the squad's turn, guards act: blade patrols loop their routes and attack adjacent turtles, and lookouts shoot along open lanes. A turtle at 0 hit points is downed and stays down. Tests cover a patrol loop, a lookout shot and a downing | Open |
| B4 | BUILD · Concealment and the alarm | Opus | DESIGN.md §3, §5, TESTING.md (Concealment, First rescue), B3 files | src/sim/vision.ts, src/sim/alarm.ts, src/sim/ai.ts, src/scenes/Mission.ts, src/render/board.ts, src/render/overlays.ts, tests/vision.test.ts, tests/alarm.test.ts | The squad starts concealed, and tiles a guard would see are marked before a move. A spotting guard is alerted and raises the alarm at the start of their next turn unless downed first. The alarm alerts every guard, no guard spawns, and alerted guards move to hold the pump floor and exit. Tests cover a safe move, a revealing move, silencing a witness and the alarm | Open |
| B5 | BUILD · Freeing Splinter, carrying and extraction | Sonnet | DESIGN.md §5, TESTING.md (First rescue), B4 files | src/sim/carry.ts, src/sim/mission.ts, src/sim/turn.ts, src/scenes/Mission.ts, src/scenes/Hud.ts, src/scenes/Result.ts, tests/carry.test.ts, tests/mission.test.ts | A turtle frees Splinter at the cell. A carrier holds one body, picking up or setting down costs one action, and a carrier can leave a body at extraction and go back. A downed carrier drops the body. Carriers can only move and dash. Victory needs Splinter and all four turtles extracted, and failure comes when no turtle is standing. Tests cover each rule | Open |
| B6 | BUILD · The four signature abilities | Sonnet | DESIGN.md §2 (Starting signature abilities), B5 files | src/sim/abilities.ts, src/sim/turn.ts, src/scenes/Hud.ts, src/scenes/Mission.ts, src/render/overlays.ts, tests/abilities.test.ts | Follow My Lead, Break Guard, Spoof the Radio and Slip Past work with the recorded ranges, cost one action, do not end the turn and recharge for one turn. A carrier cannot use their own ability but can receive Leonardo's move. Tests cover each ability, the recharge and the carrier rule | Open |
| B7 | BUILD · Full rescue playthrough and Pages publish | Sonnet | TESTING.md, B6 files, ../index.html | src/scenes/Menu.ts, src/main.ts, README.md, CHANGELOG.md, TESTING.md, ../index.html, index.html and build/ (via `npm run publish`) | The rescue starts from a title screen and can be played twice through to the end: once without combat and once after the alarm. `npm run publish` writes `index.html` and `build/`. `../index.html` links "Play Turtle Tactics (early build)". Commit and push only when the user asks | Open |

## Later build order

1. A small in-game art sample to verify readability before making the roster.
2. A pair of linked missions that test persistent characters and recovery.
3. The first hideout research and upgrade choice with a visible effect in combat.

Implement with: Sonnet — B1 is the next unit, when the user asks for it.
