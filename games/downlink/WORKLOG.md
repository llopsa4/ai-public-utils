# Downlink current status

Updated 2026-12-19 after the D45 build. Shared procedure: [WORKFLOW.md](../WORKFLOW.md).
Per-agent activity and requests: [from Claude](handoff/from-claude.md),
[from Codex](handoff/from-codex.md). Per-unit history lives in the git log and the PLAN.md rows, not
here.

## Mode
- **Codex + Claude** (default). Follow the owners in [PLAN.md](PLAN.md).

## Current state
- D1 and D2 are complete. The canyon greybox uses the approved 640×360 default. Import and both
  headless tests passed again on 2026-12-17. The 2026-12-16 1080p benchmark measured 4.78 ms p99
  at that resolution. See [TESTING.md](TESTING.md).
- D13–D15c are local and uncommitted on `v3` at `821a3a55`. D13 touches project settings,
  interface scripts and scenes, art and capture tests. D14 adds the title staging, wordmark and
  title-only particles. D15 adds generators, flipbooks, a decal and GLBs under `art/`.
  D15b adds the review sheets under `art/concepts/ships/`.
  D15c installs the new ship and debris models, their Blender generators and collision radii.
  The published Windows release remains `downlink-v0.1.0` and was not rebuilt.

- D3 is complete. The user approved flight on 2026-12-18. The leader flies (WASD with drift, nose to the mouse, Space dash with
  invulnerability) inside invisible room bounds, through rebindable actions in `src/input/`.
  Smoke, render and flight tests pass; 1080p p99 4.55 ms at 640×360.

- D4 is done: left click fires a homing missile for one of three charge segments; hulls, the HUD
  bar and two grey practice targets (stand-ins until D5). All four headless tests pass.

- D5 is complete. The user approved the fighter encounter on 2026-12-18.
- D6 is complete. The user approved both ships, and the main project uses the Blender-restyled
  models. Import, all five headless suites and a standalone Windows launch passed on the
  installed project. The review build measured 7.62 ms p99 at 1080p on the Intel UHD 620.

- D7 is complete. `art/STYLE.md` holds the look, palette, portrait format (six frames) and the
  operator Ines Varga, approved by the user on 2026-12-18, with the portrait prompt.
- D8 is complete. Six approved 512×512 Ines portrait frames are installed. Import, all six
  headless suites, the graphical dialogue test and a standalone Windows launch passed.
- D9 is complete. The user approved the opening briefing text and dialogue box.
- D10 is complete. The title opens the mission. After the briefing, both endings pause combat
  and offer Restart and Quit. Godot import, seven headless suites and a graphical room-flow
  check passed. Captures are under `out/d10/`.
- D11 is complete. A clean-folder title launch and all seven headless suites passed. Three
  1080p combat benchmark passes measured 5.73, 6.61 and 7.71 ms p99 on the Intel UHD 620.

- Phase 2 (art pass) was grilled with the user on 2026-12-18: DESIGN §13, `art/STYLE.md`, PLAN
  rows D12–D16.
- Gate 1 passed on 2026-12-18. The user judged the look, the flight feel and the charge-bar
  missile good, after playing the room with the D15c ships and the D16 effects.
- D12 is complete. The user approved the canyon and ship finishes. The main project has the
  reviewed canyon scene, models, textures and art sources. Import and all seven headless
  suites passed after installation. The reviewed assets measured up to 8.79 ms p99 at 1080p.
  Captures and raw timings are under `out/d12/`.
- D13 is complete. The user approved it on 2026-12-18. Combat telemetry, the briefing, both endings and the menu
  share the 640×360 console theme and Kenney pixel font. Import and the seven headless suites
  passed during implementation. The final windowed combat, enemy, dialogue and room suites passed.
  At 1080p with the 640×360 render setting, the graphical render check measured 5.29 ms p99
  on the Intel UHD 620. Full-size captures and logs are under `out/d13/`.
- D14 is complete. The user approved it on 2026-12-18. The title has a 640×360 live canyon, hovering leader,
  smoking wreck, drifting dust and a pixel wordmark. Import, the headless smoke and room
  suites, and windowed room flow passed. The title measured 4.83 ms p99 at 1080p on the
  Intel UHD 620. The full-size capture and motion preview are under `out/d14/`.
