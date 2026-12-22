# Downlink art style

Written by Claude on 2026-12-18 (PLAN unit D7), extended the same day for the Phase 2 art pass
and the Phase 4 enemy brief (D32).
Settled decisions are in [../DESIGN.md](../DESIGN.md) §8, §9 and §13. Every outside asset gets a
line in [PROVENANCE.md](PROVENANCE.md).

## Look in one line

Small, crisp, worn military drones seen from a high fixed angle over a realistic, painted-looking planet
surface, rendered at 640×360 and upscaled without smoothing, with a pre-rendered feel in the spirit
of *Shattered Galaxy* (look only, DESIGN §1). Gunmetal friendly drones and olive-grey enemies,
teal light for friends, warm amber for anything hostile or dangerous. Humans appear only as portraits (DESIGN §2).

## Palette

Taken from `art/source/build_ships.py`, so ships, HUD and portraits share one set. Approximate sRGB
values.

| Name | Hex | Use |
|---|---|---|
| Gunmetal | about `#4E5A66` | friendly ship hulls (cool blue-grey) |
| Olive grey | about `#4A4C3C` | enemy ship hulls |
| Ceramic | `#8799A6` | ship trim and panel detail, UI panels |
| Graphite | `#161F26` | ship trim, UI backgrounds, text outlines |
| Glass | `#0A1218` | canopies, deepest shadow |
| Teal | `#055C6E` | friendly markings, wingman accents |
| Teal glow | `#09D6FA` | friendly thrusters, charge bar, link and radio light |
| Amber | `#AB300B` | enemy markings |
| Amber glow | warm orange, brighter than Amber | enemy thrusters, bolts, warnings |

Rules: friendly light is teal, hostile light is amber, never swapped. No other saturated hue on
ships. Terrain may use its own muted region colours (Canyons: dusty ochre and rust, kept darker and
less saturated than Amber so enemies stay readable).

## Ships

Redesigned on 2026-12-18 (DESIGN §13, *Ships*). D6's Kenney ships and D12's worn-metal pass on
them are replaced by the models below.

- **Forms:** realistic military VTOL drones: ducted fans or tilt-nacelles, sensor turrets, weapon
  pylons, intakes. Original designs. Copy no real aircraft and nothing from *Shattered Galaxy*.
  No cockpit canopy: they are drones, and a sensor ball or camera blister takes its place.
- **Size:** about 28 px tall at 640×360 (1.4× the D6 ships). Detail must survive that size: fan
  ducts, sensor ball, pylons and pods, intakes, two or three panel breaks. Nothing finer.
- **Colour:** muted military. Friendly hulls are Gunmetal; enemy hulls are Olive grey. Ceramic and
  Graphite are for trim and panels. Teal and Amber are small markings (a stripe, a fin tip, a
  number) plus the lights, never large areas.
- **Material:** keep D12's worn metal: pixel-scale panel and grime textures and a slight metallic
  sheen, under the current lighting. No smooth pre-rendered shading.
- **Lights:** a thruster or duct glow at each fan plus small nav lights. Friendly teal, hostile
  amber.
- **Motion:** spinning fans are the only moving part (cheap rotation, DESIGN §1). Name fan meshes
  `Fan*` so the game can spin them.
- **Silhouettes:** the leader and the fighter must differ in shape alone, in a grey thumbnail.

## Ship concept brief (assignment R2)

Codex generates one concept sheet per ship from these prompts. The user approves both before any
modelling (PLAN D15b, D15c). Files go to `art/concepts/ships/` as `leader_concept.png` and
`fighter_concept.png`. Record the generator and prompt in PROVENANCE.md. **Approval authority:
user.**

