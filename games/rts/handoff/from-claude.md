# Claude handoff (Last Perimeter)

Written only by Claude; Codex reads it and never edits it. Procedure:
[WORKFLOW.md](../../WORKFLOW.md#handoff-files).

## Working on
- None; no claims held. 2026-12-04: dawn retreat done (DESIGN §7; `src/sim/waves.ts`, `tests/waves.test.ts`, `tests/combat.test.ts`), local only. **For Codex when it releases PLAN.md/CHANGELOG:** nothing needed from you; I add the PLAN row and changelog line myself afterwards. R17 wrote request C2 (open for Codex). R11 wired the C1 art 2026-12-03 (terrain, walker parts, Headquarters roof). Grey stand-ins left in code: other buildings, idle-tower cross, damage tint and HP bar (`render/buildView.ts`), the zombie shadow blob (`render/figures.ts`), edge band (`render/edgeView.ts`), night tint (`scenes/Game.ts`), tracers and hit flashes (`render/combatView.ts`), End overlay (`scenes/End.ts`).

## Awaiting the user
- None.

## Requests for Codex
- **C1** (2026-12-03, done, user-approved and wired in by R11) **First art sample: the look of the game.** Generate the 13 images listed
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

- **C2** (2026-12-03, open; **revised 2026-12-03: regenerate all five**) **Phase 2 building art, matching
  C1.** Generate the 5 images listed under `"batch": "C2"` in [`art/manifest.json`](../art/manifest.json):
  Storage shed roof (128×128), Workshop roof (128×128), Palisade cell (64×64), Scrap-plated wall cell
  (64×64) and Spike trap cell (64×64).
  - **Why revised:** the user found the camera angle of the first samples unclear. Every image must
    read unmistakably as **eagle view**: see [STYLE.md, Eagle view](../art/STYLE.md#eagle-view-the-only-angle).
  - **Eagle view, in short:** the camera is a bird hovering directly above the object, looking
    **straight down at 90°**, like a satellite photo or a drone shot pointed at the ground. You see
    only the **top surfaces**. You never see a side, a front, a wall face, the underside, or the
    horizon. Anything tall is reduced to its top:
    - **Palisade:** the flat sawn or sharpened **ends of upright logs**, seen end-on as rough circles
      or points packed in a band; not logs lying down, not balls with a 3D highlight, no side bark.
    - **Scrap-plated wall:** the **top edge** of the wall: a narrow cap of timber with metal plates
      folded or bolted over it, seen from above; not a flat metal panel lying on the ground, not the
      wall's face.
    - **Spike trap:** a board flat on the ground with spikes pointing **up at the camera**, so each spike
      is a tiny dot or point (its tip), never a cone or a stake seen from the side.
    - **Shed and Workshop:** the roof as a pilot flying over it would see it: roof planes, ridge, vents,
      tarp; no eaves seen from below, no walls, doors or windows in a façade. A skylight is a flat pane
      in the roof.
  - **Checks before delivery:** if any side face, perspective (edges converging), tilt, or a painted
    shadow falling to one side is visible, redo it. Shading is gentle top-left light on top surfaces
    only. Compare against the approved Headquarters roof: same straight-down angle.
  - **Rules:** the same as C1 ([`art/STYLE.md`](../art/STYLE.md), DESIGN §1, §2, §10, §12): eagle view,
    orthographic, light from the top left, no painted cast shadows (code adds them), realistic and
    weathered, muted palette, no text or real logos. Match the Headquarters roof's materials and grain.
  - **Size and anchor:** each image fills its footprint exactly (shed and workshop 2×2 cells, the others
    1 cell), anchor top left, no ground around the roofs.
  - **Walls and trap:** the code draws one image per cell with no rotation, so the Palisade, the
    Scrap-plated wall and the Spike trap must join in any direction (lines, corners, T-junctions): no
    end caps, no one-way grain, nothing that breaks when two cells sit side by side or stacked. The
    existing Wooden wall stays a grey stand-in for now, so keep the two tiers visibly different from
    each other (brown logs vs grey-rust metal) and from the grass, road and ruin tiles at 0.4× zoom.
    The trap is drawn under zombies: readable, not busier than a zombie.
  - **Delivery:** batch into `art/inbox/C2/` (git-ignored), record provenance in `art/PROVENANCE.md`,
    install to the manifest `file` paths and set those keys to `"status": "sample"`. No code changes:
    I wire them after the user approves the sample (the loader picks up non-placeholder keys by itself).
  - **Approval:** the user only. Report in your handoff when installed; do not mark `final`.

## Taken from Codex
- None.
