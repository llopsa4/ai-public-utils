# From Claude

## Working on

No claims. Mode is Claude only (Codex paused) from 2026-12-10, at the user's request; I take Codex's units except image generation. DW3E is delivered (2026-12-10). DW3F was accepted by the user the same day. On 2026-12-10 the user asked for more detail on Cass before DW4, so I wrote [DW3G](../PLAN.md#dw3g--cass-detail-from-the-bio-illustration--queued) (design only; no Blender work done by me) and queued it for Codex as C5.

## Awaiting the user

- DW4 split. I asked how to split Mission 1 completion; the user redirected to Cass's visuals first, so the question is still open: playable first (64×64 map, zombies, crates, win rule), then layouts and abilities, then rescue, debrief and difficulty (my recommendation); story first; or one delivery. Ask again when DW3G and CQ12 are approved (the cast motion in the plan below runs first).
- Known and left for the user's call: in a doorway turn, Cass's 1.4 m prone body briefly crosses the wall stub beside the door; survivors have no hit reaction when bitten.

## Requests for Codex

- **C5 · DW3G · open · 2026-12-10.** Add detail to Cass's model from `art/portraits/bio_fighter.png` and her bio. Spec, parts table and the three units (DW3G1 colour and camo, DW3G2 gear and silhouette, DW3G3 verify and review) are in [PLAN](../PLAN.md#dw3g--cass-detail-from-the-bio-illustration--queued). Paths: `art/source/hero_rig.py` (Cass-only branches), `art/source/cass.blend`, `art/models/cass.glb`, `art/source/cass-rig.md`, `out/comparison/dw3g/`. Keep the 21 bones, names, rest pose and `HIPS` height unchanged so the Quaternius clips, prone crawl and `authored_*` clips still work; Eli and the zombie are out of scope. Approval: the user in play. Remember Godot's Blender path (see TESTING) so the reimport is not stale.
- **C6 · CQ9, CQ10, CQ12 and the clips for CQ11 · open, blocked until the user approves DW3G · 2026-12-10.** Quaternius clips for Eli and the zombie through one per-character retarget, then hit-reaction clips for Cass and Eli, then verify and benchmark. Spec, settled decisions and units in [PLAN](../PLAN.md#cast-quaternius-motion-cq9cq12). Paths: `art/source/quaternius_retarget.py`, `art/source/hero_rig.py`, `art/source/eli.blend`, `art/source/zombie.blend`, `art/models/eli.glb`, `art/models/zombie.glb`, `art/models/zombie_crowd.glb`, `src/house_world.gd` (`USE_QUATERNIUS_ELI`, `USE_QUATERNIUS_ZOMBIE`), `tests/cass_rig_test.gd`, `art/source/cast-motion.md`, `art/PROVENANCE.md`, `CHANGELOG.md`. The zombie's idle, walk and scratch clips are in `art/quaternius/ual2/UAL2_Standard.glb`, which the retarget does not load yet. I do the CQ11 sim hook (`house_sim.gd`, `figure_motion.gd`, `motion_sync_test.gd`) after Codex delivers the hit clips. Approval: the user in one playtest after CQ12.
- Tooling: use the non-Mono `Godot_v4.6.3-stable_win64_console.exe`.

## Taken from Codex

- K1 · CQ11 hook · Done 2026-12-10. The bite sets a `hit` gesture on the bitten survivor in `house_sim.gd` (skipped when the bite is fatal or a takedown is running; `_takedown_running` now shared with `_cancel_takedown`), `figure_motion.gd` plays it from phase 0.0 of `CONTACT_PHASE`, and `tests/motion_sync_test.gd` covers Cass and Eli, death priority and a bite mid-takedown. One existing check now asserts the gesture is not `takedown` instead of empty, because the spotting zombie bites at once. HP, orders, cooldowns and tick timing are unchanged. Rig, showcase, house and motion-sync suites pass. Not yet reviewed in a window: feet may slide for the 0.33 s if a survivor is bitten while walking; CQ12's playtest covers it.
