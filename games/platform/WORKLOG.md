# Platform current status

Updated 2026-12-10 (P8 done; P5 feel gate still open). Shared procedure: [WORKFLOW.md](../WORKFLOW.md). Per-agent activity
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
- P5 built, feel gate pending: `Sword` (startup/active/recovery, attack buffer, side/up/down aim),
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
  resets every enemy. `tests/world_test.gd`. Two choices made in code, not in DESIGN yet: dying also
  resets enemies, and a second death before recovery replaces the old pile.
- P8 done: `GateWarden` (`src/enemies/gate_warden.gd`): sleeps until the hero is within 10 m, then
  cycles cleave → lunge → slam (`data/enemies.json` "gate_warden"), each with an orange windup and a
  harmless recovery; never flinches; 14 health. Defeat grants `Abilities.WALL_JUMP`
  (`src/player/abilities.gd`, a static set: kept through death and rest, lost when the game closes)
  and the Warden stays down. `PlayerMotor` gains wall cling (hold toward a wall while falling: slide
  at 2.5 m/s, air dodge back) and wall jump (push 9 m/s, 3 m high, 0.14 s input lock, 0.1 s wall
  coyote); `Player.wall_side` from two side rays. Test room widened to the right (bounds 56 × 18):
  Warden's yard x 15–37, shaft x 38–42 entered under its left wall, climbing to `RampartHigh`
  (top y 11). `tests/warden_test.gd`, `tests/wall_jump_test.gd`; all eight suites pass.
  Choices made in code, not in DESIGN yet: the three attacks and their counters, the Warden staying
  down for the session, and the unlock lasting only for the session (no saving).
  P1–P8 local only, not committed. Export refreshed with P8 (`out/Platform.exe`).

## Next action
- **User:** P5 feel gate still open (the user said "move on" without a verdict): play the room —
  dummy, spikes, soldier under the middle ledge, bat above it, sentinel on the high ledge. Also try
  P7 by hand: kill something, die, walk back to the pile; rest at the shrine on the left (E).
- **User:** try P8: walk right past the spikes to wake the Warden; learn cleave (jump it), lunge
  (jump or dodge through), slam (be in the air when it lands); then climb the far-right shaft.
- **Claude (Opus):** `BUILD task P10 from PLAN.md` once P9 lands (or the user says to go grey).
  **Codex:** P9 (knight hero), after the user approves P5.
