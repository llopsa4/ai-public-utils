# Coronela development

How to run, test and extend the game. Task units: [PLAN.md](PLAN.md). The Godot project is created by
PLAN unit C3; folders not yet created describe the target.

## Tools

- **Godot 4.6.x**, Compatibility renderer, Windows x64. Scripting language: **GDScript**
  ([DESIGN §9](DESIGN.md)). Use the same Godot version as the other Godot games on this PC.
- **Blender** for original geometry (period streets, rubble, trenches, barricades, workshop interior)
  and for cleaning up and exporting outside models to GLB. Scripts run from the command line so both
  agents can repeat them: `blender --background --factory-startup --python art/source/<script>.py`.
- **Quaternius** (CC0) characters and animations as a rig and animation base; **Poly Haven** (CC0)
  materials and HDRIs; **Krita** for painted textures and portraits.
- Godot MCP and Blender MCP support live editor inspection; the CLI commands below stay the
  repeatable path.

## Commands (from C3)

```powershell
godot --headless --editor --path . --import
godot --path .
godot --headless --path . --script res://tests/smoke_test.gd
godot --headless --path . --script res://tests/map_camera_test.gd
New-Item -ItemType Directory -Force out
godot --headless --path . --export-release "Windows Desktop" "out/coronela.exe"
```

On this PC `godot` is a shim in `%USERPROFILE%\bin`; if PowerShell picks the WinGet link instead,
run the commands through Git Bash.

## Performance target

The [target laptop](../HARDWARE.md) (integrated UHD 620): 60 fps, a render-scale setting
(100/75/50%) with UI at native resolution, playable at 1280×720 and at 16:10. Tableau scenes use
baked or few lights and a small number of close-up characters; battles stay within the DESIGN §6
unit counts. Measured budgets go into [art/STYLE.md](art/STYLE.md) after C8.

## Layout

- `project.godot`, `export_presets.cfg`: project and Windows export.
- `src/`: scenes and scripts (map, camera, combat, story, hub, save, chapters, UI).
- `data/`: tuning numbers and content definitions (units, enemies, gear, maps, chapters, scenes, text).
- `art/source/`: Blender files and scripts; `art/models/`: exported GLBs used by the game.
- `tests/`: headless test scripts.
- Render scale: `src/settings.gd`, saved as `[video] render_scale` in `user://settings.cfg`
  (1.0, 0.75 or 0.5; scales 3D only). No in-game menu for it yet.
- Battle maps: `data/maps/tiles.json` defines tile kinds (letter, floor, height, cover, what it breaks
  into); each map file draws rows of those letters, north first, plus roofs and starting tiles.
  `src/map/battle_map.gd` is the rules side (walkable, step, cover, picking) and draws nothing;
  `map_view.gd` draws it and `wall_fade.gd` decides what hides a unit. Call `map_view.rebuild()` after
  `set_kind`. The stand-in units and click-to-place in `src/main.gd` are temporary until C5.
- Camera: `src/camera/battle_camera.gd`, tuned in `data/camera.json`.
- `out/`: exports and screenshots (git-ignored).

## Conventions

- **Numbers live in `data/`**, not in scripts, so balance can be tuned without code changes.
- **Content is data:** a new character, enemy, mission, scene or dialogue line is a data entry plus
  its model, with code only for new behaviour.
- **Keyed text:** every player-facing string lives in `data/text/` by id (English only for now).
- **Deterministic combat:** turns resolve from a seeded random generator so headless tests can replay
  them.
- **Provenance:** every outside asset gets a line in [art/PROVENANCE.md](art/PROVENANCE.md).
