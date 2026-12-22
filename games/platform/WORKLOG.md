# Platform current status

Updated 2026-12-22 (P49: enemy art review). Shared procedure: [WORKFLOW.md](../WORKFLOW.md). Per-agent activity
and requests: [from Claude](handoff/from-claude.md), [from Codex](handoff/from-codex.md).
Per-unit history lives in git log and the PLAN.md rows, not here.

## Mode
- **Codex + Claude**, confirmed by the user on 2026-12-10. Follow the owners in [PLAN.md](PLAN.md).
  Follow the dependencies and user approvals in the plan.

## Current state
- **WW2 pivot (P39, 2026-12-21, documents only).** The user moved the game from a dark-fantasy knight to
  a WW2 rifleman with firearms (DESIGN, all sections; PLAN *WW2 pivot*, P39–P52). On-screen
  words (P40) and the hero's weapons (P41) have changed so far; the rest of the running game is still
  the knight slice described below. P34–P38 are cancelled, the
  P34 knight preview needs no verdict, and P29 waits for P52.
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

- P19 done (built by Claude at the user's request; the unit is Codex's): 22 CC0 clips in
  `art/audio/sfx/*.ogg` (mono Ogg Vorbis, 165 KB in all), made by `art/source/build_sfx.py` from five
  OpenGameArt packs (artisticdude, Kenney x2, rubberduck, StarNinjas) with one provenance row per clip.
  Names: `strike_1-3`, `hit_1-3`, `block_1-2`, `hurt_1-2`, `telegraph`, `death_enemy`, `death_hero`,
  `dodge`, `jump`, `land`, `wall_cling`, `shrine_rest`, `pickup`, `menu_move`, `menu_confirm`,
  `menu_back` (numbered ones are variants for P20 to pick from at random). Trimmed, balanced per event
  to a target RMS with the peak under -1.5 dBFS. All load in Godot 4.6.3 as `AudioStreamOggVorbis`.
  Chosen by name and measured duration, loudness and brightness, **not heard**: the user judges them
  by playing once P20 wires them, and any clip can be swapped by editing `CLIPS` in the script.
  `telegraph` is one shared clip (no separate boss version).

- P20 done (feel awaits the user): `Sfx` (`src/audio/sfx.gd`, numbers in `data/audio.json`): one node
  under the scene root (made on first use by `Sfx.emit(anchor, event, at)`, survives scene changes,
  plays while paused), 12 voices on the Effects bus, a random variant that never repeats back to
  back, a pitch spread, a per-event cooldown, and for world events an `at` point that fades with
  distance from the hero (full within 9 m, -22 dB at 32 m, silent beyond). Effects volume 0 mutes the
  bus and `play` returns false. `PlayerMotor` gains `jumped(from_wall)`, `dodged` and `clung`
  signals (a cling reports once); hooks: `Player` (strike, jump, dodge, wall cling, land from a fall
  of 4 m/s or more, hurt, hit, block), `Enemy` (telegraph on the first frame of a windup),
  `ShrineLoop` (rest, pickup on recovering Remains, enemy death, hero death), `MenuScreen`
  (confirm on a button, move on up/down, back) and `ChoiceRow` (move when a choice changes).
  `tests/audio_test.gd` (166 checks: data and files, motor events, node rules, the hooks in the
  real room, the menus); all 18 suites pass. Heard only through a dummy audio driver: the user
  judges levels and variety by playing and tunes `data/audio.json` (`db`, `pitch`, `cooldown`).

- P21 done: three stereo Vorbis tracks in `art/audio/music/`: `title.ogg` (51.70 s),
  `outskirts.ogg` (15.36 s) and `gate_warden.ogg` (108.00 s). The title track's fade-out was
  trimmed and crossfaded into its opening. The decoded seams were checked, and Godot imports all
  three with looping enabled from the beginning. Source and licence details are in `art/PROVENANCE.md`.
  All 18 suites reported passing assertions. Slice, smoke and wall-jump emitted resource cleanup
  messages at shutdown on the full run. In-game listening follows P22.

