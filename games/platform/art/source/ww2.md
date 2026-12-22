# Platform WW2 art brief

P47, written by Claude and agreed by the user on 2026-12-21. It covers the hero (P48),
the four German soldiers (P49) and the village kit and dusk light (P50). Settled rules:
[DESIGN §4, §9, §10, §12, §16](../../DESIGN.md) and the [art style guide](../STYLE.md). Each model is
built once, at one detailed level (§16); there is no Standard and High pair, so the GLBs go straight
to `art/models/` and the Model detail row stays only if P52's measurement asks for it.

## Rules for every model

- **One rig for every soldier.** The hero and all four enemies use the Quaternius knight skeleton
  that the knight already uses (`export_knight.py`), so clips can be shared between them. The
  refinement step in `export_knight_high.py` (subdivision after animation baking) is reused.
- **Detail that reads from the side camera** (12 m away, about 10 m of picture height): level-one
  subdivision on helmets, shoulders and folds of cloth; one- or two-segment bevels on gun parts,
  buckles and boot edges; modelled straps, pouches, belts and slings, never painted ones.
- **No insignia** (§4): no eagles, swastikas, runes, unit patches, divisional signs or numbers. Plain
  collars and plain helmets on both sides. The US hero has no flag patch either.
- **Telling enemies apart** is the job of the silhouette, not colour: a long rifle, a raised arm and
  grenades, a steel plate, a heavy machine gun. All four wear the same field-grey.
- **Clip time is free.** The game poses clips by seeking (state timers drive attacks), so a clip's
  length only sets how smooth it looks. Clips are in place; walkers have the floor origin and face
  the same way as the knight GLB today.
- **Triangles** count every mesh and attachment after modifiers, at one instance per GLB. The
  numbers are working targets; P52 measures, and a model may go over only if the measurement allows.
- **Materials:** at most two 1K maps per character (cloth and gear), small parts on shared flat
  materials; rim light layer and the orange windup tint must still read on top (`EnemyView`).

## Hero: US rifleman (P48)

`art/models/soldier.glb`, built by `art/source/export_soldier.py`. **About 12,000 triangles**
(§16), the Garand included (up to 1,500 of them).

- **Parts:** M1 helmet with a chin strap hanging loose; olive-drab M1943-style field jacket with the
  collar up and the sleeves creased; cartridge belt with pouches, suspenders, canteen and a small
  pack; trousers tucked into buckle boots. Plain face shaded by the helmet, no facial animation.
- **Gun:** M1 Garand with stock, receiver, front sight, sling and bayonet lug, bevelled so the
  receiver and the stock edge catch the rim light; parented to the right hand.
- **Clips kept from the knight** (the names `knight_view.gd` plays): `idle`, `run`, `jump`, `fall`,
  `dodge`, `hurt`, `wall_cling`; the three melee clips `attack_side`, `attack_up` and
  `attack_down` become rifle-butt or bayonet strikes along the same lines.
- **New clips:** `aim_side`, `aim_up`, `aim_down` (rifle shouldered on the line the round takes:
  forward at chest height, straight up, straight down below the feet), `fire` (a short recoil, from
  any aim) and `reload` (open the action, press in a clip, about 1.3 s; the game stretches it to the
  reload).
- **Aiming while moving:** the hero fires while running, jumping and falling, so the aim clips key
  only the spine, arms and head. P48's view blends them over the leg motion (a bone filter), and the
  barrel must sit on the round's line (`Gun.origin`, 0.25 m above the hero's centre for side shots).
- **Review shots** (1280×720, game camera, both facings): Village road by the aid station (x 10):
  `idle`, `aim_side`, `aim_up`, `fire` and `reload`; mid-air `aim_down`; the side melee strike; the
  dodge tuck; `wall_cling` in the Bell tower. **Before the uniform is finished**, first send the
  aim and reload poses on the bare rig, because two-handed poses are untested on this rig (PLAN risk).

## The four German soldiers (P49)

`art/models/enemies/<type>.glb` for `rifleman`, `grenadier`, `shield_soldier` and `mg_gunner`,
built by one script on the shared rig. Once installed, the `"model"` entries in `data/enemies.json`
and the stand-in boxes (`_rifle`, `_gun`) go. Common parts: field-grey tunic and trousers, a
helmet with the flared rim but no decals, Y-straps, belt with ammunition pouches, jackboots or
ankle boots with gaiters, a bread bag. Every type has `idle`, `move` and `death`; the ones that
flinch have `hurt`.

| Type | Parts that set him apart | Clips (states from the code) | Triangles |
|---|---|---|---:|
| Rifleman | Kar98k rifle with a fixed bayonet, sling, gas-mask canister on the hip | `idle`, `move` (patrol and advance), `aim` (shouldered, plus `aim_up` and `aim_down` at ±30° for the pitch), `fire`, `bolt` (works the bolt, rifle tipped up; 1.2 s), `telegraph` (draws the bayonet back), `attack` (thrust, then recover), `hurt`, `death` | 9,000 |
| Grenadier | Stick grenades in his belt and boot, a carbine slung on his back, no rifle in his hands | `idle` (stands on a ledge, looking down), `telegraph` (draws back, grenade raised; the grenade leaves the hand at its end, `hand()`), `attack` (throw, then recover), `hurt`, `death` (may fall forward off the ledge) | 8,000 |
| Shield soldier | A steel trench shield, about 1.1 × 0.8 m, with a viewing slit, worn on the left arm; an entrenching tool on the belt | `idle` (guard), `move`, `telegraph` (pulls the shield back), `attack` (bash), `hurt`, `death` | 10,000 |
| MG gunner | Broader build in a greatcoat, an MG 42 with bipod, an ammunition belt across his chest, a spare-barrel case | `idle`, `move`, `telegraph_burst` (braced low, muzzle 0.45 m above the floor), `burst` (firing, recoil shake), `telegraph_charge` (shoulder dropped behind the gun), `charge` (a running rush), `telegraph_bundle` (bundle drawn back; it leaves `hand()` at the end), `throw`, `death`; no `hurt` (he never flinches) | 14,000 |

