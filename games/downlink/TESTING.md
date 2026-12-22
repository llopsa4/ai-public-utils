# Testing

From `games/downlink/`, use the Godot console executable configured in [Development](DEVELOPMENT.md).

```powershell
& $downlinkGodot --headless --editor --path . --import
& $downlinkGodot --headless --path . --script res://tests/smoke_test.gd
& $downlinkGodot --headless --path . --script res://tests/render_test.gd
& $downlinkGodot --headless --path . --script res://tests/flight_test.gd
& $downlinkGodot --headless --path . --script res://tests/combat_test.gd
& $downlinkGodot --headless --path . --script res://tests/enemy_test.gd
& $downlinkGodot --headless --path . --script res://tests/dialogue_test.gd
& $downlinkGodot --headless --path . --script res://tests/room_test.gd
& $downlinkGodot --headless --path . --script res://tests/fx_test.gd
& $downlinkGodot --headless --path . --script res://tests/save_test.gd
& $downlinkGodot --headless --path . --script res://tests/base_test.gd
& $downlinkGodot --headless --path . --script res://tests/fabricator_test.gd
& $downlinkGodot --headless --path . --export-release "Windows Desktop"
```

The smoke test loads the configured title scene, opens the room and checks for an active 3D camera.
Success prints `Downlink smoke test passed.` and exits with code 0. The headless render test
checks the orthographic camera, nearest filtering, room setup and configured viewport sizes.
The flight test (about 30 seconds) checks the named input actions and rebinding, the cursor
mapping, screen-relative movement, inertia, the dash's invulnerability window, cooldown and input
buffer, collision with rocks and the room bounds, and the nose turning toward the flight direction at 180° per second (a half turn takes 1 second). It prints one
`ok` line per check and ends with `Downlink flight test passed.`
The combat test (about 15 seconds) checks the charge bar (spending, blocking when empty, refill
timing), role modules and paradigm switching, the missile's input buffer, direct hit, splash,
homing and rock cover, hull destruction, dash invulnerability against damage, and the HUD bar's
layout at 1080p. It ends with `Downlink combat test passed.` Run with a window and a directory
after `--` to also save a 1920×1080 HUD capture:

```powershell
& $downlinkGodot --path . --script res://tests/combat_test.gd -- (Join-Path $PWD 'out/d4')
```

## D1 results

On 2026-12-16, Godot 4.6.3 imported the project, passed the headless smoke test and exported
`out/Downlink.exe`. The standalone executable opened from its own folder, rendered the grey
scene using OpenGL Compatibility on the Intel UHD 620, and exited with code 0.
The capture is [d1-grey-scene.png](out/d1-grey-scene.png).

## D2 results

On 2026-12-16, import, the smoke test and the headless render test passed. The graphical run
confirmed the leader's cast shadow by comparing rendered frames with the ship's shadow enabled
and disabled. On the Intel UHD 620, the test ran at 1920×1080 with VSync and the frame cap
disabled, warming up for 300 frames and measuring 1,800 frames per candidate.

```powershell
& $downlinkGodot --path . --script res://tests/render_test.gd -- (Join-Path $PWD 'out/d2')
```

| Internal resolution | Median | p99 |
|---|---:|---:|
| [480×270](out/d2/canyon-480x270.png) | 2.81 ms | 4.54 ms |
| [640×360](out/d2/canyon-640x360.png) | 2.94 ms | 4.78 ms |
| [960×540](out/d2/canyon-960x540.png) | 3.25 ms | 4.77 ms |

All three met the 16.7 ms p99 target for the static greybox. On 2026-12-17, 640×360 was
confirmed as the default. Godot import and both headless tests passed again.

## D3 results

On 2026-12-17, import and the smoke, render and flight headless tests passed (42 flight checks),
and a windowed launch ran 300 frames without errors. The graphical render test, which now
freezes the flying ship during captures, measured p99 4.64 / 4.55 / 4.52 ms at 480×270 / 640×360 /
960×540 on the Intel UHD 620, with captures in `out/d3/`. Flight feel awaits the user's gate.

## D4 results

On 2026-12-17, import and the smoke, render, flight and combat headless tests passed (51 combat
checks). The windowed combat run passed and saved [hud-1920x1080.png](out/d4/hud-1920x1080.png).
In it, one full segment, one partly refilled segment, one empty segment and the hull bar are
distinct at a glance. A 300-frame windowed launch with the practice targets ran without errors.

## D5 results

On 2026-12-18, import and the smoke, render, flight, combat and enemy headless tests passed. The
enemy test (about 35 seconds) checks the three fighters and their hulls, one hull bar each at 1080p,
the circle → strafe → recover cycle, the held range while circling, a burst of three aimed bolts per
run, a bolt's hit on a still leader (damage, kind, role and shooter), a dash dodging a bolt, a bolt
passing through an invulnerable ship, rocks stopping bolts, stacked fighters pulling apart, at most
two strafing at once, and missile damage and destruction. The flight test now frees the fighters
first, since they would shoot the leader down. A windowed run saves
[fighters-1920x1080.png](out/d5/fighters-1920x1080.png):

```powershell
& $downlinkGodot --path . --script res://tests/enemy_test.gd -- (Join-Path $PWD 'out/d5')
```

Feel gate: the user fights the three in the greybox; tuning is in `data/enemies.json` (movement
and phases) and `data/abilities.json` (`bolt`, the `fighter` loadout and its hull).

