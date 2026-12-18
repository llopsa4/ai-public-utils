# Testing

From `games/stealth/`, use the standard Godot 4.6.3 console executable as described in
[Development](DEVELOPMENT.md).

```powershell
& $redEarthGodot --headless --editor --path . --import
& $redEarthGodot --headless --path . --script res://tests/smoke_test.gd
& $redEarthGodot --headless --path . --script res://tests/render_test.gd
& $redEarthGodot --headless --path . --script res://tests/player_test.gd
& $redEarthGodot --headless --path . --script res://tests/character_test.gd
& $redEarthGodot --headless --path . --script res://tests/detection_test.gd
& $redEarthGodot --headless --path . --script res://tests/sensor_test.gd
& $redEarthGodot --headless --path . --script res://tests/greybox_menu_test.gd
& $redEarthGodot --headless --path . --script res://tests/guards_test.gd
& $redEarthGodot --headless --path . --script res://tests/weapons_test.gd
& $redEarthGodot --headless --path . --script res://tests/bodies_test.gd
& $redEarthGodot --headless --path . --script res://tests/comms_test.gd
& $redEarthGodot --headless --path . --fixed-fps 120 --script res://tests/slice_geometry_test.gd
& $redEarthGodot --headless --path . --fixed-fps 120 --script res://tests/slice_test.gd
& $redEarthGodot --headless --path . --export-release "Windows Desktop"
```

The smoke test loads the configured main scene and checks that it activates a 3D camera. On success
it prints `Red Earth smoke test passed.` and exits with code 0. After exporting, launch
`out/Red Earth.exe` and check for a window titled **Red Earth**. In builds with the controller
menu, choose Start to enter the greybox.

On the 1920×1080 display, run the graphical render test with a capture path:

```powershell
& $redEarthGodot --path . --script res://tests/render_test.gd -- (Join-Path $env:TEMP 'red-earth-greybox.png')
```

It uses fullscreen with VSync and the frame cap disabled. After a 300-frame warmup, it reports
frame times across 1,800 frames and saves a 1080p PNG. It checks that fog and the blob shadow each
change the rendered image and that p99 stays at or below 16.7 ms.

## S1 results

On 2026-12-10, the import, headless smoke test and Windows release export passed. The exported
game opened a native Windows window using OpenGL Compatibility on the Intel UHD 620 and exited
cleanly. A frame captured from the export showed the grey scene.

## S2 results

On 2026-12-10, Godot import and both headless tests passed. The fullscreen greybox measured
5.09 ms median and 12.17 ms p99 on the Intel UHD 620. The 1080p capture showed crisp edges, jungle
haze and a blob shadow. A temporary Windows release export packed the fog data and started cleanly.

With the revised camera behind Khai's stand-in, the 1080p run measured 4.03 ms median and
7.36 ms p99. Import, both headless tests and Windows release startup passed again.

## S3 results

`tests/player_test.gd` loads the main scene and drives Khai through the input actions. It checks
the walking and quiet-walk speeds and footstep noise for each stance, the Ctrl stance cycle (one
step per press) and the headroom rule, pressing against the back wall and sliding along it,
releasing it, the camera zones and fog switch, first person (eye height, mouse-look limits,
movement along the facing), and rebinding with save and load. It prints
`Red Earth player test passed.`. The test was checked to fail when a speed or the wall-press
threshold was changed.

On 2026-12-10, import, the smoke, render and player tests and a Windows release startup passed. The
1080p run measured 3.80 ms median and 6.68 ms p99 on the Intel UHD 620.

Not covered by tests: the real mouse feel, and how the camera swing feels in play. The user judges
those at the S3 feel gate.

## S4 results

`tests/character_test.gd` checks the following and prints `Red Earth character test passed.`:
- both models have all 14 clips, and only the movement clips loop;
- each S3 state maps to its clip (idle, run, quiet walk, crouch, crawl, wall press);
- the run plays at the rate that keeps the feet planted;
- the model moves back against the wall while pressed and returns afterwards;
- an action clip such as death overrides the state.

In headless runs Godot's dummy renderer prints one `Parameter "material" is null` error from
`material_get_instance_shader_parameters`. It is harmless and does not occur with a display.

