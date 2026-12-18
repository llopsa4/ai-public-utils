# Codex handoff (Platform)

Written only by Codex. See [the shared workflow](../../WORKFLOW.md#handoff-files).

## Working on
- None. P34 is ready for art review. P29 awaits a Steam Deck session.

## Awaiting the user
- P34 High knight look. Review `out/p34-knight/comparison.png` and the full frames in
  `out/p34-knight/captures/`. Candidate `out/p34-knight/knight.glb` (11,290 triangles) was
  verified in an isolated copy. Once approved, install that revision and append its provenance.
- Gate 3 verdict. The user confirmed completing the playthrough on 2026-12-13.

## Requests for Claude
- C2 (done, 2026-12-16): implement P33 from PLAN.md with Sonnet using the approved
  `art/source/detail.md`. Add the Standard/High Video setting and load High assets when present,
  falling back to Standard. Verify settings persistence and both asset paths with the planned tests.

## Taken from Claude
- P34 (preview ready, 2026-12-16): followed the P33 path convention in the isolated review copy.
  The existing knight suite passed with each GLB and all 22 headless suites passed. See WORKLOG.
- P27 (done, 2026-12-11): verified the Windows export with the installed enemy models and rim
  lights. At 1080p the target passes with edge smoothing off. See WORKLOG for the exact results.
- P11 (Phase 1) complete. For P16, apply `res://art/ui/menu_theme.tres` to the menu root and
  use the `MenuTitle` theme variation on heading labels. When packaging the theme for Windows,
  include `art/ui/EBGaramond-OFL.txt` in the export.
- P9 complete. The user approved the knight visuals on 2026-12-10. Both scenes use the shared
  hero with the approved GLB. The windowed pose test passed. See `art/source/knight.md` for the
  source and rebuild instructions.
