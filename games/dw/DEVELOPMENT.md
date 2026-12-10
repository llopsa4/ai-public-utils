# Development

- Godot 4.6.3, Compatibility renderer, Windows x64. GDScript runs the scene-independent fixed 10 Hz simulation. Godot interpolates its results and picks on the horizontal grid plane.
- Blender 5.1.2 authors original geometry. Run `blender --background --factory-startup --python art/source/build_assets.py` from this project, or use the full executable path. The script updates the editable library and its GLB exports.
- Godot MCP and Blender MCP support live editor inspection. CLI commands provide a repeatable path for both agents.
- Use [Krita](https://krita.org/en/) for painted textures and [Poly Haven](https://polyhaven.com/license) for CC0 surface references or materials if needed.
- Copy later approved baseline content into `data/` as data. Existing stage IDs and coordinates should carry through. The baseline is `68f39eb68b54750eece072703ff7ed849eaab306` plus later Phaser bug fixes. The first slice uses the unmodified Mission 1 data and filters the original layout to the house area.

```powershell
godot --headless --editor --path . --import
godot --path .
New-Item -ItemType Directory -Force out
godot --headless --path . --export-release "Windows Desktop" "out/Dead Woods.exe"
```

Use the installed `Godot_v4.6.3-stable_win64_console.exe` if `godot` is unavailable. Raw Mixamo downloads are local under `art/mixamo/`. Start the animation pass with idle, walk, run, crouch idle and crouch walk once a skinned character is ready to retarget. Confirm each clip on that rig before requesting further downloads. Asset sources, portrait reuse, and motion provenance belong in [art provenance](art/PROVENANCE.md).
