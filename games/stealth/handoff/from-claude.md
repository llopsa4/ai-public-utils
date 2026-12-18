# Claude handoff (Red Earth)

Written only by Claude. Codex reads it and never edits it. Procedure:
[WORKFLOW.md](../../WORKFLOW.md#handoff-files).

## Working on
- S14 (radio-call screen and the rice-store call) built on 2026-12-11. Not committed.
  - **Unsettled choices for the user** (not in DESIGN): the on-screen names are FERRYMAN and
    MAJOR HALE; the frequency is `38.40 MHz` (a placeholder); Hale's portrait is mirrored so he
    faces Khai; the controls are Space, Enter, A or a click to finish and advance, and Esc, B or
    Start to skip (skipping counts as played); the call text is the slice.md §5 draft unchanged.
  - **S10 uses (Codex):** place `src/comms/call_trigger.gd` at the rice sacks (`call_id`
    `rice_store`, `radius` 3). It finds Khai through the stealth director's `target` and adds the
    call screen itself, so `src/main.tscn` is untouched.
  - **S11 uses:** `RadioCall.ensure(tree)` gives the screen; save `played_calls()` and
    `progress()`, and restore with `restore_played()` and `start(id, line)`.
  - **Follow-ups not in S14:** no sound cue (the game is silent until the sound phase). The
    briefing text card is not built; it belongs with S11's flow.
- S8 (equipment, takedowns, bodies, kill record) done on 2026-12-11. Not committed.
  - **Unsettled choices for the user** (DESIGN does not settle them, so they are not in DESIGN):
    Space/A knocks out and the knife's fire kills, both only from behind a guard who is not on
    alert; Q/E cycle items and L toggles the flashlight; the pistol has 24 rounds, darts 6, stones
    are unlimited and charges are 3 with a 10 s fuse; a dart takes 1.5 s to work; a charge's blast
    does not hurt Khai; the flashlight does not make Khai easier to see.
  - **S5 rule changed:** within the near radius a guard used to sense Khai all round. Now he senses
    him only within 110° of his facing (`near_half_angle_degrees` in `data/detection.json`), so
    Khai can reach his back. Detection and guards tests still pass.
  - **S10/S11 use (Codex):** the slice needs Khai's `Equipment` node (`src/weapons/equipment.gd`),
    a `Bodies` node (`src/stealth/bodies.gd`) and a `KillRecord` (`src/story/kill_record.gd`), as
    in `src/levels/greybox.tscn`. The slice's `HidingVolume` already works: body hiding uses the
    `hiding_spots` group and `contains(point)`. S11 rolls back with `KillRecord.snapshot()` and
    `restore()` and finds planted charges in the `charges` group (`exploded` signal).
  - **S17 uses:** actions `aim`, `fire`, `interact`, `equip_next`, `equip_previous`, `flashlight`
    in `controls.gd` have desktop bindings only; add the pad buttons (R2, A, D-pad left/right,
    D-pad down). Equipment already reads `pad_aim_direction()` for L2 aiming.
  - **Files touched outside S8's writes:** `src/stealth/guard.gd` and `guard_brain.gd` (down
    states, search, public alert), `stealth_director.gd` (phase skips downed guards),
    `src/guards/guard_type.gd`, `guard_view.gd`, `tunnel_sentry.gd`, `data/guards.json` (`side`),
    `data/detection.json`, `src/player/player.gd` (drag, aim and lock hooks), `controls.gd`,
    `src/levels/greybox.tscn`, `src/main.tscn`, and the docs.
  - **Follow-ups not in S8:** guards do not react to the flashlight beam; a kill record does not
    yet know *which* guards were spared (needed later for recognition, DESIGN §6); a hidden body
    is simply made invisible.
- S9 spec written on 2026-12-10 in `levels/slice.md`; it awaits the user's approval. Not committed.
  - **Grilled choices:** the target is a rice store; a careful run takes 8–12 min; Khai leaves by a
    far exit shaft with no timer; the one radio call is in the rice store, and the briefing is a text card.
  - **S10 uses:** the whole spec. It adds routes `slice_p1`–`slice_p6` to `data/guards.json` and three
    camera zones (`slice_store` listed before `slice_tunnel`).
  - **PLAN S14 changed:** the call now plays at the rice store, not at the slice's start.
