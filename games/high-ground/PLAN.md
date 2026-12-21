# High Ground build queue

The approved prototype is in [DESIGN.md](DESIGN.md). Start a fresh Claude or Codex session in `games/high-ground/` for each unit. Say `BUILD HG1 from PLAN.md`, substituting the next pending ID. Plan model: **Sonnet**. Codex owns the scaffold and export units. Claude Sonnet owns the gameplay units under the default Codex + Claude workflow.

## Common instructions

- Read [AGENTS.md](AGENTS.md), [WORKLOG.md](WORKLOG.md), both handoffs ([Claude](handoff/from-claude.md), [Codex](handoff/from-codex.md)), and the assigned unit below. Read only the additional inputs named by that unit. Section numbers refer to [DESIGN.md](DESIGN.md).
- Check the existing diff and handoff claims before working. Treat the unit's writes as its scope. The common writes are this plan's status, WORKLOG, your handoff, and CHANGELOG for player-visible changes. Godot may create UID sidecars for files in scope.
- Run the Godot import and available headless suites at each delivery. Record the actual checks and unresolved items in the handoff. Release the claim, set the unit status with the date, and record the next pending unit in WORKLOG. Deliver one unit per session.
- Stop at the assigned acceptance check. Add unrelated improvements to the handoff for later discussion. Follow the [shared workflow](../WORKFLOW.md) for coordination and the [repository rules](../../AGENTS.md) for Git actions.

## HG1 · Launchable greybox

**Status:** Done 2026-12-20. **Owner:** Codex. **Depends on:** Markdown delivery.

