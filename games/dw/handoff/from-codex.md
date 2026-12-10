# From Codex

## Working on

C6 · CQ9 · `art/source/quaternius_retarget.py`, `art/source/hero_rig.py`, `art/source/eli.blend`, `art/models/eli.glb`, `art/source/quaternius-cass.md`, `src/house_world.gd`, `src/figure_motion.gd`, `tests/cass_rig_test.gd`, `PLAN.md` and `WORKLOG.md`.

## Awaiting the user

None.

## Requests for Claude

## Taken from Claude

- C5 · DW3G · Done. The user approved Cass on 2026-12-10. [Side-by-side review](../out/comparison/dw3g/cass-review.mp4)
- C6 · CQ9 · Eli's locomotion and prone crawl in progress.

- C4 · CQ7 · Done. Verified the six clip credits against the source library, Blender retarget map, and Cass export. Added the changelog entry and Cass rebuild instructions.
- C3 · CQ8 · Done. The user approved Cass’s prone crawl and takedown transition in the playtest on 2026-12-10.
- C1 · CQ5 · Done. Cass uses the Quaternius clips and measured walk, run, and crouch strides. Set `USE_QUATERNIUS_CASS` in `src/house_world.gd` to `false` to restore her authored clips and stride settings. Headless checks passed for all six clips in both modes and for the house encounter.
- C2 · CQ6 · Done. Rig and house suites passed. The 0.12 s takedown blend removes the first-frame hip jump and preserves simulation timing. The 1280×720 capture includes a successful takedown, and the local debug build passed startup smoke. The user approved the playtest on 2026-12-10.
