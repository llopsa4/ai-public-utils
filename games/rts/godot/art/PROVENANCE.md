# LP3D3 benchmark zombie

The low-poly zombie mesh and its solid-color materials were made for Last Perimeter in Blender 5.1.2. The benchmark uses ten sampled poses from Quaternius Universal Animation Library 2 Standard for each of two clips, `Zombie_Walk_Fwd_Loop` and `Zombie_Scratch`. The library's rig and motions are CC0 1.0. The local input was [UAL2_Standard.glb](../../../dw/art/quaternius/ual2/UAL2_Standard.glb), with its [bundled license](../../../dw/art/quaternius/ual2/License.txt). The asset uses the library rig and motion directly with Last Perimeter geometry.

[Editable Blender source](source/zombie_bench.blend) contains the rig, mesh, two actions and a `bake_poses.py` text block. Each pose exports as one vertex-colored mesh with a shared material. The Godot benchmark groups actors using the same pose into a MultiMesh and staggers their animations by actor index. The sampled scratch repeats during contact. A custom motion clip was unnecessary for this benchmark.

From `games/rts/godot`, regenerate the runtime mesh from the Blender file using PowerShell.

```powershell
$env:LP_ART = (Resolve-Path art).Path
blender --background --factory-startup art/source/zombie_bench.blend --python-exit-code 1 --python-text bake_poses.py
```