- **Read:** DESIGN §§1, 6, [DEVELOPMENT.md](DEVELOPMENT.md), [TESTING.md](TESTING.md) HG1, [art/STYLE.md](art/STYLE.md), [hardware budget](../HARDWARE.md). Use [Downlink's project file](../downlink/project.godot) and [export preset](../downlink/export_presets.cfg) as setup patterns.
- **Write:** `.gitignore`, `project.godot`, `export_presets.cfg`, `src/arena/arena.tscn`, `tests/smoke_test.gd`.
- **Deliver:** One Godot 4.6.3 Compatibility project that opens to a fixed-camera 3D greybox. Build the floor, boundaries, low blockers, two structures with landing and base markers, a starter spawn marker and a static primitive hover robot. Frame the whole arena at the design size. Set the Windows x64 export destination to `out/HighGround.exe`.
- **Done when:** Headless import, the startup smoke test and a windowed start pass. The floor, both marked perches and the starter are in view.

## HG2 · Hover movement and squad switching

**Status:** Done 2026-12-20. **Owner and model:** Claude Sonnet. **Depends on:** HG1.

- **Read:** DESIGN §§2, 6, TESTING HG2, `project.godot`, `src/arena/arena.tscn`, `tests/smoke_test.gd`.
- **Write:** `project.godot`, `src/arena/arena.tscn`, `src/squad/robot.tscn`, `src/squad/robot.gd`, `src/squad/squad.gd`, `data/robots.json`, `tests/squad_test.gd`.
- **Deliver:** Replace the starter stand-in with a reusable primitive robot scene. Add the numbered roster, selection, named movement actions, solo/squad toggle and collision-aware dash. Expose robot addition and active-robot lookup to later units. Allow a headless fixture to add two robots while retaining the single starter in the normal startup scene.
- **Done when:** The fixture exercises solo and squad movement, switching without position changes, each robot's independent dash cooldown, empty roster slots and dash collision. Check movement, facing and propulsion cues from the game camera.

## HG3 · Hold orders and perches

**Status:** Done 2026-12-20. **Owner and model:** Claude Sonnet. **Depends on:** HG2.

- **Read:** DESIGN §§2–3, TESTING HG3, `project.godot`, `src/arena/arena.tscn`, `src/squad/robot.gd`, `src/squad/squad.gd`, `tests/squad_test.gd`.
- **Write:** `project.godot`, `src/arena/arena.tscn`, `src/arena/perch.gd`, `src/squad/robot.gd`, `src/squad/squad.gd`, `src/squad/post_preview.gd`, `tests/posts_test.gd`.
- **Deliver:** Wire ground holds, perch selection with a direction preview, reservation, propulsion ascent, and recall descent. Expose whether a robot is posted or transitioning and its posted aim direction to combat. Show the planned cone and assigned posts in world space.
- **Done when:** A test covers cancel, valid and duplicate perch orders, selection during ascent, squad movement with a posted robot, and recall from ground and elevated posts. A windowed pass verifies distinct position and facing cues at both heights.

## HG4 · Independent autofire and test targets

**Status:** Done 2026-12-20. **Owner and model:** Claude Sonnet. **Depends on:** HG3.

- **Read:** DESIGN §§3–4, 6, TESTING HG4, `src/arena/arena.tscn`, `src/arena/perch.gd`, `src/squad/robot.gd`, `src/squad/squad.gd`, `data/robots.json`.
- **Write:** `src/arena/arena.tscn`, `src/combat/autofire.gd`, `src/combat/targets.gd`, `src/combat/target.tscn`, `src/combat/target.gd`, `data/targets.json`, `tests/autofire_test.gd`.
- **Deliver:** Add per-robot automatic targeting, cone and line-of-sight checks, damage, short tracers, target motion and destruction. Expose the destruction total to the run controller. Cap the live target count using the data file.
- **Done when:** The headless check proves range, cone and cover handling, an elevated shot over low cover, parallel fire and one destruction count per target. In a windowed run, two posted robots cover different lanes and targets stay at ground level.

## HG5 · Timed run and recruitment

**Status:** Done 2026-12-20. **Owner and model:** Claude Sonnet. **Depends on:** HG4.

- **Read:** DESIGN §§1, 5–6, TESTING HG5, `src/arena/arena.tscn`, `src/squad/robot.gd`, `src/squad/squad.gd`, `src/combat/autofire.gd`, `src/combat/targets.gd`, `data/robots.json`.
- **Write:** `src/arena/arena.tscn`, `src/squad/robot.gd`, `src/squad/squad.gd`, `data/robots.json`, `src/run/run.gd`, `src/ui/run_hud.tscn`, `src/ui/run_hud.gd`, `tests/run_test.gd`.
- **Deliver:** Add the three variant data entries, seeded recruit draws, safe ground spawning, recruitment panels, roster HUD, results and full restart. The run controller owns the clock, seeded selection and choice state. Keep the HUD responsible for display and choice input.
- **Done when:** A seeded test begins with one robot, verifies two distinct unowned offered variants at each recruitment, pauses the clock and combat during choices, reaches three controllable robots and shows results at 90 seconds. Restart restores the initial arena and roster.

## HG6 · Squad and individual upgrades

**Status:** Done 2026-12-21. **Owner and model:** Claude Sonnet. **Depends on:** HG5.

- **Read:** DESIGN §§5–6, TESTING HG6, `src/run/run.gd`, `src/ui/run_hud.tscn`, `src/ui/run_hud.gd`, `src/squad/robot.gd`, `src/squad/squad.gd`, `src/combat/autofire.gd`, `data/robots.json`, `tests/run_test.gd`.
- **Write:** `src/run/run.gd`, `src/squad/robot.gd`, `src/squad/squad.gd`, `src/combat/autofire.gd`, `src/ui/run_hud.tscn`, `src/ui/run_hud.gd`, `data/upgrades.json`, `tests/run_test.gd`.
- **Deliver:** Add both timed upgrade offers and recipient selection. Keep the squad's effects in run state and individual effects tied to stable roster slots. Apply upgrades to the live combat and dash settings and show them in the HUD.
- **Done when:** A seeded run takes a squad effect before the second recruit and a personal effect afterward. Verify inheritance by the later recruit, a personal effect on the chosen slot only, exclusion of earned effects, pauses during selection and full reset.

## HG7 · Windows playtest export and benchmark

**Status:** Done 2026-12-21. **Owner:** Codex. **Depends on:** HG6.

- **Read:** DESIGN §1, [DEVELOPMENT.md](DEVELOPMENT.md), TESTING HG7, [hardware budget](../HARDWARE.md), `project.godot`, `export_presets.cfg`, `src/arena/arena.tscn`, `src/run/run.gd`, `src/ui/run_hud.gd`, `src/combat/targets.gd`, `tests/run_test.gd`.
- **Write:** `project.godot`, `export_presets.cfg`, `src/arena/arena.tscn`, `src/run/benchmark.gd`, `src/ui/run_hud.tscn`, `src/ui/run_hud.gd`, `tests/run_test.gd`, [TESTING results](TESTING.md#results) and ignored `out/` output.
- **Deliver:** Add a 100% and 67% world render setting with crisp native-size HUD. Provide a benchmark path in the export that starts a reproducible 30-target encounter with three firing robots. Package the Windows release locally and record the launch and measurement commands.
- **Done when:** The export starts from a clean folder and a normal run can be restarted. At 1080p output measure both world scales using the TESTING protocol and verify HUD clarity. If the measured build misses 60 fps, record the results and the best verified scale in TESTING.

## HG8 · Expanded arena and follow camera

**Status:** Done 2026-12-21. **Owner:** Codex. **Depends on:** HG7.

- **Deliver:** Expand the playable floor to 76 × 76 m, distribute perches and cover, and follow the selected robot at the original orthographic zoom. Keep automatic target spawning within reach as the squad moves across the larger floor.
- **Done when:** The camera follows movement, elevation and selection. Wall collision, spawning, perch orders and a complete run pass. Export and verify the updated local Windows playtest.

Implement with: Codex for HG1 and HG7–HG8. Claude Sonnet for HG2–HG6.
