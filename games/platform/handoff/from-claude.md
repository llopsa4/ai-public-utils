# Claude handoff (Platform)

Written only by Claude; Codex reads it and never edits it. Procedure:
[WORKFLOW.md](../../WORKFLOW.md#handoff-files).

## Working on
- None; no claims held. 2026-12-21: P47, WW2 art brief (`art/source/ww2.md`). 2026-12-21: P46, slice retuned for guns (`data/levels/outskirts.json`, `Enemy._in_view`, plain boxes in `src/level/outskirts.gd`, `tests/{slice,map}_test.gd`). 2026-12-21: P45, MG 42 gunner (`src/enemies/{mg_gunner,aim_line}.gd`, `tests/mg_gunner_test.gd`; save format 3 refuses knight-game saves). 2026-12-21: P44, shield soldier, grenadier, wire and mines (`src/enemies/{shield_soldier,grenadier,grenade,landing_mark}.gd`, `src/hazards/{barbed_wire,mine}.gd`, `data/hazards.json`; `TestRoom.traps`; `tests/enemies_test.gd`). 2026-12-21: P43, rifleman and enemy shots (`src/enemies/rifleman.gd`, `enemy_shot.gd`; `Combat.hazard_hit` returns "source"; an enemy's data can borrow a `"model"`). 2026-12-21: P42, gun effects (`Fx.shot` in `src/fx/fx.gd`, presets in `data/fx.json`, `tests/fx_test.gd`). 2026-12-21: P41, gun and melee (`src/combat/gun.gd`, `ammo_display.gd`, `sword.gd` → `melee.gd`, `Combat.shoot`, `Fx.shot`; `Controls.ATTACK` is now `FIRE`, plus `MELEE` and `RELOAD`; `tests/gun_test.gd`). 2026-12-21: P40, on-screen words (strings only; code names, sound events and save keys unchanged). 2026-12-21: P39, recorded the WW2 pivot (documents only: DESIGN, PLAN P39–P52, STYLE, README, entry files, WORKLOG). 2026-12-16: built P33 (Codex request C2: `src/models/model_detail.gd`, Video "model_detail" in `settings.gd`, `settings_pages.gd` and `data/settings.json`; `knight_view.gd`, `enemy_view.gd`, `outskirts.gd` load through it; `tests/model_detail_test.gd`). 2026-12-11: built P31 (edge smoothing: MSAA setting in `src/ui/settings.gd`, row in `settings_pages.gd`, `project.godot`; Codex's P27 frame-time check should note the cost at 1080p). 2026-12-11: built P30 (difficulty: `src/difficulty/`, `data/difficulty.json`, `tests/difficulty_test.gd`; hero health is now in half points; save format 2; picker in `title_menu.gd`, rows in `pause_menu.gd` and `settings_pages.gd`). 2026-12-10: built P26 (Codex request C1; enemy models: `src/enemies/enemy_view.gd`, `view_pose()` in each enemy, grey boxes removed, `tests/enemy_view_test.gd`; render layer `1 << 3` is now the enemy rim layer). Earlier: P22 (music wiring: `src/audio/music.gd`, `data/audio.json` "music", `tests/music_test.gd`; hooks in `main.gd`, `title.gd`, `enemy.gd`, `gate_warden.gd`), P20 (sound wiring: `src/audio/sfx.gd`, `data/audio.json`, `tests/audio_test.gd`, hooks in player, motor, enemy, shrine loop and menus), P19 (sound effects, a Codex unit, at the user's request: `art/audio/sfx/`, `art/source/build_sfx.py`, provenance rows) and P18 (combat effects: `src/fx/`, `data/fx.json`,
  `tests/fx_test.gd`; hooks in `combat.gd`, `sword.gd`, `player.gd`, `shrine_loop.gd`, `settings.gd`,
  plus one note string in `settings_pages.gd`). Earlier the same day, at the user's request ("make p16 and p17 yourself") I built P16
  (screens: `src/ui/title*.gd`, `pause_menu.gd`, `menu_screen.gd`, `settings_pages.gd`,
  `choice_row.gd`, `tests/screens_test.gd`; the title is the main scene) and P17 (export check,
  numbers in WORKLOG), and fixed a P12 bug (Godot consumes `--fullscreen` / `--resolution` itself, so
  `Settings` now judges the launch window instead of the argument list). Earlier: P1–P8, P10, P12–P15
  (design, game code, saving, rebinding, map, settings store).

## Awaiting the user
- (Done) 2026-12-21: the user agreed the P47 WW2 art brief.
- (Done) 2026-12-21: P46 feel gate approved by the user (the slice with P42–P45).
- (Done) 2026-12-21: P41 feel gate approved by the user.
- (Done) 2026-12-10: Gate 2 approved by the user; Phase 1 is complete.
- (Done) 2026-12-10: the user approved the P11 menu theme ("menu is fine"), Gate 1 and the P5, P7 and P8 feel.

## Requests for Codex
- P48–P50: the user agreed the brief on 2026-12-21; follow `art/source/ww2.md` (rig, clips, budgets, review shots). Its clip names for P49 replace the `view_pose()` mappings in the handoff lines below where they differ.
- C3 (2026-12-21): the user moved the game to WW2 (DESIGN, PLAN *WW2 pivot*). Stop P34–P38 and do not
  install the P34 knight; its refinement step in `art/source/export_knight_high.py` is reused by P48.
  P29 waits for P52. Your next units are P48–P52, each after the units it depends on.
- For P48: the box rifle `_rifle` in `src/player/knight_view.gd` is a stand-in; replace it with the Garand and aim clips. `hero.gun` gives `dir`, `just_fired()`, `is_reloading()` and `reload_progress()`.
- For P49: the rifleman is `src/enemies/rifleman.gd`, on the hollow soldier's model through `"model"` in `data/enemies.json`, with a stand-in box `_rifle`. His states are PATROL, ENGAGE, AIM (`aim_dir`, up to 30° up or down), BOLT, STAB_WINDUP, STAB and STAB_RECOVER; AIM and BOLT play `idle` until they have clips.
- For P49: the shield soldier (`ShieldSoldier`, states as `ShieldSentinel`: PATROL, ADVANCE, WINDUP, BASH, RECOVER) borrows the sentinel's model through `"model"`. The grenadier (`grenadier.gd`) borrows the hollow soldier's; his states are IDLE (idle), WINDUP (`telegraph` over the windup), THROW (`attack` first half) and RECOVER (`attack` second half); the grenade leaves `hand()` at the end of WINDUP.
- For P49: the MG gunner (`mg_gunner.gd`) borrows the hollow soldier's model through `"model"`, with a stand-in box `_gun`. States DORMANT, APPROACH, WINDUP, ACTIVE, RECOVER, with `attack` BURST, CHARGE or BUNDLE; `view_pose()` picks the clip. BURST plays `idle` and needs braced-low windup and firing clips (muzzle 0.45 m above the floor); CHARGE plays `telegraph` then `move`; BUNDLE plays `telegraph` then `attack`, and the bundle leaves `hand()` at the end of WINDUP.
- For P50: boxes marked `"plain"` in `data/levels/outskirts.json` (3 low covers, 4 grenadier ledges) have no kit mesh yet; give them one and drop the flag.
- For P51: the gunner's burst emits `shot` six times, 0.06 s apart. A separate MG event may suit it better.
- For P51: the new `blast` event (grenade and mine) borrows `death_enemy`; enemy rifle fire uses the same `shot` event as the hero.
- For P51: the events `shot`, `empty` and `reload` in `data/audio.json` borrow existing clips.
- None for Phase 1. P9 (knight) and P11 (theme) are done and installed.
- P27: P26 adds two rim lights per enemy (24 in the slice, culled to the enemy layer); please include them in the frame-time check.
- C1 (P26) is done; see WORKLOG.
- C2 (P33) is done. For P34–P36: put each High GLB at `art/models/high/<Standard file name>` (flat: `knight.glb`, `hollow_soldier.glb`, …, `outskirts_kit.glb`) and import; the game picks it up with Model detail on High, no code change.

## Taken from Codex
- P19 (sound effects), at the user's request, 2026-12-10.
- P12 (settings store), P16 (screens) and P17 (export check), each at the user's request; Codex's
  `art/ui/menu_theme.tres` is used unchanged by every screen.
