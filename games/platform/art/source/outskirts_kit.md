# Castle outskirts art kit

The P23 kit combines the existing box surfaces, three background structures and six reusable
pieces. The 2,072-triangle GLB embeds two 1K diffuse textures. The live level reads the material
tints and background piece placements from `data/levels/outskirts.json`. The capture script uses
the installed art, knight, hazards, lighting and side camera at 1280 × 720 with small framing
offsets. It hides the enemy stand-ins and HUD for art review.

## Rebuild

Download the 1K diffuse JPGs to the same folder and give them these local names.

- `medieval_blocks_03.jpg` from [Medieval Blocks 03](https://polyhaven.com/a/medieval_blocks_03).
  SHA-256 `3852b4a60e0f62d2914c895f884df8d58d8d12d788851d814859dae05b7620cf`.
- `cobblestone_floor_001.jpg` from [Cobblestone Floor 001](https://polyhaven.com/a/cobblestone_floor_001).
  SHA-256 `893d3e7b4506c5935cbc6aca5b914d637bd4464484bcaa5d69e2ee205bb9ae9c`.

Run from the Platform project with Blender 5.1.2 and Godot 4.6.3. The last command opens a game window
and saves the three screenshots to `out/p24-installed/`. The approved P23 images are in
`out/p23-level/`.

```powershell
blender -b --factory-startup --python-exit-code 1 --python art/source/build_outskirts_kit.py -- "<texture folder>"
godot.cmd --headless --editor --path . --import
godot.cmd --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://art/source/preview_outskirts.gd
```

## Installation reference

`LevelSurfaces` and `ShrineSurfaces` come from `data/levels/outskirts.json` in world coordinates.
They preserve the tops and dimensions of the underlying boxes. The narrow decorative fascia
projects 12 mm from the front. Rebuild the GLB whenever the collision boxes change. The shrine's
per-pixel lighting covers the road floor and ledge. The other art uses cheaper per-vertex lighting.
`BrokenMasonry`, `CourtyardMasonry` and `GatehouseMasonry` store their depth in their imported
transforms. The six reusable pieces have centered base pivots. Piece positions and scales in the
level data use Godot axes, with negative Z behind the play plane.
