# 1714 art provenance

One row per outside asset or generated model. Append only.

| Asset | Source | Licence | Date | Files | Approval |
|---|---|---|---|---|---|
| Curtain-wall module | Original Blender geometry, scaled to the in-game front dimensions | Project original | 2026-12-10 | `art/models/curtain_wall.glb` | User review pending |
| Castle Wall Slates | [Rob Tuytel, Poly Haven](https://polyhaven.com/a/castle_wall_slates), 1K diffuse, GL normal and roughness | CC0 | 2026-12-10 | `art/source/textures/`, embedded in `art/models/curtain_wall.glb` | User review pending with wall |
| Coronela infantry | Original Blender geometry. Uniform references in [HISTORY.md](../HISTORY.md#forces-uniforms-and-weapons) and [Coronela de Barcelona](https://www.coroneladebarcelona.cat/2021/04/08/vestit-de-municio-de-la-coronela/) | Project original | 2026-12-10 | `art/models/coronela.glb` | User review pending |
| Coronela rig and clips | [Quaternius Universal Animation Library](https://quaternius.com/packs/universalanimationlibrary.html), Godot Standard GLB. Idle and formal walk used directly. Pistol recoil adapted to the musket pose. | CC0 | 2026-12-10 | `art/source/build_first_look.py`, embedded in `art/models/coronela.glb` | User review pending with soldier |
| Curtain and Coronela first look | User approved the delivered models and their art direction | Approval record | 2026-12-10 | `art/models/curtain_wall.glb`, `art/models/coronela.glb` | Approved by user |
| Bastion and breach variant | Original Blender geometry follows the playable front's dimensions. Reuses the curtain's Poly Haven masonry in Godot | Project original, CC0 masonry | 2026-12-10 | `art/models/bastion.glb` | Uses approved curtain direction |
| Catalan regular | Original model with a representative Santa Eulàlia blue-and-yellow palette from [HISTORY.md](../HISTORY.md#forces-uniforms-and-weapons). Uses the same CC0 rig and clips as the Coronela | Project original, CC0 rig and motion | 2026-12-10 | `art/models/regular.glb` | Uses approved infantry direction |
| French Bourbon besieger | Original model with a representative grey-white coat based on French line infantry of the period. Exact regimental details on this front are unresolved. Uses the same CC0 rig and clips as the Coronela. [John A. Lynn, *Giant of the Grand Siècle*, p. 96](https://www.reenactor.ru/ARH/PDF/The_French_Army_1610-1715.pdf#page=96) | Project original, CC0 rig and motion | 2026-12-10 | `art/models/besieger.glb` | Uses approved infantry direction |
| Bronze gun | Original Blender display model. Bronze is attested for the defenders' guns in [HISTORY.md](../HISTORY.md#the-siege-works-and-the-guns) | Project original | 2026-12-10 | `art/models/bronze_gun.glb` | P9 model |
| Stationary infantry poses | Renders the same three soldiers in a baked pose so formations can share instanced meshes | Project original, CC0 rig and motion | 2026-12-10 | `art/models/infantry_poses.glb` | Derived from P9 infantry |