## D6 results

The review build rendered both ship models at the approved 640×360 internal resolution.
At 1920×1080 output, the render test measured 7.62 ms p99 on the Intel UHD 620.
See the [gameplay capture](out/d6-review/fighters-1920x1080.png).

On 2026-12-18, the user approved both designs. After installation, Godot imported the models,
all five headless tests passed, and the [Windows build](out/d6/Downlink.exe) opened from
its own folder using OpenGL Compatibility and exited cleanly.

## D9 results

The dialogue test (about 5 seconds) checks the dialogue file format and the opening briefing's
content, the typewriter, the mouth frames, advancing and skipping through the named actions, that the
room is paused while the box is open and runs again afterwards (and that a tree paused by something
else stays paused), and the layout at 1080p and 720p. It ends with `Downlink dialogue test passed.`
Run with a window and a directory after `--` to also save a 1920×1080 capture of the briefing.
On 2026-12-18 it and the other five suites passed. The user approved the text and dialogue box.

## D8 installation results

On 2026-12-18, the six 512×512 portrait frames were installed and matched the reviewed files
byte for byte. Godot imported them and all six headless suites passed. The graphical dialogue
test captured the [opening briefing](out/d8/briefing-1920x1080.png). The
[Windows build](out/d8/Downlink.exe) packed all six frames and opened from its own folder.

## D10 results

On 2026-12-18, Godot import and all seven headless suites passed. The room test starts from
the configured title, uses keyboard input to play, advance or skip the briefing, and restart
from both outcomes. It applies deterministic hull damage to reach each ending and checks
that a simultaneous loss takes precedence over a clear. It verifies the pause and keyboard
focus at each ending, a fresh briefing with three fighters, full hull and full charge after
restart, and quitting via the result menu.

The graphical run also passed and captured [title](out/d10/title.png),
[Room clear](out/d10/room-clear.png) and [Link lost](out/d10/link-lost.png).

```powershell
& $downlinkGodot --path . --script res://tests/room_test.gd -- (Join-Path $PWD 'out/d10')
```

## D11 results

On 2026-12-18, Godot 4.6.3 imported the project, all seven headless suites passed, and the
standalone [Windows x64 release](out/d11/release/Downlink.exe) opened to the
[title screen](out/d11/clean-title.png) and closed normally from a fresh folder containing
only the executable. SHA-256 `0a11c3353dd3611b7a56eb7dacd0065334811750c1cb6a4f3147b2b49c5ecbe2`.

A separate Windows release export with the same game content and a benchmark autoload measured
the combat room on the Intel UHD 620. Output was fullscreen 1920×1080 at 640×360 internal
resolution, with VSync and the frame cap disabled. Each pass used 300 warm-up frames and
1,800 measured frames. The harness moved and dashed the leader, aimed its missiles, and
repaired hulls on impact to keep the three fighters active throughout. The run fired 16
missiles and 34 enemy bolts. The delivered playtest executable contains no benchmark autoload.

| Pass | Median | p99 |
|---|---:|---:|
| 1 | 3.63 ms | 5.73 ms |
| 2 | 3.61 ms | 6.61 ms |
| 3 | 3.51 ms | 7.71 ms |

All three passes met the 16.7 ms p99 target. See the [raw timings](out/d11/frame-times.csv),
[combat capture](out/d11/combat-1920x1080.png) and [harness](out/d11/room_benchmark.gd).

## D12 review results

The isolated review candidate imported successfully and passed all seven headless suites
on 2026-12-18. All 22 collision nodes and box-shape definitions match the greybox. Both ship
meshes retain their D6 vertex positions and thruster transforms. The fixed camera's
orthographic size increased from 15.0 to 16.65 to show the near riverbed as well as the far cliffs.
The [1080p still](out/d12/look-target-1920x1080.png) contains the leader and all three fighters.
The [ship-material comparison](out/d12/ship-materials-comparison.png) uses identical poses,
lighting, and framing.

The instrumented Windows release reran the D11 combat benchmark on the Intel UHD 620 at
1920×1080 with 640×360 internal rendering. Each pass sampled 1,800 frames after 300 warm-up frames.
Median frame times were 4.32, 4.50 and 4.11 ms. p99 values were 7.02, 8.79 and 6.06 ms.
All passed the 16.7 ms target with the leader and all three fighters active, firing 20
missiles and 41 bolts across the run. [Raw timings](out/d12/frame-times.csv)

The user approved D12 on 2026-12-18. After installation, the main project imported successfully
and passed all seven headless suites. The installed scene, models, textures and model import
metadata matched the review build byte for byte. The frame timings above are from the
instrumented review build.

## D15c review results

On 2026-12-18, Godot 4.6.3 imported the isolated `out/d15c/project/` candidate and passed
all seven headless suites. The Godot capture harness verified the instantiated 0.84 collision
radius for both ships, two centered rotor meshes on the leader, and four on each fighter.
The leader and fighter contain 1,384 and 1,820 triangles respectively. The wreck and three
debris variants also imported and rendered under the canyon lighting.

The instrumented Windows release reran the D11 encounter benchmark on the Intel UHD 620 at
1920×1080 with a 640×360 internal viewport. Each pass sampled 1,800 frames after 300 warm-up
frames. Median frame times were 3.28, 3.17 and 3.40 ms. The p99 times were 5.26, 5.49 and
6.68 ms, below the 16.7 ms target. The encounter fired 15 missiles and 30 bolts across the
three passes. [Raw timings](out/d15c/frame-times.csv)

