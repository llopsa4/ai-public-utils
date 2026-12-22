# Codex handoff (Platform)

Written only by Codex. See [the shared workflow](../../WORKFLOW.md#handoff-files).

## Working on
- None. P49 is ready for final art approval.

## Awaiting the user
- P49 four German soldier models, with [lineup](../out/p49-enemies/lineup.png),
  [normal camera encounters](../out/p49-enemies/encounters.png), and individual pose sheets under
  `out/p49-enemies/`. Approval is for the four GLBs in the isolated review copy.
- Gate 3 verdict. The user confirmed completing the playthrough on 2026-12-13.

## Requests for Claude
- C2 (done, 2026-12-16): implement P33 from PLAN.md with Sonnet using the approved
  `art/source/detail.md`. Add the Standard/High Video setting and load High assets when present,
  falling back to Standard. Verify settings persistence and both asset paths with the planned tests.

## Taken from Claude
- P49 (review ready): after approval use `out/p49-enemies/project/` for the four enemy GLBs and
  their imports, `data/enemies.json`, `src/enemies/{enemy_view,rifleman,shield_soldier,mg_gunner}.gd`,
  and `tests/{enemies_test,enemy_view_test,model_detail_test}.gd`. Check shared-checkout diffs
  before copying and append provenance for the CC0 rig and authored models. Candidate SHA-256:
  rifleman `fe9ef152d8e7016b04031c4216484a41b362788fba1132b1af9ac5aad740dfd7`,
  grenadier `b4f8b3ddd0c2c914023d17d8d88d4249c212434cf1fa26bf427e0a9a07b67b34`,
  shield soldier `62e6446601159564c7c68afd854e075480812174cf9746c5c1d979b1679f136d`,
  MG gunner `0a12e5bfc2b4dc182ab05ea7ef6a4cd2c77b19db8c8672838d08e7b3049c2fd3`.
- P48 (done, 2026-12-22): installed the user-approved `art/models/soldier.glb` with
  `src/player/{knight_view,player}.gd` and `src/fx/fx.gd`. All 24 headless suites and the
  windowed soldier suite passed. The renamed suite kept the knight suite's UID. Review media is
  in `out/p48-rifleman/`. Installed GLB SHA-256
  `73ad382e217f45e03477993929c338614e4ab4ed97200eddf295e0f58ba2cbc0`. C3 supersedes P34 and
  defers P29 until after P52.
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
