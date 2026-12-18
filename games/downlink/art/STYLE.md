# Downlink art style

Written by Claude on 2026-12-18 (PLAN unit D7), extended the same day for the Phase 2 art pass.
Settled decisions are in [../DESIGN.md](../DESIGN.md) §8, §9 and §13. Every outside asset gets a
line in [PROVENANCE.md](PROVENANCE.md).

## Look in one line

Small, crisp, worn machines seen from a high fixed angle over a realistic, painted-looking planet
surface, rendered at 640×360 and upscaled without smoothing, with a pre-rendered feel in the spirit
of *Shattered Galaxy* (look only, DESIGN §1). Cool grey-teal hardware, warm amber for anything
hostile or dangerous. Humans appear only as portraits (DESIGN §2).

## Palette

Taken from `art/source/build_ships.py`, so ships, HUD and portraits share one set. Approximate sRGB
values.

| Name | Hex | Use |
|---|---|---|
| Ceramic | `#8799A6` | ship hulls, UI panels |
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

- One shared palette and a chunky silhouette that reads at about 20 px tall in the 640×360 frame.
- Two glow points per ship at the thrusters. Friendly teal, hostile amber.
- CC0 bases (Kenney, Quaternius) are restyled in Blender; signature ships come later (DESIGN §9).
- **Worn metal (Phase 2):** shapes unchanged. Replace the flat colours with small pixel-scale panel
  and grime textures, a slight metallic sheen and lower saturation. Ceramic and Graphite stay the
  base; Teal and Amber become accents and glow only. Judge it side by side with the D6 look.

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

## Effects

- **Flipbooks** (explosions, impacts, static burst): rendered in Blender, shown on camera-facing
  billboards, drawn at the same pixel size as the 3D (no smooth sprites over crisp ships). Fire and
  sparks warm; the link-lost static teal.
- **Particles** (trails, exhaust, dash, dust): small square sprites, counts capped and tuned in
  `data/`.
- Friendly effects lean teal, hostile ones amber, explosions neutral fire.

## Interface: remote-link console

- The HUD is a telemetry feed: Graphite panels, thin Teal glow edge lines, a faint scanline
  texture, corner brackets instead of full boxes. Hostile information in Amber.
- Everything on the 640×360 grid, scaled with the game. One CC0 pixel font (Kenney font pack).
  No smooth fonts on top of the pixel image.
- The charge bar is Teal glow. The cursor is a small Teal pixel reticle.
- Original look only: nothing from the *Shattered Galaxy*, *Hades* or *Final Fantasy XIII* UI.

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