[1080p live combat frame](out/d15c/combat-1920x1080.png) ·
[Same-pose ship comparison](out/d15c/before-after.png)

The user approved D15c on 2026-12-18. The main project imported the 42 installed files
byte for byte and rendered the [ships](out/d15c/installed/after-1920x1080.png) and
[wreck and debris](out/d15c/installed/wreck-1920x1080.png) pixel for pixel against the candidate.
Six headless suites passed on the first run. The enemy suite's stacked-fighter separation
check failed once and passed on a standalone rerun with the same files. No gameplay or
test code changed during installation.

## D16 results

The effects test checks that each event spawns its effect: the missile's model, flare,
smoke, explosion, scorch and camera shake; the bolt's tail and impact sparks; the hull flash; the
dash streak and dust puff; spinning fans, exhaust that grows with speed and hover dust. It also
checks that a destroyed fighter leaves debris and a smoking wreck that stays until the room
restarts. Scorches must be gone after their fade time (about 10 seconds). Every effect group and
the particle total must stay within the caps in `data/fx.json`. It ends with
`Downlink effects test passed.` The room test now waits for the end screen, which follows the
last explosion: 0.9 seconds after Room clear and 1.35 seconds after Link lost.

On 2026-12-18, Godot import and all eight headless suites passed with no errors.
The worst case was measured on the Intel UHD 620 at 1920×1080 with the 640×360 viewport, from
the source project. In live combat with missiles and dashes, all three fighters exploded
together every two seconds, 15 times per run. Each pass sampled 1,800 frames after 300
warm-up frames. Median frame times were 4.66, 4.66 and 4.50 ms. The p99 times were 9.57,
7.67 and 7.03 ms, and no frame exceeded 16.7 ms. An earlier run showed 20–50 ms hitches at each
explosion. Effect scenes and textures were reloaded from disk every time; they now stay loaded
from the first room onward. [Raw timings](out/d16/frame-times.csv) ·
[harness](out/d16/fx_benchmark.gd)

Captures: [missile in flight](out/d16/missile-flight.png), [missile hit](out/d16/missile-hit.png),
[dash](out/d16/dash.png), [three fighters exploding](out/d16/fighters-exploding.png),
[wrecks and debris](out/d16/wrecks.png), [link lost](out/d16/sequence-sheet.png). The user played
the room on 2026-12-18 and approved the effects (the feel gate).

## D20 installation verification

On 2026-12-18, the installed seven files matched the approved D19 v1 manifest after import.
All eight headless suites passed. In the live mission, primary input fired the last charge and
recharge restored the ready notch. The low-hull warning appeared after a nonlethal hit. Restart
restored full hull and all three charges. The Windows probe confirmed the plain cursor on the
result screen and after loading the configured title scene in the same process.

At a fixed drawable size each reticle kept its aiming center. Resizing while the reticle stayed
plain left the native cursor at its old scale until readiness changed. D19 v2 reproduces the
same HUD with a change limited to cursor scaling. The v2 Windows probe verified resize with
each cursor state held and verified the plain title cursor after resize. The user then approved v2.

The installed v1 benchmark sampled three passes of 1,800 frames at 1920×1080 with a 640×360
viewport on Intel UHD 620. The p99 times were 10.39, 14.23 and 8.46 ms against a budget of
16.7 ms. [Raw timings](out/d20/frame-times.csv) · [Installed 640×360 capture](out/d20/fight-ready-640.png)
· [Installed 1080p capture](out/d20/fight-ready-1080.png) · [Native resize results](out/d19/v2/logs/cursor.log)

After v2 installation, all seven installed files matched its SHA-256 manifest. Godot import and
all eight headless suites passed again. The installed Windows probe verified both cursor
hotspots at 640×360 and 1920×1080, a plain cursor held through resize at 1280×720 and 1920×1080,
and a ready cursor held while shrinking back to 640×360. The native hotspot projected to the
same aim point. Restart restored full hull and three charges. Loading the configured title scene
restored the plain reticle, which also scaled correctly when the title was resized.

Installed v2 p99 times were 6.23, 6.25 and 6.00 ms at 1920×1080, using the same benchmark
and 640×360 viewport. [Raw timings](out/d20/v2/frame-times.csv) · [Native cursor check](out/d20/v2/logs/cursor.log)
· [640×360 combat](out/d20/v2/fight-ready-640.png) · [1080p combat](out/d20/v2/fight-ready-1080.png)

## D21 glass cockpit foundation

On 2026-12-18, the isolated D23 v1 project imported successfully and passed all eight
headless suites. On Windows with Intel UHD 620, the same room resized from 1280×800
to 1920×1080 and back with a fixed 640×360 internal viewport. Three off-center pointer
positions mapped back to their original camera projections within 0.01 internal pixels
at each size. Hostile HUD anchors stayed within their one-pixel snap. The 1280×800
drawable contained a 1280×720 canvas with 40-pixel bars above and below the feed.
At 1920×1080 the canvas filled the drawable. The graphical room-flow suite also
passed at both sizes.

[1280×800 capture](out/d23/v1/cockpit-1280x800.png) ·
[1920×1080 capture](out/d23/v1/cockpit-1920x1080.png) ·
[Resize log](out/d23/v1/logs/resize.log) ·
[Review project and test command](out/d23/v1/D21.md)