**Leader (the player's drone).** A long, sleek twin ducted-fan gunship. A narrow fuselage with a
chin sensor turret, two large ducted fans on short stub wings at mid-body, a missile pod under each
wing and a small tail with twin fins. It should read as fast and precise: the hero ship.

**Fighter (enemy grunt).** A smaller, squat interceptor drone with a boxy armoured body, four small
ducted fans at the corners (a quad layout), a single chin gun pod and a sensor blister on top. It
should read as cheap, sturdy and mass-produced.

Each sheet is 1536×1024 on a flat neutral mid-grey background, with three views of the same ship:

1. top view (plan);
2. a three-quarter view from the game's camera, an orthographic isometric view looking 35° down and
   turned 45°;
3. that three-quarter view shrunk to about 28 px tall and enlarged back up without smoothing, in the
   corner, to show how it reads in game.

Prompt (replace `<SHIP>`, `<COLOURS>` and `<NOTES>` per ship):

> Concept art sheet of an original military VTOL drone for a top-down strategy game. <SHIP>.
> Realistic, grounded military hardware, believable engineering, low-poly-friendly shapes with
> clear panel breaks, no fine greebles. Worn matte metal with light grime. <COLOURS>. Three views
> of the same drone on a flat neutral mid-grey background: a clean top view on the left, a
> three-quarter isometric view from above (camera 35° down, turned 45°, orthographic) on the
> right, and a tiny pixelated copy of the isometric view in the lower right corner. Even studio
> light, no cast background shadows. No text, no labels, no logos, no insignia, no watermark, no
> pilot or people. Not based on any real aircraft or existing game. <NOTES>

| Ship | `<SHIP>` | `<COLOURS>` | `<NOTES>` |
|---|---|---|---|
| Leader | A long sleek twin ducted-fan gunship: narrow fuselage, chin sensor turret, two large ducted fans on short stub wings, a missile pod under each wing, small twin tail fins | Cool blue-grey gunmetal hull, lighter grey trim, small teal stripe markings, glowing teal lights inside the fan ducts and small teal nav lights | Fast, precise, the hero ship |
| Fighter | A small squat interceptor drone: boxy armoured body, four small ducted fans at the corners in a quad layout, one chin gun pod, a sensor blister on top | Dark olive-grey hull, dark graphite trim, small amber markings, glowing amber lights inside the fan ducts and small amber nav lights | Cheap, sturdy, mass-produced, clearly a different silhouette from a long twin-fan gunship |

## Enemy concept brief (assignment R3)

Written by Claude on 2026-12-18 (PLAN D32, DESIGN §18). Codex generates the concepts and one
review sheet for all three (PLAN D33). The user approves the sheet before any modelling (D34).
**Approval authority: user.**

### Rules for the Phase 4 enemies

- **Same rules as *Ships* above:** olive-grey hulls, Graphite and Ceramic trim, small Amber
  markings, amber lights, worn matte metal, detail that survives game size, no canopy.
- **Told apart by outline alone.** In a grey thumbnail at game size, all five ships differ in
  shape:

  | Ship | Outline from above | Fans |
  |---|---|---|
  | Leader (approved) | long and narrow, with stub wings | two, side by side on the wings |
  | Fighter (approved) | a square box | four small ones at the corners |
  | Gun turret | a low octagonal mound | none: it sits on the ground |
  | Interceptor | a slim arrowhead | one flush in the body, one pusher duct at the tail |
  | Heavy gunship | a long, broad slab with side sponsons | two big ones in line, nose and tail |

- **Size at 640×360** (longest dimension; the fighter is about 28 px): turret about 26 px across,
  interceptor about 24 px long and about half as wide, gunship about 44 px long. D30's grey
  stand-ins and hitboxes use the same proportions to the fighter (about 0.95×, 0.85× and 1.6×).
- **The weapon shows the attack.** Turret: two short heavy barrels on its head. Interceptor: a
  small cannon in each wing root, for quick bursts. Gunship: on each side sponson, a cluster of
  short barrels splayed outward so the spread reads before it fires.
- **Hostile light.** Amber glow in every fan duct and small amber nav lights. The turret has no
  fans, so its glow is an amber sensor eye on the head and small amber lights around the base.
- **Moving parts.** Fans are named `Fan*` as before. The turret's head is the one exception to
  "fans only": it yaws to aim, as a separate mesh named `Head` with its origin on the yaw axis.
  The barrels belong to the head. Nothing else moves.
- **The turret stays low.** The top of its head is no higher than a cover rock, so a rock between
  it and the drone plainly blocks its line of fire. The base is bolted to the canyon floor, with
  short anchoring struts and dust at the foot.

### Sheet and files

Codex generates one concept per enemy from the prompt below, 1536×1024 with the same three views
as R2. Codex then composes `enemies_sheet.png`:

1. the three isometric views side by side, scaled to the sizes above;
2. beside them, the approved fighter and leader isometric views from `art/concepts/ships/` at the
   same scale;
3. a row of flat grey silhouettes of all five at game size (fighter about 28 px), enlarged back
   up without smoothing, to check the outline rule.

Files go to `art/concepts/enemies/` as `turret_concept.png`, `interceptor_concept.png`,
`gunship_concept.png` and `enemies_sheet.png`. Record the generator and prompts in
PROVENANCE.md.

Prompt (replace `<KIND>`, `<SHIP>`, `<LIGHTS>` and `<NOTES>` per enemy):

> Concept art sheet of an original <KIND> for a top-down strategy game. <SHIP>. Realistic,
> grounded military hardware, believable engineering, low-poly-friendly shapes with clear panel
> breaks, no fine greebles. Worn matte metal with light grime and dust. Dark olive-grey hull, dark
> graphite trim, a few lighter ceramic-grey panels, small amber markings. <LIGHTS>. Three views of
> the same machine on a flat neutral mid-grey background: a clean top view on the left, a
> three-quarter isometric view from above (camera 35° down, turned 45°, orthographic) on the
> right, and a tiny pixelated copy of the isometric view in the lower right corner. Even studio
> light, no cast background shadows. No text, no labels, no logos, no insignia, no watermark, no
> pilot or people. Not based on any real vehicle, weapon or existing game. <NOTES>

| Enemy | `<KIND>` | `<SHIP>` | `<LIGHTS>` | `<NOTES>` |
|---|---|---|---|---|
| Gun turret | automated military gun emplacement | A low, squat armoured gun turret bolted to rocky ground: a wide octagonal base plate with four short anchoring struts, and on top a low rounded armoured head with two short heavy barrels side by side and a sensor eye above them; the whole thing is much wider than it is tall | A glowing amber sensor eye on the head, small amber lights around the rim of the base, a faint amber glow in the muzzles | Stationary, hunkered down, dangerous at range. Clearly not a flying machine: no fans, no rotors, no legs, no wheels |
| Interceptor | military VTOL drone | A small, slim, dart-shaped interceptor drone: a narrow pointed arrowhead body with short swept wings, one lift fan set flush into the centre of the body, one ducted pusher fan at the tail, a small cannon in each wing root and a sensor blister at the nose | Glowing amber light inside both fan ducts, small amber nav lights at the wingtips | Fast and fragile: thin plates, exposed structure, light build. A clearly different silhouette from a square drone with four corner fans |
| Heavy gunship | military VTOL drone | A large, heavy gunship drone: a long, broad armoured hull with flat slab sides, two big ducted fans in line on the centreline (one at the nose, one at the tail), a heavy weapon sponson on each side carrying a cluster of five short barrels splayed outward like a fan, thick armour plates and a sensor turret under the nose | Glowing amber light inside both large fan ducts, small amber nav lights at the corners of the hull | Slow, massive and armoured, the biggest enemy. A clearly different silhouette from a square drone with four corner fans and from a slim drone with two fans side by side on stub wings |

## Base concept brief (assignment R4)

Written by Claude on 2026-12-19 (PLAN D36, DESIGN §19). Codex generates one concept per building,
a layout diagram and one review sheet (PLAN D37). The user approves the sheet before any modelling
(D44). **Approval authority: user.**

### Rules for the base buildings

- **Same world as the drones.** Worn, grounded military hardware, believable engineering,
  low-poly-friendly shapes with clear panel breaks, no fine greebles, detail that survives game
  size. Original designs, copied from no real base and from nothing in *Shattered Galaxy*. No
  people, no drones and no vehicles on the sheet (DESIGN §2): the base is machine-run.
- **Colour.** The buildings are friendly, so they use the friendly palette: Gunmetal walls,
  Ceramic panels, Graphite trim, small Teal markings (a stripe, a number block) and Teal glow for
  every light. **No Amber anywhere on the base**, not even a forge or furnace glow: Amber means
  hostile (see *Palette*). Warm light comes only from the sun.
- **Lit and sealed.** One model per building covers both states, with no extra mesh:
  - **Sealed:** heavy blast shutters closed over the door or bay, every light off, the glass dark,
    dust and grit collected on the roof and at the foot. It reads as a building nobody has
    powered up yet.
  - **Lit:** the same building with the shutter raised, a bright interior seen through the
    opening, and the teal lights on: strip lights along the roof edge, door frame and apron, and
    small nav lights.
  - The shutter is its own mesh named `Shutter`, with its origin at the top of the opening so it
    can slide up. Lights are meshes with emissive Teal glow named `Light*`. The Launch pad has a
    `Light*` set and no shutter.
  - Dust drift on sealed buildings is a Godot particle effect (`data/fx.json`), not part of the
    model.
- **One front.** Each building has one opening (shutter) face, which turns toward the open floor:
  buildings on the left half of the shelf face lower-right on screen, those on the right half face
  lower-left, and the top ones face down the screen. The back and the far side can be plain.
- **Low and legible.** Nothing is tall enough to hide the drone for long: every roof is at most
  2.6 units high (about 46 px at game size), and the Lounge's radio mast is the only thing taller
  (3.4). The drone flies in front of buildings, never behind them (the layout puts them on the far
  and side edges).
- **Told apart by outline alone.** In a grey thumbnail at game size, the five buildings differ in
  shape:

  | Building | Outline | Distinct features |
  |---|---|---|
  | Launch pad | a flat round disc, the only low one | raised rim, centre ring marking, three low light pylons around the edge, a small control kiosk to one side |
  | Fabricator | the tallest block, with a crane arm | a square factory hall under a flat roof, a gantry arm reaching out over the apron, a roof vent stack |
  | Armory | a low, wide bunker | sloped, thick-plated roof, a heavy wide shutter, a row of short roof hatches |
  | Lounge | a compact cube with a mast | a small cube-shaped hut, a radio mast and a dish on the roof, a small door instead of a bay |
  | Garage | a long hangar with a rounded roof | a barrel-vaulted roof, the widest opening, a rail track running out of it across the apron |

### Size and scale

World units are the game's (the camera shows about 21.6 px a unit across the screen). The fighter,
about 28 px long, is the scale reference. Sizes are the model's own width (along its front) by depth,
turned 45° to the camera like the ships, so the screen width is about (width + depth) × 15 px.

| Building | Footprint (width × depth) | Roof height | Screen width at 640×360 |
|---|---|---|---|
| Launch pad | 5.0 across, 0.3 tall | 0.3 (kiosk 1.0) | about 108 px |
| Fabricator | 5.0 × 4.0 | 2.6 | about 138 px |
| Armory | 4.5 × 4.0 | 2.2 | about 130 px |
| Lounge | 4.0 × 4.0 | 2.0 (mast 3.4) | about 122 px |
| Garage | 5.5 × 4.0 | 2.4 | about 145 px |

### The base shelf (layout sketch)

The shelf is one fixed screen, the same camera and bounds as a Canyons room: the playable floor is
a rectangle in screen axes, **u** across (±12) and **v** down (±11), measured in world units from
the centre, as in `data/rooms.json`. The far edge (top) and the sides rise to cliff walls from the
Canyons kit, and the near edge (bottom) drops to the riverbed, as in the battle rooms (§13). The
middle is open floor.

| Spot | Centre (u, v) | Zone (centre, radius) | Opens |
|---|---|---|---|
| Launch pad | (0, 5.5) | on the pad, radius 2.0 | from the start |
| Fabricator | (−6.5, −8.0) | (−6.5, −3.2), 1.8 | first arrival at the base |
| Armory | (6.5, −8.0) | (6.5, −3.2), 1.8 | sealed through Phase 5 |
| Lounge | (−9.0, 1.5) | (−4.4, 1.6), 1.8 | sealed through Phase 5 |
| Garage | (8.4, 1.5) | (3.4, 1.6), 1.6 | sealed through Phase 5 |

A new drone arrives at (0, −0.5). D40 owns the final positions in `data/base.json` and may shift
a spot by up to 1 unit to fit the real terrain. The sketch, two characters a unit across and one
row for two units down:

```
 u -12                       0                        +12
+-------------------------------------------------+  v -11  (far cliffs)
|     ############              ############      |
|     #FABRICATOR#              ###ARMORY###      |
|     ############              ############      |
|         [fab]                     [arm]         |
|############                      ############## |
|##LOUNGE####                      ###GARAGE##### |
|############  [lng]          [gar]############## |
|############       oooooooooo     ############## |
|                   oooPADoooo                    |
|                   oooooooooo                    |
|                                                 |
+-------------------------------------------------+  v +11  (drop to the riverbed)
```

### Sheet and files

Codex generates one concept per building from the prompt below, 1536×1024. Each shows the
building's top view on the left, the **sealed** isometric view above and the **lit** isometric view
below on the right, and a tiny pixelated copy of both in the lower right corner. The Launch pad
is open from the start, so its sheet shows the lit state twice: the upper view is the pad with
its lights off and dusty (a spare, not used in game), the lower is lit. Codex then composes
`base_sheet.png`:

1. the five buildings' sealed and lit isometric views, scaled to the sizes above, with an
   approved fighter isometric view from `art/concepts/ships/` beside them as the scale reference;
2. a row of flat grey silhouettes of all five at game size (fighter about 28 px), enlarged back
   up without smoothing, to check the outline rule;
3. the layout, `base_layout.png`: a flat top-down diagram drawn by script from the table above,
   with the shelf rectangle, cliff side, riverbed side, the five footprints and zones (the pad's
   ring included), the drone's arrival spot and plain text names (this one image may carry text).

Files go to `art/concepts/base/` as `pad_concept.png`, `fabricator_concept.png`,
`armory_concept.png`, `lounge_concept.png`, `garage_concept.png`, `base_layout.png` and
`base_sheet.png`. Record the generator and prompts in PROVENANCE.md.

Prompt (replace `<KIND>`, `<BUILDING>` and `<NOTES>` per building):

> Concept art sheet of an original <KIND> for a machine-run military forward base on a dead
> planet, for a top-down strategy game. <BUILDING>. Realistic, grounded military engineering,
> low-poly-friendly shapes with clear panel breaks, no fine greebles. Worn matte metal and
> concrete with light grime and dust. Cool blue-grey gunmetal walls, a few lighter ceramic-grey
> panels, dark graphite trim, small teal markings. Three views of the same building on a flat
> neutral mid-grey background: a clean top view on the left; on the right two three-quarter
> isometric views from above (camera 35° down, turned 45°, orthographic), one above the other. The
> upper view is SEALED: heavy blast shutters closed, every light off, glass dark, dust and grit
> collected on the roof and around the foot. The lower view is LIT: the same building with the
> shutter raised, a bright interior visible through the opening and glowing teal lights along the
> roof edge, door frame and apron. In the lower right corner, a tiny pixelated copy of both
> isometric views. Even studio light, no cast background shadows. Only teal light: no orange, red
> or amber glow anywhere. No text, no labels, no logos, no insignia, no watermark, no people, no
> drones, no vehicles. Not based on any real base or existing game. <NOTES>

| Building | `<KIND>` | `<BUILDING>` | `<NOTES>` |
|---|---|---|---|
| Launch pad | drone launch pad | A flat round launch pad about five metres across: gunmetal deck plates with a raised rim, a ceramic-grey painted ring marking and a centre cross, three low light pylons spaced around the edge, short cable conduits running off one side, and a small low control kiosk beside it | The only flat, round building: the lower, LIT view is the one that matters. Make the upper view the same pad with lights off and dust, not a shutter. Nothing taller than the kiosk |
| Fabricator | drone fabrication hall | A square factory hall under a flat roof with a wide rolling shutter on the front, a gantry crane arm reaching out over the apron in front of it, a tall vent stack on the roof and a row of thick pipes along one side | The tallest building. Reads as a place that makes and repairs parts. Interior glow behind the raised shutter is teal-white, not orange |
| Armory | armoured weapons bunker | A low, wide armoured bunker with a thick sloped roof, a heavy wide blast shutter on the front, a row of short sealed roof hatches and angled armour plates on the corners | Low and heavy, the widest low profile. Looks like it stores weapons, with no weapons shown |
| Lounge | radio and crew hut | A compact cube-shaped hut with a small armoured door on the front, a lattice radio mast and a small dish on the roof, and a few narrow slit windows | The smallest and friendliest building, the pilots' radio room. Narrow windows glow teal when lit. The mast is the only thing taller than the roof line |
| Garage | drone hangar | A long hangar with a barrel-vaulted roof, a very wide opening with a heavy rolling shutter on the front, a pair of rails running out of the opening across the apron, and a row of small roof lights | The widest building. Reads as a place that houses vehicles, with none shown. Rails end in the apron |

## Terrain (Canyons)

- **Texel density:** about one texel per screen pixel at 640×360 from the game camera. Small
  textures, nearest filtering, so the ground does not shimmer as ships move.
- **Colour:** muted and realistic. Dusty ochre and rust, always darker and less saturated than
  Amber. Poly Haven photo textures are reduced to this palette by script, never used raw.
- **Shading:** a fixed mid-afternoon sun at about 45°, warm but not golden, cool fill in shadows,
  live shadows, light dust haze toward the far cliffs.
- **Cliffs:** modular segments (straight, corner, slope) built by a Blender script, with strata
  running horizontally. Far edges only; near edges drop to a riverbed.
- **Scatter:** scanned rocks, craters, wrecked machine parts. No plants. Scatter never hides a ship:
  keep it under ship hover height.

### Dead relay landmark

Archived brief. The user discarded this landmark on 2026-12-18.

Use the far rim for one bent relay mast with a torn mounting plate and a snapped, slack cable
against the cliff face. Use dull graphite or weathered metal without powered lights. Break up
the ridgeline around the mast. Bake the pale dry wash into the floor in broad, muted strokes so
it leads toward the relay and leaves teal and amber readable in combat. See [DESIGN §14](../DESIGN.md#14-canyons-landmark-pass).

## Effects

- **Flipbooks** (explosions, impacts, static burst): rendered in Blender, shown on camera-facing
  billboards, drawn at the same pixel size as the 3D (no smooth sprites over crisp ships). Fire and
  sparks warm; the link-lost static teal.
- **Particles** (trails, exhaust, dash, dust): small square sprites, counts capped and tuned in
  `data/`.
- Friendly effects lean teal, hostile ones amber, explosions neutral fire.

## Interface: glass cockpit

The next interface pass follows [DESIGN §16](../DESIGN.md#16-glass-cockpit-interface).
Treat the screen as the pilot's live drone feed. Use translucent edge panels with crisp,
non-pixel type and fine rules. Give dialogue and longer copy a darker backing. Reserve the
center for the feed and reticle. Give the critical hull strip both amber color and a legible
label. Apply the same type, panel treatment and control states to combat, title, briefing and
results. Draw interface elements at output resolution while the world keeps its pixel treatment.

### Installed D13–D20 baseline

- The HUD is a telemetry feed: Graphite panels, thin Teal glow edge lines, a faint scanline
  texture, corner brackets instead of full boxes. Hostile information in Amber.
- Everything on the 640×360 grid, scaled with the game. One CC0 pixel font (Kenney font pack).
  No smooth fonts on top of the pixel image.
- The charge bar is Teal glow. The cursor is a small Teal pixel reticle.
- Original look only: nothing from the *Shattered Galaxy*, *Hades* or *Final Fantasy XIII* UI.

### Combat HUD states

- **Charge cells:** outline for empty, dim fill for recharging, solid teal with a bright edge for
  ready. Use a brief flash when a cell finishes charging.
- **Reticle:** a small teal notch for missile charge readiness. Keep the aiming center fixed.
- **Hull:** a short, thick bar beside the charge cells. Show a steady amber warning icon at
  critical hull.
- **Hostile bars:** keep the dark backing. Use muted amber for full hull and brighter amber for
  damaged hull.

## Portraits

Painted busts of the carrier's pilots and operator, seen on the radio screen. They are the only
humans in the game.

**Style:** painted, soft brush, readable shapes, no photo realism, no anime outline. A single
cool-teal key light from the radio screen on one side and a warm amber rim from the other, over a
dark graphite background with a faint scanline or signal-noise texture. Adults of varied ages, build
and skin tones; practical flight-deck clothing in ceramic, graphite and one teal accent. No logos,
no text, no real people, no franchise costume or insignia.

**Format (for each person):**

- Master 512×512, bust and shoulders, head about 60% of the frame height, eyes on the upper third
  line, looking slightly past the camera. Transparent corners are not used: the dark background is
  part of the image.
- Shown in game at 128×128 (or the nearest integer multiple of the internal resolution), upscaled
  without smoothing, so faces must survive a 4× reduction: strong eye and mouth shapes, no fine
  detail in the mouth.
- **Six frames:** three moods, each with a closed-mouth and an open-mouth (talking) frame.

| File | Mood | Mouth |
|---|---|---|
| `<name>_neutral_closed.png` | calm, attentive | closed |
| `<name>_neutral_open.png` | calm, attentive | open |
| `<name>_worried_closed.png` | brows raised and drawn together, tense jaw | closed |
| `<name>_worried_open.png` | same | open |
| `<name>_angry_closed.png` | brows lowered, set jaw | closed |
| `<name>_angry_open.png` | same | open |

- Within one person the six frames share the same pose, crop, lighting, clothing and background
  pixel for pixel. Only the eyebrows, eyes and mouth change.
- Dialogue alternates the closed and open frames of the current mood while text types, then rests on
  closed.
- Files go in `art/portraits/<name>/`. A grey placeholder bust (same 512×512) is used until the user
  approves the real set.

## Delivery and approval

Each portrait assignment names its ID, allowed paths, the six file names above and **Approval
authority: user**. Codex generates from the prompt, checks size (512×512), that the six frames match
outside the face, and that no text or logo appears, then records the generator and prompt in
PROVENANCE.md. Installation waits for the user's approval of that exact revision.

## Carrier operator: Ines Varga

Approved by the user on 2026-12-18. She runs the carrier's flight deck and speaks the radio
briefings. Woman in her 50s, close-cropped grey-streaked dark hair, tired but steady eyes, a few
lines at the mouth. Ceramic flight-deck jacket with a teal collar and a slim headset. Manner: dry and
economical, calls pilots by callsign, hides worry behind routine. Her moods: neutral is her default,
worried slips out only when a drone is in trouble, angry is controlled and quiet.

### Portrait prompt (assignment R1)

Use the same base prompt for all six frames and change only the last line. Generate the neutral
closed-mouth frame first and approve it with the user before the other five, then derive each
other frame from it (image edit, same seed or reference) so everything outside the face is identical.

> Painted bust portrait of Ines Varga, a woman in her 50s with close-cropped dark hair streaked grey,
> tired steady eyes and faint lines around the mouth, wearing a ceramic grey flight-deck jacket with
> a teal collar and a slim headset. Soft-brush painterly style, readable shapes, no photorealism, no
> anime outline. Head and shoulders, head about 60% of the frame height, eyes on the upper third
> line, looking slightly past the camera. Cool teal key light from a radio screen on her left, warm
> amber rim light on her right, dark graphite background with a faint scanline signal-noise texture.
> Square 512×512. No text, no logos, no insignia, no watermark. Expression: <EXPRESSION>

| Frame | `<EXPRESSION>` |
|---|---|
| neutral_closed | calm and attentive, lips closed |
| neutral_open | calm and attentive, mouth slightly open mid-word |
| worried_closed | brows raised and drawn together, tense jaw, lips closed |
| worried_open | brows raised and drawn together, tense jaw, mouth slightly open mid-word |
| angry_closed | brows lowered, set jaw, lips pressed, controlled not shouting |
| angry_open | brows lowered, set jaw, mouth slightly open mid-word, controlled not shouting |

Files: `art/portraits/ines/ines_<mood>_<closed|open>.png`.

## First wingman: Sefa Marlow (D55)

Draft written by Claude on 2026-12-22 (DESIGN §20). **Approval authority: user**, on the pilot and
the lines. Not approved yet.

### Pilot

Sefa Marlow flies the first Ravager remotely from the carrier. The drone in battle is unmanned, so
Sefa survives its loss. The surface Lounge is a radio room, where Sefa speaks as a portrait.

**Voice:** friendly, quick and plain-spoken, with short sentences and a light joke. Where Ines is
dry and procedural, Sefa talks like a teammate. Sefa calls the player "Lead".

**First Lounge visit:** `data/dialogue/lounge_first.json`, speaker id `sefa`. No portrait art is
needed yet: the dialogue box draws its grey placeholder bust when the files are missing.

### Ship stand-in

Reuse the approved leader model. No new model or texture.

- **Size:** 0.85× the leader, about 24 px at 640×360.
- **Styling cue:** one flat crossbar across the tail, made from a Godot box mesh. It extends about
  2 px past each tail fin, turning the tail into a clear T. Ceramic bar, Teal glow tips about
  2×2 px each.
- **Colour and motion:** keep the leader's Gunmetal hull, teal lights and spinning fans. No Amber.
- **Readability check:** in a grey thumbnail at game size, the smaller hull and T tail must set it
  apart from the leader. Check again from several headings over the canyon floor. If the bar
  disappears, thicken it before adding anything else.
