# Red Earth current status

Updated 2026-12-16, after production art integration. Shared procedure:
[WORKFLOW.md](../WORKFLOW.md). Per-agent activity and requests: [from Claude](handoff/from-claude.md),
[from Codex](handoff/from-codex.md). Per-unit history lives in the git log and the PLAN.md rows, not
here.

## Mode
- **Codex + Claude**, restored at the user's request on 2026-12-10. Follow the owners in
  [PLAN.md](PLAN.md). Codex owns the remaining Phase 1 units S10 and S15, subject to the plan's
  dependencies and user approvals.

## Current state
- S1 and S2 are complete. The Godot project opens the greybox at 854×480 with nearest-neighbor
  scaling and an elevated view behind Khai's stand-in. The room has collidable walls, cover and a
  tunnel mouth. The fog presets and reusable
  blob shadow live under `data/` and `src/render/`.
- Import, both headless tests and a temporary Windows release startup passed. At 1080p the
  1,800-frame run with the revised camera measured 7.36 ms p99 on the Intel UHD 620. See
  [Testing](TESTING.md).
- The S1, S2 and S3 project files, tests and docs are uncommitted on `v3` at `c015d0c4`. The
  standard [Windows preview](<out/Red Earth.exe>) contains S3.
- S13 is complete. All six approved portraits are available under the standard asset names in
  `art/portraits/`, local and uncommitted. The six PNGs passed 128×128 and transparency checks.
  Godot import and both headless tests passed.
- S3 is complete; the user approved the feel gate on 2026-12-10. Khai moves, quiet-walks, cycles stance, presses against walls and toggles first
  person; the camera follows from behind with per-zone tilt and distance; actions are rebindable.
  `tests/player_test.gd`, the smoke test and the render test pass (6.68 ms p99 at 1080p).
- S4 is complete. The user approved the look on 2026-12-10. Khai is the Quaternius Superhero body, slimmed at
  the user's request, and dressed by `art/source/build_characters.py`. First review: the crawl
  now moves the body like dw's, and the run is steadier. There is a guerrilla model
  for S6. Fourteen clips each, all tests pass, and the 1080p p99 is 7.00 ms. The
  [Windows preview](<out/Red Earth.exe>) contains S4. Review images are in `out/comparison/s4-*.png`.
- S5 is complete. `src/stealth/` holds the guard states, sight with cover and stance, noise rings,
  "?"/"!" markers, ground cones, reinforcement calls and the alert HUD with flash and shake. The
  greybox has a sentry and a patrol (grey stand-ins). All five tests pass, and the 1080p p99 is
  14.74 ms on a slow day. The baseline without guards was 14.21 ms. The [Windows preview](<out/Red Earth.exe>) contains S5.

- S7 is complete. `src/hud/` holds the seismic sensor scope (moving guards in range as blips, no
  facing), the health bar and Khai's `Vitals` node, and the alert panel shares their plate style.
  All six tests pass, and the 1080p p99 is 11-12 ms (one cold run read 17.8 ms). The capture is
  `out/comparison/s7-hud.png`. The Windows preview was not rebuilt, so it does not contain S7.

- S6 is complete. `src/guards/` holds the guerrilla patrol (data route) and the tunnel sentry
  (tight cone, lamp pool that cancels Khai's stance, gong that alerts guards within 40 m), both on
  the guerrilla model. The greybox guards use them. All eight headless suites pass.
  The graphical greybox test measured 10.91 ms p99 at 1080p with both models.

- S16 is complete in the greybox. S17 and S18 are complete in the slice. The
  [controller preview](<out/s19-controller/Red Earth.exe>) started from its own Windows folder.
  Import, all 13 headless suites and a scripted 1280×800 graphical Windows run passed on dirty
  `v3` at `fd7e851c`. S19 still needs Steam Deck access for the built-in controller and
  suspend/resume checks. Published output was not rebuilt.

- S8 is complete (2026-12-11, uncommitted). Khai has the pistol, dart pistol, knife, stones,
  charges and flashlight, with ground aiming, takedowns from behind, dragging and hiding bodies,
  wake timers, found-body reactions and the kill record per side. The greybox has them, and an
  alcove in the tunnel is a hiding spot. All eleven headless suites pass, and the 1080p p99 is
  9.72 ms at the S8 stage. S17 supplies the controller bindings.

- S14 is built (2026-12-11, uncommitted). `src/comms/` holds the radio-call screen, the dialogue
  loader and a one-shot proximity trigger; the rice-store call is in `data/dialogue/slice.json`.
  The comms test and the smoke, menu, sensor and player suites pass. The capture is
  `out/comparison/s14-call.png`. S10 places the trigger in the rice store. The call's text and
  frequency await the user. The S8 equipment choices in Claude's handoff also await play feedback.

- S9 is approved and S10 is complete. The [S10 Windows preview](<out/s10-slice/Red Earth.exe>)
  opens the jungle camp, tunnels and far shaft via **Play slice**. On dirty `v3` at `fd7e851c`,
  all 12 headless suites passed and the highest of four 1080p p99 results was 10.42 ms. The local
  preview launched the slice from its title screen. Published output was not rebuilt.

- S11 is complete. The [S11 Windows preview](<out/s11-slice/Red Earth.exe>) adds the briefing,
  objective, rations, checkpoint saves, Continue, restart on death, and ending. All 13 headless
  suites passed, including a complete scripted run and rollback. The preview started from its own
  folder. S11 is uncommitted on `v3` at `fd7e851c`. Published output was not rebuilt.

- V1–V4 are complete. The [art review gallery](out/visual-pass/review/index.html) and
  [standalone sample](<out/visual-pass/review/Red Earth Art Review.exe>) are local on dirty
  `v3` at `fd7e851c`. Production art, UI and published output are outside this review.

- The user approved V5 on 2026-12-16. V6–V10 are integrated and all 13 headless
  suites passed. The [Windows build](<out/s15-release/Red Earth.exe>) passed
  clean-folder startup. S15's 1080p benchmark remained over budget, including
  an over-budget control run of the pre-upgrade slice. See [Testing](TESTING.md).

## Next action
- **Codex:** repeat the S15 1080p benchmark when the laptop can sustain a stable run.
- **User:** Gate 1 follows S15. The physical S19 check still needs Deck access.
