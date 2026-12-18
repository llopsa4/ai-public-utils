# Platform enemy model previews

P25 supplies rigged candidates for review. The playable scenes still use the existing enemy
views. Preview renders show the scale and poses before the state, hit flash and orange windup
effects are wired in P26.

| Model | Changes to the Quaternius base | Triangles |
|---|---|---:|
| Hollow soldier | Skeleton with a torn surcoat, ember eyes and a notched sword. Raises the blade over its head before cutting downward. | 1,914 |
| Carrion bat | Bat with muted plum membranes and amber eyes attached to the face rig. The move clip banks forward, the windup rears back, and the attack tucks into a swoop. | 1,046 |
| Shield sentinel | Knight with a rounded helmet, green tower shield and authored guard, pullback and bash poses. | 1,552 |
| Gate Warden | Knight with a plated collar, flared pauldrons, oxide tabard and broad sword. Uses separate cleave, lunge and slam windups and strikes. | 1,956 |

Each GLB contains in-place clips named `idle`, `move`, `telegraph`, `attack`, `hurt` and `death`.
For the Warden, `telegraph` and `attack` are the cleave, with `telegraph_lunge`, `lunge`,
`telegraph_slam` and `slam` for the other two attacks. Clip time is independent of the combat
timers. The walkers are floor-origin, the bat is centered, and the rigs face the same direction
as the hero GLB.

## Source and rebuild

- Skeleton and Bat from [Quaternius Animated Monster Pack](https://quaternius.com/packs/animatedmonster.html).
  [Download at OpenGameArt](https://opengameart.org/content/lowpoly-animated-monsters).
  SHA-256 ACAB2BDDC5939F9B1B92C930507D73E0FD80037A39631CF2049BB6CFCAEC1ACD.
- Knight, Helmet2, Helmet3 and Sword from [Quaternius Animated Knight Pack](https://quaternius.com/packs/knightcharacter.html).
  [Download at OpenGameArt](https://opengameart.org/content/lowpoly-animated-knight).
  SHA-256 36AED14D0E27282BD006982E00206A852B1D8C00FC72F95C2437D9B4B5DCCDB9.
- Both packs are [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).

Run from the Platform project with Blender 5.1.2 and Godot 4.6.3. Supply the extracted monster
pack's Blend folder and the knight pack's Blends folder.

```powershell
blender -b --factory-startup --python-exit-code 1 --python art/source/build_enemies.py -- "<monster Blend folder>" "<knight Blends folder>" art/models/enemies out/p25-enemies
godot.cmd --headless --editor --path . --import
godot.cmd --headless --path . --script res://art/source/preview_enemies.gd
godot.cmd --path . --resolution 1280x720 --script res://art/source/preview_enemies.gd
```

The Blender command also accepts enemy file stems as optional final arguments for a partial
rebuild. The windowed Godot command captures the idle and windup lineup in the Gatehouse.
