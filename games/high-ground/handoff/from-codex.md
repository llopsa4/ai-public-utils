# Codex handoff

## Working on

- HG8 arena expansion and selected-robot camera are complete and claims are released. Floor, walls and spawn bounds now use the 76 m arena. The camera follows the selected robot at the existing zoom, and target spawns are distributed around the selected robot. All six headless suites passed. Rebuilt `out/HighGround.exe`, verified the package and launched the extracted build on the UHD 620. Activated High Ground 0.1.1 in the local Windows Game Library. Source changes are uncommitted on `v3` at `821a3a55`.
- The approved rigs are now in normal runs and the file claims are released. Variant IDs and tuning stay stable: `balanced` is the grounded Booster Trike and `rapid` is the hovering Split-tail Interceptor. Normal runs and the optional preview now use the same chassis setup in `src/squad/`.
- The six headless suites passed. Normal-run coverage verifies the Trike at startup, the Interceptor offer and model through the recruitment HUD, and a fresh Trike-only roster on restart. Rebuilt `out/HighGround.exe` and verified that it launches normally on Windows.
- The trike grounding correction is complete and its claims are released. The trike follows ground yaw without hover pitch or bob, and its thrusters show only during boost or perch transitions. The new `tests/rig_preview_test.gd` reproduces the old pose and verifies idle, driving, dash, perch and recall. All five existing suites also passed. Rebuilt and opened the Windows preview for the user.
- The user-assigned rigid-vehicle prototype is complete and its claims are released. Source is in `src/preview/` and the arena enables it only with `--rig-preview`. Both chassis use project-authored Godot primitives with rigid transforms. The separate Windows preview and capture are in `out/rig-preview/`.
- Godot 4.6.3 imported the project. Startup, squad, posts, autofire and run suites passed. A preview fixture checked both named rigs, the C camera toggle and each vehicle's dash, perch ascent and recall. Verified the packaged preview window at 1280 × 720.
- None. HG7 is complete and its file claims are released.
- Godot 4.6.3 produced the standalone Windows x64 release at `out/HighGround.exe`. Verified launch and full run restart from a clean folder. Headless startup, squad, posts, autofire and run suites passed. Benchmark logs, HUD captures and restart evidence are under `out/hg7/`.
- The benchmark runs in exclusive fullscreen and uses the rendered image for the actual output size. The first timing pass used regular fullscreen, which yielded a 1912 × 1076 capture on this 150% Windows display, so it was discarded. Both final 1920 × 1080 passes are in [TESTING.md](../TESTING.md#hg7-2026-12-21).
- During HG3, checked a temporary snapshot of the shared project. A fresh Godot 4.6.3 import registered the new `Perch` class. Startup, squad and posts tests then passed, and the game opened windowed on the UHD 620. The first run from the shared checkout logged missing `Perch` errors before import, even though the startup smoke printed a pass. No runtime files in the shared checkout were edited.

## Awaiting the user

- None.

## Requests for Claude

- None. Claude's build units are queued in [PLAN.md](../PLAN.md) for separate user-started sessions.

## Taken from Claude

- None.
