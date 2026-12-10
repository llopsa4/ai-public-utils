# P9 curtain wall and Coronela preview

The 30 m module uses the existing front dimensions. Its sloped masonry scarp, parapet and earthen
rampart are a visual interpretation of the curtain. The soldier wears a navy coat with crimson
facings and stockings. This is a representative Coronela palette since the guilds chose their own
coat colours. The figure uses original geometry and Quaternius idle, formal walk and recoil motion.
The fire clip adapts the arm pose to the longer prop.

## Review in Godot

From `games/1714`, import the project and run the standalone preview.

```powershell
godot.cmd --headless --editor --path . --import
godot.cmd --path . --resolution 1280x720 --script res://art/source/first_look.gd
```

Press **1** for the game camera at its closest zoom, **2** for the exterior wall, and **3** for
the uniform. In the uniform view, **Space** cycles idle, walk and fire. **Esc** closes the preview.
Add `-- --capture` to save the views and sampled animation poses in `out/` and time the preview.
The scene repeats three wall modules and places three groups of five figures on the rampart.

The user approved this first look on 2026-12-10. The full slice uses the curtain and a matching
bastion, with separate intact and breached states. The Coronela, a representative Catalan regular,
a French Bourbon besieger and a bronze gun are visible at close zoom. The regular and besieger
palettes are representative of their respective forces. The overview represents formations with
coloured markers. Cavalry remains in the squad list.

## Checks

The wall has 48 triangles and three 1024×1024 texture maps. The soldier has 2,184 triangles,
one skinned surface and three clips. At the 40 m camera setting the groups read individually.
At the 520 m starting zoom an individual figure projects to about two pixels at 720p.

On the Intel UHD 620, the 180-frame standalone preview at closest gameplay zoom measured
7.20 ms median and 26.97 ms p95 at 1280×720. At 1920×1080 fullscreen it measured 27.25 ms
median and 35.18 ms p95, above the 16.6 ms frame target. These are the original review scene
measurements, before the game began batching stationary units and limiting active rigs.

The integrated benchmark used the Windows export on the same laptop with four active assault
columns, up to eight animated figures and the camera covering Santa Clara. Over 180 measured
frames, 1280×720 took 5.47 ms median and 7.81 ms p95 at native resolution. At 1920×1080 with
the 3D view at 1440×810 and the HUD at native resolution, it took 10.44 ms median and
12.05 ms p95. This was a controlled battle snapshot, with a manual playthrough still pending.
Run `godot.cmd --headless --path . --script res://tests/front_art_test.gd` to check the art
switches, animations, restart and save/load. Add `-- --capture` in a graphical run to get
screenshots and frame timings.

## Rebuild

Use the Godot Standard GLB from the [CC0 Universal Animation Library](https://quaternius.com/packs/universalanimationlibrary.html)
as the rig input. On this checkout the same upstream GLB is already available in the location
shown below. The wall source maps are in `art/source/textures/`.

```powershell
blender --background --factory-startup --python-exit-code 1 --python art/source/build_first_look.py -- --rig ../dw/art/quaternius/ual1/AnimationLibrary_Godot_Standard.glb
```
