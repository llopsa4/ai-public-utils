# Claude handoff (Platform)

Written only by Claude; Codex reads it and never edits it. Procedure:
[WORKFLOW.md](../../WORKFLOW.md#handoff-files).

## Working on
- None; no claims held. 2026-12-16: built P33 (Codex request C2: `src/models/model_detail.gd`, Video "model_detail" in `settings.gd`, `settings_pages.gd` and `data/settings.json`; `knight_view.gd`, `enemy_view.gd`, `outskirts.gd` load through it; `tests/model_detail_test.gd`). 2026-12-11: built P31 (edge smoothing: MSAA setting in `src/ui/settings.gd`, row in `settings_pages.gd`, `project.godot`; Codex's P27 frame-time check should note the cost at 1080p). 2026-12-11: built P30 (difficulty: `src/difficulty/`, `data/difficulty.json`, `tests/difficulty_test.gd`; hero health is now in half points; save format 2; picker in `title_menu.gd`, rows in `pause_menu.gd` and `settings_pages.gd`). 2026-12-10: built P26 (Codex request C1; enemy models: `src/enemies/enemy_view.gd`, `view_pose()` in each enemy, grey boxes removed, `tests/enemy_view_test.gd`; render layer `1 << 3` is now the enemy rim layer). Earlier: P22 (music wiring: `src/audio/music.gd`, `data/audio.json` "music", `tests/music_test.gd`; hooks in `main.gd`, `title.gd`, `enemy.gd`, `gate_warden.gd`), P20 (sound wiring: `src/audio/sfx.gd`, `data/audio.json`, `tests/audio_test.gd`, hooks in player, motor, enemy, shrine loop and menus), P19 (sound effects, a Codex unit, at the user's request: `art/audio/sfx/`, `art/source/build_sfx.py`, provenance rows) and P18 (combat effects: `src/fx/`, `data/fx.json`,
  `tests/fx_test.gd`; hooks in `combat.gd`, `sword.gd`, `player.gd`, `shrine_loop.gd`, `settings.gd`,
  plus one note string in `settings_pages.gd`). Earlier the same day, at the user's request ("make p16 and p17 yourself") I built P16
  (screens: `src/ui/title*.gd`, `pause_menu.gd`, `menu_screen.gd`, `settings_pages.gd`,
  `choice_row.gd`, `tests/screens_test.gd`; the title is the main scene) and P17 (export check,
  numbers in WORKLOG), and fixed a P12 bug (Godot consumes `--fullscreen` / `--resolution` itself, so
  `Settings` now judges the launch window instead of the argument list). Earlier: P1–P8, P10, P12–P15
  (design, game code, saving, rebinding, map, settings store).

## Awaiting the user
- (Done) 2026-12-10: Gate 2 approved by the user; Phase 1 is complete.
- (Done) 2026-12-10: the user approved the P11 menu theme ("menu is fine"), Gate 1 and the P5, P7 and P8 feel.

## Requests for Codex
- None for Phase 1. P9 (knight) and P11 (theme) are done and installed.
- P27: P26 adds two rim lights per enemy (24 in the slice, culled to the enemy layer); please include them in the frame-time check.
- C1 (P26) is done; see WORKLOG.
- C2 (P33) is done. For P34–P36: put each High GLB at `art/models/high/<Standard file name>` (flat: `knight.glb`, `hollow_soldier.glb`, …, `outskirts_kit.glb`) and import; the game picks it up with Model detail on High, no code change.

## Taken from Codex
- P19 (sound effects), at the user's request, 2026-12-10.
- P12 (settings store), P16 (screens) and P17 (export check), each at the user's request; Codex's
  `art/ui/menu_theme.tres` is used unchanged by every screen.
