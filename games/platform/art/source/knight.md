# Platform knight

The castle outskirts and test room share the knight in `src/player/hero.tscn`.
The user approved this revision on 2026-12-10.

## Source and rebuild

- **Asset:** Quaternius Animated Knight Pack (knight, sword, Helmet1, and rigged motions).
- **Licence:** [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).
- **Publisher page:** [Animated Knight Pack](https://quaternius.com/packs/knightcharacter.html).
- **Download:** [Quaternius on OpenGameArt](https://opengameart.org/content/lowpoly-animated-knight).
- **Archive SHA-256:** 36AED14D0E27282BD006982E00206A852B1D8C00FC72F95C2437D9B4B5DCCDB9
- **Changes:** fitted the closed helmet and sword, muted the armor, baked the source motions to one
  in-place rig, adapted the directional attacks and wall brace, and added a hero-only light and
  sword sweep. The fit adult revision broadens the shoulders and chest, narrows the waist and
  hands, and reduces the helmet to 62% of its initial dimensions. The longer arm and leg segments
  carry over from the previous revision. The ten clips retain the same durations.
  The GLB contains 1,788 triangles and ten clips.

Run from the Platform project with Blender 5.1.2. Supply the pack's extracted Blends folder.

```powershell
blender -b --factory-startup --python-exit-code 1 --python art/source/export_knight.py -- "<Blends folder>" art/models/knight.glb
godot.cmd --headless --editor --path . --import
godot.cmd --headless --path . --script res://tests/knight_test.gd
```

