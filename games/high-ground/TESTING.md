# High Ground testing

These acceptance checks are queued. Runtime verification starts in HG1. Follow [DEVELOPMENT.md](DEVELOPMENT.md) for commands, and rerun the available headless suites at each build delivery.

- **HG1:** Import headlessly, load the startup arena in the smoke script, and open it windowed. Confirm the full floor and both perch markers fit in view.
- **HG2:** Check screen-relative movement, wall collision during dash, independent cooldowns, switching on the spot, and shared input in squad mode. Verify empty roster slots have no effect.
- **HG3:** Place ground and elevated posts, preview and cancel a perch order, reject double occupancy, and recall from both types. Verify selection can change during ascent and squad movement never drags a posted robot.
- **HG4:** Test nearest-target choice, range, an obstruction, and targets inside and outside the cone. Verify independent fire, a clear shot from high ground, blocked climbing, and one kill count per destroyed target.
- **HG5:** In a seeded run, exercise both recruitment choices, uniqueness, spawn positions, paused simulation, the result, and restart.
- **HG6:** Verify both upgrade scopes, recipient selection, effects stacking, earned-effect exclusion, inheritance at the second recruitment, and reset on restart.
- **HG7:** Launch the Windows export from a clean folder. On AC power, measure a representative fight for 30 seconds after warm-up with three robots firing and about 30 moving targets. Record resolution, world render scale, p95 and p99 frame times. Target 60 fps at 1920 × 1080 output, and verify that the HUD stays crisp at a lower world render scale. Record misses of the target alongside the measurements.
- **HG8:** Confirm the 76 × 76 m floor and camera tracking during movement, elevation and slot selection. Boost into the new outer wall, place perch orders and check that target and recruit spawns near the outer corners stay within the playable floor.

## Results

Build, playtest and benchmark results are added by their assigned units.

### HG8 (2026-12-21)

The startup, squad, posts, autofire, full run and rig preview suites passed. The Windows x64 export launched from the Game Library package directory on the UHD 620. The launcher package fixture passed and version 0.1.1 was activated locally. The HG7 frame-time measurements below are from the earlier arena.

### HG7 (2026-12-21)

From `games/high-ground/`, build the Windows x64 release and launch it with:

```powershell
godot.cmd --headless --editor --path . --import
godot.cmd --headless --path . --export-release "Windows Desktop" out/HighGround.exe
Start-Process .\out\HighGround.exe
```

In normal play, use the **3D 100%** button to switch world resolution to 67% and back. The HUD stays at the output resolution. The button starts at 100% on launch and keeps its current setting through a run restart.

The standalone executable launched from a clean folder. On an accelerated playthrough it accepted both recruit and both upgrade picks, reached the results at 1:30, and returned to a fresh arena with one starter and a cleared score when Enter was pressed. The startup, squad, posts, autofire and full run suites passed headlessly. The run suite also checks the scale toggle and the unchanged HUD canvas size.

Run both benchmark passes on the 1920 × 1080 display on AC power. The benchmark switches to exclusive fullscreen and reports the rendered output size. Each pass warms up for 5 seconds and then records 30 seconds with VSync disabled. It starts the three robots in a fixed formation, moves them across the arena and replenishes defeated targets to 30. The encounter and replenishment use the same seed at both scales.

```powershell
New-Item -ItemType Directory -Force out/hg7 | Out-Null
foreach ($scale in 100, 67) {
    Start-Process .\out\HighGround.exe -WorkingDirectory (Get-Location).Path -Wait -ArgumentList @(
        '--disable-vsync', '--log-file', "out/hg7/benchmark-$scale.log",
        '--', "--benchmark=$scale", "--benchmark-capture=out/hg7/benchmark-$scale.png"
    )
    Get-Content "out/hg7/benchmark-$scale.log"
}
```

On the HP EliteBook with Intel UHD 620 and AC power, both runs produced 1920 × 1080 captures. Each maintained 30 live targets and recorded 58, 81 and 58 shots for the three robots.

| 3D scale | Average FPS | p95 frame time | p99 frame time |
| --- | ---: | ---: | ---: |
| 100% | 171.69 | 8.34 ms | 10.10 ms |
| 67% | 99.22 | 15.46 ms | 18.04 ms |

