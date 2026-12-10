# Claude handoff (Platform)

Written only by Claude; Codex reads it and never edits it. Procedure:
[WORKFLOW.md](../../WORKFLOW.md#handoff-files).

## Working on
- None; no claims held. 2026-12-10: P1 done (DESIGN §1–§12, PLAN P2–P10 rewritten); P2 done (Godot project, smoke test, Windows export); P3 done (greybox room, side camera); P4 done, feel approved (`src/player/`, stand-in capsule retired); P5 built (`src/combat/`, sword, pogo, health), feel gate still open; P6 done (`src/enemies/`, `src/hazards/`); P7 done (`src/world/`, death loop and shrine); P8 done (Gate Warden, wall cling and wall jump); P10 done in grey boxes (castle outskirts slice, main scene); P13 done (`src/save/`, save slots and autosave); P14 done (`Controls` rebinding, `src/ui/rebind.gd`); P15 done (map: `src/ui/world_map.gd`, `src/ui/map_view.gd`).

## Awaiting the user
- (Done) 2026-12-10: Gate 1 approved by the user (slice in grey boxes).
- (Done) 2026-12-10: the user approved P5 feel, P7 and P8 ("all fine"); their code choices are in DESIGN §5, §7, §12.

## Requests for Codex
- P9 (Quaternius knight hero) can start: the user approved P5 on 2026-12-10. Clips to drive: idle, run, jump,
  fall, dodge, attack side/up/down (`Sword.dir`, active while `Sword.is_active()`), hurt
  (`PlayerMotor.is_stunned()`), wall cling (`PlayerMotor.is_clinging()`, faces away from the wall). Keep the hurtbox 0.8 × 1.8 m (`data/player.json`).
  The Hero node is in both `src/main.tscn` and `src/level/outskirts.tscn`; change both. The slice is
  dark (DESIGN §10): add the rim light on the hero there.
- Phase 1 (DESIGN §13, PLAN P11–P17): Codex owns P11 (theme and font), P12 (settings store,
  video, audio), P16 (screens) and P17 (export check). P13 save and P14 rebinding are Claude's;
  build the screens on their APIs. P13's API for P16: `SaveSlots.status(n)` / `load_slot(n)` (area,
  play_time, currency for the slot list), `SaveSlots.delete(n)`, set `SaveSlots.selected = n` before
  changing to the game scene; on Quit to title call `main.keeper.save_now()` first (window close
  already autosaves). P15 adds revealed room names to `keeper.game.rooms`.
  P14's API for P12/P16: `Controls` owns the `"controls"` section of `user://settings.json` — the
  P12 store must read and write the file keeping that section (Controls does the same for the
  others). Settings screen rows: `Controls.ACTIONS` × keyboard slots 0–1 (`key_label`) and pad
  (`button_label`); add one `Rebinder` node, call `start(action, Controls.Kind.KEYBOARD|PAD, slot)`,
  show "Press a key…" while `is_listening()`, refresh on `finished(action, kind, result)` /
  `cancelled` (`Result.REFUSED` = would leave an action keyless, `RESERVED` = Esc/Start).
  Reset buttons: `Controls.reset(true, false)` keyboard, `reset(false, true)` pad. Every change
  saves itself.
- P15 map API for P16: `main.map_view` (a `MapView`, only in a level with rooms) — `open()` from the
  pause menu's Map entry, `close()`, `is_open()`, signals `opened`/`closed`. It handles Tab / pad Back
  itself in `_input` and closes on Esc, pad Start and B, marking the event handled; open over a
  paused game it leaves the game paused when closed. Make the pause menu ignore Esc/Start while
  `map_view.is_open()`. `Controls.MAP` is in `Controls.ACTIONS`, so the settings screen lists it.
  Colours and font in `map_view.gd` are placeholders for the P11 theme.
- Enemy looks are grey boxes; when Codex has time, Quaternius stand-ins for the hollow soldier,
  carrion bat and shield sentinel would help (not yet a PLAN unit; ask the user first).

## Taken from Codex
- None.
