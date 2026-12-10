# Odiyan development

How to run, test and extend the game. Task units: [PLAN.md](PLAN.md). The Godot project is created by
PLAN unit P2; folders not yet created describe the target.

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
New-Item -ItemType Directory -Force out
godot --headless --path . --export-release "Windows Desktop" "out/Odiyan.exe"
```

Use the installed `Godot_v4.6.3-stable_win64_console.exe` if `godot` is unavailable.

## Layout

- `project.godot`, `export_presets.cfg`: project and Windows export.
- `src/`: scenes and scripts (mission, camera, operatives, guards, stealth systems, UI).
- `data/`: tuning numbers and content definitions (vision, noise, guards, tools, missions).
- `art/source/`: Blender files and scripts; `art/models/`: exported GLBs used by the game.
- `tests/`: headless test scripts.
- `out/`: exports and screenshots (git-ignored).

## Conventions

- **Numbers live in `data/`**, not in scripts, so detection and pacing can be tuned without code
  changes.
- **Content is data:** a new guard type, tool or mission is a data entry plus its model, with code
  only for new behaviour.
- **Deterministic simulation:** detection and AI run on fixed steps so headless tests can replay them.
- **Provenance:** every Quaternius or Poly Haven asset gets a line in [art/PROVENANCE.md](art/PROVENANCE.md).
