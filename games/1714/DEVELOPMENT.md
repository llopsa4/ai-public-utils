# 1714 development

How to run, test and extend the game. Task units: [PLAN.md](PLAN.md). The Godot project is created by
PLAN unit P2; folders not yet created describe the target.

## Tools

- **Godot 4.6.3**, Compatibility renderer, Windows x64. Scripting language: **GDScript**
  ([DESIGN §16](DESIGN.md)).
- **Blender 5.1.2** for original geometry (fortifications, period buildings, artillery) and for
  cleaning up and exporting outside models to GLB. Scripts run from the command line so both agents
  can repeat them: `blender --background --factory-startup --python art/source/<script>.py`.
- **Quaternius** (CC0) characters and animations as a base; **Poly Haven** (CC0) materials and HDRIs;
  **Krita** for painted textures.
- Godot MCP and Blender MCP support live editor inspection; the CLI commands below stay the
  repeatable path.

## Commands

```powershell
godot --headless --editor --path . --import
godot --path .
godot --headless --path . --script res://tests/smoke_test.gd
New-Item -ItemType Directory -Force out
godot --headless --path . --export-release "Windows Desktop" "out/1714.exe"
```

On this PC `godot` is a shim in `%USERPROFILE%\bin` that runs the Godot .NET build by its real
path; the WinGet link itself crashes on `--import`.

## Layout

- `project.godot`, `export_presets.cfg`: project and Windows export.
- `src/`: scenes and scripts (map, camera, building, defenders, attackers, siege, UI).
- `data/`: tuning numbers and content definitions (structures, units, waves, resources, scenarios).
- `art/source/`: Blender files and scripts; `art/models/`: exported GLBs used by the game.
- `tests/`: headless test scripts.
- `out/`: exports and screenshots (git-ignored).

## Conventions

- **Numbers live in `data/`**, not in scripts, so balance can be tuned without code changes.
- **Content is data:** a new structure, unit or wave is a data entry plus its model, with code only
  for new behaviour.
- **Deterministic simulation:** combat and pathing run on fixed steps so headless tests can replay them.
- **Provenance:** every outside asset gets a line in [art/PROVENANCE.md](art/PROVENANCE.md).
