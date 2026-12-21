# Claude handoff

## Working on

- None. HG6 (squad and individual upgrades) is complete (2026-12-21) and its file claims are released.
- HG6 checks run 2026-12-21: headless import, then `smoke`, `squad`, `posts`, `autofire` and `run` tests pass (the run test takes about 97 s). Breaking late-recruit inheritance and earned-effect exclusion made it fail. Windowed 1280 x 720 captures in `out/hg6/` show the upgrade panel, the recipient panel and the slot lines.
- Built: `data/upgrades.json` (times, squad and individual effects as `stat` plus `add` or `scale`); `Robot` keeps `base_range`, `base_damage`, `base_shot_interval`, `base_dash_cooldown` and `upgrade_effects`, and `set_upgrades(effects)` recomputes the live `weapon_range`, `damage`, `shot_interval` and `dash_cooldown` from them (`configure()` clears effects, so `reset_to()` returns a fresh robot); `Run` merges the recruit and upgrade times into one event list, adds `Choice` (NONE, RECRUIT, UPGRADE, RECIPIENT), `upgrade_offers`, `pending_upgrade`, `squad_upgrades`, `personal_upgrades` ({id, slot}), `choose_upgrade()`, `choose_recipient()`, `back_to_offers()`, `draw_upgrade_offers()`, `effects_for(slot)`, signals `choice_changed(kind)` and `upgrade_taken(scope, id, slot)`, and applies a slot's effects to any robot added through `Squad.robot_added`; `RunHud` has one choice panel for the three steps, a squad upgrade label beside the clock and a weapon line plus personal upgrade names in each slot. `autofire.gd` and `squad.gd` needed no change: autofire reads the robot's live values.
- For HG7 (Codex): the HUD slot panels now hold up to five lines (the Bottom container is 150 px tall), so check HUD clarity at the lower world scale. `run_test.gd` now also stops at 35 s and 70 s, so a scripted run through the timeline must resolve those choices (`choose_upgrade(0)` and, for an individual pick, `choose_recipient(slot)`). `Run.choice` says which step is open. A benchmark path that skips the timeline should leave `Run` stepping normally or call `begin()` and not step it.
- Behavior decisions in HG6: the upgrade offers are always one squad and one individual (a scope with nothing unearned offers nothing, which cannot happen with two events and two effects per scope). The player takes one of the two; the other is lost. Offers are drawn with the run's seeded generator, so a fixed seed replays them. Each effect is a single-use pick for the run (no stacking of the same effect). The robot only gets the new dash cooldown on its next dash and the new shot interval after its current cooldown. Escape backs out of the recipient step only, not the upgrade choice.
- Checks run 2026-12-20: headless import, `tests/smoke_test.gd`, `squad_test.gd`, `posts_test.gd`, `autofire_test.gd` and the new `tests/run_test.gd` pass (the run test takes about 95 s). Breaking the combat pause makes the run test fail. A windowed 1280 x 720 capture on the UHD 620 showed the HUD and recruit panel (`out/hg5/`).
- Built: `src/run/run.gd` (`Run`), `src/ui/run_hud.tscn` and `run_hud.gd` (`RunHud`), the `Run` and `RunHud` nodes in `arena.tscn`, three variants and a `run` section (duration, recruit times and pool, offer count, spawn search) in `data/robots.json`, `Robot.reset_to()` and `variant_name`, `Squad.tick()`, `Squad.reset_roster()` and `roster_reset`.
- API for HG6: `Run.state` (`State.RUNNING/CHOOSING/RESULTS`), `elapsed`, `begin(seed)`, `restart()`, `choose(index)`, `offers`, `recruits`, `rng` (seeded; HG6 should draw upgrades from it), `step(delta)` (stops exactly on an event time; one event per call), signals `state_changed`, `choice_opened(offers)`, `recruited(robot, variant_id)`, `results_shown(destroyed)`, `run_started(seed)`. The clock stops at `_next_event_time()`; HG6 adds the 35 s and 70 s events there, reusing `_set_combat(false)` and a CHOOSING-like state (the HUD currently reads `run.offers` and shows variant stats, so give upgrades their own panel). `Run._set_combat()` toggles physics processing on the squad, targets and autofire and the squad's unhandled input, so any new combat node must be added to its list. `begin()` calls `Squad.reset_roster()`, which removes recruits and frees perches but does not know about upgrades: HG6 must clear its own state in `begin()`.
- Behavior decisions in HG5: the run starts the moment the arena loads, and `--seed=N` after `--` on the command line fixes the first seed (a restart always draws a fresh one). An event is reached with a step clipped to its time, so the leftover part of that frame is dropped. If the roster is full or no variant is unowned at a recruit time, that recruitment is skipped. A recruit appears on the first clear ring point (1.6 m out, widening by 0.8 m to 8 m, 16 angles from a seeded start), checked as a 0.7 m cylinder against walls, cover, perches, robots and blocks; with the active robot on a perch, the anchor is the perch's ground marker. Keys 1 and 2 pick offers 1 and 2 while a choice is open (the squad is not reading input then); Enter restarts from the results. Tracers freeze while the run is paused.

## Awaiting the user

- None.

## Requests for Codex

- None.

## Taken from Codex

- None.

## Notes for later discussion

- Robots do not collide with each other, so squad movement can overlap them. DESIGN does not say otherwise; raise it if it looks wrong in play.
- Blocks do not collide with each other either, so a crowd can stack on one spot near a robot or perch foot. Add separation if it looks wrong with 30 blocks.
- Robots do not turn toward their target; autofire leaves `heading` alone because a dash with no input uses the last heading. A visible turret turn would need a robot.gd change.
- The dash cooldown starts when the dash starts, not when it ends.
- All variants use the same orange hull; DESIGN §5 wants them told apart by "faster fire, heavier hits or longer range" and STYLE says by color and silhouette. A tint or a small silhouette change per variant would help in play; not done in HG5 (not in its writes).
- The HUD has no earned-upgrade list or post-state icons yet (HG6 adds upgrades); the slot text carries the variant, post state and dash.
- The cone is drawn at the weapon range, so a ground cone near a wall extends past the floor edge. Clip it or accept it after playtests.
- A ground post right beside a perch aims over the perch's flat plane only for perched robots; the cone is drawn flat at the post height, so a ground cone passes under a perch it faces.
- Not covered by a test: the ascent path ignores a robot standing at the ground landing point, so a descending robot can land inside another.
- Tuning to check by playing: 3 HP at 1 damage per 0.5 s means a block lasts 1.5 s under one robot, and spawning one block a second never reaches the 30 cap with three robots. The HG7 benchmark will need to fill the arena faster (set `spawn_interval` or call `spawn_target()`).
