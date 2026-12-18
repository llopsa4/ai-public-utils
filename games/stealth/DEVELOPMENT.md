# Development

Red Earth uses Godot 4.6.3, the Compatibility renderer and GDScript. Development and exports
target Windows x64. Open `project.godot` in the standard (non-Mono) Godot editor.

Run these commands from `games/stealth/`. The first line resolves the standard WinGet installation.
For a manual installation, set `$redEarthGodot` to the full path of
`Godot_v4.6.3-stable_win64_console.exe`.

```powershell
$redEarthGodot = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.6.3-stable_win64_console.exe'
& $redEarthGodot --headless --editor --path . --import
& $redEarthGodot --path .
& $redEarthGodot --headless --path . --export-release "Windows Desktop"
```

## Characters (S4)

`art/source/build_characters.py` builds `art/models/khai.glb` and `art/models/guerrilla.glb` in
Blender 5.1. It uses the CC0 Quaternius sources in `art/quaternius/`, and both folders are hidden
from Godot by `.gdignore`. `art/source/contact_sheet.py` renders every clip to
`out/comparison/s4-<name>-clips.png`. Run these from `games/stealth/`, then import:

```powershell
blender -b --factory-startup --python-exit-code 1 --python art/source/build_characters.py -- khai guerrilla
blender -b --factory-startup --python-exit-code 1 --python art/source/contact_sheet.py -- khai guerrilla
& $redEarthGodot --headless --editor --path . --import
```

To watch every clip move on both models, open the clip viewer: `& $redEarthGodot --path .
res://src/tools/clip_viewer.tscn`. Use ←/→ to change clip, Space to pause, ↑/↓ for speed and
Q/E to turn the models. With T on (the default), moving clips travel across the ground at their
natural speed.

The build prints each moving clip's natural ground speed (`SPEED`). If a clip changes, copy the new
value into `data/characters.json` (`natural_speed`). `src/player/character_view.gd` shows a model
and plays its clips at the rate that keeps the feet planted. `src/player/khai_view.gd` picks Khai's
clip from his movement state. `src/guards/guard_view.gd` picks a guard's clip from his state and speed.

Guard types (S6) live in `src/guards/`. `guard_type.gd` extends the S5 guard with a type's profile,
model and data route; `guerrilla.gd` and `tunnel_sentry.gd` name their type. Types, routes and the
sentry's lamp and gong are tuned in `data/guards.json`. A level gives a guard a `route_id` from
that file instead of an inline route.

Install the matching 4.6.3 export templates through Godot's **Editor → Manage Export Templates**.
The preset produces a standalone `out/Red Earth.exe` with the game data embedded. Godot's import
cache and local exports are ignored by Git.

The startup scene lives in `src/main.tscn`. See [Testing](TESTING.md) for verification and
[art provenance](art/PROVENANCE.md) for recording outside assets.

## HUD and sensor (S7)

`src/hud/` holds the HUD. `data/sensor.json` holds every number and colour: the sensor's range,
speed threshold, sweep interval and fade time, the scope and health bar sizes, and the shared plate
style. `seismic_sensor.gd` is the sensor's logic (no scene needed), `sensor_scope.gd` draws it,
`health_bar.gd` draws the bar, and `hud_style.gd` gives the alert panel and health bar the same
plate. `vitals.gd` is Khai's health: a node under Khai that joins the `vitals` group. Damage, rations
and death (S11) call `damage()` and `heal()` on it and listen for `died`. The scope and bar are
children of `src/main.tscn`, beside `AlertHud`, and find the director and vitals through groups.

## Equipment and bodies (S8)

`data/weapons.json` holds every number: the items and their order, ammunition (-1 is unlimited),
ranges, noise radii, the takedown reach and angle, and the body rules (wake time, dart delay,
search time, drag speed). `src/weapons/equipment.gd` is a node under Khai (group `equipment`):
it cycles items, aims at the ground under the cursor while aim is held, and uses the item with
`use_at(point)`. The interaction (`interact()`) takes a guard down from behind (knockout), starts
dragging a body, or drops it. `stone.gd` and `charge.gd` are the thrown stone and the planted
charge (group `charges`, `detonate()`), and `equipment_panel.gd` is the HUD plate in
`src/main.tscn`.

