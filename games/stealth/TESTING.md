# Testing

From `games/stealth/`, use the standard Godot 4.6.3 console executable as described in
[Development](DEVELOPMENT.md).

```powershell
& $redEarthGodot --headless --editor --path . --import
& $redEarthGodot --headless --path . --script res://tests/smoke_test.gd
& $redEarthGodot --headless --path . --script res://tests/render_test.gd
& $redEarthGodot --headless --path . --script res://tests/player_test.gd
& $redEarthGodot --headless --path . --script res://tests/character_test.gd
& $redEarthGodot --headless --path . --export-release "Windows Desktop"
```

The smoke test loads the configured main scene and checks that it activates a 3D camera. On success
it prints `Red Earth smoke test passed.` and exits with code 0. After exporting, launch
`out/Red Earth.exe` and check for a window titled **Red Earth** showing the greybox room.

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
