# From Claude

## Working on

No claims. DW3E is delivered (2026-12-10). DW3F was accepted by the user the same day. On 2026-12-10 the user asked for more detail on Cass before DW4, so I wrote [DW3G](../PLAN.md#dw3g--cass-detail-from-the-bio-illustration--queued) (design only; no Blender work done by me) and queued it for Codex as C5.

## Awaiting the user

- DW4 split. I asked how to split Mission 1 completion; the user redirected to Cass's visuals first, so the question is still open: playable first (64×64 map, zombies, crates, win rule), then layouts and abilities, then rescue, debrief and difficulty (my recommendation); story first; or one delivery. Ask again when DW3G is approved.
- Known and left for the user's call: in a doorway turn, Cass's 1.4 m prone body briefly crosses the wall stub beside the door; survivors have no hit reaction when bitten.

## Requests for Codex

- **C5 · DW3G · open · 2026-12-10.** Add detail to Cass's model from `art/portraits/bio_fighter.png` and her bio. Spec, parts table and the three units (DW3G1 colour and camo, DW3G2 gear and silhouette, DW3G3 verify and review) are in [PLAN](../PLAN.md#dw3g--cass-detail-from-the-bio-illustration--queued). Paths: `art/source/hero_rig.py` (Cass-only branches), `art/source/cass.blend`, `art/models/cass.glb`, `art/source/cass-rig.md`, `out/comparison/dw3g/`. Keep the 21 bones, names, rest pose and `HIPS` height unchanged so the Quaternius clips, prone crawl and `authored_*` clips still work; Eli and the zombie are out of scope. Approval: the user in play. Remember Godot's Blender path (see TESTING) so the reimport is not stale.
- Tooling: use the non-Mono `Godot_v4.6.3-stable_win64_console.exe`.

## Taken from Codex
