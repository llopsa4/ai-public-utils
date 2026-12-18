# Red Earth art style

The look of the game, its palettes and the portrait prompt format. Written by Claude for PLAN unit S12
on 2026-12-10, from DESIGN §3, §4, §14 and §15. Where a rule conflicts with DESIGN, DESIGN wins.
Every outside asset and every generated image gets a line in [PROVENANCE.md](PROVENANCE.md).

## The look (DESIGN §14)

PS1-inspired, not a strict copy. Readability and low build cost come first.

- **3D render:** 854×480, upscaled to the window with nearest filtering. Never smooth the upscale.
- **Models:** low-poly. Quaternius models are used as they come. There is no polygon budget beyond the
  laptop budget in [HARDWARE.md](../../HARDWARE.md).
- **Textures:** low-resolution, nearest filtering, no mipmap blur. A wall or ground texture is 64×64 or
  128×128. A character texture is at most 256×256.
- **Lighting:** per-vertex only. Each area has one key colour and one fill colour.
- **Fog:** humid haze in the jungle, darkness in the tunnels (palettes below).
- **Shadows:** blob shadows only.
- **Dropped on purpose:** vertex wobble, affine texture warping and 15-bit dithering.
- **Readability over mood:** a guard, a vision cone, a body or a hiding spot must read at 854×480
  through the fog. If an area's palette hides them, brighten the gameplay object, not the fog.
- **Original look (DESIGN §1):** nothing may resemble the *Metal Gear* codec screen or radar.
  That means no green monochrome screen, no scan lines and no wire-frame radar.

## Area palettes

The visual pass keeps the 854×480 world render, nearest filtering, per-vertex lighting and blob
shadows. Use weathered surfaces and material-specific texture, not a single grain across the scene.
Give the camp layered broadleaf crowns, irregular red-earth trails, warm bamboo, and worn woven
roofs. Keep tall grass distinct from decorative undergrowth. In the tunnel, use warm lamp pools,
visible red clay and enough fill to separate Khai, guards and doorways from the walls.

Keep the approved portrait art, outfits, rigs and motion clips. Use cloth seams and restrained
tonal variation to improve character silhouettes. Use warm charcoal, faded brass, parchment text
and clear focus borders across the title, HUD and radio. The sensor, alert, and interaction cues
retain their meanings. Camera adjustments are limited to framing within existing zones.

Review the look in a separate playable copy before integration. Match the baseline and candidate
camera and gameplay pose for the camp, tunnel junction and rice store. Review the title, HUD and
a fully displayed radio line at 1280×800. The user approves the sample before its art is installed.

Each area uses a limited palette. The colours below are the anchors. Textures may use shades between
neighbouring anchors, but no new hues. The first half's other areas (rubber plantation, rice paddies
and hamlets) get their palettes when they are designed.

### Jungle camp (the slice)

| Role | Hex |
|---|---|
| Deep canopy | `#1F3A24` |
| Leaf | `#3F6B35` |
| Sunlit leaf | `#7A9A4A` |
| Bark and timber | `#4A3A2A` |
| Laterite path | `#9A4A2C` |
| Thatch and bamboo | `#B39A62` |
| Shadow | `#141A14` |
| Humid haze (fog) | `#A7B49A` |

Key light warm white `#F2E8C8`, fill green-grey `#5E6E58`.

### Tunnels (the slice)

| Role | Hex |
|---|---|
| Laterite wall | `#8A3A22` |
| Dark clay | `#4E1F14` |
| Damp floor | `#3A3330` |
| Timber prop | `#5A4430` |
| Lamp flame | `#E0A040` |
| Lamp glow | `#F4D58A` |
| Deep shadow | `#120806` |
| Darkness (fog) | `#0A0605` |

Key light lamp amber `#E0A040`, fill dark red `#3A1810`. Away from lamps the tunnels fall to the fog
colour within a few metres.

### Interface and radio screen

| Role | Hex |
|---|---|
| Panel background | `#101012` |
| Panel frame | `#3A3A3E` |
| Body text | `#E8E0CC` |
| Speaker name and frequency | `#C8643A` |
| Dim text | `#8A8478` |

Alert colours belong to the HUD units (S5, S7) and are not set here.

## 3D characters (S4)

- **Body:** the Quaternius Universal Base Characters Superhero male.
  - **Khai** is slimmed toward his bones. The user asked for a leaner Khai on 2026-12-10.
  - **The guerrilla** keeps the original muscular build.
- **Height in game:** scaled to 0.92, about 1.67 m.
- **Textures:** one 256×256 skin texture per character, with the clothes painted in. The gear uses
  an 8×8 palette. Filtering is nearest. There are no normal or roughness maps.
- **Khai:** black cadre shirt `#26231F` with long sleeves, dark khaki trousers `#4A4234`, a checked
  scarf (`#1A1A1A` and `#D8D4C8`), a canvas strap `#8A7A56`, parted black hair `#15120F`, and bare
  feet with dark soles.
- **Guerrilla:** dark jungle-green shirt `#3C4630` with rolled sleeves, black trousers rolled to
  mid-calf, a soft jungle hat `#4A5236`, khaki chest pouches and a dark belt, and buzzed hair.
- Shirt and trousers must stay different enough to read apart at 854×480.
- Rebuild with `art/source/build_characters.py` (see [DEVELOPMENT.md](../DEVELOPMENT.md)).

