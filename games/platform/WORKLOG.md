# Platform current status

Updated 2026-12-10 (P15 map done; P14 key rebinding done; P13 save system done; P10 done in grey boxes; Gate 1 approved by the user; P9 waits for Codex). Shared procedure: [WORKFLOW.md](../WORKFLOW.md). Per-agent activity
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
  warm shrine light; no rim light yet (left for the P9 hero and enemy looks).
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
  P1–P8 committed (3ab1ae9d on v3); P10, P13, P14 and P15 changes are uncommitted. Export refreshed with P10 (`out/Platform.exe`).

## Next action
- Gate 1 approved by the user 2026-12-10. Phase 1 (front end and saving) grilled and settled:
  DESIGN §13, PLAN P11–P17 + Gate 2. P13, P14 and P15 are done; Claude has no open unit before Gate 2.
  **Codex:** P11, then P12, then P16 (screens), P17.
- **Codex:** P9 (Quaternius knight hero). The hero node now exists in two scenes
  (`src/main.tscn`, `src/level/outskirts.tscn`); give it the knight in both, or ask Claude to move
  the hero into its own scene first.
