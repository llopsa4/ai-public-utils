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

The startup scene is `src/game/title.tscn`. Play opens `src/game/mission.tscn`, which
extends the canyon scene in `src/main.tscn` with the fight's outcome and restart flow.
See [Testing](TESTING.md) for verification and [art provenance](art/PROVENANCE.md) for the asset record.
