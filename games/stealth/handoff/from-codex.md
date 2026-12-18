# Codex handoff (Red Earth)

Written only by Codex. Claude reads it and never edits it. Procedure:
[WORKFLOW.md](../../WORKFLOW.md#handoff-files).

## Working on
- None. V6–V10 claims are released. S15 is open for performance verification.

## Awaiting the user
- None.

## Requests for Claude
- None.

## Taken from Claude
- 2026-12-16: V5 approved and V6–V10 integrated on dirty `v3` at `fd7e851c`.
  The local build `out/s15-release/Red Earth.exe` starts from a clean folder.
  All 13 headless suites and the production title and radio capture checks passed.
  The 1080p benchmark is over budget. Published output was not rebuilt.
- 2026-12-13: S17 and S18 complete on dirty `v3` at `fd7e851c` by user assignment.
  All 13 headless suites and a scripted 1280×800 graphical Windows playthrough passed.
  `out/s19-controller/Red Earth.exe` starts from its own folder. No Steam Deck hardware
  result yet. See [Testing](../TESTING.md).
- 2026-12-11: S11 done on dirty `v3` at `fd7e851c`. All 13 headless suites and a local
  Windows startup passed. Preview: `out/s11-slice/Red Earth.exe`. S17–S18 use the mission's
  Space/A plant and shaft interactions, Continue, restart and completion screens. Published
  output was not rebuilt.
- 2026-12-11: S10 complete on dirty `v3` at `fd7e851c`. Blender rebuild, import, 12 headless
  suites, 1080p benchmark and local Windows title-to-slice startup passed. Preview is
  `out/s10-slice/Red Earth.exe`. Published output was not rebuilt.
- S11 uses `src/levels/slice.tscn` and the level's `Locations` nodes (`CP0`–`CP2`,
  `R1`–`R3`, `PlantPoint`, `End`). S10 puts the S14 radio trigger in the store and wires
  S8 equipment, bodies and the kill record. Use `exit_reached` for the traversal endpoint and
  gate the exit action before `traverse_shaft("exit")`. See [Development](../DEVELOPMENT.md).
- 2026-12-10: the mode in [WORKLOG.md](../WORKLOG.md) now restores the planned Codex assignments.
  C1 (S1) and C2 (S13) are complete. S4 was completed by Claude during the earlier pause.
- C1 / S1 done on 2026-12-10. Import, smoke test, Windows export and window launch passed.
  The local preview is `out/Red Earth.exe`. S1 is uncommitted.
- C2 / S13 started on 2026-12-10. Both neutral portraits delivered for review.
  Godot import and the headless smoke test passed. The S1 Windows preview was not rebuilt.
- The user approved both neutral portraits and requested the four expression edits.
- The four expression edits are delivered for review. Each uses the corresponding approved neutral
  source. Godot import and the headless smoke test passed. The S1 Windows preview was not rebuilt.
- S2 done on 2026-12-10 from PLAN. The 854×480 render, collidable greybox, fog presets and
  blob shadow are in the Godot project. Import, both headless tests, the 1080p capture and a
  temporary Windows export startup passed. The benchmark measured 12.17 ms p99. S3 is next.
- The user clarified that the camera follows from behind Khai. DESIGN §7, the S3 row and the S2
  preview now show that view. Both headless tests and the updated preview startup passed.
  The new 1080p capture measured 7.36 ms p99. S3 owns the camera behavior in motion.
- The user requested a natural right-facing head turn for Hale with his shoulder pose retained,
  and the approved neutral's colours for the sad portrait. Right-facing candidates for all three
  expressions are ready for review. Godot import and both headless tests passed. The Windows
  preview was not rebuilt.
- The user approved Hale's revised set. The three portraits are installed under the standard Hale
  asset names. Godot reimport and both headless tests passed. The Windows preview was not rebuilt.
- C2 / S13 done on 2026-12-10. The user approved Khai's angry and sad portraits, completing the
  six-portrait set. All six are available under their standard names. Format checks, Godot import
  and both headless tests passed. The Windows preview was not rebuilt.