## Portraits (DESIGN §15)

### Format

- **Size:** 128×128 pixels, shown on the radio screen at an integer scale with nearest filtering (3×
  at 1080p).
- **Framing:** head and shoulders in three-quarter view. The eyes sit about 40% from the top, and
  the shoulders are cut by the bottom edge.
- **Facing:** Khai (FERRYMAN) sits on the left of the radio screen and faces right. Callers sit on
  the right and generally face left. Hale faces screen-right in all three approved portraits.
  Every expression of one character keeps the same facing and framing.
- **Style:** painted pixel art. It is a hand-painted portrait reduced to a pixel grid. Shading is in
  small painted colour clusters, with a dark outline only where a form needs separating. The palette
  is about 32 colours per portrait, with no dithering patterns and no blur.
- **Background:** flat `#404040` with nothing on it, so the radio screen controls the backdrop. Codex
  removes it to transparency.
- **Expressions:** neutral, angry and sad for each main character. The face, hair, clothes and
  lighting stay identical across the three. Only the expression changes.
- **Tone:** grounded and humane, with realistic proportions and period-accurate 1968 clothing.
  Vietnamese and American faces are drawn with the same care. No caricature and no exaggerated
  features.
- **Never:** text, logos, readable name tapes or unit patches, frames, borders, scan lines, a monochrome
  tint, or anything that recalls a *Metal Gear* codec portrait.

### Generation procedure (Codex, S13)

1. Generate the **neutral** portrait at high resolution (1024×1024) from the style block plus the
   character block plus the neutral line.
2. Reduce it to 128×128 with nearest-neighbour sampling, quantize to about 32 colours, and clean up
   stray pixels by hand (Krita) where needed.
3. After the user approves the neutral, make **angry** and **sad** as edits of the approved
   high-resolution neutral. Use it as the reference image so the face stays the same, then reduce
   them in the same way.
4. Files: `art/portraits/<character>_<expression>.png` (for example `khai_neutral.png`). The
   high-resolution sources go in `art/portraits/source/`. Each one gets a line in PROVENANCE.md with the
   tool, the date and the prompt's heading here.

### Prompt structure

Every prompt is: **style block** + **character block** + **expression line**, in that order and
unchanged. The edit prompts in step 3 use the expression line alone, prefixed with "Same person, same
framing, same clothes and lighting; change only the expression:".

### Style block (shared)

> Head-and-shoulders portrait for the radio screen of a late-1990s 3D stealth game. Painted pixel
> art: a hand-painted portrait reduced to a coarse pixel grid, visible square pixels, soft painted
> shading in small colour clusters, a limited palette of about 32 muted colours, no dithering, no
> blur. Three-quarter view, eyes about 40% from the top, head and shoulders filling the frame,
> shoulders cut by the bottom edge. Realistic proportions, serious and humane tone, 1968 Vietnam War
> period clothing. Soft warm key light from the front side, cooler shadow side. Flat plain #404040
> background with no scenery, gradient, frame, border, scan lines or text. No logos, no readable
> insignia or name tapes.

## Character prompts

### Khai (Le Van Khai, as FERRYMAN)

Identity choices made for these prompts (the user approves or changes them before or during S13): about
20 years old, lean and wiry, dressed as a guerrilla cadre for the infiltration.

**Character block:**

> Le Van Khai, a Vietnamese man of about 20, lean and wiry from a childhood on the streets, sun-browned
> skin, short untidy black hair, an angular face with high cheekbones, watchful dark eyes. He wears a
> faded black collarless cotton shirt, a black-and-white checked cotton scarf loosely knotted at the
> neck, and a worn canvas webbing strap across one shoulder. Dust and red clay on the collar. He faces
> toward the right of the image.

**Expression lines:**

- **Neutral:** Calm and guarded, mouth closed, eyes alert, listening carefully and giving nothing away.
- **Angry:** Controlled anger, jaw clenched, brows drawn down, eyes narrowed and hard, nostrils
  slightly flared, not shouting.
- **Sad:** Quiet grief, eyes lowered, inner brows raised, mouth slightly open, face slack with
  exhaustion.

### Hale (Major Thomas Hale, US Army)

Identity choices made for these prompts (the user approves or changes them before or during S13): a
white American in his late forties, in field uniform at a radio post.

**Character block:**

> Major Thomas Hale, a white American US Army officer in his late forties, broad-shouldered, square
> jaw, clean-shaven, short greying side-parted hair, lines around the eyes, pale skin tanned and
> weathered by the sun. He wears a 1968 olive-green jungle fatigue shirt with the sleeves rolled, a
> small subdued black oak-leaf rank badge on the collar, no readable name tape, and a radio headset
> with one earpiece pushed back. His shoulders sit naturally and his head turns toward the right
> edge of the image.

**Expression lines:**

- **Neutral:** Calm and warm, a faint fatherly half-smile, steady reassuring eye contact. A man you
  would trust.
- **Angry:** Cold anger, lips pressed thin, a hard level stare, a faint flush at the neck, the warmth
  gone.
- **Sad:** Tired regret, eyes cast down, heavy lids, mouth set, an old man for a moment.

## Other characters

Hanh, Dr. Mai, Barrow and Ruiz get portraits when their story units need them (Phase 2). Add a
character block and three expression lines for each here, in the same format, before Codex
generates them.
