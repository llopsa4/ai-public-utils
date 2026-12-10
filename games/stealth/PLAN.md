# Red Earth task plan

Written by Claude on 2026-12-10, after the design grilling. Decisions are in [DESIGN.md](DESIGN.md).
Each unit names its model, exact reads, exact writes and a checkable "done when", so a session spends
as little usage as possible.

**Plan model:** Sonnet by default. Opus is used only where a row says so and gives the reason. Codex
takes the routine, Blender and art-generation units, following the
[workflow](../WORKFLOW.md#modes-and-ownership).

**To continue in a new session,** say `BUILD task Sn from PLAN.md`, or say `continue` to pick up
handoff requests. The agent reads WORKLOG.md, both handoff files, this unit's row, and only the files
the row lists.

## Rules for every unit

- Read only the listed files, and DESIGN only by the named sections. Do not widen the unit: list
  follow-ups instead.
- Tuning numbers live in `data/`. Use grey stand-ins until approved art exists.
- From S1 on, finish with the Godot import and the headless tests. Then update WORKLOG.md *Next
  action* (3 lines or fewer), mark the row `done (date)` here, and update your handoff file.
- No commit or push unless the user asks.

## Phase 1: the vertical slice (DESIGN §18)

Rows are in dependency order, and easiest first within that.

| ID | Unit | Model | Reads | Writes | Done when | Status |
|---|---|---|---|---|---|---|
| S1 | **Godot project setup.** Godot 4.6.3 with the Compatibility renderer, a Windows export preset, a grey main scene, `out/.gdignore`, a headless smoke test, plus DEVELOPMENT.md, TESTING.md and art/PROVENANCE.md. | Codex | this row; `../dw/project.godot`, `../dw/export_presets.cfg`, `../dw/DEVELOPMENT.md` and `../dw/TESTING.md` as patterns | `project.godot`, `export_presets.cfg`, `src/main.tscn`, `tests/smoke_test.gd`, `DEVELOPMENT.md`, `TESTING.md`, `art/PROVENANCE.md`, `CHANGELOG.md` | Import, the headless test and a Windows export all succeed, and the window opens to a grey scene. | done (2026-12-10) |
| S2 | **Look and greybox room.** Render the 3D at 854×480 and upscale it without smoothing. Nearest texture filtering by default, per-vertex lighting, fog presets for jungle and tunnel, a blob-shadow component, and a greybox room with walls, cover and a tunnel mouth. | Codex | DESIGN §14; S1 files; `../HARDWARE.md` | `src/render/*`, `src/levels/greybox.tscn`, `data/fog.json`, a test | At 1920×1080, a capture shows sharp pixels, fog and blob shadows, and the greybox runs at a p99 frame time of 16.7 ms or less on the laptop. | done (2026-12-10) |
| S3 | **Camera and player movement.** An elevated third-person camera following behind Khai as he moves and turns, with tilt and distance set by per-area zones. WASD, Shift quiet walk, Ctrl cycling stand, crouch and crawl, pressing against walls, the F first-person toggle with mouse-look, and rebindable input actions. Uses a capsule stand-in. | Sonnet | DESIGN §7, §8; S2 files | `src/player/*`, `src/camera/*`, `data/camera_zones.json`, `data/player.json`, `tests/player_test.gd` | The movement rules and camera zones pass headless tests. **Feel gate:** the user plays the greybox and approves the controls and camera. | done (2026-12-10) |
| S4 | **Khai and the guerrilla from Quaternius.** Copy the UAL libraries from `../dw/art/quaternius/` with their licences. Choose a rigged Quaternius body for Khai and one for the guerrilla, clean them up in Blender from the command line, and export GLBs. Clips: idle, walk, quiet walk, run, crouch, crawl, wall press, aim, takedown, knocked out, death. | Codex | DESIGN §3, §14, §17; `../dw/art/source/quaternius-cass.md` as the pattern | `art/quaternius/*`, `art/source/*`, `art/models/*`, `art/PROVENANCE.md`, `src/player/` (visual only) | The right clip plays for each S3 state at gameplay size, provenance is recorded, and the user approves the look. | built 2026-12-10; awaiting the user's look approval |
| S5 | **Detection core and guard states.** Vision cones with line of sight, adjusted for crouching and crawling; noise events with drawn rings; the five-state machine with timers; reinforcement calls; the HUD alert phase; the "?" and "!" markers; screen flash and shake. | Opus: the core system | DESIGN §9; S3 files | `src/stealth/*`, `data/detection.json`, `tests/detection_test.gd` | Scripted headless scenarios pass: seen, hidden behind cover, heard, out of range, and the full state cycle back to patrol. Cones and markers read clearly in the greybox. | open |
| S6 | **Slice guard types.** The guerrilla patrol, with data routes, checking noises and calling help. The tunnel sentry, with a static tight cone, a lamp that lights an area, and a gong alarm. Uses the S4 guerrilla model. | Sonnet | DESIGN §10 (Viet Cong side only); S4 and S5 files | `src/guards/*`, `data/guards.json`, `tests/guards_test.gd` | Every transition for both types is covered by a headless test, and the guards follow their data routes. | open |
| S7 | **Seismic sensor and HUD.** Movement blips within range with no facing shown, the health bar, and the alert-phase panel. | Sonnet | DESIGN §11 (first half), §13; S5 files | `src/hud/*`, `data/sensor.json`, a test | Blips match moving guards within range and ignore still ones and those out of range (headless). The HUD reads clearly at 1080p. | open |
| S8 | **First-half equipment, takedowns and the kill record.** The suppressed pistol, the dart pistol with limited darts, the knife (lethal or knockout), stones, explosive charges, the flashlight, aiming at the cursor on the ground, and the kill record per side. Also the body rules: knocked-out guards wake on a timer, found bodies are handled by type, and Khai can drag bodies into hiding spots marked in level data. | Sonnet | DESIGN §6, §8, §9 (body rules), §12 (first half); S5 and S6 files | `src/weapons/*`, `src/player/takedown*`, `src/player/drag*`, `src/stealth/bodies*`, `src/story/kill_record.gd`, `data/weapons.json`, `tests/weapons_test.gd`, `tests/bodies_test.gd` | Headless checks pass: lethal and non-lethal outcomes update the kill record correctly; darts and stones produce the intended guard reactions; a knocked-out guard wakes and searches; a found dead body raises a full alert while a found knocked-out guard is woken and both search; a hidden body is never found. | open |
| S9 | **Slice level design.** A layout spec for the jungle camp that leads into the tunnel: routes, guard placements and routes, cover, body hiding spots, the sabotage target, checkpoints, ration pickups and camera zones, as a top-down sketch in text and coordinates. | Sonnet | DESIGN §2, §5, §9, §10, §13, §18; S3 camera-zone format | `levels/slice.md` | The user approves the spec. | open |
| S10 | **Build the slice level.** Build the camp and tunnel in Blender, from Quaternius nature and building packs where suitable and authored geometry elsewhere. Place everything from the S9 spec in Godot. | Codex | `levels/slice.md`, DESIGN §14; S2 and S6 files | `art/source/*`, `art/models/*`, `src/levels/slice.tscn`, `data/levels/slice.json`, `art/PROVENANCE.md` | It matches the spec, it is navigable start to finish, and the p99 frame time at 1080p is 16.7 ms or less. | open |
| S11 | **Objective, checkpoints and failure.** The sabotage objective, checkpoints, automatic save and Continue, death and restart with the kill record rolled back, ration pickups, and the slice's end screen. | Sonnet | DESIGN §13; `levels/slice.md`; S8 and S10 files | `src/game/*`, `src/save/*`, `tests/slice_test.gd` | A headless run plays the slice from start to objective with scripted input. A death restores the checkpoint state. | open |
| S12 | **Art guide and portrait prompts.** art/STYLE.md, with the look, palette and portrait prompt format. Write prompts for Khai and Hale, 3 expressions each. | Sonnet | DESIGN §3, §4, §14, §15 | `art/STYLE.md`, a request in `handoff/from-claude.md` | The prompts are ready, and Codex has an open request to generate them. Approval authority: the user. | done (2026-12-10) |
| S13 | **Generate the portraits.** | Codex | `art/STYLE.md`, the S12 request | `art/portraits/*`, `art/PROVENANCE.md` | The user approves the portraits. | done (2026-12-10) |
| S14 | **Radio-call screen and the first call.** The paused split screen, typewriter text, name and frequency, and a dialogue data format. Write the slice's opening call between Hale and FERRYMAN. | Sonnet | DESIGN §2–§5, §15, §16; S13 portraits | `src/comms/*`, `data/dialogue/slice.json`, a test | The call plays at the slice's start and can be skipped and resumed. The user approves the text. | open |
| S15 | **Export, benchmark and playtest.** A Windows release build, a clean-directory start check, and the slice benchmark on the laptop. | Codex | `TESTING.md`, `../HARDWARE.md` | `out/`, the TESTING results section | The build runs from a clean folder with a p99 frame time of 16.7 ms or less at 1080p. | open |
| — | **Gate 1.** The user plays the slice and judges the look, the tension and how readable the stealth is. | user | — | — | The verdict is recorded in WORKLOG. | open |

## Phase 2: the story (after Gate 1)

| ID | Unit | Model | Reads | Writes | Done when | Status |
|---|---|---|---|---|---|---|
| ST1 | **Story outline and boss design.** The beats for each of the 8 areas, the radio calls and cutscenes each area needs, where the kill record pays off, and the mechanics of the 3 boss fights (Hanh in the tunnels, Barrow's sniper duel, Hale at the headquarters), built on what Gate 1 showed works. Written as a proposal in Claude's handoff file. | Opus: story and boss design | DESIGN §2–§6, §9–§12; the Gate 1 verdict in WORKLOG | `handoff/from-claude.md` (the proposal); after the user approves it, DESIGN (a new section) and the Phase 2 rows of this plan | The user approves the outline, and DESIGN and PLAN are updated to match. | open |

Implement with: Opus for S5 (detection is the system everything else hangs on) and ST1 (story and
boss design), Sonnet for S3, S6–S9, S11, S12 and S14, and Codex for S1, S2, S4, S10, S13 and S15.