- **The shield** must cover the same front as today's block: the full 2.1 m body height in guard and
  during the bash, as the sentinel's does; behind and above stay open.
- **Review shots**, beside the hero at normal framing, both facings:
  - Rifleman: Village road, rifleman at x 27 and hero behind the cover at x 20. Show `aim` with
    the orange line, `bolt`, and the bayonet `telegraph`.
  - Grenadier: on the Shelled houses window ledge (x 57), seen from the floor below. Show `idle`,
    then the `telegraph` with the landing mark, then `attack`.
  - Shield soldier: on the Church square gallery (x 84). Show guard and bash facing the hero, then
    the pullback from behind.
  - MG gunner: at the Roadblock (x 120). Show `idle`, each of the three windups, `charge`, and the
    last frame of `death`.

  Each of the four must be named at a glance from its silhouette alone.

## Ruined village kit and dusk light (P50)

`art/models/level/village_kit.glb`, built by `art/source/build_village_kit.py`, replacing the castle
kit in `data/levels/outskirts.json` ("art"). **Collision stays exactly as P46 left it:** every box
keeps its size and place, and the kit's walkable tops line up with them. The boxes marked
`"plain"` (three low covers and four grenadier ledges) get kit pieces and lose the flag.

- **What the rooms become** (§12):
  - Village road: a cobbled street between house fronts, the aid station under a canvas awning
    with a lamp, and a stone garden wall as the low cover.
  - Shelled houses: broken house walls, a shell crater where the two pits are, a fallen chimney as
    the pillar, and a first-floor window with a broken sill for the grenadier.
  - Church square: the church front behind the gallery, which becomes a wooden choir loft or a
    walkway. A balcony serves the grenadier, a sandbag wall the low cover, and a fountain sits as
    background.
  - Roadblock: sandbags, a timber barrier and a wrecked cart, with the MG nest's position at the
    back. The floor stays open where the gunner fights.
  - Bell tower: the inside of a shell-holed tower. The two climbing walls are rough stone.
  - Rooftops: roof ridges and parapets on the long slab, with chimneys. A dormer serves the
    grenadier, and the crenel becomes a chimney stack.
  - Back alley: a narrow lane with washing lines, an attic window for the grenadier, and the drop
    through a broken floor.
- **Pieces and triangle limits** (one copy each; placements repeat them):

  | Piece | Each |
  |---|---:|
  | Walkable surfaces and building fronts together, in world coordinates like `LevelSurfaces` | 20,000 |
  | Church front | 4,000 |
  | House shell (broken wall) | 3,000 |
  | Bell tower inside | 4,000 |
  | Window sill, balcony or dormer (grenadier ledges) | 600 |
  | Low cover: garden wall, sandbag wall | 800 |
  | Timber barrier, wrecked cart | 1,500 |
  | Rubble, chimney, roof ridge | 1,000 |
  | Lamp, awning, fire barrel | 600 |
  | Snow drift | 400 |

  All placed instances together stay under **60,000** in the busiest shot (the old kit's working
  target), under 150,000 at most. The art may use up to four 1K CC0 maps from Poly Haven: plaster or
  brick, cobbles (the current one may stay), weathered wood and snow.
- **Dusk light** (the `"lighting"` block): cold blue-grey ambient and moon, a dark slate sky, denser
  fog with a little warm colour low down, and a few flat smoke layers behind the play plane (cheap
  unshaded cards like today's backdrop). The warm lights are the aid-station lamp and one or two
  fire barrels. Snow lies on top faces only, so ledge and floor edges stay bright against the
  darker fronts.
- **Readability** (§10): enemy tracers, aim lines and landing marks are orange and must stand out
  everywhere. Keep fires and warm light out of the riflemen's lines of fire and away from the
  grenadiers' landing zones. Wire and mines must read against the snow, so keep them dark.
- **Review shots:** the seven rooms at normal framing, with the hero at the room's entry. Then the
  Shelled houses grenadier window, the Church square cover with a rifleman's aim line showing, and
  the gunner's bundle mark across the Roadblock floor.

## Delivery checks (each of P48–P50)

1. Rebuild with a repeatable Blender CLI script and log the triangle counts per GLB.
2. Godot imports it, and the matching suite passes:
   - P48: `knight_test`, renamed for the soldier.
   - P49: `enemy_view_test`, with a case per new clip.
   - P50: `slice_test` and `model_detail_test`.
3. The rim light and the orange windup tint are checked in a window.
4. Captures at 1280×720 with 2× edge smoothing go to `out/p48-…`, `out/p49-…` or `out/p50-…`. The
   user approves the look from them before anything is installed.
5. Each outside asset gets a provenance line, and the frame time is spot-checked at 720p. P52 makes
   the full measurement.
