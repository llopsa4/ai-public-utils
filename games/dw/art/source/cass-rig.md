# DW3B · Cass rig proof

[Editable Blender rig](cass.blend) · [Godot model](../models/cass.glb) · [In-game clip](../../out/comparison/cass-rig.mp4)

Cass imports into the house encounter as one skinned mesh with a named humanoid armature. Her field jacket, pack, boots, and tied-back hair distinguish her at the default camera. The clip shows idle, walk, a transition into crouch, and crouch-walk. Its background is the working-tree house scene.

## Verification

The Godot rig test verifies the imported skin, locomotion clips, normal scene commands, and a held pose while paused. Across the interior portions of the sampled planted-ankle intervals, the walk drifted **0.8 cm** and the crouch-walk **1.3 cm**, at one metre per tile. The crouch idle lowers the hips by at least 24 cm. The house encounter regression suite also passed.

Rebuild Cass independently with `blender --background --python art/source/export_cass.py`. Verify with `godot --headless --path . --script res://tests/cass_rig_test.gd` from the Godot project. To reproduce the gameplay-size clip, add `--fixed-fps 30 --write-movie <path.avi>` and run the same script with `-- --showcase` in a graphical Godot session at 1280×720.

## Optional Mixamo comparison

The proof uses authored clips. For a motion-capture comparison, choose **Walking** and **Crouch Walk Forward**, described as walking forward while crouched. Use the same stock humanoid for both, **FBX Binary**, **Without Skin**, **30 fps**, **Keyframe Reduction: None**, and **In Place** where offered. Put the FBXs in the local `art/mixamo/` folder. Compare their foot contact and silhouettes against the authored clips before replacing anything. [Mixamo](https://www.mixamo.com/) · [Adobe’s usage FAQ](https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html)

## DW3G2 · Gear and silhouette

Cass’s single skinned mesh went from 4,916 to 4,590 triangles. The export retains the 21-joint hierarchy, rest transforms and 24 clips. The ponytail blends head and neck weights, the knee pads bridge the thigh and shin, and the pouches follow the chest, hips or thighs. The [six Blender poses](../../out/comparison/dw3g/gear.jpg) cover idle, walk, run, crouch, crawl and prone idle. Godot reimport and the Cass rig suite passed. DW3G3 measures in-game performance.

## DW3G3 · Playtest review · 2026-12-10

[Portrait, turntable and gameplay](../../out/comparison/dw3g/cass-review.mp4) · [Windows playtest at 1080p](<../../out/DW3G Playtest/Play at 1080p.lnk>)

The house, Cass rig, motion sync and recorded showcase checks passed. The standalone release started in a clean directory with six actors, four crates and six dialogue entries. On the EliteBook at 1920×1080 and 75% 3D scale, the encounter measured 23.33 ms p95 and 26.39 ms p99 over 1,521 frames. That meets the accepted DW3F comparison of 29.44 ms p99. The original 16.7 ms target remains unmet. [Benchmark log](../../out/comparison/dw3g/benchmark.log)
