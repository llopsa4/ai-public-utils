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

The build prints each moving clip's natural ground speed (`SPEED`). If a clip changes, copy the new
value into `data/characters.json` (`natural_speed`). `src/player/character_view.gd` shows a model
and plays its clips at the rate that keeps the feet planted. `src/player/khai_view.gd` picks Khai's
clip from his movement state. The guards (S6) can reuse `character_view.gd` with `guerrilla.glb`.

Install the matching 4.6.3 export templates through Godot's **Editor → Manage Export Templates**.
The preset produces a standalone `out/Red Earth.exe` with the game data embedded. Godot's import
cache and local exports are ignored by Git.

The startup scene lives in `src/main.tscn`. See [Testing](TESTING.md) for verification and
[art provenance](art/PROVENANCE.md) for recording outside assets.
