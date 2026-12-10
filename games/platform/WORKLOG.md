# Platform current status

Updated 2026-12-10 (Phase 1 complete: Gate 2 approved). Shared procedure: [WORKFLOW.md](../WORKFLOW.md). Per-agent activity
and requests: [from Claude](handoff/from-claude.md), [from Codex](handoff/from-codex.md).
Per-unit history lives in git log and the PLAN.md rows, not here.

## Mode
- **Codex + Claude** since 2026-12-10 (default): Claude designs and writes new or tricky gameplay
  code; Codex sources and builds models in Blender and integrates them
  ([modes](../WORKFLOW.md#modes-and-ownership)).

## Current state
- P1 done: DESIGN §1–§12 settled (dark-fantasy metroidvania with roguelike/RPG elements, fallen
  knight, sword combat, castle-outskirts first slice); later topics listed under DESIGN *Deferred*.
- P2 done: Godot 4.6.3 project (GDScript, Compatibility, 1280×720), grey `src/main.tscn`, Windows
  export to `out/Platform.exe`, `tests/smoke_test.gd`.
- P3 done: greybox room from `data/test_room.json`, stand-in capsule locked to the z = 0 plane
  (temporary arrows + Space movement), leading side camera (`data/camera.json`), `tests/camera_test.gd`.
  (P4 replaced the stand-in with `src/player/`.)
- P4 done (feel approved by the user 2026-12-10): `PlayerMotor` (run, variable jump, coyote, buffer, dodge + i-frames, one air dodge),
  `data/player.json`, `tests/player_test.gd`. Controls: A/D or arrows, Space jump, Shift dodge;
  pad stick/d-pad, A, B.
- P5 done (feel approved by the user 2026-12-10): `Sword` (startup/active/recovery, attack buffer, side/up/down aim),
  `Combat` (one hit per swing, pogo, hazards), `Health`; motor gains hurt knockback + stun, pogo
  bounce, strike recoil; hitstop on hits. Training dummy and a spike strip (P6 stand-in) placed from
  `data/test_room.json`; dying respawns at the room spawn (P7 replaces). Numbers: `data/weapons.json`,
  `data/player.json`. Controls: J or X strike, W/S or up/down aim; pad X strike, stick/d-pad aim.
  `tests/combat_test.gd`.
- P6 done: `src/enemies/` (Enemy base; HollowSoldier, CarrionBat, ShieldSentinel, each with an
  orange telegraph; decisions in `think()` for headless tests), `EnemySpawner` from room data,
  `data/enemies.json`. Spikes moved to `src/hazards/` and return the hero to the last safe ledge
  (`Player.last_safe`). Strikes can be blocked (sentinel front) with a stronger recoil. Collision
  layers: 1 world, 2 hero, 3 enemies. Enemies have `reset()` ready for P7. `tests/enemies_test.gd`.
- P7 done: `src/world/` — `ShrineLoop` (death loop), `Shrine`, `Remains`, `Wallet`, `WorldDisplay`;
  numbers in `data/world.json`, shrine placed from `data/test_room.json`. Defeated enemies pay
  currency (`Enemy.slain`); dying drops the wallet as Remains on the floor under the death spot and
  respawns the hero at the last shrine rested at (room spawn before any); touching the Remains
  recovers it. Resting (E, pad Y, within reach, on the floor) refills health, lights the shrine and
  resets every enemy. `tests/world_test.gd`. Played and approved by the user 2026-12-10; its two
  code choices (dying resets enemies; a second death loses the old pile) are now in DESIGN §5.
- P8 done: `GateWarden` (`src/enemies/gate_warden.gd`): sleeps until the hero is within 10 m, then
  cycles cleave → lunge → slam (`data/enemies.json` "gate_warden"), each with an orange windup and a
  harmless recovery; never flinches; 14 health. Defeat grants `Abilities.WALL_JUMP`
  (`src/player/abilities.gd`, a static set: kept through death and rest, lost when the game closes)
  and the Warden stays down. `PlayerMotor` gains wall cling (hold toward a wall while falling: slide
  at 2.5 m/s, air dodge back) and wall jump (push 9 m/s, 3 m high, 0.14 s input lock, 0.1 s wall
  coyote); `Player.wall_side` from two side rays. Test room widened to the right (bounds 56 × 18):
  Warden's yard x 15–37, shaft x 38–42 entered under its left wall, climbing to `RampartHigh`
  (top y 11). `tests/warden_test.gd`, `tests/wall_jump_test.gd`; all eight suites pass.
  Played and approved by the user 2026-12-10; the attack set, the Warden staying down and
  session-only unlocks are now in DESIGN §5, §7 and §12.
- P10 done in grey boxes (the user said go ahead before P9): `src/level/outskirts.tscn` is now the
  main scene; `Outskirts` (extends the TestRoom builder) from `data/levels/outskirts.json`: 7 camera
  rooms in one continuous world — Road (spawn, shrine), Broken rampart (pillar between two spike
  pits, bat), Courtyard (ledges, gallery with sentinel, floor spikes), Gatehouse (Warden), Gate
  tower (wall-jump shaft), Upper rampart and Postern walk (back west; a hole drops beside the
  shrine). 11 enemies + Warden. `RoomCamera` pans the camera bounds between rooms and snaps on
  respawn. Lighting per §10: dark background, ambient, depth fog, cool moon, two backdrop layers,
  warm shrine light. P9 adds rim light to the hero.
  `src/main.tscn` still runs the old test room (tests use it). `tests/slice_test.gd` plays start →
  Warden → gate tower → upper rampart → postern drop with scripted input (ordinary enemies cleared
  first). All nine suites pass.
  Frame time on the target laptop (exported, AC power, vsync off, `-- --measure` tour of all
  rooms): 1280×720 avg 4.0 ms, p95 10.1, p99 15.0, max 25.2; 1920×1080 fullscreen avg 5.2 ms,
  p95 9.6, p99 11.1, max 27.8. Within the 11 ms p95 aim; the max spikes come at the probe's teleports.
- P13 done: `src/save/` — `SaveGame` (format 1: area, abilities, beaten bosses, last shrine id,
  currency, remains, map rooms for P15, play time; anything else is refused), `SaveSlots`
  (`user://saves/slot_<n>.json`, n = 1–3; write via a temp file; a refused file is kept as `.bad`
  before being overwritten; `delete`, `status`; `selected` for the P16 slot select, else
  `-- --slot n`; no slot = no saving), `SaveKeeper` (loads the slot into the world, counts play time
  while unpaused, autosaves on rest, unlock, boss defeat and window close; `save_now()` for quit to
  title). `Abilities` gained `events.granted`, `owned()`, `restore()`; `Enemy.set_down()`,
  `is_boss()`, `save_id()`; shrines have ids (`shrine_<n>` unless the data names one).
  `tests/save_test.gd`; all ten suites pass. Not checked by hand in a window (headless run with
  `--slot 1` loads cleanly).
- P14 done: `Controls` (`src/player/controls.gd`) now holds a binding table: two keyboard slots
  and one pad button per action (stick fixed on move and aim). `bind_key`, `bind_button`,
  `clear_key`, `reset(keyboard, pad)`, `key_label`, `button_label`; a used key or button swaps
  slots; taking another action's only key into an empty slot is refused; Escape and pad Start are
  reserved. Overrides are saved in the `"controls"` section of `user://settings.json` (other
  sections kept); a broken or conflicting section falls back to the defaults. `Rebinder`
  (`src/ui/rebind.gd`) captures the next key or button (keyboard and pad kept apart; Escape/Start
  cancel; runs while paused). `tests/controls_test.gd`; all eleven suites pass. Not checked by hand
  (no screen yet; P16 adds it).
- P15 done: `WorldMap` (`src/ui/world_map.gd`: revealed rooms, doors, markers) and `MapView`
  (`src/ui/map_view.gd`: the screen). `RoomCamera.entered(room_name)` reveals rooms (at the start,
  after a respawn and on walking in); `WorldMap.revealed` is the keeper's `game.rooms` array itself,
  so reveals are saved with the next autosave. A door is the edge segment shared by two rooms that
  touch edge to edge (overlapping rooms, like the postern drop onto the road, get none); drawn as a
  gold line on that segment, shown when either side is revealed. Markers (hero, shrines, undefeated
  bosses at their spawn, remains) show only in revealed rooms. New `Controls.MAP` (Tab, pad Back,
  rebindable). `MapView.toggle()` pauses the game and restores the previous pause state on close;
  `open()`/`close()` are for the P16 pause menu's Map entry; Esc, pad Start and B close it.
  `tests/map_test.gd`; all twelve suites pass. Looked at in a window (screenshot): draws as designed.
  Platform through P15 is committed at `v3` HEAD `c015d0c4`.
- P9 done: the approved 1,788-triangle knight and ten animation clips are installed in the
  outskirts and test room through `src/player/hero.tscn`. The hero retains the 0.8 × 1.8 m hurtbox.
  Godot import and all 14 headless suites passed. The pose test also passed at 1280 × 720 on the
  UHD 620, including the three active strike windows. Screenshot: `out/p9-installed/outskirts.png`. Source, rebuild steps and
  approval are recorded in `art/source/knight.md` and `art/PROVENANCE.md`.
- P11 done: `art/ui/menu_theme.tres` uses EB Garamond (OFL), pale text, dark translucent panels
  and a gold focus edge. Godot 4.6.3 import and all 13 headless suites passed. A 1280 × 720
  outskirts preview passed a scripted keyboard focus check on the UHD 620. Gamepad navigation
  and screen integration are part of P16. The user approved the menu look on 2026-12-10. P9/P11 assets, code, tests and records are uncommitted.
  Published output was not rebuilt.

- P12 done (built by Claude as a user-assigned exception): `Settings` (`src/ui/settings.gd`,
  defaults in `data/settings.json`): `video` (fullscreen, resolution from a list of four, vsync),
  `audio` (master, music, effects 0..1 on buses from `default_bus_layout.tres`) and `gameplay`
  (hitstop, screen_shake) in `user://settings.json` beside the `controls` section (each writer keeps
  the other's). `Settings.ensure()` runs from `Main._ready`; `set_value(section, key, value)`
  validates, applies and saves; `reset(section)`; bad or hand-edited values fall back to defaults. A
  `--resolution`/`--fullscreen`/`--windowed` flag wins at startup. `Player` skips the hitstop freeze
  when it is off; screen shake is stored only. `tests/settings_test.gd`; all 15 suites pass. Checked
  in a real window: resolution, vsync, fullscreen and back apply. Fullscreen uses the desktop size.

- P16 done (built by Claude at the user's request, "make p16 and p17 yourself"): `src/ui/title.tscn`
  is the main scene: `Title` (foggy outskirts view, frozen, camera drifting along the road) over
  `TitleMenu` (Start → three slots, Delete with a Cancel-first confirmation; Settings; Quit).
  `PauseMenu` (Esc or pad Start; Resume, Map, Settings, Quit to title, which saves first) is added
  by `Main` to every level; the map hides it while open and returns to it. Shared: `MenuScreen`
  (pages, back stack, focus memory, the P11 theme), `ChoiceRow` (left/right and Enter), and
  `SettingsPages` (Video, Audio, Gameplay on `Settings`; Controls on `Controls` and `Rebinder`,
  Delete clears a key). Godot 4.6 ships no pad events on `ui_accept`/`ui_cancel`, so `MenuScreen`
  adds A and B. `-- --slot n` and `-- --measure` on a cold start still skip the menus.
  `tests/screens_test.gd` walks title → slots → delete → settings → rebind → game → pause → map →
  quit to title with scripted input and sweeps every page for focus reachability; all 16 suites
  pass. Looked at in a window (screenshots of every screen). Pad navigation is tested through the
  `ui_*` actions, not with a physical pad.
- P17 done (same request): `export_presets.cfg` now also packs `art/ui/*.txt` (the EB Garamond
  licence). Exported from an empty folder to one `Platform.exe`, then driven with real key presses:
  it opens to the title; a change of master volume went to `%APPDATA%/Platform/settings.json`;
  starting slot 1 and quitting to title wrote `%APPDATA%/Platform/saves/slot_1.json` (play time
  10.7 s); a second launch showed the slot, continued it and closing the window saved 20.1 s. The
  test files were deleted afterwards. A saved 1600×900 window size applies with no flags.
  Frame time, exported, AC power, vsync off, `-- --measure` tour of all rooms: 1280×720 avg 2.31 ms,
  p95 3.88, p99 4.69, max 13.59; 1920×1080 fullscreen avg 5.37 ms, p95 9.56, p99 10.63, max 25.06.
  Within the 11 ms p95 aim. Found and fixed a P12 bug on the way: Godot consumes `--fullscreen` and
  `--resolution` itself, so `Settings` never saw them in `OS.get_cmdline_args()` and overrode the
  window; it now judges by the window Godot opened (`Settings._video_on_command_line`).

- P18 done (feel awaits the user): procedural combat effects in `src/fx/`, numbers in `data/fx.json`.
  `Fx` (one node beside the hero, `Fx.of(hero)` finds or makes it; no scene edits) spawns one-shot
  `CPUParticles3D` bursts that free themselves: hit sparks along the blow, blue block sparks flying
  back, red hurt sparks, enemy death (grey puff, harder shake for a boss), hero death, and shrine
  rest (gold motes plus a warm light pulse). `SlashTrail` is an arc on the hero drawn from the sword's
  hitbox ellipse during the active frames, then fading (cosmetic only; the knight view's older sweep
  box is untouched). `ScreenShake` moves the camera's own `h_offset`/`v_offset` (so `SideCamera` is
  unchanged), reads `Settings.screen_shake_enabled()` every frame, and puts the picture back when
  off or paused. Hooks: `Combat.strike` also returns `points` and `blocked_points`, `Sword` has a
  `swing_started` signal, `Player` and `ShrineLoop` call `Fx`. The settings page note no longer says
  shake does nothing. `tests/fx_test.gd`; all 17 suites pass. Looked at in a window (screenshot of
  a strike on the dummy): sparks and arc draw; spark sizes were then enlarged from 0.09 to 0.14.
  Not measured for frame time (P27 does that).

## Next action
- Gate 2 approved 2026-12-10: Phase 1 is complete. Phase 2 (polish the first slice) is grilled and planned: DESIGN §14, PLAN P18–P27. P18 is built; the user judges its feel by playing (tune `data/fx.json`). Next: P19 (Codex, sound effects), then P20 (Sonnet, audio wiring).
