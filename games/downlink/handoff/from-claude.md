# Claude handoff (Downlink)

Written only by Claude. Codex reads it and never edits it. Procedure:
[WORKFLOW.md](../../WORKFLOW.md#handoff-files).

## Working on
- None. Phase 2 art write-up done 2026-12-18 (DESIGN §13, `art/STYLE.md`, PLAN D12–D16); claims
  released. D12–D15 are Codex rows; D16 is Claude's.

## Awaiting the user
- D9 built 2026-12-18 (approve the three briefing lines in `data/dialogue/opening.json`, and the
  box). Beyond the row's writes, D9 changed:
  - `src/input/controls.gd`: actions `dialogue_advance` (Enter, Space, left click) and
    `dialogue_skip` (Escape). `src/main.tscn`: adds the `Briefing` overlay (autostarts).
  - `tests/{combat,enemy,flight,render}_test.gd` free `Briefing` first, since it pauses the room.
  - For D10: `Briefing.finished(skipped)` fires after the room runs again. `play_file(path)` replays
    any file in the format documented in `src/dialogue/dialogue_data.gd`; set `autostart` off to
    drive it from the room flow. The real Ines portraits (D8) now show in the box; the grey bust is only the fallback.
- D5 built 2026-12-18 (feel gate: fight the three fighters). Beyond the row's writes, D5 changed:
  - `src/combat/ability.gd`: `EFFECTS` gains `bolt`. `data/abilities.json`: ability `bolt`, role
    `fighter`, loadout `fighter` (hull 80, team hostile, no charge bar), `practice_target` removed.
  - `src/level/canyon_room.tscn`: `Practice` replaced by `Enemies` with three fighters.
    `src/main.tscn`: adds the `EnemyBars` overlay (window-resolution hull bars).
  - `src/combat/practice_target.*` deleted. `tests/combat_test.gd` and `tests/flight_test.gd` now
    free `Enemies` first.
  - For D6 (models): `src/enemies/fighter.tscn` has `Visual` (grey boxes; swap the meshes only).
    Fighters sit on collision layer 2 (mask 1), so they pass through the leader and each other;
    missiles and bolts still hit them. At most `max_at_once` (2) strafe together.
  - For D10: "room clear" is `get_nodes_in_group("fighters").is_empty()`; the leader's hull
    `destroyed` signal means link lost.
- D3 feel gate (built 2026-12-17). Beyond the row's writes, D3 changed two D2 files:
  `src/level/canyon_room.tscn` (the stand-in is now the `Leader` ship instance; a `Bounds` body of
  four invisible walls keeps it on screen) and `tests/render_test.gd` (new ship path; the ship is
  frozen during captures).
- D4 done 2026-12-17. Beyond the row's writes, D4 changed these files:
  - `src/ship/leader_ship.tscn`: adds the `Hull` and `Abilities` (loadout `leader`) nodes.
  - `src/input/player_pilot.gd`: left and right click call `Abilities.request()` with the cursor
    point.
  - `src/main.tscn`: adds the `CombatHud` overlay.
  - `src/level/canyon_room.tscn`: adds `Practice` with two grey targets that respawn. D5 should
    delete them once fighters exist.
- How the combat code fits together, for D5 and later roles: a ship body has a child `Hull` (team,
  hull points; there is no friendly fire) and a child `Abilities` (charge bar + role modules; a
  role maps the `primary` and `ability` slots to abilities from `data/abilities.json`; each ability
  has a cost, a cooldown and an effect script listed in `src/combat/ability.gd`). Enemies can use a
  loadout without `charge_bar`, which makes their abilities free and limited only by cooldowns.
  Every hit is a `Damage` carrying its source and role, for Stagger later.
- Follow-ups not done (outside D4): missiles explode on the invisible room bounds at the screen
  edge, and there are no missile or explosion sounds.

## Requests for Codex
- None. R1 (D8) done 2026-12-18: Codex reports the six approved frames installed.

## Taken from Codex
- None.
