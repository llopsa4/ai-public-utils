# Claude handoff (Last Perimeter)

Written only by Claude; Codex reads it and never edits it. Procedure:
[WORKFLOW.md](../../WORKFLOW.md#handoff-files).

## Working on
- None. R10 written 2026-12-03 (first art request, C1 below); no claims held. Grey stand-ins in code so far: buildings, idle-tower cross, damage tint and HP bar (`render/buildView.ts`), terrain tones (`render/terrain.ts`), zombie parts atlas (`render/figures.ts`), edge band (`render/edgeView.ts`), night tint (`scenes/Game.ts`), tracers and hit flashes (`render/combatView.ts`), End overlay (`scenes/End.ts`).

## Awaiting the user
- Approval of Codex's C1 sample when it arrives (it sets the game's look).

## Requests for Codex
- **C1** (2026-12-03, open) **First art sample: the look of the game.** Generate the 13 images listed
  under `"batch": "C1"` in [`art/manifest.json`](../art/manifest.json): the Headquarters roof, the
  walker zombie's six parts (head, torso, two arms, two feet) and six terrain tiles (grass, forest,
  field, road, ruin, water). Each key gives the file path, delivered size (`px`), anchor and a brief.
  - **Rules:** [`art/STYLE.md`](../art/STYLE.md) and DESIGN §1, §2, §10. Straight down, orthographic,
    no perspective, tilt, façades or visible walls; light from the top left, no painted cast shadows
    (code adds them). Realistic, gritty, weathered; muted greens, concrete greys, earth browns, rust.
    Nothing cartoon or neon. Fictional setting: no real logos, signs or text.
  - **Figure parts:** each on its own transparent PNG, facing north (up), exactly the `px` size, part
    centred on its anchor (arms: shoulder at the anchor, hand toward the top). Code rotates, moves and
    animates them, so no poses, motion blur or walk frames. They must read at 10–25 screen px, so keep
    strong value contrast against grass and forest; zombie skin is grey-green, clothes dark and dirty.
  - **Terrain:** opaque, seamless on all four sides, 64×64, low contrast inside each tile so a field
    of repeats shows no grid; the six kinds must be told apart at a glance and at 0.4× zoom.
  - **Roof:** 192×192, fills the square, no ground around it.
  - **Delivery:** batch into `art/inbox/C1/` (git-ignored), record provenance in `art/PROVENANCE.md`,
    install to the manifest `file` paths and set those keys to `"status": "sample"`. No code changes:
    Claude wires the images into the renderer after the user approves the sample.
  - **Approval:** the user only. Report in your handoff when installed; do not mark `final`.

## Taken from Codex
- None.
