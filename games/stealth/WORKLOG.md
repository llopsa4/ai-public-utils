# Red Earth current status

Updated 2026-12-10, after S3. Shared procedure:
[WORKFLOW.md](../WORKFLOW.md). Per-agent activity and requests: [from Claude](handoff/from-claude.md),
[from Codex](handoff/from-codex.md). Per-unit history lives in the git log and the PLAN.md rows, not
here.

## Mode
- **Claude only (Codex paused)** since 2026-12-10, at the user's request
  ([modes](../WORKFLOW.md#modes-and-ownership)). Claude does every Codex task except image
  generation, which would be queued for Codex in [from Claude](handoff/from-claude.md). Switching
  back to Codex + Claude needs a new instruction from the user.

## Current state
- S1 and S2 are complete. The Godot project opens the greybox at 854×480 with nearest-neighbor
  scaling and an elevated view behind Khai's stand-in. The room has collidable walls, cover and a
  tunnel mouth. The fog presets and reusable
  blob shadow live under `data/` and `src/render/`.
- Import, both headless tests and a temporary Windows release startup passed. At 1080p the
  1,800-frame run with the revised camera measured 7.36 ms p99 on the Intel UHD 620. See
  [Testing](TESTING.md).
- The S1, S2 and S3 project files, tests and docs are uncommitted on `v3` at `c015d0c4`. The
  standard [Windows preview](<out/Red Earth.exe>) contains S3.
- S13 is complete. All six approved portraits are available under the standard asset names in
  `art/portraits/`, local and uncommitted. The six PNGs passed 128×128 and transparency checks.
  Godot import and both headless tests passed.
- S3 is complete; the user approved the feel gate on 2026-12-10. Khai moves, quiet-walks, cycles stance, presses against walls and toggles first
  person; the camera follows from behind with per-zone tilt and distance; actions are rebindable.
  `tests/player_test.gd`, the smoke test and the render test pass (6.68 ms p99 at 1080p).
- S4 is built and awaits the user's look approval. Khai is the Quaternius Superhero body (the user
  chose the muscular build), dressed by `art/source/build_characters.py`. There is a guerrilla model
  for S6. Fourteen clips each, all tests pass, and the 1080p p99 is 7.00 ms. The
  [Windows preview](<out/Red Earth.exe>) contains S4. Review images are in `out/comparison/s4-*.png`.

## Next action
- **User:** play the preview and approve S4's look, or ask for changes.
- **Claude:** after approval, mark S4 done and start S5 (detection core, Opus).
