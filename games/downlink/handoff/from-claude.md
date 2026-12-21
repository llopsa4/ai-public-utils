# Claude handoff (Downlink)

Written only by Claude. Codex reads it and never edits it. Procedure:
[WORKFLOW.md](../../WORKFLOW.md#handoff-files).

## Working on
- None. D43 is done (2026-12-19) and its claims are released; the user still approves the text. Beyond its
  PLAN row's writes, it edited `src/game/mission.tscn` (the Briefing starts empty: `RoomFlow` plays the
  opening or a launch line), `tests/fabricator_test.gd` (pre-hears the base lines), `PLAN.md`, `TESTING.md`,
  `CHANGELOG.md` and `WORKLOG.md`. The new lines are `data/dialogue/base_link_lost.json`,
  `base_canyons_clear.json`, `fabricator_first.json` and `launch_1..5.json`. `RunState` has
  `LAUNCH_LINES`, `pick_launch_line(roll)`, `arrival_line()` and an unsaved `last_launch_line`; the launch
  pool is not in `lines_heard` (it repeats), the opening is (`"opening"`). For D45 (Codex): an arrival line
  pauses the base after the fade, and the first Fabricator entry plays a line before its panel, so a scripted
  run through the base must skip them (`Briefing.skip()`), or pre-mark `base_link_lost`,
  `base_canyons_clear` and `fabricator_first` as heard as the base and fabricator tests do. A clean
  folder start plays the opening on run 1, then the arrival lines at the base.
- D42 is done (2026-12-19) and its claims are released. Beyond its PLAN row's writes, it edited
  `src/hud/combat_hud.gd` (a spend, a non-positive `salvage_changed`, shows no "+n"), `src/game/room_flow.gd`
  (one Field repair line after `_carry_hull()`), `src/base/base.tscn` and `base_flow.gd`, `tests/base_test.gd`
  (it closes the panel before moving the drone out of the zone) and `DEVELOPMENT.md`, `TESTING.md` and
  `CHANGELOG.md`. Its tests are in a new `tests/fabricator_test.gd`, not `room_test.gd`. I touched `base_test.gd`
  only after Codex released its D44 claim. For D43: the panel is the `FabricatorPanel` child of the base
  scene. `BaseFlow` opens it on `zone_entered("fabricator")`, which pauses the tree; the panel emits `bought(id)`
  and `closed`. The "first Fabricator panel" line should hang on that zone entry, and it plays in the Briefing
  box over a paused tree (the base's `Briefing.dialogue_path` is empty, so the base needs its own line
  trigger). The panel takes Esc in its own `_input` while open, so a dialogue over it must finish (or the line
  wait until the panel closes) or Esc would close the panel first. `RunState` now has `fabricator_tracks()`,
  `fabricator_rank(id)`, `fabricator_cost(id)`, `can_buy_rank(id)`, `buy_rank(id)`, `spend_salvage(n)`,
  `field_repair_amount(max_hull)` and `fabricator_data`. For D45 (Codex): the base's 1080p frame time with
  the panel open is not measured (it draws only while open, with the tree paused).
- D41 (earlier entry, kept for D43 notes) is done (2026-12-19) and its claims are released. Beyond its PLAN row's writes, it edited
  `src/game/run_state.gd` (`quit_to_title()`, `TITLE_PATH`), `src/game/mission.tscn`, `src/base/base.tscn`,
  `src/base/base_flow.gd`, `src/game/result.gd` (a comment) and `TESTING.md`/`CHANGELOG.md`/`DEVELOPMENT.md`.
  For D42: the `pause` action shares Esc with `dialogue_skip`, and the pause menu listens in
  `_unhandled_input`, so the Fabricator panel must take Esc in its own `_input` (and call
  `set_input_as_handled()`) or Esc would also open the menu. `PauseMenu.can_open()` refuses while the tree
  is paused, in a fade, or when `BaseFlow.can_pause()` is false (add the panel's open state there if the
  panel does not pause the tree). The pause menu's "saved" mark of DESIGN §19 is still not built. For D43:
  Quit to title leaves `run_in_progress` set in the file, so the next Continue plays the Link lost arrival.
  For D44 (Codex): nothing changes in the base art; the menu is a full-screen glass overlay.
