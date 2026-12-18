# Downlink task plan

Written by Claude on 2026-12-16, after the design grilling. Decisions are in [DESIGN.md](DESIGN.md).
Each unit names its model, exact reads, exact writes and a checkable "done when", so a session spends
as little usage as possible.

**Plan model:** Sonnet by default. Opus is used only where a row says so and gives the reason. Codex
takes the routine, Blender and art-generation units, following the
[workflow](../WORKFLOW.md#modes-and-ownership).

**To continue in a new session,** say `BUILD task Dn from PLAN.md`, or say `continue` to pick up
handoff requests. The agent reads WORKLOG.md, both handoff files, this unit's row, and only the files
the row lists.

## Rules for every unit

- Read only the listed files, and DESIGN only by the named sections. Do not widen the unit: list
  follow-ups instead.
- Tuning numbers live in `data/`. Use grey stand-ins until approved art exists.
- From D1 on, finish with the Godot import and the headless tests. Then update WORKLOG.md *Next
  action* (3 lines or fewer), mark the row `done (date)` here, and update your handoff file.
- No commit or push unless the user asks.

## Phase 1: the first playable (DESIGN §11)

Rows are in dependency order, and easiest first within that. D7 and D8 do not block the playable:
D9 uses a grey placeholder portrait until D8 is approved.

| ID | Unit | Model | Reads | Writes | Done when | Status |
|---|---|---|---|---|---|---|
| D1 | **Godot project setup.** The same Godot version and renderer as `../stealth/`, a Windows export preset, a grey main scene, `out/.gdignore`, a headless smoke test, plus DEVELOPMENT.md, TESTING.md, art/PROVENANCE.md and CHANGELOG.md. | Codex | this row; DESIGN §10; `../stealth/project.godot`, `../stealth/export_presets.cfg`, `../stealth/DEVELOPMENT.md`, `../stealth/TESTING.md` as patterns | `project.godot`, `export_presets.cfg`, `src/main.tscn`, `tests/smoke_test.gd`, `DEVELOPMENT.md`, `TESTING.md`, `art/PROVENANCE.md`, `CHANGELOG.md` | Import, the headless test and a Windows export all succeed, and the window opens to a grey scene. | done (2026-12-16) |
| D2 | **Look, camera and greybox room.** Fixed orthographic isometric camera. Render the 3D at a low internal resolution and upscale without smoothing; produce captures at two or three candidate resolutions for the user to pick. A flat Canyons greybox floor with a few rock blocks as cover, a sun with ground shadows, and a grey ship stand-in hovering above the floor with its shadow below. | Codex | DESIGN §8, §11; D1 files; `../HARDWARE.md` | `src/render/*`, `src/level/canyon_room.tscn`, `data/render.json`, a test | The user picks a resolution from the captures. At 1920×1080 the greybox runs at a p99 frame time of 16.7 ms or less on the laptop. | done (2026-12-17) |
| D3 | **Leader flight and dash.** WASD movement in screen directions with hover inertia, the ship turning toward the mouse cursor, a dash with brief invulnerability and a cooldown, collision with rocks and room bounds. All input through named, rebindable actions. Grey stand-in. | Sonnet | DESIGN §5, §7; D2 files | `src/ship/*`, `src/input/*`, `data/leader.json`, `tests/flight_test.gd` | Movement, dash invulnerability window and cooldown pass headless tests. **Feel gate:** the user flies in the greybox and approves the handling. | done (2026-12-18) |
| D4 | **Charge bar and missile launcher.** A 3-segment charge bar that refills over time, built as the general ability system later roles and paradigms plug into (an ability declares its cost, cooldown and effect; a ship holds role modules). The missile: left click fires toward the cursor, spends one segment, has tunable homing and splash in `data/`. Hull and damage components shared by all ships. HUD bar. | Opus: the ability system must carry roles, paradigms and Stagger later without a rewrite | DESIGN §5, §6, §11; D3 files | `src/combat/*`, `src/hud/*`, `data/abilities.json`, `tests/combat_test.gd` | Headless tests: firing spends a segment, an empty bar blocks firing, refill timing, missile hit and splash damage, hull reaching zero destroys a ship. The bar reads clearly at 1080p. | done (2026-12-17) |
| D5 | **Enemy fighters.** Three fighters that circle at range, make strafing runs and fire slow projectiles the dash can avoid, with separation so they don't stack, and a hull bar each. Projectiles damage the leader. | Sonnet | DESIGN §11; D4 files | `src/enemies/*`, `data/enemies.json`, `tests/enemy_test.gd` | Headless tests: each fighter cycles circle → strafe → recover, projectiles hit a still target and miss a dashing one. **Feel gate:** the user fights the three in the greybox. | done (2026-12-18) |
| D6 | **Ship models.** Source one CC0 low-poly ship for the leader and one for the enemy fighter (Quaternius or Kenney), restyle both in Blender to one palette, add thruster glow points, export GLBs, and swap them in for the stand-ins. | Codex | DESIGN §8, §9; D2 and D5 files | `art/source/*`, `art/models/*`, `art/PROVENANCE.md`, `src/ship/` and `src/enemies/` (visual only) | Both ships read clearly at gameplay size at the chosen resolution, provenance is recorded, and the user approves the look. | done (2026-12-18) |
| D7 | **Art guide and the operator portrait prompt.** art/STYLE.md with the look, palette and portrait format (moods and talking frame). Propose the carrier operator (name, look, manner) for the user to approve, then write the portrait prompt. | Sonnet | DESIGN §1, §2, §8, §9 | `art/STYLE.md`, a request in `handoff/from-claude.md` | The user approves the operator, the prompt is ready, and Codex has an open request to generate it. Approval authority: the user. | done (2026-12-18) |
| D8 | **Generate the operator portrait.** | Codex | `art/STYLE.md`, the D7 request | `art/portraits/*`, `art/PROVENANCE.md` | The user approves the portrait. | done (2026-12-18) |
| D9 | **Radio briefing.** A dialogue box with portrait, speaker name and typewriter text that pauses the room; skip and advance; a dialogue data format the hub will reuse. Write the 2–3 line opening briefing. Uses a grey placeholder portrait until D8 is approved. | Sonnet | DESIGN §2, §11; D7 (operator, if approved) | `src/dialogue/*`, `data/dialogue/opening.json`, `tests/dialogue_test.gd` | The briefing plays at room start and can be advanced and skipped. The user approves the text. | done (2026-12-18) |
| D10 | **Room flow.** Briefing → fight → "Room clear" when all fighters are destroyed, or "Link lost" when the leader is; both offer restart and quit. A simple title screen with Play and Quit. | Codex | DESIGN §11; D4, D5 and D9 files | `src/game/*`, `tests/room_test.gd` | A headless run with scripted input reaches both endings, and restart resets the room. | done (2026-12-18) |
| D11 | **Export, benchmark and playtest build.** A Windows release build, a clean-folder start check and the room benchmark on the laptop. | Codex | `TESTING.md`, `../HARDWARE.md` | `out/`, the TESTING results section | The build runs from a clean folder with a p99 frame time of 16.7 ms or less at 1080p. | done (2026-12-18) |
| — | **Gate 1.** The user plays the first room and judges the look, the flight feel and the charge-bar missile. | user | — | — | The verdict is recorded in WORKLOG. Then grill Phase 2 (DESIGN §12). | open |

Implement with: Sonnet, except D4 (Opus — the ability system is the foundation for roles,
paradigms and Stagger) and the Codex rows.

## Phase 2: the art pass (DESIGN §13)

Grilled with the user on 2026-12-18. Art only: no new scenes, weapons or enemies. Gate 1 above can
be recorded at any point. D12 is the look target: no later unit starts until the user approves it.
Every unit's "done when" includes Godot import, all headless suites and a 1080p p99 of 16.7 ms or
less on the laptop, recorded in TESTING.md.

| ID | Unit | Model | Reads | Writes | Done when | Status |
|---|---|---|---|---|---|---|
| D12 | **Look target.** Poly Haven CC0 ground, gravel and cliff textures, reduced to pixel scale and the Canyons palette by script; scripted modular cliffs along the far edges and a riverbed drop along the near edges, matching the existing `Bounds`; Poly Haven scanned rocks (decimated, baked) replacing the grey cover boxes on the same collision footprints; scatter of craters, small rocks and scorched Kenney Space Kit wreck parts; mid-afternoon light with cool fill and light haze; the worn-metal material pass on both ships. | Codex | DESIGN §8, §9, §13; `art/STYLE.md`; `art/PROVENANCE.md`; `art/source/build_ships.py`; `src/level/canyon_room.tscn`; `src/render/room_display.gd`; `data/render.json`; `src/ship/leader_ship.tscn`; `src/enemies/fighter.tscn`; `TESTING.md` | `art/source/*`, `art/textures/*`, `art/models/*`, `art/PROVENANCE.md`, `src/level/canyon_room.tscn`, `data/render.json`, the TESTING results section, `out/d12/` | A 1920×1080 still of the room with the leader and three fighters (no effects or new interface), plus a side-by-side of old and new ship materials, is approved by the user. Collision footprints unchanged: flight, enemy and room tests pass. | done (2026-12-18) |
| D13 | **Interface theme.** The remote-link console look on the combat HUD (teal charge bar), enemy hull bars, dialogue box, Room clear / Link lost screens and menus; everything on the 640×360 grid with a CC0 Kenney pixel font; a teal pixel reticle cursor. | Codex | DESIGN §13; `art/STYLE.md` (Interface); `src/hud/combat_hud.gd`; `src/enemies/enemy_bars.gd`; `src/dialogue/dialogue_box.gd`; `src/game/menu.gd`, `menu.tscn`, `result.tscn`; `src/input/cursor.gd`; `src/main.tscn` | those files, `art/ui/*`, `art/fonts/*`, `art/PROVENANCE.md`, `out/d13/` | 1080p captures of combat HUD, the briefing, both end screens and the menu are approved by the user, and text reads at 1080p. Dialogue and room tests pass. | open |
| D14 | **Title backdrop.** The title shows the finished room live (the leader hovering over a smoking wreck, drifting dust, no combat), a pixel *DOWNLINK* logo and Play / Quit on a console panel. | Codex | DESIGN §13; `src/game/title.tscn`; `src/game/menu.gd`; `src/game/room_flow.gd`; D12 and D13 outputs | `src/game/title*`, `art/ui/*`, `out/d14/` | The user approves a 1080p title capture; Play still starts the mission and the room test passes. | open |
| D15 | **Effect assets.** Blender-rendered flipbooks (missile explosion, larger fighter explosion, bolt impact sparks, teal link-lost static burst), a ground scorch decal, a small missile model, debris chunks and a fighter wreck model in the worn-metal style, all at the game's pixel size. | Codex | DESIGN §13 (effects table); `art/STYLE.md` (Effects, Ships); `art/source/build_ships.py`; `art/models/fighter.glb` | `art/source/effects/*`, `art/effects/*`, `art/models/*`, `art/PROVENANCE.md`, `out/d15/` | The user approves a contact sheet and looping previews at in-game size. Provenance is recorded. | open |
| D16 | **Effects in game.** Wire the §13 effects table: missile model, flare and smoke trail; amber bolt slug and tail; flipbook explosions and impacts; scorch decals that fade over about 10 s; camera shake and hull flash; debris and a persistent smoking wreck per destroyed fighter; teal static on link lost; dash afterimage and dust puff; speed-scaled thruster exhaust; hover dust. Counts and timings in `data/fx.json`. | Sonnet | DESIGN §13; `art/STYLE.md` (Effects); `src/combat/missile.gd`, `missile.tscn`, `blast.gd`, `hull.gd`; `src/enemies/bolt.gd`, `bolt.tscn`, `fighter.gd`; `src/ship/leader_ship.gd`, `leader_ship.tscn`; `src/game/room_flow.gd`; D15 output list | `src/fx/*`, `data/fx.json`, visual hooks in the files read, `tests/fx_test.gd` | Headless tests: a destroyed fighter leaves a wreck that stays until restart, scorch decals are gone after their fade time, particle counts never exceed their caps. p99 at 1080p stays at or under 16.7 ms in the worst case (three fighters exploding at once). **Feel gate:** the user plays the room and approves the effects. | open |
