# Art provenance

Record each outside asset here with its project path, source URL, author, CC0 license evidence
and any local modifications. The D1 placeholder is a built-in Godot primitive.

- `art/models/leader.glb` derives from `craft_speederD.glb` by Kenney. Recentered and scaled
  for Downlink, recolored in ceramic, graphite and teal, with two emissive teal exhaust ports.
  [Kenney Space Kit](https://kenney.nl/assets/space-kit) · [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)
- `art/models/fighter.glb` derives from `craft_racer.glb` by Kenney. Recentered and scaled for
  Downlink, with broader proportions, ceramic, graphite and amber materials, and two emissive
  amber exhaust ports. [Kenney Space Kit](https://kenney.nl/assets/space-kit) · [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)

The original GLBs and the Space Kit 2.0 license are in `art/source/kenney/`. Run
`blender -b --factory-startup --python-exit-code 1 --python art/source/build_ships.py` from the
Downlink folder to rebuild both models.

## Ines Varga

- `art/portraits/ines/ines_*.png`, D8 R1 set v1. Six opaque 512×512 portraits generated with
  built-in OpenAI ImageGen and approved on 2026-12-18. Each talking pair shares its eye and
  eyebrow pixels. The edited facial regions were blended onto the neutral master to retain
  identical pixels in the rest of the frame.
- The [R1 base prompt and six expression lines](STYLE.md#portrait-prompt-assignment-r1) supplied
  the prompts. The five edits referenced the neutral master and appended the following
  instructions, using “lips” for the neutral talking frame and “eyebrows, eyelids and lips”
  for the other four.

  > Edit the supplied frame directly. Match face landmark positions, lock camera, crop, head
  > angle, background, scalp, skin tone, nose, ears, outline, headset, jacket, light and painterly
  > texture. Change `<facial regions>` only. Match both centroid and scale of the eyes and
  > mouth to the supplied frame. No added marks. Subtle but legible at 128×128.

## Canyon look target (D12)

The floor, cliffs, dry riverbed, cover and scatter are packed in `art/models/canyon.glb`.
The 1K scan inputs and the diffuse textures are retained in `art/source/polyhaven/`.
The Canyon palette, gravel channels, crater shading, and rock ambient-occlusion bakes
come from `canyon_textures.py`. Blender welds the scan seams and reduces the tall and
low rocks to 596 and 420 faces. The five cover transforms come from the room scene.

- Rocky Trail 02 by Amal Kumar and Rock Ground by Rob Tuytel supply the dirt and gravel.
  [Rocky Trail 02](https://polyhaven.com/a/rocky_trail_02) · [Rock Ground](https://polyhaven.com/a/rock_ground)
- Rock Face by Dario Barresi and Greg Zaal supplies the layered wall and bank texture.
  [Rock Face](https://polyhaven.com/a/rock_face)
- Boulder 01 by Rico Cilliers supplies tall cover. Rock 09 by Jenelle van Heerden supplies
  low cover and loose stones. [Boulder 01](https://polyhaven.com/a/boulder_01) ·
  [Rock 09](https://polyhaven.com/a/rock_09)
- Wreck fragments are clipped and recolored from Kenney's `craft_racer.glb`. The two ship
  GLBs retain their D6 meshes and use original generated panel textures and a subdued metal
  material. [Kenney Space Kit](https://kenney.nl/assets/space-kit)

[Poly Haven assets are CC0.](https://polyhaven.com/license)

From the project directory, rebuild using Python with Pillow and NumPy, followed by Blender.

```powershell
python art/source/canyon_textures.py
blender -b --factory-startup --python-exit-code 1 --python art/source/build_canyon.py
blender -b --factory-startup --python-exit-code 1 --python art/source/build_ships.py
```
