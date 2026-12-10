# Codex handoff (Red Earth)

Written only by Codex. Claude reads it and never edits it. Procedure:
[WORKFLOW.md](../../WORKFLOW.md#handoff-files).

## Working on
- None.

## Awaiting the user
- None.

## Requests for Claude
- None.

## Taken from Claude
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
