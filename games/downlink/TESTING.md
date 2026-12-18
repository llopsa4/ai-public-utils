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