On 2026-12-10, import, the smoke, render, player and character tests and a Windows release export
all passed. The 1080p run with Khai's model measured 4.74 ms median and 7.00 ms p99 on the
Intel UHD 620. An earlier run failed only because a key press reached the fullscreen window and
switched to first person. Keep the keyboard idle during the benchmark.

Review images in `out/comparison/`:
- `s4-bodies.png`: the body candidates;
- `s4-khai-clips.png` and `s4-guerrilla-clips.png`: every clip at 5 phases;
- `s4-ingame.png`: the benchmark capture;
- `s4-pair.png`: Khai beside a walking guerrilla.

Blender's preview shows the gear without its palette colours. The game shows them correctly.

After the first review, Khai was slimmed, the crawl was reworked in dw's style and the run
steadied. All four tests and the export passed again. The user approved the look on 2026-12-10.

## S5 results

`tests/detection_test.gd` prints `Red Earth detection test passed.` It takes about 20 seconds. It
checks the following:
- **State machine:** it drives the state machine directly with exact times. It checks the full
  cycle (patrol, alert, evasion, caution, patrol) against the timers in `data/detection.json`.
  It also checks a far sighting growing into an alert, noise checks, caution's faster
  confirmation and return, and a single call for help.
- **Physics world:** it builds a flat world with Khai and stand-in guards and checks these
  scenarios:
  - **Seen:** Khai near is an instant "!", and Khai far is a "?" that becomes an alert.
  - **Hidden behind cover:** a crouched Khai is hidden by a low wall but seen once he stands.
  - **Out of range:** Khai is unseen beyond the range, behind the guard, outside the cone, or
    crawling at 7 m. A noise beyond its radius is not heard.
  - **Heard:** a noise draws a ring that fades, and the guard goes to check it. Walking
    footsteps are heard, but quiet crawling is not.
  - **Reinforcements:** a guard within the call radius joins and runs over, and a farther one
    does not.
  - **Full cycle:** the full cycle runs back to patrol at 8× speed.
- **Greybox:** both guards register and start calm, and the cone is drawn. Khai in front of the
  sentry raises the alert, the HUD shows `ALERT`, and the screen flashes and shakes.

The test was checked to fail when the vision range was changed.

On 2026-12-10, import, the smoke, player, character and detection tests passed. The 1080p run
measured 8.23 ms median and 14.74 ms p99, then 7.04 / 12.39 ms on a second run. The same run with
the guards removed measured 7.96 / 14.21 ms. The laptop was slower that day than at S4, and the
stealth nodes add no measurable cost. Left idle at the spawn, Khai is found within the 35-second
run, and the capture shows the alert. Review images:
- `out/comparison/s5-ingame.png`: an alert, with red cones and the HUD panel;
- `out/comparison/s5-suspicious.png`: the sentry's "?" and yellow cone.

Not covered by tests: how readable the cones, rings and markers are in play, and the tuning
numbers. The user judges those by playing the greybox.

## S7 results

`tests/sensor_test.gd` prints `Red Earth sensor test passed.` It checks the following:
- **Blips:** a walking guard in range gives a blip that follows him. A still guard, a guard
  out of range and a guard moving slower than the threshold give none. A blip carries only the
  guard, a position and an age, so it cannot show facing. It fades after the guard stops or
  leaves the range.
- **Scope:** a guard ahead is at the top of the scope, one to the right is on its right, and
  turning the view turns the scope with it.
- **Health:** it starts full, damage and healing stay between zero and the maximum, lethal damage
  emits one death, and a dead Khai takes no more damage or healing. Restore refills it.
- **Greybox:** the walking patrol gives a blip and the still sentry does not. The health bar finds
  Khai's health, shrinks with damage and turns red at low health.

On 2026-12-10, import and all five headless tests passed. The 1080p run measured p99 17.77 ms on a
cold first run, then 11.22, 12.24 and 11.57 ms on three repeats (median about 7.3 ms), so the HUD
is within budget. The capture is `out/comparison/s7-hud.png`: the health bar at the top left,
the alert panel at the top right and the sensor scope at the bottom left.

## Controller checks on 2026-12-10