## D22 glass cockpit screens

On 2026-12-18, Godot imported the isolated D23 v1 project and all eight headless
suites passed. The graphical room-flow suite passed at 1280×800 windowed and
1920×1080 fullscreen. It checked the title and result panels and button hit areas,
then exercised Play, keyboard focus, dialogue advance and skip, Restart and Quit.
The title's Quit button passed separately at both sizes. All three briefing lines
fit without clipping. Four captures per size show the live title, the longest
briefing line and both outcomes. [Captures and logs](out/d23/v1/D22.md)

## D23 glass cockpit combat review

The isolated D23 v1 project imported in Godot 4.6.3 and passed all eight headless
suites. At 1280×800 and 1920×1080, the graphical room check exercised Play,
briefing advance and skip, the two result screens, Restart and Quit. The combat
check exercised normal flight, dash and missile input, the target-card linger,
contact loss, restart cleanup and the 25% hull warning. The resize check verified
pointer and hostile-bar projection in both directions.

The Intel UHD 620 measured 8.82, 7.61 and 8.40 ms p99 in three uncapped
1080p combat passes with the 640×360 feed. Each measured 1,800 frames after
300 warm-up frames. See the [review build, captures, logs and timings](out/d23/v1/D23.md).

## D24 installed glass cockpit

Godot 4.6.3 imported the main project and all eight headless suites passed. At
1280×800 and 1920×1080, the installed project passed the title, briefing, live
combat, Room clear, Link lost, Restart and Quit checks. Resizing through both
sizes and back preserved the native pointer hotspot and aim projection.

The 1080p combat benchmark on Intel UHD 620 with the 640×360 feed measured
8.36, 10.20 and 8.15 ms p99 across three uncapped passes. The budget was 16.7 ms.
See the [installed evidence, hashes and raw frame times](out/d24/D24.md).

## D26 hull stages

Godot 4.6.3 imported the project, all eight headless suites passed, and the local
Windows playtest build passed a headless startup check. The combat suite verified
the 33% warning boundary and the amber and red schematic tints. The effects suite
verified thin smoke at 66%, heavy smoke and interrupted exhaust at 33%, and that
repairs restore the previous effects for both the leader and a fighter.

The uncapped 1920×1080 benchmark on Intel UHD 620 used the 640×360 scene feed
and held the leader and all three fighters at 30% hull during live combat.
Each of the three runs collected 1,800 measured frames after 300 warm-up frames.
After limiting damage smoke simulation to 30 Hz, p99 was 15.72, 15.89 and
14.30 ms across the three runs, within the 16.7 ms budget. The first run of the
benchmark before that change reached 17.06 ms p99.
See the [build, combat capture and raw timings](out/d26/Review.md).

## D27 room chain

The room test now plays the whole Canyons run (about 30 seconds headless). It checks the room
data (seven rooms, 2–5 enemies a wave, 3–4 cover layouts, a second wave only in room 7). Room 1
plays the briefing; there the test damages the leader to 60% and spends two charge segments.
It then clears every room by destroying the wave. In rooms 1–6 it holds the move-up action to
fly into the exit beacon from just below it, on a lane every layout keeps clear. In each room it
checks the run and room numbers, the skipped briefing, the fade, the carried hull and damage
stage, the refilled charge, the first wave entering at the canyon edges, and the cover layout.
Room 7 must break between waves, spawn the second wave, then end in "Canyons clear" with Title
and Quit. Title then starts run 2 at room 1 with full hull. Link lost in room 2 restarts at
room 1 as run 3, and the count of rooms cleared keeps rising across runs. A loss in the same
tick as the last kill still ends in Link lost, with no beacon.

On 2026-12-18, Godot import and all eight headless suites passed (237 room checks). The
graphical run also passed and captured the [beacon](out/d27/beacon.png),
[Canyons clear](out/d27/canyons-clear.png) and [Link lost](out/d27/link-lost.png):

```powershell
& $downlinkGodot --path . --script res://tests/room_test.gd -- (Join-Path $PWD 'out/d27')
```

The finale's frame time was not measured in D27. Room 6 has five fighters and room 7's second
wave has four, while D26 measured 15.89 ms p99 with three smoking fighters. D34 measures it.

## D28 route choice and rewards

Before the title, the room test applies each upgrade in `data/rewards.json` alone to a fresh
leader and checks that only its stat changes, by its factor. The run seeds `RunState.rng` (28).
Rooms 1–3 must light one plain beacon at the `rooms.json` spot. Rooms 4–6 must light two
labelled beacons, Upgrade and Repair, at the `route_spots`, and unlock `route_choice`. Room 4
takes Upgrade: the room pauses on a panel of three different upgrades with focus on the first,
and a click picks Hull plating, whose added hull leaves with the leader. Room 5 brings the hull
to 30% and takes Repair, which restores 40% of max hull and the damage stage. Room 6 takes
Upgrade and picks with key 2. Every later room must show the leader's stats with the run's
upgrades, and run 2 must start with none.

On 2026-12-19, Godot import and all eight headless suites passed (263 room checks). The
graphical run also passed and captured the [two routes](out/d28/routes.png) and the
[upgrade panel](out/d28/upgrade-panel-room6.png):

```powershell
& $downlinkGodot --path . --script res://tests/room_test.gd -- (Join-Path $PWD 'out/d28')
```

## D30 new enemies

