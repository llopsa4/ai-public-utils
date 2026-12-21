# High Ground development

Use Godot 4.6.3, GDScript and the Compatibility renderer. Target Windows x64 on the [shared laptop](../HARDWARE.md). HG1 creates the runtime project and Windows preset. Until HG1 is delivered, this directory contains project Markdown only.

From `games/high-ground/` after HG1, use the installed `godot.cmd` shim. The export needs matching Godot templates.

```powershell
godot.cmd --headless --editor --path . --import
godot.cmd --path .
godot.cmd --headless --path . --script res://tests/smoke_test.gd
godot.cmd --headless --path . --export-release "Windows Desktop" out/HighGround.exe
```

- `src/arena/` holds the arena and perch geometry. `src/squad/` holds robot and squad behavior. `src/combat/` owns targeting and test blocks. `src/run/` owns the run clock and choices. `src/ui/` renders information and relays input.
- `data/robots.json` holds the movement, variants and run timeline; `data/upgrades.json` holds the upgrade times and the four effects (`stat` with `add` or `scale`).
- `data/` holds prototype tuning shared by game code and fixtures. `tests/` holds each unit's headless acceptance check. Add and run those checks as units land.
- `out/` holds ignored exports and benchmark outputs. Keep `.godot/` and generated local output ignored. Define named input actions in the Godot project.
- Keep viewport output and HUD separate from the adjustable 3D world render scale. The project starts directly in the arena.

See [TESTING.md](TESTING.md) for what to verify and [PLAN.md](PLAN.md) for scoped ownership.
