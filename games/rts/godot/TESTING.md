# Last Perimeter Godot testing

## LP3D3 animated horde benchmark

Open the Windows benchmark export. It starts with 500 zombies and shows frame and simulation timings after the sample. Choose **100 zombies** or **500 zombies**, or use **Rerun** to repeat the selected count. Click **Render** to cycle 100%, 75% and 67% world resolution. The HUD stays at window resolution. Use WASD to pan, the mouse wheel to zoom, F to restore the default camera and Esc to exit.

Build from `games/rts/godot` with the matching Godot Windows export templates installed. Stage the benchmark separately so the exported executable opens directly on the siege and the gameplay project still opens on Wave 1. From the source project, `godot.cmd res://scenes/horde_bench.tscn` opens the benchmark.

```powershell
$src = (Get-Location).Path
$stage = Join-Path $env:TEMP ('lp3d3-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force "$stage/art", "$stage/scenes", "$stage/scripts" | Out-Null
$project = (Get-Content project.godot -Raw).Replace('res://scenes/base.tscn', 'res://scenes/horde_bench.tscn')
Set-Content "$stage/project.godot" $project
Copy-Item export_presets.cfg $stage
Copy-Item art/zombie_bench.glb "$stage/art"
Copy-Item scenes/horde_bench.tscn "$stage/scenes"
Copy-Item "$src/scripts/horde_bench.gd", "$src/scripts/horde_view.gd",
    "$src/scripts/horde.gd", "$src/scripts/flow_field.gd" "$stage/scripts"
godot.cmd --headless --path $stage --editor --import
$build = Join-Path $env:LOCALAPPDATA 'Last Perimeter/LP3D3'
New-Item -ItemType Directory -Force $build | Out-Null
$exe = Join-Path $build 'Last Perimeter Horde Benchmark.exe'
godot.cmd --headless --path $stage --export-release "Horde benchmark" $exe
$log = Join-Path $build 'profile-100.log'
Start-Process -FilePath $exe -WorkingDirectory $build -ArgumentList (
    '--fullscreen --resolution 1920x1080 --log-file "' + $log + '" -- --profile --scale=100')
```

The automated profile alternates 100 and 500 zombies three times each with the default camera. Each seeded siege warms up for 2 seconds and samples for 9 seconds. The rendered frame interval includes presentation with VSync and the frame cap disabled. Simulation time measures each 30 Hz tick, including one shared route rebuild per sample and tower target selection. The scene keeps the population fixed, with animated approaches and contact, static cover and four towers with tracers and muzzle flashes. The world uses a single directional light and ambient light with no dynamic shadows. Keep the profile window foreground for comparable timings.

### Windows results, 2026-12-21

Godot 4.6.3 Compatibility on Intel UHD 620 with fullscreen 1920×1080 output. Each timing cell shows p50 / p95 / p99 in milliseconds. Simulation is per fixed tick.

| World scale | Zombies | Sample | Frame | Simulation |
|---|---:|---:|---:|---:|
| 100% | 100 | 1 | 7.49 / 10.20 / 11.54 | 0.41 / 1.04 / 1.38 |
| 100% | 500 | 1 | 9.21 / 10.57 / 11.74 | 1.70 / 2.62 / 5.19 |
| 100% | 100 | 2 | 7.47 / 10.38 / 11.63 | 0.52 / 0.98 / 1.22 |
| 100% | 500 | 2 | 9.26 / 10.82 / 13.17 | 1.73 / 4.05 / 5.78 |
| 100% | 100 | 3 | 7.55 / 10.39 / 11.76 | 0.51 / 0.95 / 1.33 |
| 100% | 500 | 3 | 9.20 / 10.73 / 12.68 | 1.69 / 2.71 / 5.33 |

At 500 zombies, native 1080p met the 16.7 ms p95 target in all three animated samples. The
500-zombie playtest was opened at 100% world scale.

## Placement and Wave 1 regression checks

```powershell
godot.cmd --headless --script res://tests/test_placement.gd
godot.cmd --headless --script res://tests/test_wave_one.gd
```

## LP3D5 four-wave playtest

Open `%LOCALAPPDATA%/Last Perimeter/LP3D5/Last Perimeter.exe`. Survive Wave 1, then place the
Watchtower near HQ. Claim a reward after Wave 2 and start Wave 3. During Wave 4, click **Focus fire**
or press **Q**, then click a zombie inside the blue range ring. The target gets a blue marker.
The Watchtower resumes automatic targeting if the zombie dies or leaves range. **Esc** or
right-click cancels aiming. **New run** opens fresh preparation after the Wave 4 checkpoint or defeat.

Run from the Godot project folder:

```powershell
godot.cmd --headless --script res://tests/test_rewards.gd
godot.cmd --headless --script res://tests/test_four_waves.gd
godot.cmd --script res://tests/test_four_waves.gd
```

The four-wave regression exercises a seeded run and dispatches Q and a projected mouse click
through the viewport. It checks the targeting gate, fallback, checkpoint, defeat and replay.
The rendered run passed on Intel UHD 620 with Compatibility. Pacing and difficulty await live play.
The Windows export uses a clean gameplay-only staging folder, including `data/rewards.json`
as a non-resource file. It opens at Wave 1.