The enemy test checks each stand-in (turret, interceptor, gunship): a hostile hull from its
loadout, a visual 0.95×, 0.85× and 1.6× the fighter's (within 0.12), the data hitbox radius, and
the 85% and 70% stage multipliers. The interceptor's chase speed must beat the leader's top speed,
and the gunship must be slower than a fighter with at least three times its hull. With rocks
solid, a turret behind `NorthCover` must see nothing and fire nothing for 2 s. Once the leader is
in the open, it must wait out its lock time and then fire at the leader. An interceptor must reach
attack range at least 8% sooner against a crippled leader than an intact one. It must chase,
burst three needles, break away and chase again. A gunship volley must be five bolts across 64°
centred on the leader, and the next volley must be turned by half a gap. The room data must debut
the turret alone in room 3, the interceptor alone in room 5 and the gunship as the only new kind
in room 7. Each must mix with other kinds later, and every turret wave must give one spot per
turret. The room test checks that turrets stand at their spots and the other ships enter at the
edges.

On 2026-12-19, Godot import and all eight headless suites passed. The
[stand-in capture](out/d30/stand-ins-1920x1080.png) comes from `out/d30/capture.gd`:

```powershell
& $downlinkGodot --path . --script res://out/d30/capture.gd -- (Join-Path $PWD 'out/d30')
```

The finale's frame time was not measured in D30; D34 measures it with the final models.

## D31 Ines's run lines

The dialogue test loads each run line file in `data/dialogue/` (route choice, autocannon, turret,
interceptor, gunship, Canyons clear): one or two lines by Ines, each fitting the box. It then
opens rooms as if reached through a beacon. Room 3 must open the turret line, which pauses the room
and does not play again when room 3 reopens. Room 5 with the autocannon must play the swap line and
the interceptor line as one dialogue. Room 4 must stay silent until its clear lights two beacons,
then play the route choice line. Room 7 must play the gunship line, stay silent at its second wave,
and play the Canyons clear line before the end screen. The room test skips each line as it opens
and checks the room each was first heard in: turret 3, route choice 4, interceptor 5, gunship and
Canyons clear 7, one dialogue each and none again in runs 2 and 3.

On 2026-12-19, Godot import and all eight headless suites passed (room 284 checks).

## D34 installed Canyons art

The approved 48-file manifest matched the main project after Godot import. All eight headless
suites passed on the installed project, including the D31 dialogue and room checks. The capture
harness saved the [enemy lineup](out/d34/installed/enemy-lineup.png),
[route beacons](out/d34/installed/beacons.png), [autocannon firing](out/d34/installed/autocannon.png),
and [impact](out/d34/installed/autocannon-impact.png). The tracer fired through the normal ability
entry point and created the impact sprite on collision.

On Intel UHD 620 at 1920 × 1080 with a 640 × 360 internal viewport, the main project passed the
16.7 ms p99 target on 2026-12-19. Both passes warmed up for 300 frames and measured 1,800 frames
with the frame cap and VSync disabled. The benchmark dismissed D31 arrival dialogue before timing,
then measured active enemies and autocannon fire at 30% hull.

| Encounter | Pass 1 p99 | Pass 2 p99 |
|---|---:|---:|
| [Room 6, five enemies](out/d34/installed/room-6-wave-1.png) | 12.57 ms | 11.87 ms |
| [Room 7, second wave](out/d34/installed/room-7-wave-2.png) | 16.08 ms | 13.94 ms |

[Raw timings](out/d34/installed/frame-times.csv) · [Benchmark log](out/d34/installed/benchmark.log) ·
[Installed manifest](out/d34/installed/files.txt)

## D35 Canyons Windows playtest

On 2026-12-19, Godot 4.6.3 imported the project and all eight headless suites
passed, including 284 checks in the room suite. The standalone
[Windows x64 build](out/d35/release/Downlink.exe) opened at 1280 × 720 and closed
with exit code 0 from a fresh folder containing only the executable. The same
executable rendered the [title screen](out/d35/clean-title.png) during a separate
capture run. SHA-256 `ffb8f65b58160bb4f568f5dceb5bcc34162f80e5f85d9191029fb03d42963caa`.

A separate Windows release export of the same game content used the
[benchmark autoload](out/d35/benchmark.gd). It measured active combat with all
ships held at 30% hull, the leader moving, dashing and firing the autocannon,
and enemies firing. The Intel UHD 620 rendered at 1920 × 1080 with a 640 × 360
internal viewport. Each pass sampled 1,800 frames after 300 warm-up frames with
VSync and the frame cap disabled. The playtest executable ships without the
benchmark autoload.

| Encounter | First run p99 | Repeat p99 |
|---|---:|---:|
| [Room 6, five enemies](out/d35/room-6-wave-1.png) | 16.82 ms / 12.46 ms | 12.78 ms / 13.23 ms |
| [Room 7, second wave](out/d35/room-7-wave-2.png) | 13.44 ms / 13.82 ms | 12.52 ms / 11.74 ms |

The finale met the 16.7 ms p99 target on all four passes. Room 6 exceeded it
by 0.12 ms on the first pass, and all three later room 6 passes were within
budget. See the [first run log](out/d35/benchmark.log) and
[timings](out/d35/frame-times.csv), and the [repeat log](out/d35/repeat/benchmark.log)
and [timings](out/d35/repeat/frame-times.csv).

The full-run player approval is pending. Play through room 7, try the routes
from room 4, and start a second run in the same session to try the New weapon route.

