# Testing

Import the project, then run `godot --headless --path . --script res://tests/house_test.gd`, `res://tests/cass_rig_test.gd` and `res://tests/motion_sync_test.gd`. Use the non-Mono `Godot_v4.6.3-stable_win64_console.exe` (the Mono `godot` on PATH crashes headless), and keep the editor setting `filesystem/import/blender/blender_path` pointed at Blender, or the import stops at the Quaternius `.blend` and leaves the models stale.

`motion_sync_test.gd` drives the scene at 60 fps and checks that animation follows the 10 Hz simulation: the takedown kill lands while Cass's hand is at full reach, the throw and bite show their contact on the effect tick, a spotted, abandoned or moved-off takedown leaves the clip at once, pause holds the pose, and retry restarts from idle. For the matching visual review, `godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie out/comparison/dw3e-sync.avi --script res://tests/dw3e_capture.gd` stages a prone doorway crawl, a takedown, a spotted takedown with a bite, and a lure throw, and writes stills of each contact to `out/comparison/dw3e/`.

Exercise selection and movement, crouching, takedown, lure, crates, the roof reveal, and retry in the exported Windows build. Compare the included actors, crates, and opening dialogue with the Phaser baseline. The first slice uses Normal tuning and the base layout.

For visual review check the approach and the interior at 1280×720 and 1920×1080. On the [target laptop](../HARDWARE.md), use `-- --benchmark` for the encounter or `-- --benchmark --crowd` for the render test with 60 extra animated zombies. Add `--reduced` to test 75% 3D render scale. The benchmark drops the first five seconds, runs 30 seconds with VSync disabled, and reports p95 and p99 frame times. Run on AC power.

## DW2 results

- The headless suite passed. It includes a complete run from the original spawns using the regular move, attack and crate orders. Separate checks cover the one-second takedown, lure, occlusion, roof reveal, and scene retry.
- The standalone Windows export loaded with its original dialogue and Blender assets from a clean directory containing only the executable. Run it with `-- --smoke` for the repeatable startup check.
- Reviewed the approach and interior at both resolutions. The screenshots are in `out/`.
- The EliteBook at native 1920×1080 and 100% render scale measured 13.78 ms p95 and 16.61 ms p99 in the encounter. The separate test with 60 extra instanced zombies measured 13.33 ms p95 and 14.82 ms p99. Its extra figures exercise rendering only.

## DW3F results

The user accepted the local Windows preview on 2026-12-10. At 1920×1080 with 75% 3D render scale, the tuned encounter measured 27.78 ms p95 and 29.44 ms p99. With 60 extra animated zombies it measured 28.57 ms p95 and 30.49 ms p99. Both p99 results exceed the original 16.7 ms target. The export passed its startup check. [Windows preview](<out/DW3F Playtest/Dead Woods DW3F.exe>) · [Matched gameplay clips](out/comparison/dw3f/comparison.mp4)
