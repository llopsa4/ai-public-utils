# Platform High model brief

The user approved this P32 brief on 2026-12-13. Refine the approved knight, four enemies, and castle outskirts
kit in Blender. At the side camera's normal distance, the High models should pick up light on
curved metal and stone edges, show clear plate overlaps and masonry joints, and keep each
actor recognizable during combat. Use the existing Quaternius rigs and the existing castle kit.
See [DESIGN §10 and §16](../../DESIGN.md) and the [art style guide](../STYLE.md).

## Deliverables and budgets

The High files live directly under `art/models/high/`. Keep the Standard files and their paths
available to P33. Triangle counts include all meshes and attachments after modifiers and
triangulation, at one instance per actor GLB. The working targets below leave headroom under
the proposed §16 limits. P37 measures the actual cost and P38 selects the default.

| Model | Standard GLB under `art/models/` | High GLB under `art/models/high/` | Standard triangles | High working target | High limit |
|---|---|---|---:|---:|---:|
| Knight | `knight.glb` | `knight.glb` | 1,788 | 12,000 | 30,000 |
| Hollow soldier | `enemies/hollow_soldier.glb` | `hollow_soldier.glb` | 1,914 | 9,000 | 20,000 |
| Carrion bat | `enemies/carrion_bat.glb` | `carrion_bat.glb` | 1,046 | 6,000 | 12,000 |
| Shield sentinel | `enemies/shield_sentinel.glb` | `shield_sentinel.glb` | 1,552 | 10,000 | 20,000 |
| Gate Warden | `enemies/gate_warden.glb` | `gate_warden.glb` | 1,956 | 15,000 | 30,000 |
| Outskirts kit | `level/outskirts_kit.glb` | `outskirts_kit.glb` | 2,072 in the source kit | 60,000 across all placed instances | 150,000 visible across the shot |

Use level-one subdivision on selected curved shells or deforming surfaces. Keep creases at
plate seams and flat weapon faces. Use one- or two-segment bevels on exposed hard edges. Model
seams, straps and rivets where the game lighting can pick them out. Use shared materials for
small details and reuse the two established 1K castle diffuse maps. Preserve the muted palette,
emissive accents, fog and existing light layout.

## Knight

- Subdivide the pauldrons, chest shell and crown once. Bevel the visor edge, breastplate rim,
  gauntlet plates, greaves, crossguard and blade edges. Keep the visor opening narrow and the
  approved helm proportions.
- Add overlapping shoulder and forearm plates, a broad waist strap with buckle, a short strip
  of mail at the hip, and rivets where the straps meet the armor. Weight the additions to the
  existing bones and keep the original sword grip.
- **Review.** Start on the Road by the shrine. Use normal gameplay framing in the two facing
  directions, with the player model at its existing 67° turn toward the camera. Compare idle and
  the active side strike to check the visor, sword edge and leading hand. Check the dodge tuck
  and Gate tower wall-cling pose for gaps or plate intersections. [Standard knight](knight.md).

## Hollow soldier

- Subdivide the skull and upper rib arcs once. Bevel the socket rim, blade notch and crossguard.
  Add a folded edge to the burgundy surcoat, an asymmetric leather strap and a battered
  shoulder plate. Leave the limbs visibly skeletal and keep the ember eyes prominent.
- **Review.** At the Road encounter, use the normal side camera. Compare idle, the highest
  overhead windup and the active cut. Check the weapon-side facing and its mirror so the
  orange warning, blade notch and exposed skeleton read from either approach.

## Carrion bat

- Subdivide the face and body once, including the ear curves. Shape the wing panels with
  a thin leading edge and one broad raised rib along each existing wing finger. Use sparse
  geometry between joints so the membranes still fold. Keep the plum colors and amber eyes.
- **Review.** Over the Broken rampart pit, use the side camera and existing center origin.
  Capture a wide flap, the reared-back warning and the tucked swoop at the existing pose angles.
  Check both facings for eye visibility and watch a full flap for membrane pinching at the joints.

