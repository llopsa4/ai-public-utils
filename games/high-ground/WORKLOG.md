# High Ground current status

## Mode

**Codex + Claude.** One named [PLAN.md](PLAN.md) unit per session.

## Current state

- High Ground 0.1.1 is active in the local Windows Game Library and the installed executable passed startup. The public release is pending authorization.
- HG8 expanded the floor to 76 × 76 m with ten perches and cover across the map. The camera follows the selected robot at the original zoom, and targets spawn near that robot. The six headless suites and Windows package fixture passed.
- Normal runs start with the wheeled Booster Trike. The Split-tail Interceptor is the rapid-fire recruit. The optional `--rig-preview` opens both chassis side by side with the close-up camera, a paused run clock and no target spawning. Press C to toggle between the close-up and the follow camera.
- HG7 is complete. The Windows x64 playtest is at `out/HighGround.exe`. The standalone restart passed. At 1920 × 1080 on the UHD 620, 100% world scale averaged 171.69 fps (p95 8.34 ms, p99 10.10 ms). Use 100% on the target laptop. [TESTING.md](TESTING.md#hg7-2026-12-21) records both passes.
- HG6 is complete: upgrade offers at 35 s and 70 s from `data/upgrades.json` (squad: damage, range; individual: fire rate, dash cooldown), recipient selection by slot with a back step, squad effects kept in `Run` and applied to every robot including later recruits, personal effects tied to roster slots, and the HUD showing them. `tests/run_test.gd` passes.
- HG5 is complete: `Run` owns the 90 s clock, seeded recruit draws at 15 s and 50 s, the choice and results states and the full restart; `RunHud` shows the time, mode, slots and panels. `tests/run_test.gd` passes.
- HG4 is complete: per-robot autofire, 3 HP test blocks that walk to the nearest ground robot (or the foot of an occupied perch), tracers and a destruction total on `Targets`. `tests/autofire_test.gd` passes.
- HG3 is complete: E ground posts, right-click perch orders with a cone preview, left-click confirm, Esc cancel, boost ascent, R recall, perch reservation and world-space cones. `tests/posts_test.gd` passes.
- HG2 is complete: a reusable hover robot, the numbered roster, solo and squad movement, switching and a collision-aware dash. The headless squad test passes.
- HG1 is complete. Godot 4.6.3 imports the arena, the startup smoke test passes and the game opens windowed. The Windows export preset is configured for HG7.
- The project docs and HG1–HG8 runtime files are local and uncommitted on `v3` at `821a3a55`. No published output was rebuilt.
- Agent activity lives in the [Claude handoff](handoff/from-claude.md) and [Codex handoff](handoff/from-codex.md).

## Next action

Playtest the expanded arena in Windows Game Library or from `out/HighGround.exe`. HG1–HG8 are complete.
