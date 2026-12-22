# Platform development

How to run, test and extend the game. Task units: [PLAN.md](PLAN.md). The Godot project exists since P2;
folders not yet created (`src/level`, `art/models`, …) describe the target.

## Tools

- **Godot 4.6.3**, Compatibility renderer, Windows x64. The scripting language is decided in P1
  ([DESIGN](DESIGN.md#open-decided-in-p1)).
- **Blender 5.1.2** for original geometry and for cleaning up and exporting Quaternius models to GLB.
  Scripts run from the command line so both agents can repeat them:
  `blender --background --factory-startup --python art/source/<script>.py`.
- **Quaternius** (CC0) characters, animations and props; **Poly Haven** (CC0) materials; **Krita** for
  painted textures.
- Godot MCP and Blender MCP support live editor inspection; the CLI commands below stay the
  repeatable path.

## Commands

```powershell
godot --headless --editor --path . --import
godot --path .
godot --headless --path . --script res://tests/smoke_test.gd
godot --headless --path . --script res://tests/camera_test.gd
godot --headless --path . --script res://tests/player_test.gd
godot --headless --path . --script res://tests/combat_test.gd
godot --headless --path . --script res://tests/gun_test.gd
godot --headless --path . --script res://tests/controls_test.gd
godot --headless --path . --script res://tests/enemies_test.gd
godot --headless --path . --script res://tests/enemy_view_test.gd
godot --headless --path . --script res://tests/world_test.gd
godot --headless --path . --script res://tests/warden_test.gd
godot --headless --path . --script res://tests/mg_gunner_test.gd
godot --headless --path . --script res://tests/difficulty_test.gd
godot --headless --path . --script res://tests/wall_jump_test.gd
godot --headless --path . --script res://tests/slice_test.gd
godot --headless --path . --script res://tests/save_test.gd
godot --headless --path . --script res://tests/map_test.gd
godot --headless --path . --script res://tests/settings_test.gd
godot --headless --path . --script res://tests/theme_test.gd
godot --headless --path . --script res://tests/soldier_test.gd
godot --headless --path . --script res://tests/screens_test.gd
godot --headless --path . --script res://tests/fx_test.gd
godot --headless --path . --script res://tests/audio_test.gd
godot --headless --path . --script res://tests/music_test.gd
godot --headless --path . --script res://tests/model_detail_test.gd
godot --path .                              # the game, from the title screen (main scene src/ui/title.tscn)
godot --path . -- --slot 1                 # skip the menus: play saving to slot 1 (2, 3); no --slot = no saving
godot --path . res://src/level/outskirts.tscn   # the slice directly, without the title (no saving)
godot --path . res://src/main.tscn          # the old test room instead of the slice
out/Platform.exe --resolution 1280x720 -- --measure   # frame times to %APPDATA%/Platform/frame_times.txt
out/Platform.exe --fullscreen -- --measure
New-Item -ItemType Directory -Force out
godot --headless --path . --export-release "Windows Desktop" "out/Platform.exe"
```

`-- --slot n` and `-- --measure` skip the title only on a cold start; coming back from the game always
shows it. Godot consumes its own flags (`--fullscreen`, `--resolution`, `--quit-after`) and leaves
them out of `OS.get_cmdline_args()`; only what follows `--` reaches `OS.get_cmdline_user_args()`.

Use the installed `Godot_v4.6.3-stable_win64_console.exe` (WinGet package `GodotEngine.GodotEngine`) if `godot` is unavailable.
**Do not use the `godot` on PATH here:** it is the Mono build and crashes on editor import (".NET: Assemblies not found"); this project is GDScript only.

## Layout

- `project.godot`, `export_presets.cfg`: project and Windows export.
- `src/`: scenes and scripts (level, camera, player, entities).
- `data/`: tuning numbers and content definitions (player movement, hazards, levels).
- `art/source/`: Blender files and scripts; `art/models/`: exported GLBs used by the game. High-detail
  versions (Video → Model detail) go flat in `art/models/high/` under the Standard file's name; a
  missing one falls back to Standard (`src/models/model_detail.gd`).
- `tests/`: headless test scripts.
- `out/`: exports and screenshots (git-ignored).

## Conventions

- **Numbers live in `data/`**, not in scripts, so feel can be tuned without code changes.
- **Content is data:** a new hazard or collectible is a data entry plus its model, with code only for
  new behaviour.
- **Provenance:** every Quaternius or Poly Haven asset gets a line in [art/PROVENANCE.md](art/PROVENANCE.md).
