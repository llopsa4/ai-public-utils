# DW3D · Cast and stealth motion

[Gameplay clip](../../out/comparison/dw3d-cast.mp4) · [Local Windows build](<../../out/Dead Woods - DW3D.exe>) · [Cass](cass.blend) · [Eli](eli.blend) · [Zombie](zombie.blend)

Eli wears a blue-grey running jacket, centered cap, trail shoes, and a hydration vest with paired bottles and pouches. The approved character sheet supplies the palette and gear. The zombie has a worn jacket, dropped shoulder, and an uneven gait with one low-swinging foot. Cass keeps her DW3B silhouette.

The Godot scene blends starts, stops, and stance changes and uses travel distance to advance gait cycles. Standing pivots lift the turning foot. The crawl lowers the hips and alternates hand and knee support. The action clips show Cass reaching and recovering, Eli following through on a lure throw, and the zombie lunging and settling after a fall.

The 13-second clip uses the default gameplay camera at 1280×720. Cass walks at **0:00–0:02**, then crouches as Eli runs at **0:02–0:04**. Eli throws the lure at **0:04** and a zombie moves toward it while Cass crawls across the approach at **0:05–0:07**. Cass performs the takedown and the zombie falls at **0:07–0:08**. The second zombie bites at **0:10**. The capture stages zombie positions for the lure, takedown, and bite.

Both headless suites passed. In the sampled portions of the planted-ankle intervals, Cass drifted **0.7 cm** walking and **1.1 cm** crouched, Eli drifted **1.3 cm** walking and **0.4 cm** running, and the zombie drifted **3.5 cm** shambling. The local Windows build also passed startup from a clean directory with the crowd asset loaded. It is an intermediate DW3D build. Contact timing at different gameplay distances and interruption handling are part of DW3E. The 1080p benchmarks and user playtest are part of DW3F.

Rebuild the cast and the twelve instanced crowd poses from the Godot project folder with `blender --background --factory-startup --python art/source/export_cast.py`. Reproduce the clip with `godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie out/comparison/dw3d-cast.avi --script res://tests/review_capture.gd -- --cast`. All motion in this pass was authored in Blender. No local Mixamo clips were available.
