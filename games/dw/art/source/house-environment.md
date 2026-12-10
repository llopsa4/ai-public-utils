# DW3C · Cabin and woods

[Before and after](../../out/comparison/environment-comparison.jpg) · [Approach at 1080p](../../out/comparison/environment-approach.png) · [Revealed interior at 1080p](../../out/comparison/environment-interior.png) · [Editable Blender kit](house_environment.blend)

The cabin has irregular cedar courses, exposed rafters, a stone chimney, recessed thresholds, and closed shutters. The interior shares a continuous worn-board floor and has a layered bed, woven rug, cabinet, shelves, and dressed table. The woodland mixes two pine silhouettes, exposed bark, low bushes, ground litter, and a softer trail. Trees close to the camera still lower when they obscure a survivor. The game uses lighter ambient fill and thin vision-cone outlines to keep the figures and rules readable against the added detail.

The screenshots use the DW3A camera positions and default zoom with the HUD visible. At that size the approach, entry, interior partition opening, crate labels, and vision-cone edges read in both states. The shutters dress existing wall tiles. Mission coordinates, collision, and roof-reveal conditions are still defined by the original encounter data.

Rebuild the environment kit from the Godot project with `blender --background --python art/source/build_assets.py -- --environment`. Capture the matched views in Godot with `--fullscreen --resolution 1920x1080 -- --capture`. The house encounter and Cass rig tests passed after import.

The final house encounter benchmark on the EliteBook’s Intel UHD 620 at native 1920×1080 measured **13.33 ms p95** and **14.57 ms p99** over 30 seconds. The scene uses simpler distant pines, mipmapped forest litter, and a 2048-pixel directional shadow map.