100% was faster and met the 16.67 ms frame budget at both percentiles. 67% exceeded that budget at p99. The HUD clock and roster stayed sharp in both captures while world edges softened at 67%. Some blocks overlap around their shared pursuit goals. Use 100% on this machine.

### Earlier builds

- **HG6 (2026-12-21):** `res://tests/run_test.gd` passes headlessly (about 97 s) with the new upgrade checks. Data and timeline: the four effects and their numbers come from `data/upgrades.json`, and the clock stops at exactly 15, 35, 50, 70 and 90 s with a recruit, upgrade, recruit, upgrade and the results. A seeded run takes a squad effect at 35 s (offers are one squad and one individual; combat, input and the clock stop; wrong indexes do nothing; the squad effect reaches every robot and resumes the run with no recipient step), the next recruit at 50 s inherits it, and at 70 s the squad offer is the effect not yet earned. An individual pick asks for a recipient, holds the pause, refuses an empty slot, backs out with nothing earned, then lands on the chosen slot only (the other slots keep their own shot interval and dash cooldown, and the squad effect stays active beside it). A dash with the dash upgrade starts the shortened cooldown. Over 24 seeds, taking either scope first, no earned effect is ever offered again, both scopes still offer at 70 s, and the same seed repeats its offers. Through the HUD: the offer buttons, key 3 ignored with two offers, the recipient panel with a Back button, Esc back, a number key to pick the slot, the squad label and the slot lines. A restart clears squad and personal upgrades and the starter returns to the base stats. Breaking inheritance and the exclusion at once made the test fail (29 problems). Startup, squad, posts and autofire tests still pass. A windowed 1280 x 720 capture on the UHD 620 showed the upgrade panel, the recipient panel and the slot lines (`out/hg6/`).

- **HG5 (2026-12-20):** `res://tests/run_test.gd` passes headlessly (about 95 s: it plays the 90-second run in lockstep with real physics frames). It checks the data timeline and variant tuning, equal seeds drawing equal offers and different seeds varying them, two distinct unowned variants at 15 s and again at 50 s (the second never repeats the first pick), the clock stopping at exactly 15, 50 and 90 s, nothing moving, firing or spawning during a choice or the results (the squad, targets and autofire stop stepping and the squad stops reading input), a pick by number key and by button through the HUD, clear spawn points near walls, a blocker, a perch and an occupied spot, the selection unchanged by a recruit, three robots all selectable with only the selected one moving, the results total matching `Targets.destroyed_total`, and a restart that restores one balanced starter on its spawn, frees posts and perches, clears targets, cooldowns and the count, and draws a fresh seed. A fixed seed replays the same first offers. Disabling the combat pause makes the test fail. A windowed 1280 x 720 capture on the UHD 620 showed the HUD, the recruit panel over the dimmed arena and the second robot beside the first (`out/hg5/`). Startup, squad, posts and autofire tests still pass.
- **HG4 (2026-12-20):** `res://tests/autofire_test.gd` passes headlessly (exact 1/60 s steps): the 30-block cap from `data/targets.json`, nearest choice with spawn-order ties, the 8 m range and a longer variant range, the 90-degree cone and mobile fire in any direction, cover and perch obstruction, a shot over the 0.8 m blocker from the west perch that a ground robot cannot make, a shot from a perch to a block at its own foot, no fire while transitioning, independent cooldowns, two lanes in parallel, one destruction count per block when two robots kill it together, block goals, blocked climbing (a block sliding against a perch wall stays at y = 0) and edge spawning. Raising the muzzle height makes the cover checks fail. A windowed 1280 x 720 run on the UHD 620 showed one robot perched on the west perch and one ground-posted, each with its cone over a different lane, tracers and blocks being destroyed, and every live block at y = 0. Startup, squad and posts tests still pass.
- **HG2 (2026-12-20):** `res://tests/squad_test.gd` passes headlessly (exact 1/60 s steps): screen-relative movement at 5 m/s, solo and squad modes, switching without position or cooldown changes, empty slots refused, independent dash cooldowns, a 3.75 m dash that stops at a blocker, the wall and a perch, and thruster and facing cues. The startup smoke test still passes. A windowed capture at 1280 x 720 on the UHD 620 showed the slot numbers, the selection ring and the facing nose from the game camera.