`src/player/takedown.gd` and `src/player/drag.gd` hold the takedown and drag rules. Guards gain
`knock_out()`, `kill()`, `hit_by_dart()` and `wake()` in `src/stealth/guard.gd`. A level needs
three more nodes: `src/stealth/bodies.gd` (found bodies), `src/story/kill_record.gd` (group
`kill_record`, with `snapshot()` and `restore()` for checkpoints) and hiding spots. Any node in
the `hiding_spots` group with a `contains(point)` method is a hiding spot;
`src/stealth/bodies_hiding_spot.gd` is a round one for hand-placed spots.

## Radio calls (S14)

`data/dialogue/slice.json` holds the dialogue (DESIGN §16): `settings` (typing speed, panel size,
dimming, shade), `speakers` (id → on-screen name, portrait set and side) and `calls` (id →
frequency and lines of `speaker`, `emotion`, `text`). A line's portrait is
`art/portraits/<portrait>_<emotion>.png`. `src/comms/dialogue_data.gd` reads it and `problems()`
lists unknown speakers, missing portraits and empty text. `src/comms/radio_call.gd` is the screen,
a `CanvasLayer` that joins the group `radio_call`: `start(id, from_line)` pauses the game and
`finished(call_id, skipped)` fires when the call ends and the game resumes (a pause that was
already on stays on). `progress()` gives the call and line to save, and `played_calls()` and
`restore_played()` carry which calls are done. `RadioCall.ensure(tree)` finds the screen or adds
one beside the main scene, so `src/main.tscn` needs no change. `src/comms/call_trigger.gd` is a
`Node3D` a level places where a call should start: it fires once when Khai (the stealth director's
`target`) comes within `radius`, and not at all if the call has already played.

## Jungle camp and tunnel (S10)

Choose **Play slice** on the title screen. **Start** still opens the greybox. At either shaft,
use Space or controller A while standing or crouching to travel to the other end.

`data/levels/slice.json` holds the tunnel footprints, shaft endpoints and named locations.
`src/levels/slice.tscn` loads the Blender geometry and its collisions. The level script creates
`Locations/CP0`–`CP2`, `R1`–`R3`, `PlantPoint`, `End` and the body-hiding volumes.

```powershell
blender -b --factory-startup --python-exit-code 1 --python art/source/build_slice.py
& $redEarthGodot --headless --editor --path . --import
```

## Slice mission (S11)

`src/game/slice_mission.gd` runs the objective, ration pickups, guard-hit damage and the ending.
At the rice sacks, Space or A starts the three-second plant while Khai is standing or crouching.
The mission provides that charge. Once planted, the far shaft opens and there is no escape timer.

The title offers **Continue** when Godot's `user://slice-checkpoint.cfg` contains a valid save.
The game writes it only at CP0, CP1 and CP2. Beginning a new slice replaces the previous save at
CP0. Death restarts at full health with the checkpoint's objective, kill record, downed guards,
ammunition, ration state and played calls. The last checkpoint stays available after completion.

## Controller play (S17–S18)

Use the left stick to move, L1 to quiet-walk, X to cycle stance and Y to toggle first person.
In third person, the right stick turns the camera. Hold L2 to aim from Khai's facing, then point
the stick to set the aim direction. Centering the stick keeps that direction until L2 is released.
In first person, the right stick looks around. R2 uses the selected item.

A performs the prompted action. D-pad left and right cycle items, up toggles the sensor and down
toggles the flashlight. Menu pauses. The D-pad and left stick navigate menus, A confirms, and B
backs out. In radio calls, A finishes or advances the line, and B or Menu skips the call.