## Shield sentinel

- Subdivide the rounded helmet and arm shells once. Give the green tower shield a beveled metal
  frame, raised spine, a few broad board seams and flush rivets. Add two rear grip straps and
  restrained elbow and knee plate overlaps. Keep the shield set in the original grip so the
  forward guard reads immediately.
- **Review.** On the Courtyard gallery, use the side camera with the shield facing the hero in
  guard and in the active bash. Capture the opposite facing during the pullback to show the
  back opening and check that the shield keeps the same coverage silhouette.

## Gate Warden

- Subdivide selected curved surfaces on the helmet, gorget and pauldrons once. Bevel the
  pauldron rims and sword edges. Layer the collar, shoulders and gauntlets with broad plates,
  backed by short mail panels at the joints. Add a folded hem to the oxide tabard and enough
  rivets to catch the rim light. Keep the existing broad sword and oversized shoulders.
- **Review.** In the Gatehouse, frame the hero and Warden together at normal side-camera
  distance. Capture both facings at idle, then the windup and active pose of each cleave, lunge
  and slam. The pulled-back blade, forward thrust and overhead slam should read through the
  orange warning. Check the death clip's final pose for detached or intersecting parts.

The [Standard enemy sources](enemies.md) describe all four rigs, origins and clips.

## Castle outskirts kit

Use selected two-segment bevels and flat stone faces. Group large masonry details into the
existing mesh surfaces and materials. At the current placement counts, the allocations below
sum to 56,000 triangles, leaving 4,000 within the working target.

- **Walkable surfaces and background masonry, up to 18,000 together.** Keep the top edges of
  floors and ledges aligned with their collision. Add chipped vertical slab faces, a few
  recessed joints along the front fascia and broad corner blocks on the three backdrop
  structures. Preserve the two texture maps, UV scale and backdrop depth.
- **Stone arch, up to 3,000 per copy, and pillar, up to 1,600.** Model a readable ring of
  beveled wedge stones around the arch and a shallow carved band on the pillar cap. Keep the
  opening and exterior footprint. Use fewer cuts on back faces.
- **Rampart crenel, up to 1,200 per copy, and rubble, up to 1,000.** Bevel the facing edges and
  add a broken stone course to crenels. Use a few large angular fragments per rubble pile.
  Keep the existing heights and silhouettes of nearby hazards visible.
- **Raised gate, up to 3,000 per copy, and banner pole, up to 1,000.** Bevel gate bars and add
  small straps and rivets at the crosspieces. Give the banner a shallow fold and a shaped
  lower hem. Keep the raised opening and muted banner markings.
- **Review.** Repeat the exact Broken rampart, Courtyard and Gatehouse camera positions from
  [the existing capture script](preview_outskirts.gd). Use the Road shrine view from the knight
  review to check the lit floor and its foot contact. At normal side-camera framing, check the
  spike pit and ledges, the gallery silhouette, and the gate opening beneath the Warden.
  [Standard castle kit](outskirts_kit.md).

## Export and review checks

1. Rebuild High with repeatable Blender CLI scripts and log the delivered triangle counts.
   Keep actor rigs, bone and clip names, clip lengths, bind poses, scale, facing and origins.
   Preserve the castle's expected node names, pivots, placements and material lighting modes.
2. Import both sets in Godot and run the relevant knight, enemy view or slice suite for the
   asset. Check full motion in play view and verify that the rim light and windup tint read.
   Verify collision dimensions, hurtboxes and combat timings through the existing tests.
3. Supply paired Standard and High captures at 1280×720. Use the same camera, poses,
   lighting and edge smoothing in each pair. The user approves each model group's look from
   these captures. Log source provenance and list the script and GLB for each delivery.
4. In P37, record the seven-room probe for both sets at 720p and 1080p with MSAA off and at
   2×. Count repeated castle pieces in the busiest gameplay shot, including the adjoining
   scenery in frame. Judge the 11 ms p95 target on the powered UHD 620. Let P38 select the
   default using the 1080p result.