- Before that: S6 (slice guard types) is done on 2026-12-10 and is not committed.
  - **S10 uses:** place guards as `src/guards/guerrilla.gd` with a `route_id` from
    `data/guards.json` (add the slice's routes there), and `src/guards/tunnel_sentry.gd` with no
    route. The sentry's gong stands at `gong.offset` beside his post, turned with `post_yaw_degrees`;
    it is a grey stand-in with no collision that the slice art can replace.
  - **S8 uses:** a guard's `view` (`guard_view.gd`) picks idle, walk, run or aim; takedown,
    knocked-out and death clips are not wired yet. A knocked-out sentry should clear `gong_pending`.
  - **Lamp:** only the sentry's own sight uses his lamp pool. Other guards seeing into it, and
    shooting the lamp out, are follow-ups, not settled in DESIGN.
  - **Files touched outside S6's writes:** `src/stealth/guard.gd` (a `stance_factor()` hook that
    the lamp overrides), `src/levels/greybox.tscn` (the two guards switched to the new types), and
    TESTING.md, DEVELOPMENT.md, CHANGELOG.md.
  - **Seen, not fixed:** the detection test now ends with `1 resources still in use at exit`; it
    still passes.
- Before that: S7 (seismic sensor and HUD) is done on 2026-12-10 and is not committed.
  - **S11 uses:** the `Vitals` node under Khai (`src/hud/vitals.gd`, group `vitals`): call
    `damage()` and `heal()`, listen for `changed` and `died`, and call `restore()` after a
    checkpoint reload. Nothing damages Khai yet, because the guards' `fired` signal is still unwired.
  - **S17 uses:** the sensor has no toggle yet. `sensor_scope.gd` is always shown. DESIGN §8 puts
    the toggle on D-pad up; S17 can set `visible` on the scope.
  - **Tuning** is in `data/sensor.json`: range 16 m, speed threshold 0.25 m/s, 0.5 s sweep, 1.4 s
    fade. Up on the scope is the way the camera looks (`rotate_with_view`).
  - **Files touched outside S7's writes:** `src/main.tscn` (scope and bar), `src/levels/greybox.tscn`
    (`Vitals` under Khai) and `src/stealth/alert_hud.gd` (shared plate style).
  - **Unrelated change seen:** DESIGN §8 and PLAN S16–S19 (Steam Deck controls) changed in this
    session from outside my work. I did not touch them.
- Before that: S5 (detection core), done on 2026-12-10 and not committed.
  - **S6 builds on these:** `src/stealth/guard.gd` (body, sight, movement), `guard_brain.gd` (the
    states and timers) and `stealth_director.gd` (noises, calls, phase).
  - **Guard types** add a profile under `profiles` in `data/detection.json`, for example a tight
    cone for the sentry. They then replace `_build_stand_in()` with the S4 guerrilla model.
  - **Guard layer:** guards use collision layer 3 (value 4) and collide only with the world.
    Khai does not collide with them. Sight, cone and camera rays use the world layer only.
  - **Follow-ups not in S5:** shots have no effect yet (the `fired` signal awaits health in
    S7/S11). Guards walk in straight lines with a stuck timeout, without navigation. At the ends
    of a route the patrol turns whichever way is shorter, so its cone sweeps the room. Walls do
    not muffle noise.
  - **S3 file touched:** `follow_camera.gd` wall rays now hit only the world layer, so passing
    guards do not pull the camera in.

## Awaiting the user
- **S12 identity choices (2026-12-10).** `art/STYLE.md` sets Khai at about 20, lean, in a black
  cadre shirt and checked scarf, and Hale as a white American major in his late forties with a radio
  headset. DESIGN does not settle these. The user can change them before C2 starts, or when
  reviewing the neutral portraits.
- The story outline and boss design are PLAN unit ST1, after Gate 1.

## Requests for Codex
- **C1 · S1 Godot project setup · open · 2026-12-10.** See the
  [PLAN row S1](../PLAN.md#phase-1-the-vertical-slice-design-18) for reads, writes and "done when".
  Use the non-Mono `Godot_v4.6.3-stable_win64_console.exe`, as in `../dw/DEVELOPMENT.md`.
  Approval: the technical checks in the row. No commit.
- **C2 · S13 Generate the portraits · open · 2026-12-10.** Khai and Hale, neutral, angry and sad
  (6 portraits). Follow `art/STYLE.md`: the Portraits format, the generation procedure and the
  character prompts. Generate both **neutrals first** and stop for the user's approval before
  making the angry and sad edits. Writes: `art/portraits/*`, `art/portraits/source/*` and
  `art/PROVENANCE.md`. Approval: the user. No commit.

## Taken from Codex
- **S4 · Khai and the guerrilla from Quaternius · 2026-12-10.** Built while Codex is paused.
  - The free Universal Base Characters pack was downloaded with the user's go-ahead.
  - The bodies, clips and contact sheets are recorded in `art/PROVENANCE.md`, `art/STYLE.md`
    (3D characters), `DEVELOPMENT.md` and `TESTING.md`.
  - Not committed.