## D38 Salvage

On 2026-12-19, Godot 4.6.3 imported the project and all eight headless suites passed. The room
test (about 330 checks) now proves each kind's kill value (fighter 3, turret 4, interceptor 4,
gunship 15, written out in the test so a change to `data/enemies.json` fails it), that a full run
pays 124 Salvage from 29 kills, that the Salvage route adds 25 to the total and the run with no kill,
that Salvage and the kept total survive Link lost and a new run while the run tally resets, and that
the HUD counter shows the total and the "+n" just gained. The test fixes the route pool (Upgrade and
Repair in run 1, Salvage and Repair in run 2) so each beacon is known, and run 2 now plays to room 5.
A windowed run at 1280 × 800 passed and saved the captures in `out/d38/`, including the
[Salvage route](out/d38/salvage-route.png). The frame time was not measured: the counter is a few
draw calls on the existing HUD.

## D39 Save file and title

On 2026-12-19, Godot 4.6.3 imported the project and all nine headless suites passed (the new
`save_test.gd` plus the eight earlier ones). The save test proves a round trip of every field (run
count, rooms cleared, unlocks, heard lines, Salvage, Fabricator ranks, the run flag), that five kinds
of unreadable file (garbage, not an object, a newer version, a missing field, a wrong type) are kept
as `.bak` with their bytes and a fresh save then starts, that nothing is written until the title
turns saving on, that a run left in progress loads as a link drop with its Salvage, rooms and run
count kept (and counts once), that ending a run clears the flag, that New game erases the save, and
the title's buttons: New game alone with no save, Continue plus New game with one, the confirmation
(Cancel keeps the save, Erase starts over) and the first-focus rules. Tests write to
`user://save_test.json`, `user://room_test_save.json` and `user://smoke_test_save.json`, never
`user://save.json`. The room and smoke tests now press New game, not Play. A windowed run at 1280 × 720
captured [the title with a save](out/d39/title_continue.png) and
[the confirmation](out/d39/title_confirm.png); both fit their panel. The frame time was not measured:
the title only gained buttons.

## D40 Base greybox and run flow

On 2026-12-19, Godot 4.6.3 imported the project and all ten headless suites passed (the new
`base_test.gd` plus the nine earlier ones). The base test proves `data/base.json`'s layout (every
footprint and zone fits the shelf, no zone overlaps another or any footprint, the arrival spot and the
rocks are clear of every zone), that the Fabricator is sealed before the first arrival and open after it
(the Launch pad is always open, the other three stay sealed), the arrival (saved, run over, no enemies,
full hull, drone at the arrival spot, shutters glowing on open buildings only), the weapons lock (a request
does nothing, a held click spends no charge, the HUD reports `weapons_locked()` with no ready notch, the
Salvage counter and the dash stay), the name tags (the name when open, SEALED when not, hidden when far),
the zone signals (an open building announces entry and exit, a sealed one announces nothing), the pad (the
ring fills while hovering, flying off cancels it, a full ring launches after about 1.5 s into room 1 of run 2
with the opening briefing as the only pause) and Continue (to the base after a mid-run quit, counted as a
link drop; to run 1 when no run has begun). The room test now ends each run with the report and Return to
base, then launches from the pad. A windowed run at 1280 × 720 saved the
[arrival](out/d40/base-arrival.png), the [Fabricator tag](out/d40/base-fabricator.png), the
[pad ring](out/d40/base-pad-ring.png) and the [Canyons clear](out/d40/room/canyons-clear.png) and
[Link lost](out/d40/room/link-lost.png) reports. The 1080p frame time at the base was not measured (five
boxes, a disc and some labels): D44's benchmark covers it.

## D41 Pause menu

