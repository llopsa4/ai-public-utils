# Last Perimeter art style

Rules for every image in the game. Codex generates and installs art from Claude's prompts; Claude
draws only grey code stand-ins ([AGENTS.md](../AGENTS.md)). Decisions behind these rules: DESIGN §1,
§2, §10.

## Camera

### Buildings

Draw buildings from the south, looking north at about 60° above horizontal (view B, DESIGN §1).
Use orthographic projection and zero yaw. An east–west roof edge runs horizontally across the
screen. The roof occupies most of the sprite, with the south face beneath it. The comparison's
Storage shed has an open loading bay and stacked crates. The Workshop has a sawtooth roof and
a chimney that rises above its outline.

Keep the building on a transparent background. Match its width to the square ground footprint
and anchor its lower centre to the footprint's south edge. The sprite height follows the building.
Wall segments should join along both grid axes, and a ground-level trap should be low enough for a
zombie walking over it to remain visible. Check role and silhouette on terrain at 1× and 0.4× zoom.

### Terrain and figures

Draw terrain and figures straight down at 90°, north up. Figures use separate transparent parts
for head, torso and shoulders, arms, feet, and optional clothing or gear. Each part faces north
so code can rotate and animate it.

Light comes from the top left. The renderer adds cast shadows unless the manifest entry specifies
painted shadows.

## Look

- Realistic, gritty, weathered; not cartoon, not neon.
- Palette: muted greens, concrete greys, earth browns, rust, dark forest tones; warm light only from
  artificial sources and fire.
- Readability first: zombies, walls and towers must stay distinct from terrain at every zoom, and at
  night.

## Files

- One manifest key per image in `art/manifest.json` (created with the first art request, PLAN R10),
  with size, anchor and status (`placeholder` / `sample` / `final`).
- Batches arrive in `art/inbox/<batch>/` (git-ignored); provenance goes to `art/PROVENANCE.md`.
- Free tools only.
