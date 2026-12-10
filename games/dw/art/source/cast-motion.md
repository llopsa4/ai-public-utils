# DW3D · Cast and stealth motion

[Gameplay clip](../../out/comparison/dw3d-cast.mp4) · [Local Windows build](<../../out/Dead Woods - DW3D.exe>) · [Cass](cass.blend) · [Eli](eli.blend) · [Zombie](zombie.blend)

Eli wears a blue-grey running jacket, centered cap, trail shoes, and a hydration vest with paired bottles and pouches. The approved character sheet supplies the palette and gear. The zombie has a worn jacket, dropped shoulder, and an uneven gait with one low-swinging foot. Cass keeps her DW3B silhouette.

The Godot scene blends starts, stops, and stance changes and uses travel distance to advance gait cycles. Standing pivots lift the turning foot. The crawl lowers the hips and alternates hand and knee support. The action clips show Cass reaching and recovering, Eli following through on a lure throw, and the zombie lunging and settling after a fall.

The 13-second clip uses the default gameplay camera at 1280×720. Cass walks at **0:00–0:02**, then crouches as Eli runs at **0:02–0:04**. Eli throws the lure at **0:04** and a zombie moves toward it while Cass crawls across the approach at **0:05–0:07**. Cass performs the takedown and the zombie falls at **0:07–0:08**. The second zombie bites at **0:10**. The capture stages zombie positions for the lure, takedown, and bite.

Both headless suites passed. In the sampled portions of the planted-ankle intervals, Cass drifted **0.7 cm** walking and **1.1 cm** crouched, Eli drifted **1.3 cm** walking and **0.4 cm** running, and the zombie drifted **3.5 cm** shambling. The local Windows build also passed startup from a clean directory with the crowd asset loaded. It is an intermediate DW3D build. Contact timing at different gameplay distances and interruption handling are part of DW3E. The 1080p benchmarks and user playtest are part of DW3F.

Rebuild the cast and the twelve instanced crowd poses from the Godot project folder with `blender --background --factory-startup --python art/source/export_cast.py`. Reproduce the clip with `godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie out/comparison/dw3d-cast.avi --script res://tests/review_capture.gd -- --cast`. All motion in this pass was authored in Blender. No local Mixamo clips were available.

## CQ10 zombie motion

The zombie retarget uses the UAL2 Standard skeleton with its own bone map and 1.03 leg ratio. The live clips are `Zombie_Idle_Loop`, `Zombie_Walk_Fwd_Loop` and `Zombie_Scratch`. The shamble is baked half a cycle ahead to start on the left-foot plant. Its stride is 1.33 m and the planted ankle moved 2.2 cm in the Godot check. The scratch is a one-shot assigned by actor ID and simulation tick, with movement and combat taking priority. Set `USE_QUATERNIUS_ZOMBIE` to `false` to restore the authored idle and shamble for encounter actors.

`Death01` is in UAL1. In the takedown comparison it is still winding up when Cass recovers, and the final slide reaches her feet. The authored fall remains active and starts on the grip. [Takedown comparison](../../out/comparison/cq10/takedown-fall-comparison.png)

The crowd GLB contains twelve distinct shamble poses. On the UHD 620 at fullscreen 1920×1080 with 75% render scale, three 60-zombie runs measured 34.56, 29.87 and 29.17 ms p99. The median was 29.87 ms against the accepted DW3F limit of 30.49 ms. The Godot rig, showcase, house and motion-sync tests passed. Blender rebuilt the Cass and Eli gameplay GLBs byte for byte.

To rebuild only the zombie and its twelve crowd poses from `games/dw`, run:

```powershell
blender --background --factory-startup --python-exit-code 1 --python-expr "import sys; sys.path.insert(0, 'art/source'); from export_cast import rebuild; rebuild('Zombie')"
```

## CQ11 survivor hit clips

Cass and Eli each export `hit`, a 0.333-second one-shot retargeted from Quaternius UAL1 `Hit_Chest` (CC0). The clip is available under the same name with either locomotion setting. Godot imported and played it on both rigs. Both exports retain their 24 existing clips with identical animation data.

The runtime handoff is to play `hit` on the bite damage tick, with death and an active takedown taking priority. Verify the transition back to locomotion and check moving feet for sliding once the hook is in place.

To rebuild both survivors from `games/dw`, run:

```powershell
blender --background --factory-startup --python-exit-code 1 --python-expr "import sys; sys.path.insert(0, 'art/source'); from export_cast import rebuild; rebuild('Cass'); rebuild('Eli')"
```