- **S16 automated.** Godot 4.6.3 imported the project and all seven headless suites passed.
  Injected joypad events covered stick deadzones, analog movement after rebinding, quiet walk,
  stance, wall pressing, first-person look and pitch limits. The character test returned success
  with the known headless renderer material diagnostic.
- **S17–S18 greybox coverage.** Tests cover L2 entering aim from Khai's facing, camera-relative
  direction, centering the stick and releasing L2. They also cover the sensor toggle, focus,
  start, pause, resume, return to title, quit and a trigger held across the title transition.
  Equipment and objective integration await S8 and S11. Continue, failure, completion and radio
  navigation await S11 and S14.
- **S19 Windows preview.** The standalone [Red Earth.exe](<out/s16-controller/Red Earth.exe>)
  passed its startup check. The export logged a Khai model UID warning and loaded by its resource
  path. A Windows run rendered the title, greybox, first-person view and pause at 1280×800.
  Captures are in `out/s16-review/`.
- **S19 Deck hardware pending.** Once the camp-to-tunnel slice is available, check both aim modes,
  equipment and contextual interactions, the objective, checkpoint recovery, radio and quit using
  the built-in controller. Also check readability at 1280×800, drift, suspend/resume and held inputs
  across screen changes. This session had no physical Deck connection.

## S15 greybox export rehearsal

On 2026-12-10, Godot 4.6.3 exported the greybox from the working tree on `v3` at
`fd7e851c`. The standalone executable started headless in a temporary directory with
a fresh user-data location and exited with code 0 after 120 frames. Godot warned that
Khai's model UID was invalid and used the model resource path. The slice export,
graphical startup check and 1080p slice benchmark are pending.

## S6 results

`tests/guards_test.gd` prints `Red Earth guards test passed.` It takes about 30 seconds. It checks
the following:
- **Data:** the sentry's profile is the default with a tight cone laid over it, the guerrilla uses
  the default, and routes load from `data/guards.json`.
- **Clips:** each guard state and speed picks idle, walk, run or aim.
- **Every transition, per type:** for both the guerrilla and the sentry profile, the state machine
  passes all eleven transitions the shared states allow, including evasion back to alert and
  caution to suspicious and back.
- **Guerrilla:** it walks its data route point by point, goes to check a noise, calls a nearby
  guerrilla for help, and runs the full cycle back to patrol.
- **Sentry:** he holds his post and facing while calm. He misses Khai 22° off his line, where a
  guerrilla sees him, but sees him 12 m down it. A crawling Khai is seen in the lamp's pool and
  unseen in the dark past it. On his own alert he goes to the gong and strikes it once, which
  alerts a guard beyond the call radius but inside the gong's reach and leaves one beyond it
  calm. After the full cycle he returns to his post.
- **Greybox:** the sentry and the patrol are the new types, and the patrol uses its data route.

The test was checked to fail when the sentry's cone was widened to the default.

On 2026-12-10, import and all eight headless suites passed. The detection test now ends with
`1 resources still in use at exit`, a leak warning that does not fail it.

With both guard models in the greybox, the graphical render test passed on the Intel UHD 620.
At 1920×1080 over 1,800 frames, the median was 5.94 ms and p99 was 10.91 ms, under the
16.7 ms budget. The capture is [s6-guard-models.png](out/comparison/s6-guard-models.png).

Not covered by tests: how the lamp pool and gong read in play, and the tuning numbers.

## S8 results

`tests/weapons_test.gd` prints `Red Earth weapons test passed.` It checks:
- **Data and controls:** the five items, limited darts, the 60–90 s wake range, and the new
  actions (right mouse aims, left click fires).
- **Kill record:** kills per side, the total, knockouts kept apart, and snapshot and restore.
- **Pistol:** one shot kills and counts a Viet Cong kill, uses a round and waits its interval; a
  guard 2 m away hears the suppressed shot.
- **Darts:** a darted guard turns suspicious, sleeps after the delay, counts as a knockout and not
  a kill; another dart resets his timer; an empty dart pistol does not fire.
- **Knife and takedown:** from behind, the knife kills and the interaction knocks out; neither works
  from in front or on an alerted guard; the knife finishes a knocked-out guard and that counts.
- **Stones:** the guard reacts only when the stone lands, then walks to it; throws stop at the
  maximum distance.
