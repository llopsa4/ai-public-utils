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

## Interface (D13)

- `art/fonts/kenney_pixel_square.ttf` is Kenney Pixel Square, unmodified, from the official
  Kenney Fonts pack. The included license is in `art/fonts/kenney_license.txt`.
  [Kenney Fonts](https://kenney.nl/assets/kenney-fonts) · [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)

- `art/ui/reticle_ready.png` is a Downlink variant of the D13 reticle with an added teal
  charge notch. Both 13×13 sprites share the same aiming center. The user approved it in the D19
  playtest, and D20 installed the approved PNG and Godot import metadata.

## Glass cockpit (D24)

- `art/fonts/Barlow-Regular.ttf` and `art/fonts/Barlow-SemiBold.ttf` are unmodified
  Barlow from the Barlow Project Authors. The SIL Open Font License 1.1 is included
  in `art/fonts/barlow_ofl.txt`. D21 introduced the fonts and the D24 installation
  uses the exact files from the approved D23 revision.
  [Barlow source](https://github.com/google/fonts/tree/main/ofl/barlow)

## Combat effect assets (D15)

- The four RGBA flipbooks in `art/effects/` were authored for Downlink and rendered in
  Blender 5.1.2 with Cycles. Each atlas packs four columns in row-major playback order.
  The anchor is the center of the cell and the intended sampling is nearest.

  | Atlas | Cell | Frames | Preview playback |
  | --- | --- | --- | --- |
  | `missile_explosion.png` | 32 × 32 | 8 | 50 ms per frame |
  | `fighter_explosion.png` | 48 × 48 | 12 | 60 ms per frame |
  | `bolt_impact.png` | 24 × 24 | 8 | 40 ms per frame |
  | `link_lost_static.png` | 32 × 32 | 8 | 50 ms per frame |

- `scorch.png` is an original 48 × 48 transparent scorch texture. The reviewed floor
  quad is 2.35 × 2.35 world units with a centered anchor.
- `missile.glb` and `debris_{plate,shard,trim}.glb` are original meshes using Downlink's
  generated D12 panel textures. The missile points down Godot's **−Z**, is about 0.61
  world units long, and has its nozzle at **+Z**. The debris pivots are centered for tumbling.
- `fighter_wreck.glb` is a cut and charred derivative of the approved `fighter.glb`
  (Kenney's CC0 `craft_racer.glb`). It has a floor-level origin, a detached wing and dark
  engine cavities. It inherits the D12 panel textures. [Kenney Space Kit](https://kenney.nl/assets/space-kit)
- Godot extracts the GLBs' embedded textures into the matching `art/models/*_ship_*.png`
  files during import. The three generators are in `art/source/effects/`.

From the project directory:

```powershell
blender -b --factory-startup --threads 5 --python-exit-code 1 --python art/source/effects/render_flipbooks.py
blender -b --factory-startup --threads 5 --python-exit-code 1 --python art/source/effects/build_models.py
python art/source/effects/build_scorch.py
```

## Ship concept sheets (D15b, R2 v1)

- `art/concepts/ships/leader_concept.png` and `fighter_concept.png` (1536 × 1024)
  were generated for Downlink with built-in OpenAI ImageGen from the
  [R2 brief](STYLE.md#ship-concept-brief-assignment-r2). Each lower-right inset is a
  28-pixel-high crop of that sheet's three-quarter view, enlarged 7× with nearest-neighbor
  sampling. The large views are the original generated artwork.

**Leader prompt**

> Concept art sheet of an original military VTOL drone for a top-down strategy game. A long
> sleek twin ducted-fan gunship: narrow fuselage, chin sensor turret, two large ducted fans on
> short stub wings, a missile pod under each wing, small twin tail fins. Realistic, grounded
> military hardware, believable engineering, low-poly-friendly shapes with clear panel breaks,
> no fine greebles. Worn matte metal with light grime. Cool blue-grey gunmetal hull, lighter
> grey trim, small teal stripe markings, glowing teal lights inside the fan ducts and small teal
> nav lights. Three views of the same drone on a flat neutral mid-grey background: a clean top
> view on the left, a three-quarter isometric view from above (camera 35° down, turned 45°,
> orthographic) on the right, and a tiny pixelated copy of the isometric view in the lower right
> corner. Even studio light, no cast background shadows. No text, no labels, no logos, no
> insignia, no watermark, no pilot or people. Not based on any real aircraft or existing game.
> Fast, precise, the hero ship. Uncrewed, with a solid nose, no cockpit canopy or windscreen.
> The top view points straight up. Exactly two ducted fans, one on each side at mid-body. The
> paired pods fit tight under the short wings and the twin fins stay small.

**Fighter prompt**

> Concept art sheet of an original military VTOL drone for a top-down strategy game. A small
> squat interceptor drone: boxy armoured body, four small ducted fans at the corners in a quad
> layout, one chin gun pod, a sensor blister on top. Realistic, grounded military hardware,
> believable engineering, low-poly-friendly shapes with clear panel breaks, no fine greebles.
> Worn matte metal with light grime. Dark olive-grey hull, dark graphite trim, small amber
> markings, glowing amber lights inside the fan ducts and small amber nav lights. Three views of
> the same drone on a flat neutral mid-grey background: a clean top view on the left, a
> three-quarter isometric view from above (camera 35° down, turned 45°, orthographic) on the
> right, and a tiny pixelated copy of the isometric view in the lower right corner. Even studio
> light, no cast background shadows. No text, no labels, no logos, no insignia, no watermark, no
> pilot or people. Not based on any real aircraft or existing game. Cheap, sturdy,
> mass-produced, clearly a different silhouette from a long twin-fan gunship. Uncrewed, with no
> cockpit canopy or windscreen. The top view points straight up. Exactly four separate fans, one
> per corner, spaced so both far-side ducts remain legible in the three-quarter view. The center
> is a compact armored box.

**Layout instructions appended to both prompts**

> 1536 × 1024 landscape sheet, edge to edge solid neutral mid-grey. Accurate matched
> silhouettes, material breaks and component placement in both large views. Match the precise
> number of visible, open circular ducts and rotors across views. Keep each large rendering
> separate with complete silhouette and ample clear space. Position the tiny inset by itself in
> the bottom right, below the large right-hand ship, with ample clear space around it so it can
> be replaced by an exact pixel-size proof.

## VTOL ship models (D15c)

- `art/models/leader.glb` and `fighter.glb` are original meshes built in
  Blender 5.1.2 from the approved D15b sheets. They use Downlink's D12 baked panel and grime
  pattern, recolored to gunmetal and olive grey, with teal and amber markings and lights.
- `fighter_wreck.glb` derives from the new fighter with a detached port duct,
  displaced rotors and charred lighting recesses. The debris is cut from its side
  armour, duct rim and amber trim. The D12 Kenney-derived ships and D15 wreck remain the prior art.
- `Fan*` meshes have centered local origins and spin about local **Y** in Godot. Fixed fan
  housings and lights are part of the airframe. The GLBs contain embedded textures and no animations.

From the project directory, rebuild the ships followed by their damage variants:

```powershell
blender -b --factory-startup --threads 5 --python-exit-code 1 --python art/source/build_ships.py
blender -b --factory-startup --threads 5 --python-exit-code 1 --python art/source/effects/build_models.py -- --ships-only
```

## D33 enemy concepts (R3, 2026-12-18)

- `art/concepts/enemies/turret_concept.png`, `interceptor_concept.png` and `gunship_concept.png`
  were generated with the built-in OpenAI ImageGen tool from the corresponding substitutions
  in [STYLE.md](STYLE.md#enemy-concept-brief-assignment-r3). Each prompt uses the R3 text and
  specifies a 1536 × 1024 landscape layout, separation between the large views and an isolated
  thumbnail below the isometric view. The [exact prompts](../out/d33/prompts.md) are in the local
  review record.
- `enemies_sheet.png` was composed from the three new isometric views and the two approved D15b
  isometric views. Flat grey outlines were rasterized at 32 px (estimated leader size), 28 px
  (fighter), 26 px (turret), 24 px (interceptor), and 44 px (gunship), then enlarged 4× with
  nearest-neighbor sampling. The new concepts await user approval for D34.

The user approved the D33 sheet for D34 modelling on 2026-12-18.

## D34 Phase 4 art (2026-12-19)

The user approved the D34 review, and its 48-file manifest was installed and checked after import.

- `turret.glb`, `interceptor.glb` and `gunship.glb` are original meshes built with Blender
  5.1.2 from the approved D33 sheets. They share Downlink's D12 baked panel textures and hostile
  olive and amber palette. Rebuild them with `art/source/build_turret.py` and
  `art/source/build_phase4_ships.py`. The turret head and four fan rotors have local spin origins.
- The beacon and route glyphs are original Godot meshes. The labels reuse Barlow SemiBold.
  The autocannon tracer uses two Godot meshes. Both autocannon sprites are original pixel art
  drawn by `art/source/effects/build_autocannon.py`.

## D37 surface base concepts (2026-12-19)

- `art/concepts/base/{pad,fabricator,armory,lounge,garage}_concept.png` are original
  1536 × 1024 concept sheets generated with the built-in OpenAI ImageGen tool from
  [the R4 brief](STYLE.md#base-concept-brief-assignment-r4). A follow-up ImageGen edit
  raised the Lounge door in both lit views. The [generation prompts](../out/d37/prompts.json)
  and [Lounge edit prompt](../out/d37/lounge-edit-prompt.txt) are in the local review record.
- `base_layout.png` uses the brief's coordinates and interaction-zone radii. `base_sheet.png`
  combines the isometric views with grey silhouettes rasterized at the target game widths,
  the layout and the approved fighter concept as a greyscale scale reference.
  [D37 review and validation](../out/d37/Review.md).

The user approved the D37 sheet for D44 modelling on 2026-12-19.

## D44 surface base buildings (2026-12-19)

- `art/models/base_{launch_pad,fabricator,armory,lounge,garage}.glb` are original Blender
  5.1.2 models built from the approved D37 concepts. They reuse Downlink's D12 ceramic,
  graphite and gunmetal panel textures. Rebuild them with `art/source/build_base.py`.
- The models fit the D40 footprints. Four blast shutters pivot at their headers and the
  `Light*` meshes use teal emission when their building opens. The launch pad has no shutter.
  The hover ring uses Godot multimeshes and the sealed-building dust reuses the Downlink
  particle materials.
- The user approved the [D44 review](../out/d44/Review.md) and its models were installed on
  2026-12-19. [Installed file hashes](../out/d44/installed/installed-files.sha256).
