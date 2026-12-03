# Last Perimeter art style

Rules for every image in the game. Codex generates and installs art from Claude's prompts; Claude
draws only grey code stand-ins ([AGENTS.md](../AGENTS.md)). Decisions behind these rules: DESIGN §1,
§2, §10.

## Camera

- **Straight down, orthographic.** Every image is drawn as seen from directly above, with no
  perspective, no tilt and no visible walls or façades. Light comes from one fixed direction (top
  left); shadows are added in code, not painted in, unless the manifest key says otherwise.
- Buildings: roof and footprint only (roof material, vents, debris, patches).
- Figures: separate parts (head, torso and shoulders, left arm, right arm, left foot, right foot,
  optional clothing or gear layers), each on its own transparent image, drawn facing up (north) so
  code can rotate them. No walk cycles, no directional sheets.

## Look

- Realistic, gritty, weathered; not cartoon, not neon.
- Palette: muted greens, concrete greys, earth browns, rust, dark forest tones; warm light only from
  artificial sources and fire.
- Readability first: zombies, walls and towers must stay distinct from terrain at every zoom, and at
  night.

## Files

- One manifest key per image in `art/manifest.json` (created with the first art request, PLAN R10),
  with size, anchor and status (`placeholder` / `final`).
- Batches arrive in `art/inbox/<batch>/` (git-ignored); provenance goes to `art/PROVENANCE.md`.
- Free tools only.