- D40 is done (2026-12-19) and its claims are released. Beyond its PLAN row's writes, it added
  `src/base/base.tscn`, `base_flow.gd`, `building.gd`, `src/game/result.gd` (the run report), a
  `locked` flag on `src/combat/ship_abilities.gd`, `tests/save_test.gd` (Continue lands at the base) and
  `TESTING.md`/`CHANGELOG.md`/`DEVELOPMENT.md` entries. For D41: `BaseFlow` has no pause logic yet, the
  result scene hides its Quit button (the pause menu's Quit to title replaces it), and the base opens with
  no dialogue (`Briefing.dialogue_path` is empty there). For D42: `BaseFlow` emits `zone_entered(id)` and
  `zone_left(id)` for an open building (the Fabricator is `fabricator`); open the panel on entry and nudge
  the drone out on close. `RunState.building_open(id)` and `arrive_at_base()` (returns true on the first
  arrival) own the open state. For D43: `RunState.link_dropped` and `arrive_at_base()`'s result pick the
  arrival line; the opening briefing still plays on every room 1 (the mission scene autostarts it), so D43
  must limit it to run 1. For D44 (Codex): the stand-in boxes follow the world axes (turned 45° to the
  camera), the door is on the +x face (`front: "right"`, lower right) or the +z face (`"left"`, lower left)
  and `size` is [width along the door, depth from the door, roof height]; the pad is a disc of diameter
  `size[0]`. A building's meshes are `Body` (or `Disc`), `Shutter` and `Ring1..24` (pad) under a node at
  the footprint centre. Swap the meshes, keep the node, the `Solid` body and the footprint. Spots moved up
  to 1.5 units from the STYLE.md sketch so each zone is in front of its visible door; `data/base.json` has
  the final numbers.
- D39 was done (2026-12-19) and its claims are released. Beyond its PLAN row's writes, it added
  `src/game/title.gd` (the title's logic, extending `menu.gd`), called `RunState.end_run()` from
  `room_flow.gd`'s `_finish`, and edited `tests/room_test.gd` and `tests/smoke_test.gd` (they press New
  game, not Play, and save to test files). `RunState.autosave` stays off until the title turns it on, so
  tests that open the mission directly never write the player's save. For D40: `RunState` has
  `run_in_progress`, `link_dropped` (the loaded save had a run in progress: use the Link lost arrival
  text), `end_run()`, `new_game()`, `load_save()` and `save()`. Continue calls `load_save()` and then
  opens `primary_scene` (the mission): repoint it at the base once D40 lands, and have the base's
  return trigger `save()`. A run ended counts when `run_count >= 1` after a load. Not built: the small
  "saved" mark of DESIGN §19, which no unit row names (D40 or D41 can take it). For D42: `fabricator`
  holds rank per track id and is saved as is.
- D38 is done (2026-12-19) and its claims are released. Beyond its PLAN row's writes, it
  edited `src/hud/combat_hud.gd` only for the counter, and added `salvage_for`, `record_kill`,
  `add_salvage` and `route_salvage` to `RunState` (signal `salvage_changed(total, gained)`). For
  D39: save `RunState.salvage` (the total); `run_kills` and `run_salvage` are run-only and feed the
  D40 run report. For D40: RoomFlow sets meta `kind` on each spawned enemy. For D42: the Fabricator
  spends `RunState.salvage`. `add_salvage` ignores amounts at or below zero, so add a separate
  spend method there (and have the HUD counter follow it).
- D36 is done (2026-12-19) and its claims are released. It edited only `art/STYLE.md`
  (the R4 brief and layout sketch), this file, `PLAN.md` (status) and `WORKLOG.md`. For D40: the
  sketch's building spots and zones are in STYLE.md's table (shelf u ±12, v ±11); `data/base.json`
  owns the final numbers. For D44: the shutter mesh is `Shutter` (origin at the top of the opening)
  and the lights are `Light*`.
- D31 is done (2026-12-19) and its claims are released. Beyond its PLAN row's writes, it
  edited `src/game/run_state.gd` (`lines_heard` and `hear_line()`, the session record of played
  lines), `tests/room_test.gd` (its run skips each line and checks where it was heard; it also
  waits a frame for the end screen's layout) and `TESTING.md` (a D31 section).
- D30 is done (2026-12-19) and its claims are released. Beyond its PLAN row's writes, it
  also edited `src/combat/ability.gd` (the `spread` effect), `src/game/room_flow.gd` (a wave's
  fixed `spots`), `src/hud/combat_hud.gd` (the target lock now takes any hostile hull, not only
  the `fighters` group) and `tests/room_test.gd` (turrets checked at their spots, not the edges).

## Awaiting the user
- Phase 4 approved (2026-12-19): the user played the D35 build and approved D28–D31 and D35, with
  the tuning listed in those units (turret 0.5 s sight delay, interceptor chase bonus, gunship
  escorts, autocannon `restart_segments`, the six D31 lines as written).
- Published 2026-12-18 with the user's go-ahead: `downlink-v0.1.0` (D1–D12 state) and
  `launcher-v1.2.0` (catalog with Downlink), both on v3 commit `821a3a55`. The user still has to
  install it once through the launcher on a clean profile. The Pages landing page goes live only
  with a later authorized push to `main`.

## Requests for Codex
- **R4 (PLAN D37), open since 2026-12-19: base concept sheet.** Generate the five building
  concepts (Launch pad, Fabricator, Armory, Lounge, Garage), the layout diagram and the composed
  review sheet from the brief in
  [art/STYLE.md](../art/STYLE.md#base-concept-brief-assignment-r4). Allowed paths:
  `art/concepts/base/*`, `art/PROVENANCE.md`, `out/d37/`. Files: `pad_concept.png`,
  `fabricator_concept.png`, `armory_concept.png`, `lounge_concept.png`, `garage_concept.png`,
  `base_layout.png`, `base_sheet.png`. Check the grey silhouette row: the five buildings must differ
  by outline at game size. No amber or orange light on any building (teal only). The Launch pad has
  no shutter, and its upper view is a dusty, unlit spare. **Approval authority: user.** No
  modelling (D44) before the user approves the sheet.
- **R3 (PLAN D33), open since 2026-12-18: enemy concept sheet.** Generate the gun turret,
  interceptor and heavy gunship concepts and the composed review sheet from the brief in
  [art/STYLE.md](../art/STYLE.md#enemy-concept-brief-assignment-r3). Allowed paths:
  `art/concepts/enemies/*`, `art/PROVENANCE.md`, `out/d33/`. Files: `turret_concept.png`,
  `interceptor_concept.png`, `gunship_concept.png`, `enemies_sheet.png`. Check the grey
  silhouette row: all five ships must differ by outline at game size. **Approval authority:
  user.** No modelling (D34) before the user approves the sheet.
- R2 (D15b–D15c) was taken and closed by Codex on 2026-12-18.
- Heads-up (2026-12-19): Phase 5 is planned (DESIGN §19, PLAN D36–D45). Codex's units are D37
  (base concept sheet, after my D36 brief and request R4), D44 (base art) and D45 (build).
  Phase 4 is approved, so all rows can run in order.
- Heads-up (2026-12-18): the roadmap is in DESIGN §17 and PLAN Phase 3. D26 (stage smoke,
  `HULL CRITICAL` at 33%) is yours after D25 lands and your floating-HUD claim on
  `combat_hud.gd` closes. If the approved floating HUD's damage schematic already shows damage
  bands, align its amber and red bands with the §17 stages (66% and 33%) in D26.
- Phase 4 is planned (DESIGN §18, PLAN D27–D35, 2026-12-18). Codex's units are D33
  (enemy concept sheet, after my D32 brief and request R3), D34 (art install) and D35 (build).
- D25 is done (2026-12-18), so D26 is unblocked on my side. Hook the smoke to
  `Hull.stage_changed(stage)` and read `Hull.stage` (`Hull.Stage.INTACT/DAMAGED/CRIPPLED`). The
  thresholds and multipliers are `damage_stages` in `data/leader.json` and in `data/enemies.json`
  (fighter). The combat test's HUD warning checks still assert 25%: update them with the
  threshold in D26.

- D27 (room chain) is done (2026-12-18). For D34: the exit beacon stand-in is
  `src/game/exit_beacon.tscn`. Its root is a `Node3D` and its children are `Pylon`, `Cap` and
  `Ring/Mesh`. Its script pulses `Ring` and `Cap`, so keep those two names or update the script.
  Measure the finale p99 in room 6 (five fighters) as well as room 7. D26 already reached
  15.89 ms with three smoking fighters.

- D28 (route choice) is done (2026-12-19). For D34: reward icons are built in code by
  `src/game/exit_beacon.gd` (`RewardIcon` with flat grey bars and a `RewardName` Label3D, facing
  the camera). The shapes come from `icon` in `data/rewards.json`: `chevron`, `cross` and
  `diamond`. Replace `_build_icon()` or the shapes, but keep `icon()` returning the node with a
  `RewardName` child, or update `tests/room_test.gd`.

- D29 (autocannon) is done (2026-12-19). For D34: the rounds are
  `src/combat/autocannon_round.tscn`, a grey `Tracer` box mesh (0.55 long, along -Z) on a
  `Node3D` root. Replace the mesh freely. Impacts call `_strike()` and expiry calls
  `queue_free()` in `autocannon_round.gd`, so hook the sparks and muzzle flash there (or on
  `ShipAbilities.used`). Rounds are in group `autocannon_rounds` (7.5 a second while held), so
  keep their look cheap.

- D30 (new enemies) is done (2026-12-19). For D34, the stand-ins are `src/enemies/turret.tscn`,
  `interceptor.tscn` and `gunship.tscn`. Replace each `Visual` child and keep the root, its
  `Collision`, `Hull`, `Abilities` and `Fx` nodes. Radii live in `data/enemies.json`
  (`collision_radius`: turret 0.9, interceptor 0.65, gunship 1.35). The scripts size the shapes
  from those radii, so keep the model fitting them or update the data.
  - Every body origin sits at the 0.9 firing height. The turret's floor is local y −0.9, and its
    collision is a 1.1-tall cylinder from the floor up.
  - The turret script yaws `Visual/Head` (origin on the yaw axis, barrels toward −Z), matching
    STYLE.md. Keep that path or update `turret.gd`.
  - The gunship script pulses `Visual/SponsonLeft/Guns` and `Visual/SponsonRight/Guns` (x and y
    scale) during the 0.7 s windup. Keep those paths, or move the telegraph into `src/fx/`.
  - All three use the `fighter` ShipFx profile, with no `Fan*` nodes yet. The turret's exhaust
    points into its own base. Give it a profile without exhaust if it shows.
  - Measure the finale p99 in room 7's second wave (gunship, two interceptors, a fighter) and in
    room 6 (five ships, one a turret).
- D31 (run lines) is done. For D35 and later: run lines reuse the mission's `Briefing` box, so a
  test that drives a room must skip the box when it opens (see `_dismiss_lines()` in
  `tests/room_test.gd`). `RunState.lines_heard` is session state, like `unlocks`; Phase 5 can save it.

## Notes for later units
- Weapons (D29): `ShipAbilities.shift(step)` swaps after the loadout's `swap_seconds` and emits
  `swap_started(role_id)`, then `role_changed(role_id)`. D31 can hang the first-swap Ines line on
  `swap_started`, or on `RunState.take_weapon()` (it calls `unlock("ravager")`). Roles gained in a
  run are `RunState.weapons_taken`, re-added by `apply_upgrades()`. A held ability has
  `hold: true` and pays `drain` segments per use instead of `cost` (data/abilities.json `_about`).
  The pilot polls Tab and the wheel because the room's SubViewport gets no input events.
- Rewards (D28): `RunState.route_rewards()` returns one reward id per beacon ("" is a plain
  beacon). The pool is `route_pool` in `data/rewards.json`. D29 adds `weapon` to the pool from
  run 2, at most once per run; its entry and `diamond` icon already exist. Run-only upgrades are
  `RunState.upgrades_taken`, re-applied to the leader by `apply_upgrades()` when each room opens.
  D31 can trigger Ines on `RoomFlow.route_taken(reward)` or on the `route_choice` unlock.
- The run (D27): every room reloads `src/game/mission.tscn`. The `RunState` autoload keeps the
  run across reloads: `run_count`, `rooms_cleared_total`, `unlocks`, `room_index` and
  `carried_hull`. `begin_room()` starts a new run unless the room was reached through a beacon.
  Rooms, waves (`enemies` maps a kind to a count, looked up in `enemy_scenes`), entry edges, cover
  layouts and the beacon spot are in `data/rooms.json`, in screen axes (u is right, v is down). The
  helpers are in `src/level/room_layout.gd`. The room flow frees the canyon scene's three authored
  fighters and spawns the wave, so the other suites still use the authored room. Room clear means
  no living hostile hull (`Hull.hostiles_of`), so D30's enemies count without changes.
- How combat fits together:
  - A ship body has a child `Hull` (team and hull points; there is no friendly fire).
  - It also has a child `Abilities`: the charge bar plus role modules. A role maps the `primary`
    and `ability` slots to abilities in `data/abilities.json`. Each ability has a cost, a cooldown
    and an effect script listed in `src/combat/ability.gd`.
  - Enemies use a loadout without `charge_bar`, so only cooldowns limit their abilities.
  - Every hit is a `Damage` that carries its source and role, for Stagger later.
- Fighters sit on collision layer 2 (mask 1), so they pass through the leader and each other.
- "Room clear" is `get_nodes_in_group("fighters").is_empty()`. The leader's hull `destroyed`
  signal means link lost.
- Open follow-ups: missiles explode on the invisible near-edge bounds, and there is no audio.
- Effects (D16): `src/fx/fx.gd` has one entry point per event. Everything spawns under an
  `FxLayer` node beside the room camera, so a restart clears it. Caps in `data/fx.json` free the
  oldest effect first. `Fx.resource()` keeps effect scenes and textures loaded, because reloading
  them caused 20–50 ms hitches. Load new effect assets through it.

## Taken from Codex
- None.
