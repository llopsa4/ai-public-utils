# Development

Downlink uses standard Godot 4.6.3, the Compatibility renderer and GDScript. Development and
exports target Windows x64. Open `project.godot` in the standard (non-Mono) Godot editor.

Run these commands from `games/downlink/`. For a manual Godot installation, set
`$downlinkGodot` to the full path of `Godot_v4.6.3-stable_win64_console.exe`.

```powershell
$downlinkGodot = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.6.3-stable_win64_console.exe'
& $downlinkGodot --headless --editor --path . --import
& $downlinkGodot --path .
& $downlinkGodot --headless --path . --export-release "Windows Desktop"
```

Install the matching 4.6.3 export templates through **Editor → Manage Export Templates**. The
preset embeds the game data in `out/Downlink.exe`. Git ignores local builds and Godot's import
cache.

The startup scene is `src/game/title.tscn`. New game opens `src/game/mission.tscn`, which
extends the canyon scene in `src/main.tscn` with the room flow (`src/game/room_flow.gd`).
Each room of a run reloads the mission scene. A run's end opens the base, `src/base/base.tscn`
(also an extension of `src/main.tscn`, with `src/base/base_flow.gd`, the building stand-ins in
`src/base/building.gd` and the layout in `data/base.json`), whose Launch pad starts the next run;
Continue on the title lands there once a run has ended. The `RunState` autoload (`src/game/run_state.gd`)
keeps the run and session state across reloads and fades between rooms. The pause menu (`src/game/pause_menu.tscn`, Esc through the `pause` action) is a child of both the
mission and the base scene; each flow gives it a gate (`can_pause()`) and, in a run, handles Abandon run. The rooms, waves, cover
layouts and beacon spot are in `data/rooms.json`. The Fabricator (`src/base/fabricator_panel.tscn`, a child of the
base scene that `BaseFlow` opens when the drone enters its zone) buys permanent ranks from `data/fabricator.json`
through `RunState.buy_rank()`; `RunState.apply_upgrades()` applies them to each room's leader and `RoomFlow`
adds Field repair at each room start. `tests/fabricator_test.gd` covers it (windowed, pass an absolute
directory after `--` to save the panel capture).
See [Testing](TESTING.md) for verification and [art provenance](art/PROVENANCE.md) for the asset record.
