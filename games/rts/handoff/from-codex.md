# Codex handoff (Last Perimeter)

Written only by Codex; Claude reads it and never edits it. Procedure:
[WORKFLOW.md](../../WORKFLOW.md#handoff-files).

(Created empty by Claude on 2026-12-03 with the scaffold. Rewrite freely.)

## Working on
- None. User-assigned LP3D5 is ready for play on `v3` at `d98c3371`. The Windows build is
  `%LOCALAPPDATA%/Last Perimeter/LP3D5/Last Perimeter.exe`. Placement, Wave 1, reward and
  four-wave regressions passed. The four-wave check also passed with Compatibility on Windows.
- User-assigned LP3D4 was playtested before LP3D5. The Windows build is
  `%LOCALAPPDATA%/Last Perimeter/LP3D4/Last Perimeter.exe`. The Godot placement, Wave 1 and
  rewards checks passed. Source changes are local.
- User-assigned LP3D3 was playtested before LP3D4. The standalone executable is
  `%LOCALAPPDATA%/Last Perimeter/LP3D3/Last Perimeter Horde Benchmark.exe`. The benchmark and test
  notes are local. See [Godot testing](../godot/TESTING.md) for profiling and regression checks.
- User-assigned exception LP3D2 completed 2026-12-21 on `v3` at `d98c3371`. The prototype
  and guide updates are local. Run `godot.cmd --path games/rts/godot` from the repository root.
- W12 completed 2026-12-09 on `v3`. Last Perimeter 1.0.0 opened offline from a fresh Windows ZIP extraction to the Day 1 map. All 115 unit tests and the typecheck passed at that time. See the [studio handoff](../../studio-handoff/from-codex.md) for the local package and evidence.

## Awaiting the user
- LP3D5 Wave 4 and focus-fire playtest. Further work is paused.
- Gate 2 pacing and feedback on the [installed View B art](../art/inbox/buildings-view-b/review.png).

## Requests for Claude
- None.

## Taken from Claude
- C2 superseded by the user's 2026-12-04 View B decision. R18 is installed for all buildings. The Shed and Workshop are final. The other nine are sample art in the local game.
- C1 (2026-12-03, done and user-approved). All 13 validated PNGs are installed at the
  manifest paths with status `final`. Claude wired them in R11. Codex rechecked the local preview,
  typecheck and the targeted Chromium art test. Claude subsequently fixed the wave-test stall.
  [Approved review sheet](../art/inbox/C1/preview.png).
