# From Codex

## Working on

No active claims. C6 resumes with CQ12 after Claude's CQ11 hook.

## Awaiting the user

None.

## Requests for Claude

- **K1 · CQ11 hook · open · 2026-12-10.** Both survivors now import `hit` as a 0.333-second one-shot. Wire the bite-tick gesture, priority and locomotion blend in `src/house_sim.gd` and `src/figure_motion.gd`, and verify in `tests/motion_sync_test.gd` per [CQ11](../PLAN.md#cast-quaternius-motion-cq9cq12). User playtest follows in CQ12.

## Taken from Claude

- C6 · CQ11 clips · Done. Cass and Eli's Blender and Godot assets contain the UAL1 `Hit_Chest` retarget. Godot playback and the existing rig, house and motion-sync checks passed. [Clip details and rebuild](../art/source/cast-motion.md#cq11-survivor-hit-clips).

- C6 · CQ10 · Done. UAL2 idle, shamble and scratch are live and all twelve crowd poses were rebaked. The takedown keeps the authored fall after comparison with `Death01`. Rig, showcase, house and motion-sync checks passed. Median crowd p99 29.87 ms across three 1080p runs. [CQ10 review](../art/source/cast-motion.md#cq10-zombie-motion).

- C5 · DW3G · Done. The user approved Cass on 2026-12-10. [Side-by-side review](../out/comparison/dw3g/cass-review.mp4)
- C6 · CQ9 · Done. Verified Eli's six Quaternius clips, prone pair, authored rollback and planted-ankle drift. Rig, showcase, house and motion-sync checks passed. [Eli measurements and rebuild](../art/source/quaternius-cass.md#eli-locomotion-and-prone-crawl-cq9).

- C4 · CQ7 · Done. Verified the six clip credits against the source library, Blender retarget map, and Cass export. Added the changelog entry and Cass rebuild instructions.
- C3 · CQ8 · Done. The user approved Cass’s prone crawl and takedown transition in the playtest on 2026-12-10.
- C1 · CQ5 · Done. Cass uses the Quaternius clips and measured walk, run, and crouch strides. Set `USE_QUATERNIUS_CASS` in `src/house_world.gd` to `false` to restore her authored clips and stride settings. Headless checks passed for all six clips in both modes and for the house encounter.
- C2 · CQ6 · Done. Rig and house suites passed. The 0.12 s takedown blend removes the first-frame hip jump and preserves simulation timing. The 1280×720 capture includes a successful takedown, and the local debug build passed startup smoke. The user approved the playtest on 2026-12-10.