On 2026-12-19, Godot 4.6.3 imported the project and all ten headless suites passed. The room test proves
that Esc pauses a running room behind the menu (Resume, Abandon run, Quit to title, Resume focused, the
panel inside the canvas), that the leader and the enemies stand still while it is open, that a second
open is refused, that Esc and Resume both let the room run again, that Esc during a dialogue skips it
without pausing, that Esc at the Upgrade panel and over an end screen does not stack a menu on them, that
Abandon run opens the Link lost report with the run counted and over, the Salvage and the run's kill kept
and the save written, and that Quit to title saves the run still in progress (with the Salvage from the
room's kill), opens the title, and that Continue then lands at the base as a link drop. The base test
proves the base's menu offers only Resume and Quit to title, holds the drone still, and that Quit to
title saves the base state. A windowed run at 1280 × 720 saved the [menu in a run](out/d41/pause-menu.png).
Frame time was not measured: the menu draws only while it is open.

## D42 Fabricator

On 2026-12-19, Godot 4.6.3 imported the project and all eleven headless suites passed on the tree with
D44 installed (the new `fabricator_test.gd`, 84 checks; `base_test.gd`, 213; room, 422). The Fabricator test
proves the data (four tracks, three ranks, costs 30, 60 and 100, 760 in all), buying (refusal at 0, 29, 59
and 99 Salvage, the exact cost spent, MAX after rank 3 with Salvage to spare, an unknown track refused,
every purchase saved, the run's recovered Salvage untouched by a spend), each track's effect on a freshly
built leader (hull +10, 20 and 30%; charge refill time −8, −16 and −24%; dash cooldown −10, −20 and −30%;
Field repair changes no stat), stacking with run boosts (hull ×1.2 × 1.2, dash ×0.9 × 0.7), Field repair in
real rooms (40 carried hull becomes 50 with rank 2, 95 stops at 100, none without a rank), ranks surviving
a save and load and applying to the next leader, and the panel at the base (it opens in the zone and
pauses the base, the drone is held still, Buy is greyed at 29 Salvage and Close takes the focus, Esc closes
it without opening the pause menu, the drone is nudged out of the zone, Buy by click and by the keys 1
and 3, the HUD counter drops with no "+n", MAX with all pips lit, the panel fits the canvas, and Esc then
opens the pause menu). The base test now closes the panel before it moves the drone out of the zone. A
windowed run at 1280 × 720 saved [the panel](out/d42/fabricator-panel.png). Frame time was not measured:
the panel draws only while open, with the base paused behind it. [Record](out/d42/D42.md).

## D43 Ines at the base

On 2026-12-19, Godot 4.6.3 imported the project and all eleven headless suites passed. `base_test.gd` now
proves that all ten new dialogue files load and validate, that both arrival versions have two or three
lines that name Salvage and the Fabricator, that the opening says nothing about Salvage, that the
launch pool has five one-line files and the pick never repeats the last line (300 picks reach all five;
a roll chooses among the other four), that the arrival version follows the run (Canyons clear heard, or
a link drop), that the first arrival plays its lines once the fade ends and is marked heard, that a
later arrival plays nothing, that the first Fabricator zone entry plays its line before the panel, that
Esc skips that line and then the panel opens without the pause menu, that the next entry opens the panel
at once, that the first launch plays the opening, and that four later launches each play one short
line that differs from the one before and is not marked heard. `room_test.gd` proves the opening is
marked heard in run 1 and skips the base lines before launching. The other base suites pre-mark the base
lines as heard, since an arrival line pauses the base. Frame time was not measured: the box draws only
while a line plays.

## D45 Phase 5 Windows playtest

Godot 4.6.3 imported the snapshot and all eleven headless suites passed. The base and room
suites emitted an ObjectDB cleanup warning at shutdown after passing. The packaged
[Windows x64 game](out/d45/release/Downlink.exe) started and exited from a directory containing
only the executable. It uses a dedicated Phase 5 playtest save directory. A separate export
confirmed [New game on the fresh title](out/d45/clean-title.png) and
[run one's opening briefing](out/d45/clean-opening.png). The review executable's SHA-256
is `609bbcef8e78071919e1f70d193519307aa151c5cc93c559ba70b6d3225ed208`.

Two 1,800-frame passes per scene used 1920 × 1080 output and a 640 × 360 scene feed on
Intel UHD 620 with VSync and the frame cap disabled. The combat passes held ships at 30% hull
while the leader flew, dashed and fired the autocannon and the enemies returned fire. The older
D35 build was minimized during measurement and restored afterward.

| Scene | Pass 1 p99 | Pass 2 p99 |
| --- | ---: | ---: |
| [Surface base](out/d45/base.png) | 10.93 ms | 8.89 ms |
| [Fabricator open](out/d45/fabricator.png) | 11.74 ms | 11.22 ms |
| [Room 6, five enemies](out/d45/room-6-wave-1.png) | 9.92 ms | 10.66 ms |
| [Room 7, second wave](out/d45/room-7-wave-2.png) | 14.29 ms | 12.24 ms |

All eight passes met the 16.7 ms p99 target.
[Benchmark](out/d45/benchmark.gd) · [Log](out/d45/benchmark.log) ·
[Raw timings](out/d45/frame-times.csv) · [Playtest checklist](out/d45/Playtest.md).
Player sign-off and [D43 text approval](out/d45/Ines.md) are pending.

## D49 debug panel and larger arenas

The eleven headless suites passed. The room and base tests verify fivefold collision area, the
camera's original zoom, the F9 panel, the disabled enemy action at the base, and the finale debug
clear through both waves with normal kills, Salvage and completion. A windowed pass flew to the
expanded boundary. The 1,800-frame sample of room 7's second wave measured 10.83 ms p99 at
1920 × 1080 with a 640 × 360 scene feed on Intel UHD 620.

The [Windows playtest](out/d49/release/Downlink.exe) started and exited from its standalone folder.
The startup check used an isolated copy of the `Downlink Phase 5 Playtest` save profile.
[Debug panel capture](out/d49/debug-panel.png) · [Expanded boundary](out/d49/expanded-edge.png) ·
[Graphical check log](out/d49/graphical-check.log).

## Base spacing and faster flight playtest

The flight, combat, effects, room, base and Fabricator suites passed. In a windowed run, the player
ship reached 15 m/s at the base. The Fabricator panel stayed closed on approach and opened as the
drone entered its 1.05 m door zone.
[Base arrival](out/base-spacing/arrival.png) · [Fabricator panel](out/base-spacing/fabricator-panel.png) ·
[Graphical check log](out/base-spacing/graphical-check.log).

## D50–D54 solo-loop playtest

Godot import, Windows x64 export and standalone startup passed. The build uses a separate
`Downlink Solo Loop Playtest` save profile. SHA-256 of `out/solo-loop/release/Downlink.exe` is
`9F06D1C45A0B9D639BDDD0559B3EB6C725BBC42452BC7A66D633E10027CB638F`.

Ten of eleven headless suites passed. The enemy suite fails its interceptor speed assertion.
It compares the existing 9 m/s chase speed against the existing 15 m/s leader cruise speed.
Those values predate the solo-loop changes. All other checks in the enemy suite passed.

The windowed room suite passed through the full run, both reports and return to base. It
checked fixed beacon placement and flew through the beacons to advance. The preview fit at
1280 × 800 and 1920 × 1080 and gave the same three upgrades as the selection panel. A beacon
lighting up under the leader left the choice open. The windowed Fabricator suite also passed.

At 1920 × 1080 with a 640 × 360 world feed on Intel UHD 620, the active room 7 second wave
measured 22.47 and 18.91 ms p99 in two 1,800-frame passes with hull held full for each ship.
Holding all ships at crippled hull with continuous smoke raised p99 to 37.55 and 29.12 ms.
Both workloads are above the 16.7 ms target. The pilot and all four enemies stayed active and
fired across the samples. [Full-hull timings](out/solo-loop/benchmark-normal/frame-times.csv) ·
[Crippled-hull timings](out/solo-loop/benchmark/frame-times.csv).

A comparison run used the same full-hull driver and the D49 snapshot with the pre-existing
15 m/s flight and dash effects changes applied. It measured 29.60 and 31.95 ms p99 in the
same wave. That snapshot also missed the target under this active workload. The earlier D49
result above used a different windowed check. [Comparison timings](out/solo-loop/baseline/benchmark-normal/frame-times.csv).

[Windows playtest](out/solo-loop/Playtest.md) · [Room 3 approach estimates](out/solo-loop/baseline/Timing.md) ·
[1280 × 800 preview](out/solo-loop/windows-review/route-preview-1280x800.png) ·
[1920 × 1080 preview](out/solo-loop/windows-review/route-preview-1920x1080.png) ·
[Run report](out/solo-loop/windows-review/canyons-clear.png) · [Headless suite logs](out/solo-loop/suites/) ·
[Windowed room log](out/solo-loop/room-window-final.log).

## D46–D48 Canyons finale candidate

D46 used the current solo-loop worktree, including the 15 m/s leader. The interceptor test now
asserts that an intact interceptor gains only on a crippled leader at cruise speed. The dialogue
test fixture skips projectiles while clearing enemies. Baseline import and eleven headless suites
passed after a serial rerun of an input check. Active wave-two baseline p99 was 17.68 and 16.79 ms.
[Baseline captures and raw timings](out/finale-review/v2/baseline/Timing.md).

The isolated v2 candidate passed Godot import, the eleven headless suites and a windowed run
through the finale, both reports, the base and another launch. Enemy tests verify both volley
patterns, exact bolt headings and endpoints, cover, pause and resume, target loss, death, and dash
invulnerability. FX tests verify that wreck smoke stops and is freed while the wreck remains.
Standalone Windows startup passed with a clean `Downlink Finale Playtest v2` save profile.

The first active candidate samples overlapped two busy Blender jobs. The follow-up with those
jobs idle measured 16.47 and 22.91 ms p99, so the candidate still missed the two-pass gate. In
four short profile samples, temporarily suppressing the bolt tails lowered the world viewport’s
CPU render p99 from 8.16–8.51 ms to 5.81–6.02 ms. The candidate now uses six particles per bolt
tail instead of ten, with its original size, color and lifetime. The separate damaged-ship
smoke is kept. [Profile data](out/finale-review/v2/candidate/profile/render-cost.csv).

After the trail tuning, two 1,800-frame passes at 1920 × 1080 with the 640 × 360 world feed
measured **16.42 and 14.25 ms p99**, both within the 16.7 ms target. The pilot and all four
enemies stayed live and fired. The separate sustained crippled-smoke diagnostic measured
27.69 and 32.31 ms p99. [Active timings](out/finale-review/v2/candidate/benchmark-tuned/active/frame-times.csv) ·
[Smoke stress timings](out/finale-review/v2/candidate/benchmark-tuned/stress/frame-times.csv).

Godot import, all eleven headless suites and clean standalone startup were rerun after the trail
tuning. All passed. [Final suite summary](out/finale-review/v2/candidate/suite-summary-tuned.txt) ·
[Final export SHA-256](out/finale-review/v2/candidate/release-sha256.txt).

[Windows playtest](out/finale-review/v2/Playtest.md) · [Finale clip](out/finale-review/v2/candidate/captures/gunship-volley.mp4) ·
[Candidate manifest](out/finale-review/v2/candidate/manifest.txt) ·
[Windowed room log](out/finale-review/v2/candidate/run-review.log).

## D48 installed Canyons finale

The user approved the combined solo loop and finale on 2026-12-22. All ten v2 manifest files
were installed on local `v3` at `d98c3371` and matched the approved hashes. Godot import and
all eleven headless suites passed. The installed windowed playthrough passed through the fixed
exits, route preview and Upgrade choice, both finale waves, and the next Launch pad departure.

Two 1,800-frame passes of the active second wave measured **15.54 and 14.19 ms p99** at
1920 × 1080 with a 640 × 360 world feed on Intel UHD 620. Both met the 16.7 ms target. The pilot
and all four enemies remained active across the samples.

[Verified hashes](out/finale-review/v2/installed/manifest-verified.txt) ·
[Headless suite summary](out/finale-review/v2/installed/suite-summary.txt) ·
[Windowed playthrough log](out/finale-review/v2/installed/windowed.log) ·
[Raw frame times](out/finale-review/v2/installed/benchmark/frame-times.csv).