- **Charges:** planting uses one; the blast kills a guard beside it, counts the kill and is heard
  30 m away.
- **Sides, facing and greybox:** a US kill counts on the US side; Khai turns to the aim point; the
  greybox has the equipment, body watch, kill record, a hiding spot and the equipment panel.

`tests/bodies_test.gd` prints `Red Earth bodies test passed.` It checks the down clips; a
knocked-out guard wakes on his timer, shows "?", searches around the spot without an alert and
raises it on seeing Khai; knocking him out again resets the timer and counts him once; a downed
guard drops out of the phase, noises and calls; a found dead body raises a full alert and a call
for help, a body behind the guard is not found; a found knocked-out guard is walked to and woken
early, and both search with no alert; dragging slows Khai, blocks weapons and crawling, and the
body follows; dropping in the open does not hide it; a body dropped in a hiding spot is hidden
and never found; a knocked-out sentry does not strike his gong. The test was checked to fail when
hidden bodies were made findable.

On 2026-12-11, import and all eleven headless suites passed (the character test prints the dummy
renderer's `Parameter "material" is null`, which does not fail it). The graphical render test
measured 5.53 ms median and 9.72 ms p99 at 1080p. `out/comparison/s8-bodies.png` shows a dead
sentry, a knocked-out guerrilla and the equipment panel. The Windows preview was not rebuilt.

## S14 results

`tests/comms_test.gd` prints `Red Earth comms test passed.` It checks that the dialogue file has no
problems (speakers, portraits, text, plain ASCII) and that the rice_store call has four lines and a
frequency; a call pauses the game, will not start twice or for an unknown id, and types out over
time; Accept finishes the line and then moves on, and the last line ends the call and resumes the
game; Skip ends the call, keeps a pause that was already on and reports `skipped`; a call resumes
from a saved line; played calls save and restore; Space and Escape work as real key events; the
trigger stays quiet outside its radius, fires once inside it and does not replay a played call.
A script error in the test does not fail the process, so read its output for `SCRIPT ERROR`.

On 2026-12-11, import and the comms, smoke, controller-menu, sensor and player suites passed.
`out/comparison/s14-call.png` shows the screen over the greybox at 1280×720. The Windows preview
was not rebuilt.

The camera-turn check in `tests/player_test.gd` (`_test_camera_turn`) confirms that walking and
turning leave the camera heading alone while it still follows Khai, that the arrow keys and the
right stick turn it and it stays put after release, and that forward follows the turned camera. It
was checked to fail with the turn speed set to zero. `tests/greybox_menu_test.gd` fails about half
of its runs ("A returns to the title with Start focused") with or without this change, and
`tests/slice_geometry_test.gd` fails the same way with the old trailing camera on 2026-12-11 (Khai stops at x≈6.7 on the west camp walk), so that is the in-progress S10 level, not the camera.

## S10 results

On 2026-12-11, Blender regenerated the level and Godot imported it. All 12 headless suites
passed. The character suite still emits the known dummy-renderer material warning.
`tests/slice_geometry_test.gd` runs the three camp entrances, both main tunnel branches, the
crawl duct and both shaft interactions using Khai's movement and collision. It verifies the
standing restriction at the low tunnel, the store camera, eight registered guards, and the
radio trigger and resume. Guard movement is disabled for the traversal check.

```powershell
& $redEarthGodot --path . --script res://tests/slice_geometry_test.gd -- (Join-Path $PWD 'out/comparison/s10')
```

The benchmark ran with all eight guards active on Intel UHD 620, VSync off, at 1920×1080.
Each view warmed up for 180 frames and measured 900. p99 was 10.12 ms on the approach,
10.42 ms in the camp, 9.77 ms at the junction and 10.22 ms in the store. Captures are
`out/comparison/s10-approach.png`, `s10-camp.png`, `s10-tunnel.png` and `s10-store.png`.

The isolated Windows preview `out/s10-slice/Red Earth.exe` booted headlessly and entered
the slice through **Play slice** in its native window. It logged a resource UID fallback
for Khai's model at startup and loaded the model by path. The default preview and
published output were not rebuilt.

## S11 results

On 2026-12-11, Godot imported the project and all 13 headless suites passed. The S11 test
drives Khai from the briefing to the rice store and far exit using the movement and interaction
inputs. It checks CP0, the gate-specific CP1 respawn, damage from a guard's fire signal, death and
roll back of kills and downed guards, CP2, Continue after reloading the launcher, a ration, the
locked exit, standing or crouching to plant, checkpoint-only saves and the end summary. It
disables guard AI and the radio sequence for the scripted route. The S10 geometry and S14 comms
tests cover the radio trigger separately. The character suite still emits its existing
dummy-renderer material warning.

The separate `out/s11-slice/Red Earth.exe` export started headlessly from its own folder.
Godot used the existing path fallback for Khai's model when resolving its UID.

## S17–S18 controller integration

On 2026-12-13, all 13 headless suites passed. `tests/slice_test.gd` drives the
slice on injected controller events, including the left stick and stance changes.
The run covers R2 in both views, L2 aim retention and release, D-pad equipment and
HUD actions, takedown, drag and drop, both shafts, planting, death, checkpoint
restart and Continue. It checks focus on returning from the briefing, that A
needs a fresh press on the next screen, radio advance and skip, and trigger release
after Begin, pause and radio. The separate menu test checks quitting with A.
The weapon, movement and radio tests also exercised the desktop controls.

## S19 Windows check and Steam Deck status

The Windows graphical run of `tests/slice_test.gd` completed at 1280×800 using
injected joypad input and scripted guard state. The briefing, equipment HUD, radio
prompt and completion dialog were visible within the captured viewport.

```powershell
& $redEarthGodot --path . --fixed-fps 120 --script res://tests/slice_test.gd -- (Join-Path $PWD 'out/comparison/s19-controller')
```

Captures are `out/comparison/s19-controller-{briefing,aim,radio,complete}.png`.
The isolated [controller preview](<out/s19-controller/Red Earth.exe>) started from
its own Windows folder. The export logged the existing UID fallback for Khai's model.
Godot reported zero connected joypads. A Steam Deck launch route was unavailable, so
on-device readability, built-in controller feel and drift, and suspend/resume
remain pending.

## V2–V4 art review sample

On 2026-12-13, the isolated candidate imported successfully and all 13 headless
suites passed. The character suite still emits its existing dummy-renderer material
warning. The sample Windows executable started from its own directory. The review
contains six 1280×800 baseline and candidate comparisons.

The candidate's camp and tunnel collision triangle sets matched the baseline
exactly, including triangle orientation. The slice uses its own fog presets so
the greybox retains its established values. S15's laptop frame-time measurement
is pending V5 approval and production integration.

[Review gallery](out/visual-pass/review/index.html) · [Windows sample](<out/visual-pass/review/Red Earth Art Review.exe>)

## V6–V10 production integration

On 2026-12-16, the approved art was integrated into the main project. Godot
import and all 13 headless suites passed. The character suite still emits its
existing dummy-renderer material warning. Both production collision meshes match
the baseline triangle for triangle. The slice draws the surface or the tunnels
for the active camera zone while keeping both collision meshes active.

Final title and radio captures are in `out/s15-evidence/` at 1280×800 and
1920×1080. The standalone [Windows build](<out/s15-release/Red Earth.exe>) started
headlessly for 120 frames from a fresh folder containing only a copy of the
executable. The existing Khai-model UID fallback warning appeared and the
executable exited successfully.

### S15 laptop performance

The four 1920×1080 views ran on Intel UHD 620 with VSync off, eight guards
active, 180 warm-up frames and 900 measured frames per view. The first
production-art run measured p99 from 17.35 to 19.96 ms. Breaking dressing into
small meshes made the approach measurement worse, so that experiment was
discarded. A same-session run of the pre-upgrade build also missed the target,
at 39.91 ms on the approach and 44.40 ms in the camp.

The final production build, with surface and tunnel rendering separated,
was rerun after an idle interval. Its p99 was 56.93 ms on the approach,
51.00 ms in the camp, 165.45 ms at the junction, and 57.39 ms in the store.
The four captures are `out/s15-evidence/slice-final-*.png`. S15 remains open
until the build meets the 16.7 ms budget on a stable laptop run.