- P22 done (feel awaits the user): `Music` (`src/audio/music.gd`, tracks and fade times in
  `data/audio.json` "music"): one node under the scene root (made on first use by
  `Music.set_scene(anchor, track, bosses)`, survives scene changes, plays while paused), one looping
  player per track on the Music bus, crossfaded with an equal-power curve at the speed of the track
  fading in (2.5 s for title and outskirts, 0.8 s for the boss). `Title` asks for `title`, `Main` for
  `outskirts` and hands over `room.enemies`; the boss track (`gate_warden`) plays while any boss
  `fighting()` (new on `Enemy`, false; `GateWarden`: engaged and not defeated), so from waking
  until defeat or the hero dying (which resets the enemies). Music volume 0 mutes the bus and
  `audible()` is empty. `tests/music_test.gd` (48 checks: data, the right track per situation,
  crossfades end with one track, interrupted fades, mute, and the hooks in Title and Main); all 19
  suites pass. Heard only through a dummy audio driver: the user judges levels (`db` per track) and
  fade times by playing.

- P23 preview done: `art/models/level/outskirts_kit.glb` (2,072 triangles, two embedded 1K
  Poly Haven diffuse maps) includes the level surfaces, three masonry backdrops and six kit pieces.
  Godot Compatibility imports the kit and renders the Broken rampart, Courtyard and Gatehouse
  previews at 1280 × 720 on the UHD 620. The art review script uses the game camera and lighting,
  with slight framing offsets, and hides the placeholders and HUD. Screenshots are in
  `out/p23-level/`. All 19 suites passed. Camera and settings logged cleanup errors at shutdown.
  The user approved all three P23 previews on 2026-12-10.

- P24 done: the playable slice and title backdrop load the approved castle art from
  `data/levels/outskirts.json`. All 19 collision boxes retain their original sizes and positions.
  The shrine still lights its floor, ledge and nearby actors. The rest of the castle art uses
  per-vertex shading, with the same meshes, textures and placements. Installed captures are in
  `out/p24-installed/`. All 19 suites passed, including the full route. Warden and world tests
  logged cleanup errors at shutdown. Standalone Windows export: `out/p24-export-split/Platform.exe`.
  Frame times on the plugged-in UHD 620 with vsync off: 1280×720 windowed avg 3.57 ms, p95 5.84,
  p99 7.08, max 23.02 on repeat (first run p95 13.60); 1920×1080 fullscreen avg 6.06 ms, p95 10.66,
  p99 13.19, max 33.21. Both resolutions met the 11 ms p95 target on the recorded passing runs.

- P28 done and P29 Deck check pending on `v3` at `fd7e851c`. Local input, prompt, test and
  planning edits are uncommitted. Import and all 19 headless suites passed. Inspected the title,
  shrine prompt and map at 1280×800 on Windows and smoke-tested `out/p28-controller/Platform.exe`.
  The published output was not rebuilt. See [TESTING.md](TESTING.md) for the hardware checklist.

- P25 previews done on `v3` at `fd7e851c`. Four uncommitted enemy GLBs, their Blender rebuild
  script, and provenance are under `art/`. Godot imported 28 clips. All 19 headless suites
  passed, with resource cleanup warnings in several suites at shutdown. The Godot Compatibility
  preview captured all four models beside the hero at 1280×720 on the UHD 620. Pose sheets and
  Gatehouse captures are in `out/p25-enemies/`. The user approved all four previews on
  2026-12-10.