- D15 is complete. The user approved it on 2026-12-18. The contact sheet and four loops are in `out/d15/`.
  Godot import and all seven existing headless suites passed. The review staged the five GLBs and
  the scorch in Godot's 640×360 canyon. All 36 atlas frames have clear margins. D16 owns runtime
  wiring and the combat performance measurement.
- D15b is complete. The user approved both concepts on 2026-12-18.
- D15c is complete. The user approved it on 2026-12-18. Both VTOL models, the 0.84 collision
  radii and the rebuilt wreck and debris are installed. Import and the graphical checks passed.
  The enemy separation check failed once and passed on rerun; the other six headless suites
  passed on the first run. The reviewed Windows candidate measured up to 6.68 ms p99 at 1080p.
  Captures, test logs and raw timings are in `out/d15c/`.
- D16 is complete. The user approved the effects in play on 2026-12-18. All §13 effects are wired through `src/fx/`
  and `data/fx.json`. Import and eight headless suites (with the new effects test) passed. The
  worst case (three fighters exploding together) measured up to 9.57 ms p99 at 1080p. See
  [TESTING.md](TESTING.md#d16-results).
- The user discarded the D17 canyon landmark preview. D18 installation is cancelled. Downlink
  uses the existing canyon.
- D19 v1 was approved in play and installed in D20. The user then approved the v2 cursor resize
  correction. The main project matches the seven-file approved v2 manifest. On `v3` at
  `821a3a55`, local D13–D16 and D20 changes remain uncommitted. D20 touches the manifested
  HUD and cursor files, the combat test and project records. No published build was rebuilt.
- D20 v2 import, all eight headless suites and the Windows combat, resize, restart and title
  checks passed. The slowest 1080p combat pass measured 6.25 ms p99 at 640×360 internal
  on the laptop. See [TESTING.md](TESTING.md#d20-installation-verification).

- The user approved the glass cockpit design (DESIGN §16). PLAN D21–D24 split the work into
  a crisp interface foundation, menus, a playable combat and menu review at 1280×800 and
  1920×1080, and installation after approval.
- D21 is complete in the isolated [D23 v1 review project](out/d23/v1/D21.md) on local
  `v3` at `821a3a55`. The output-resolution glass panel sits over the 640×360 feed.
  Godot import and all eight headless suites passed. Windows resize preserved aim and HUD
  projection at 1280×800, 1920×1080 and 1280×800 again. The installed project runtime
  and published build were untouched.
- D22 is complete in the same [D23 v1 review project](out/d23/v1/D22.md) on local
  `v3` at `821a3a55`. The title, briefing and both result screens use the shared glass theme.
  Import, all eight headless suites and graphical layout and controls at 1280×800 and
  1920×1080 passed. Only the isolated candidate runtime was edited.

- D23 v1 was approved in play on 2026-12-18. D24 installed the approved glass cockpit
  in the main project. The installed files match the [D24 record](out/d24/installed-files.txt)
  and keep the original Downlink user-data directory. Import, all eight headless suites,
  and graphical room, combat and resize checks at 1280×800 and 1920×1080 passed.
  The slowest of three installed 1080p combat passes was 10.20 ms p99 on Intel UHD 620.
  [D24 captures and logs](out/d24/D24.md). Installation and project records are local
  and uncommitted on `v3` at `821a3a55`. The published release was untouched.

- The user approved the [floating HUD](out/d24/floating/Review.md) and its one-file manifest
  was installed. Open instruments and the lead drone schematic are in the main project.

- The roadmap (hub base, vehicles, onboarding ladder) was grilled on 2026-12-18: DESIGN §17.
- D25 is complete (2026-12-18). Hull stages (intact, damaged ≤66%, crippled ≤33%) slow the
  leader and fighters to 85% and 70%; the dash is unaffected. Import and all eight headless
  suites passed. Local and uncommitted on `v3`.
- D26 is complete. The user approved it on 2026-12-18. The leader and fighters trail stage-specific smoke and
  their exhaust sputters when crippled. The cockpit warning and schematic use the hull stages.
  Import, all eight headless suites and a local Windows export startup check passed.
  The slowest 1080p pass with the leader and all three fighters smoking was 15.89 ms p99.
  Changes to the effects, HUD, data, tests and records are uncommitted on `v3` at `821a3a55`.
  The published build was not rebuilt. See the [D26 playtest](out/d26/Review.md).

- Phase 4 (the Canyons run) was grilled on 2026-12-18: DESIGN §18, PLAN rows D27–D35.
- D33 is complete and the user approved the [enemy concept sheet](art/concepts/enemies/enemies_sheet.png)
  on 2026-12-18. The three source sheets are local on `v3` at `821a3a55`. The [review](out/d33/Review.md)
  records the PNG dimensions and the five gameplay-size grey silhouettes checked. No runtime or published
  build changes were needed for D33.
- D27 is complete (2026-12-18). The Canyons run chains seven data-defined rooms
  (`data/rooms.json`). The rooms use four cover layouts, waves enter from the canyon edges, and
  room 7 has a second wave. A grey exit beacon fades to the next room. Hull carries over and the
  charge refills. Room 7 ends in "Canyons clear" and returns to the title. Link lost restarts at
  room 1. The session's `RunState` autoload counts runs, rooms cleared and unlocks. Import and
  all eight headless suites passed. Captures are in `out/d27/`. The finale's frame time is not
  measured yet. Local and uncommitted on `v3`.
- D28 is complete (2026-12-19) and awaits the user's play check. From room 4 a clear lights two
  beacons with grey icons: Upgrade (a glass panel to pick one of three run-only boosts from
  `data/rewards.json`) and Repair (+40% hull). Upgrades reset on a new run. Import and all eight
  headless suites passed (263 room checks). Captures are in `out/d28/`. Local and uncommitted on
  `v3` at `821a3a55`. The published build was not rebuilt.
- D29 is complete (2026-12-19) and awaits the user's play check. The Ravager autocannon fires
  while left click is held (7.5 rounds a second, 1.2 s of fire per segment, no refill while
  firing, a full segment to restart after running dry; rocks stop rounds). Tab or the wheel swaps
  weapons in 0.3 s, and the HUD names both weapons over the charge cells. From run 2 the New
  weapon route adds it for the rest of the run, at most once. Import and all eight headless
  suites passed (combat 114, room 270 checks). The HUD capture is in `out/d29/`. Grey stand-in
  rounds until D34. Local and uncommitted on `v3` at `821a3a55`.
- D34 is complete. The user approved the [review](out/d34/review/Review.md) and its 48 files
  were installed on local `v3` at `821a3a55`. All installed hashes matched after import.
  All eight headless suites and graphical captures passed alongside D31. The slowest 1080p p99
  was 12.57 ms in room 6 and 16.08 ms in room 7's second wave. [Installed checks](TESTING.md#d34-installed-canyons-art).
  Local and uncommitted. No active Codex claims or published rebuild.

- D30 is complete (2026-12-19) and awaits the user's playtest of the full run. Grey stand-ins:
  the gun turret (room 3, alone: solid, fires bursts only after 0.5 s of unbroken sight, rocks
  block it), the interceptor (room 5, alone: 40 hull, chases faster than the leader and harder
  after a damaged one, three-needle bursts then a break) and the heavy gunship (room 7, with two
  fighters: 320 hull, slow, a five-bolt 64° fan every 2.8 s after a pulsing windup, alternate fans
  shifted by half a gap). Rooms 4, 6 and 7's second wave mix them. Turrets stand at fixed spots
  from `data/rooms.json`. Import and all eight headless suites passed. Capture in `out/d30/`.
  Local and uncommitted on `v3` at `821a3a55`.
- D31 is complete (2026-12-19) and awaits the user's approval of the text. Ines speaks once per
  session at each trigger: the turret, interceptor and gunship debuts (rooms 3, 5, 7), the first
  room carrying the autocannon, the first two-beacon route choice (room 4) and Canyons clear.
  Lines live in `data/dialogue/<id>.json` and play in the briefing box once the room is visible.
  Import and all eight headless suites passed (room 284 checks). Local and uncommitted on `v3`.
- D35 produced a local [Windows x64 playtest build](out/d35/release/Downlink.exe) from the
  uncommitted Downlink tree on `v3` at `821a3a55`. The clean-folder launch and all eight headless
  suites passed. The [D35 results](TESTING.md#d35-canyons-windows-playtest) record the 1080p
  benchmark. The published release was untouched.

- Phase 4 is complete. The user played the D35 build through the full Canyons run and approved
  D28–D31 (routes, autocannon, the three enemies, Ines's lines) and D35 on 2026-12-19.
- Phase 5 (the surface base) was grilled on 2026-12-19: DESIGN §19, PLAN rows D36–D45.

- D36 is complete (2026-12-19). The base concept brief is in
  [art/STYLE.md](art/STYLE.md#base-concept-brief-assignment-r4): friendly teal-only lighting, one
  model per building covering sealed and lit, outline rules, sizes, and the shelf layout sketch
  (u ±12, v ±11).

- D37 (R4) was approved by the user on 2026-12-19. The [surface base concept sheet](art/concepts/base/base_sheet.png)
  shows both states, the game-size outlines and the shelf layout. All seven PNGs passed dimension
  and decode checks. [Review](out/d37/Review.md). Art and records are local and uncommitted on
  `v3` at `821a3a55`. The published release was untouched.

- D38 is complete (2026-12-19). Each kill pays its kind's `salvage` (fighter 3, turret 4,
  interceptor 4, gunship 15; a full run pays 124 from 29 kills). `RunState` keeps the total
  `salvage` and the run's `run_kills` and `run_salvage` (reset on a new run). A Salvage route
  reward (25, stack icon) is in the pool, and the combat HUD has a top-left Salvage counter with a
  "+n" flash. Import and all eight headless suites passed (the room test also plays run 2 to room
  5). Captures in `out/d38/`. Local and uncommitted on `v3`. Nothing is saved to disk yet (D39).

- D39 is complete (2026-12-19). `src/game/save_game.gd` reads, validates and writes one versioned
  JSON (`user://save.json`); `RunState` saves at the start of a run, after each room clear, at the end
  of a run and when the window closes mid-run, and loads a save still marked in progress as a link
  drop (`link_dropped`). The title (`title.gd`) shows Continue and New game (confirm before
  erasing) with a save, or New game alone. Until D40, Continue loads the save and starts a run. Import
  and all nine headless suites passed. Captures in `out/d39/`. Local and uncommitted on `v3`.

- D40 is complete (2026-12-19). `src/base/base.tscn` (extends the mission scene; `base_flow.gd`,
  `building.gd`, `data/base.json`) is one fixed shelf on the battle camera: the Canyons room with its rocks
  moved to the edges, the five grey building stand-ins (turned 45° like the ships, door on the lower-right or
  lower-left face, zone on the apron in front of it, name tag or SEALED), the drone at full hull on the
  arrival spot with its weapons locked (`ShipAbilities.locked`; the cockpit shows a dim WEAPONS LOCKED in
  place of the charge cells). Hovering on the pad fills a 1.5 s ring of 24 segments, flying off resets it,
  a full ring fades to room 1 (`RunState.launch()`). Both endings show the run report (rooms cleared, enemies
  destroyed, Salvage recovered) with one button, Return to base (`result.gd`); Continue lands at the base once
  a run has ended. The first arrival unlocks `fabricator`. Import and all ten headless suites passed
  (new `tests/base_test.gd`). Captures in `out/d40/`. Local and uncommitted on `v3`.

- D41 is complete (2026-12-19). `src/game/pause_menu.tscn` is a child of the mission and the base scene.
  Esc (a new `pause` action, sharing the key with `dialogue_skip`) pauses behind the glass panel: Resume,
  Abandon run and Quit to title in a run, Resume and Quit to title at the base. Abandon run calls
  `RoomFlow.abandon()` (Link lost report, Salvage and rooms kept); Quit to title is `RunState.quit_to_title()`
  (saves with the run still in progress, fades to the title). A dialogue still takes Esc first. The menu
  refuses to open over any other pause, a fade, a briefing, the Upgrade panel or an end screen. Import and
  all ten headless suites passed. Capture in `out/d41/`. Local and uncommitted on `v3`.

- D44 is approved and installed (2026-12-19). Five finished buildings replace the base
  placeholders. The Fabricator's shutter retracts and its lights turn teal, while dust
  drifts past the sealed buildings. The [installed results](out/d44/installed/Results.md)
  record 43 matching files, ten passing headless suites and 11.49 ms worst p99 at 1080p
  on the D41 snapshot. Local and uncommitted on `v3` at `821a3a55`. The published release
  was untouched.

- D42 is complete (2026-12-19) and awaits the user's play check. Flying into the Fabricator's zone opens
  its glass panel (`src/base/fabricator_panel.*`), which pauses the base and so holds the drone. Four tracks
  from `data/fabricator.json` (hull +10%, charge refill −8%, dash cooldown −10%, field repair +5% hull per
  room start), three ranks each at 30, 60 and 100 Salvage. Buy greys out when short and reads MAX when full;
  the keys 1–4 buy; Esc or Close shuts it and sets the drone just outside the zone. Each purchase saves.
  Ranks apply to every room's leader before the run's boosts. Import and all eleven headless suites
  passed on the tree with D44 installed (new `tests/fabricator_test.gd` 84 checks, base 213, room 422).
  Capture and record in [out/d42/](out/d42/D42.md). Local and uncommitted on `v3`.

- D43 is complete (2026-12-19) and awaits the user's approval of the text. Ines now speaks at the base:
  `base_link_lost.json` or `base_canyons_clear.json` on the first arrival (once the fade ends),
  `fabricator_first.json` before the Fabricator panel first opens (the panel opens when the line ends), the
  full opening on a save's first launch only, and a pool of five one-line `launch_1..5.json` for later
  launches (never the same twice in a row). All eleven headless suites pass. Local and uncommitted on `v3`.

- D45 is ready for player sign-off (2026-12-19). The local [Phase 5 Windows playtest](out/d45/Playtest.md)
  uses a separate save directory. Clean start and 11 headless suites passed. The 1080p benchmarks
  peaked at 10.93 ms p99 at the base, 11.74 ms with the Fabricator open and 14.29 ms in the finale.
  The project remains uncommitted on `v3` at `821a3a55`. The published release was untouched.

## Next action
- Phase 6 first-wingman scope is approved and recorded in DESIGN §20 and PLAN D55–D59. Claude
  Sonnet drafted Sefa Marlow, a ship stand-in and the Lounge introduction in D55. Godot loaded
  both lines and resolved the stand-in model. The user reviews the draft before D56. No active claim.
- User: play the [updated Phase 5 build](out/base-spacing/release/Downlink.exe) and review [Ines’s new lines](out/d45/Ines.md).
- The player ship tops out at 15 m/s, base stations are farther apart, and the Fabricator has
  a 1.05 m activation radius by the door. Six affected suites, the windowed base check and
  Windows startup passed. Local on `v3` at `d98c3371`, with no active claim or published rebuild.
- Leader acceleration increased from 32 to 48 in `data/leader.json`. In room 2, reaching full
  speed took 10 physics ticks instead of 15 at 60 Hz. Flight, combat and effects tests and Windows
  startup passed. Local on `v3` at `d98c3371`, with no active claim or published rebuild.
- D49 adds the F9 enemy wipe and fivefold arenas with a follow camera. Local on `v3` at
  `d98c3371`. Eleven headless suites, a graphical boundary check and Windows startup passed.
  The finale measured 10.83 ms p99 at 1080p. [Verification](TESTING.md#d49-debug-panel-and-larger-arenas).
  No active claim or published rebuild.
- Dash dust fix is local on `v3` at `d98c3371` in `src/fx/fx.gd`, with a regression in
  `tests/fx_test.gd` and a changelog entry. Flight and effects tests passed. A windowed
  particle check measured the dust under the requested floor position, and the Windows
  export started with the Phase 5 profile. No active claim or published rebuild.
- D50–D54 are local and uncommitted on `v3` at `d98c3371`, with no active claim. Rooms, route
  rewards and beacon flow, the report and Fabricator, and their tests and records changed.
  The [solo-loop Windows playtest](out/solo-loop/Playtest.md) uses a separate save profile and
  awaits player sign-off. Import, standalone startup, ten headless suites and the windowed
  playthrough passed. The existing interceptor speed assertion fails and the active finale
  exceeds its 1080p target. [Verification](TESTING.md#d50d54-solo-loop-playtest).
- The user approved D48 on 2026-12-22. All ten v2 manifest files are installed and hash-verified,
  local and uncommitted on `v3` at `d98c3371`. Godot import, the eleven headless suites and the
  windowed playthrough passed. Installed active finale p99 was 15.54 and 14.19 ms at 1080p.
  No active claim or published rebuild. [Verification](TESTING.md#d48-installed-canyons-finale).
