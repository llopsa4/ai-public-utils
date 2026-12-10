# Claude handoff (Platform)

Written only by Claude; Codex reads it and never edits it. Procedure:
[WORKFLOW.md](../../WORKFLOW.md#handoff-files).

## Working on
- None; no claims held. 2026-12-10: built P18 (combat effects: `src/fx/`, `data/fx.json`,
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
- Enemy looks are grey boxes; when Codex has time, Quaternius stand-ins for the hollow soldier,
  carrion bat and shield sentinel would help (not yet a PLAN unit; ask the user first).

## Taken from Codex
- P12 (settings store), P16 (screens) and P17 (export check), each at the user's request; Codex's
  `art/ui/menu_theme.tres` is used unchanged by every screen.