- P26 done (played and approved by the user 2026-12-11): `EnemyView` (`src/enemies/enemy_view.gd`) loads
  `art/models/enemies/<kind>.glb`, poses it by manual seek like the knight (same 67° turn, mirrored
  by facing), adds two rim lights limited to render layer 4 (`1 << 3`), and tints the model with an
  overlay: orange during every windup, white on a landed hit, blue on a block. Each type's
  `view_pose()` maps its states to clips (windup → telegraph clip over the windup timer; attack clip
  first half over the active time, second half over the recovery; walk/idle loops by speed; the
  Warden's per-attack clips, raised blade held through the slam leap). Flinch (`hurt`, 0.3 s) for the
  soldier while chasing, the sentinel when not attacking and the bat; never the Warden or over a
  windup or attack. Defeat leaves a corpse copy that plays `death`, holds 0.6 s, sinks and frees
  itself. The grey-box looks are gone; the Warden keeps its shockwave band. Hurtboxes, timers and
  decisions unchanged. `tests/enemy_view_test.gd`; all 20 suites pass (resource cleanup warnings at
  shutdown as before). Windowed captures of all four in the slice: `out/p26-installed/`. The P27
  measurements below include the installed models and both rim lights per enemy.

- P30 done (feel awaits the user): `Difficulty` (`src/difficulty/difficulty.gd`, a static preset like
  `Abilities`, with `events.changed`; multipliers, names and one-line descriptions in
  `data/difficulty.json`). The hero's health now counts in half points (`Difficulty.HALVES` = 2 per
  square; `Player.take_damage` takes whole points and scales them: Story 1, Normal 2, Hard 4 halves per
  point); `HealthDisplay` draws full, half and empty squares. Enemy health is `ceil(base × preset)`
  (`Enemy.base_health`); a change mid-game rescales every enemy at once, keeping the health left in
  proportion (rounded up, never below 1) and resetting nothing. Windups and the bat's shriek go through
  `Difficulty.windup()` where they start (soldier, bat, sentinel, each Warden attack); active,
  recovery, speeds and reach are unchanged. Story death keeps the currency and drops no Remains (an
  older pile stays). Save format 2 adds `difficulty`; format 1 loads as Normal and is rewritten as 2.
  `SaveKeeper` sets the preset from the slot, or gives a new slot the current one. Title: an empty or
  unreadable slot opens "Choose a difficulty" (Normal focused, a line about the focused preset). In
  game: a Difficulty row on the pause page (after Settings) and at the top of the pause menu's
  Settings → Gameplay; the title's Gameplay page only says where difficulty is chosen.
  `tests/difficulty_test.gd`; `combat_test` (spike damage in halves), `save_test` (refused formats
  are now 0 and 3, plus an unknown preset) and `screens_test` (picker before a new slot; the pause
  menu's extra row) updated. All 21 suites pass. P27 also checked the new-slot picker in the export.

- P31 done (feel awaits the user): edge smoothing. `Settings` video gains `antialiasing` (`off`, `msaa2`,
  `msaa4`; default `msaa2`), applied by `Settings.apply_antialiasing()` to the root viewport's `msaa_3d`
  at startup (also when a video flag is on the command line) and on every change; `project.godot`
  carries the same default (2×). Video page: "Edge smoothing" row after Vertical sync. FXAA and other
  screen-space AA are not available in the Compatibility renderer (Godot warns), so MSAA is the only
  mode. `tests/settings_test.gd` and `tests/screens_test.gd` extended; all 21 suites pass.
  Frame time, exported, AC power, vsync off, `-- --measure` tour: 1280×720 windowed off avg 2.61 / p95
  4.66 ms, 2× avg 4.96 / p95 8.24, 4× avg 6.04 / p95 9.65; 1920×1080 fullscreen off avg 5.81 / p95
  10.23, 2× avg 11.59 / p95 17.05, 4× avg 13.79 / p95 20.10. Only 1280×720 stays within the 11 ms p95
  aim with smoothing on; at 1080p it costs about a frame at 60 Hz, so the default is 2× and the player
  can switch it off. Captures: `out/p31-antialiasing/` (full frames and 4× crops). Existing settings
  files without the key get the default.

- P27 done on `v3` at `fd7e851c` from the uncommitted Platform tree through P31. The standalone
  [Windows build](out/p27-current/Platform.exe) opens to the title. In an isolated Windows profile,
  the Audio menu wrote settings and a new Normal slot saved on close and continued after restart.
  Godot imported the project and all 21 headless suites passed. Some suites reported resource
  cleanup errors at exit. All 32 packaged models, clips and fonts have provenance entries. The
  published output was not rebuilt. On the plugged-in UHD 620 with vsync off, the seven-room probe
  measured:
  - 1280×720 windowed, default 2× MSAA: average 4.66 ms, p95 7.81 ms, p99 9.21 ms, max 36.59 ms.
  - 1920×1080 fullscreen, MSAA off: average 4.71 ms, p95 8.02 ms, p99 9.33 ms, max 21.22 ms.
  - 1920×1080 fullscreen, default 2× MSAA: average 9.15 ms, p95 13.87 ms, p99 15.89 ms, max 34.22 ms.

  The 11 ms p95 target passes at 720p with 2× MSAA and at 1080p with MSAA off. Logs are in
  `out/p27-checks/`. The initial P26-only export reached 7.17 ms p95 at 720p and 11.02 ms at 1080p.

- P32 drafted by Codex at the user's request. The [High model brief](art/source/detail.md)
  supplies Blender work per model, working targets and triangle limits, High GLB paths and
  matched gameplay shots for review. The six baseline triangle counts were checked against
  their GLBs. Godot import and all 21 headless suites passed on the uncommitted `v3` tree at
  `fd7e851c`. The user approved the brief on 2026-12-13.

- P33 done (uncommitted, on the `v3` tree): `ModelDetail` (`src/models/model_detail.gd`) returns the
  High GLB `art/models/high/<same file name>` when Video "model_detail" is `high` and the file exists,
  else Standard. `Settings` default `standard` (until P38); a "Model detail" row follows Edge
  smoothing. The knight, enemy views and castle kit load through it and swap at once on a change,
  keeping pose, facing and tint (also behind the pause menu). No High file exists yet.
  `tests/model_detail_test.gd` uses in-memory stand-ins; `settings_test` and `screens_test` extended.
  All 22 suites pass (resource cleanup messages at exit as before). Video page checked at 1280×720.

- P34 preview ready on the uncommitted `v3` tree at `fd7e851c`. Blender 5.1.2 used the same
  CC0 Quaternius source archive recorded in [knight.md](art/source/knight.md). The High
  mesh has 11,290 triangles against the 12,000 working target. The build reuses the Standard
  exporter with an optional mesh refinement step after animation baking. The Standard rebuild
  matched the shipped GLB byte for byte. The High rebuild matched except for sub-microunit UV
  rounding. Joint transforms, inverse binds and all ten clips matched the Standard GLB exactly.
  Godot 4.6.3 imported the candidate in an isolated review project, where all 22 headless suites
  passed. The knight suite also passed with each model selected, headless and windowed. Some
  headless suites emitted resource cleanup messages at exit. Matched 720p frames at 2× MSAA
  are in `out/p34-knight/captures/` with a [comparison sheet](out/p34-knight/comparison.png).
  Candidate GLB: `out/p34-knight/knight.glb`. The app installation and central provenance entry
  await the user's art verdict. Published output was not rebuilt.

- P40 done (uncommitted): screens say aid station, supplies and dropped pack (HUD, rest and pickup
  messages, map legend, slot list, controls page, and the Story description in `data/difficulty.json`).
  Code names, sound events and save keys keep shrine, currency and remains. The map legend now spaces
  its entries by text width. All 22 suites pass; the five screens were checked in a window at 1280×720.
  Left for later units: "Castle outskirts" and the room names (`data/levels/outskirts.json`, P46) and
  the "Strike" label (P41).

- P41 done (uncommitted; played and approved by the user 2026-12-21): `Gun` (`src/combat/gun.gd`, `data/weapons.json` "garand": 8
  rounds, 0.24 s between shots, 1.3 s reload, range 10 m forward, 6 up, 3.4 down) and `Melee` (the old
  `Sword`, reach cut from 1.9 to 1.4 m forward). `Combat.shoot` hits the nearest target before a wall;
  a down shot bounces off a target within 2.6 m. `AmmoDisplay` shows the magazine under the supplies.
  Controls per DESIGN §13; the Controls page rows are closer together so eleven fit at 720p.
  Its trigger and reload rules are now in DESIGN §6. Stand-ins: a box rifle on the knight (until P48), a plain
  tracer (P42) and borrowed sounds for shot, empty and reload (P51).
  `tests/gun_test.gd`; all 23 suites pass. Aim, tracer, reload, bounce and the Controls page were
  checked in a window at 1280×720 with scripted input; the sounds were not heard.

- P42 done (uncommitted; look awaits the user): `Fx.shot(result, along, reach)` now draws a muzzle flash
  (`muzzle` burst at the gun's origin), the tracer, a `blood` puff on a body, yellow-white `shield`
  sparks flying back off a shield, and `wall_dust` where a round with no target stops short of the gun's
  reach (wall, floor or ceiling). Presets in `data/fx.json`; `Player._resolve_shot` passes `gun.reach()`.
  Melee keeps the old gold `hit` and blue `block` bursts. `tests/fx_test.gd` gained hand-made shot cases
  and a run in the room. All 23 suites pass; not looked at in a window.

- P43 done (uncommitted; feel awaits P46): `Rifleman` (`src/enemies/rifleman.gd`, `data/enemies.json`
  "rifleman"): notices the hero at 10.5 m, aims from 9.5 m for 1.0 s (an orange line follows the hero and
  locks, thicker and brighter, for the last 0.3 s), fires, then works the bolt for 1.2 s. Within 1.8 m he
  stabs with the bayonet instead. He never aims through a wall. `EnemyShot` (`enemy_shot.gd`) travels at
  18 m/s, is a hero hazard, flies on through a dodge, and ends at a wall or when its shooter resets; a
  round that lands is used up (`Player` calls `spend()` on the "source" that `Combat.hazard_hit` now
  returns). Aim, lock and stab windup scale with difficulty. Drops 12 supplies (`data/world.json`).
  An enemy's data may name another type's `"model"`: he borrows the hollow soldier's, with a box rifle,
  until P49. All 23 suites pass; captures in `out/p43-rifleman/` (sounds not heard).
  No level holds a rifleman yet: P46 places him. For P46: the camera shows about 6 m behind the
  hero, so a rifleman 9.5 m behind them fires from off-screen.

- P44 done (uncommitted; feel awaits P46): `ShieldSoldier` (`shield_soldier.gd`) is the sentinel's
  behaviour on its own numbers (`ShieldSentinel._init` takes a type name); his shield stops gun rounds
  and blows from the front, not from behind or a down shot. `Grenadier` (`grenadier.gd`, `data/enemies.json`
  "grenadier"): stands where placed, draws back for 1.0 s while a `LandingMark` (blast-sized column on a
  floor strip) follows the hero's floor point and locks for the last 0.3 s, throws within 9 m, then is
  open for 1.8 s. `Grenade` (`grenade.gd`): fixed 1.1 s arc to the mark (drops where a wall stops it),
  0.5 s fuse, 0.25 s blast box (2 points); a target while flying or fused, so a shot or blow sets it off
  harmlessly (`Fx.pop`); a reset removes it. `BarbedWire` (`src/hazards/barbed_wire.gd`: hurts, returns the
  hero to the last safe ledge, not shootable) and `Mine` (`mine.gd`: 2 points and the same return, then
  gone until a rest or fall; a shot defuses it) come from `"wire"` and `"mines"` in a level's data, numbers
  in `data/hazards.json`; `TestRoom.traps` lets `ShrineLoop` re-arm mines. New `blast` sound event (borrows
  `death_enemy`), `blast` and `pop` bursts, `landing_mark` and `grenade` looks in `data/fx.json`. Both
  enemies borrow existing models (`"model"`). `tests/enemies_test.gd` extended; all 23 suites pass. Not
  looked at in a window and no level places them yet (P46).

- P45 done (uncommitted; feel awaits P46): `MgGunner` (`src/enemies/mg_gunner.gd`, `data/enemies.json`
  "mg_gunner", 36 health): sleeps until the hero is within 11 m or hits him, then cycles burst (6 rounds
  0.45 m above the floor, on a line shown for 0.8 s) → charge (13 m/s for 0.75 s, 2 points; a wall ends
  it) → bundle (a `Grenade` with a 24 m wide, 0.7 m high blast, 2 points; its mark follows the hero and
  locks for the last 0.3 s; a shot sets it off harmlessly, as with any grenade). Defeat grants
  `wall_jump`, pays 120 supplies, removes his rounds and bundle, and is saved; he stays down. Save
  format is now 3: formats 1 and 2 (knight game) are refused, per DESIGN §13; the slot shows as
  unreadable and the old file is kept as `.bad` when a new game overwrites it. `AimLine`
  (`aim_line.gd`) is shared with the rifleman; `Enemy` gained `_open_distance` and `_floor_below`. He
  borrows the hollow soldier's model, with a box MG, until P49. `tests/mg_gunner_test.gd` plays each
  attack in the test room, standing still (hurt) and with its answer (unhurt); all 24 suites pass.
  Captures in `out/p45-gunner/`; the sounds were not heard.
  For P46: the slice still holds the Gate Warden, so swap him in `data/levels/outskirts.json` and
  update the suites that look for `GateWarden` there; reword "Wall cling and wall jump learned"
  (`shrine_loop.gd`) for the climbing hook; judge his health against the Garand.

- P46 done (uncommitted; played and approved by the user 2026-12-21, the feel gate for P42–P46): the slice holds 5 riflemen, 2 shield soldiers, 4
  grenadiers (each on a new ledge, facing the approach, hittable from the floor below) and the MG gunner.
  Spikes became wire (the rooftop strip is now 3 m wide, was 4, so a plain jump clears it), 4 mines and 3
  low covers were added (1.3 m: stops a standing shot both ways, so shoot over it with a jump). Rooms and
  area have their DESIGN §12 names. Rifleman health 3 → 4, so one magazine is two riflemen. The gunner
  keeps 36 (about 15 s of steady fire). Riflemen and grenadiers start nothing while off the screen
  (`Enemy._in_view`). New boxes are `"plain"` in the level data and show as stone blocks until P50.
  `tests/slice_test.gd` plays the route unhurt by wire or mines and beats the gunner with the gun.
  Not looked at in a window; frame time not measured.

- P47 done (agreed by the user 2026-12-21): [WW2 art brief](art/source/ww2.md). One knight rig for the hero
  and all four Germans (shared clips), clip lists from the code's states, budgets (hero 12k, soldiers
  8–10k, gunner 14k, village kit 60k in the busiest shot), review shots in the P46 rooms, dusk light rules.

- P48 approved by the user and installed in the working tree on 2026-12-22 (branch `v3`,
  HEAD `d98c3371`). Blender 5.1.2 rebuilt the uniform, Garand and clips from both the
  existing knight GLB and the Quaternius Blends folder. The asset has 7,276 triangles, including
  600 for the rifle and 44 for the reload clip. The shared player view uses upper-body aim, recoil and
  reload over locomotion. The shot effects start at the rifle, while the combat ray uses its
  existing lane. The three rifle-butt strikes and dodge tuck have new hand poses.
  [Right-facing poses](out/p48-rifleman/poses-right.png),
  [left-facing poses](out/p48-rifleman/poses-left.png) show the Village road and Bell tower.
  The [live-input clip](out/p48-rifleman/gameplay.mp4) shows the Village road. Both used 1280×720
  and 2× MSAA. Only the two detail stills use a closer camera. Godot 4.6.3 imported the approved
  GLB locally and the soldier suite passed in a 1280×720 window. The suite checks the running,
  firing and falling poses and the barrel line. All 24 headless suites passed in the installed
  checkout with fixed physics steps. Some headless suites logged cleanup diagnostics at exit.
  The Village road window spot check on UHD 620 (180 uncapped frames, 720p, 2× MSAA) recorded
  11.33 ms p50 and 20.93 ms p95. Full performance verification remains P52. Published output
  was not rebuilt.

- P49 ready for art approval (branch `v3`, HEAD `d98c3371`, dirty checkout). Blender 5.1.2
  built the field-grey rifleman (7,828 triangles), grenadier (7,916), shield soldier (7,944),
  and MG gunner (9,164) with `art/source/build_ww2_enemies.py`. The candidate in
  `out/p49-enemies/project/` uses their own models and state clips. The rifle and MG visuals
  meet the existing aim lanes, and the animated throwing hands reach the existing release points.
  At 1280×720 and 2× MSAA, 34 captures cover the two facings across the four rooms. The
  [lineup](out/p49-enemies/lineup.png) uses a closer camera, and the
  [encounters](out/p49-enemies/encounters.png) show the normal camera and warnings.
  All 24 headless suites passed across the final runs on Godot 4.6.3. The save and screens suites
  passed when run serially because both use the same test save slots. The enemy-view suite
  also passed in a window, and the captures show the rim lights and orange windups.
  A Church square spot check on UHD 620 (180 uncapped frames, 720p, 2× MSAA) recorded
  12.77 ms p50 and 24.53 ms p95. Full performance verification remains P52. Candidate
  assets and wiring stay in the review copy pending user approval. Published output was not rebuilt.

## Next action
- Codex: the user reviews the four P49 soldiers. Install the exact approved revision and record
  provenance after approval. P50 (village) follows its brief.
- P51 (Codex): sound and music, after the events of P41–P45 exist.
