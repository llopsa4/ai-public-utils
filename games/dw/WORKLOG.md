# Dead Woods 3D worklog

Mode is Codex + Claude. The project is local Windows and uses real-time stylized 3D on a fixed isometric camera. See [PLAN](PLAN.md) for the slice and campaign queue.

The old Phaser project is the reference. The approved art exceptions are the original dialogue portraits and bio images. The first delivery is the Mission 1 house encounter. Campaign expansion follows the user's visual and gameplay review.

The DW2 Windows baseline uses the original Mission 1 opening dialogue, Normal tuning, and base-layout coordinates.

DW3A is complete. Use the [visual brief and DW2 comparison captures](art/source/brief.md) for the next art review.

DW3B is complete. [Cass’s skinned rig proof](art/source/cass-rig.md) is available in Godot and as a gameplay-zoom clip. The working-tree environment is visible in the proof. Only Cass’s rig and locomotion were reviewed for this unit.

DW3C is complete. The [cabin and woods review](art/source/house-environment.md) has the editable kit and matched DW2/DW3C gameplay views.

DW3D is complete in the working tree on `v3` at `68f39eb6`. See the [cast and stealth motion delivery](art/source/cast-motion.md) for the Blender sources, gameplay capture, and intermediate local Windows build. The house and rig tests and clean-directory startup passed.

C1 (CQ5) and C2 (CQ6) are complete in the working tree on `v3` at `68f39eb6`. Cass uses the Quaternius clips and measured strides by default. Both headless suites and the takedown timing probe passed. The user approved the [CQ6 playtest](<out/CQ6 Playtest/Dead Woods CQ6.exe>) on 2026-12-10.

C3 (CQ8) adds Cass's prone crawl and idle in `art/source/hero_rig.py`, `art/source/cass.blend`, and `art/models/cass.glb`. The previous clips are available as `authored_crawl` and `authored_crawl_idle`. `src/figure_motion.gd` applies the 0.52 m stride and a 0.24 s blend into the takedown from prone. The updated `tests/cass_rig_test.gd` and the house encounter suite pass. [DW3E](PLAN.md#dw3e--wire-animation-to-gameplay--queued) covers broader gameplay synchronization and interruptions.

The user approved the [C3 playtest](<out/CQ8 Playtest/Dead Woods CQ8.exe>) on 2026-12-10. The [gameplay capture](out/comparison/cass-prone-crawl.mp4) shows Cass crawling beside the cabin and completing a takedown from prone. C4 is complete in the local working tree with the [clip credits](art/PROVENANCE.md), [changelog](CHANGELOG.md), and [rebuild instructions](art/source/quaternius-cass.md#rebuild-cass). DW3E is complete in the working tree on `v3` at `68f39eb6` (uncommitted): the takedown kill lands on Cass's grip, throw, attack and bite blend into their contact pose, and interrupted takedowns, pause and retry are covered by `tests/motion_sync_test.gd`. The house, Cass rig, showcase and motion sync suites passed on 2026-12-10. DW3F was accepted on 2026-12-10 with the [measured frame times](TESTING.md#dw3f-results). The user prioritized Cass’s visual detail before DW4. DW3G1 is complete locally in `art/source/hero_rig.py` and `art/source/cass.blend`. The [gameplay comparison](out/comparison/dw3g/cass-colour.png) uses a temporary GLB. Only the vertex colour buffer changed across 4,916 triangles, 21 joints and 24 clips. DW3G2 is complete locally. Cass’s detailed gear is in the Blender source and gameplay GLB. Godot reimport and the Cass rig suite passed. [Pose review](out/comparison/dw3g/gear.jpg). DW3G3 is ready for the user’s playtest. The [review and benchmark](art/source/cass-rig.md#dw3g3--playtest-review--2026-12-10) cover the local release on v3 at 68f39eb6 with uncommitted changes. All four checks and the startup smoke passed. The encounter measured 26.39 ms p99 against the accepted 29.44 ms baseline. DW4 awaits approval.
