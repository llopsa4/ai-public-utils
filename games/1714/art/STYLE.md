# 1714 art style

Realistic (DESIGN §5), approached as in DESIGN §17: realism from materials, lighting and layout, not close-up detail. These rules hold.

- **Realistic and period-accurate:** early 18th-century fortifications, buildings, uniforms, weapons
  and artillery follow references recorded in [HISTORY.md](../HISTORY.md). No anachronisms.
- **Sources:** models are authored in Blender or taken from Quaternius (CC0) and reworked to the
  realistic look; materials and HDRIs from Poly Haven (CC0) or painted in Krita. Nothing paid,
  nothing with an unclear licence.
- **Readable from the isometric camera:** judge every model at gameplay size. Walls, breaches,
  defenders, attackers and artillery must read at a glance despite the realistic palette.
- **Pipeline:** Codex cleans up and exports models to GLB with repeatable Blender CLI scripts in
  `art/source/`; exported files go to `art/models/`.
- **Budget:** realism must fit the [target laptop](../../HARDWARE.md) budgets: polygon counts,
  texture sizes and unit counts are measured.
- **Provenance:** every outside asset gets a line in [PROVENANCE.md](PROVENANCE.md).
- **Approval:** the user approves each new look; passing technical checks is not approval.
- **Environment:** a Blender kit (walls, bastions, houses, ground) with Poly Haven PBR materials and
  one warm directional light with soft shadows.
- **People:** simple period-correct low-poly bodies built in Blender and instanced per squad;
  Quaternius characters only as a rig and animation base; faces and hands minimal.
- **P9 budgets:** up to 2,200 triangles and one surface per infantry figure, 700 triangles for the
  gun, 250 per bastion state and 50 per curtain tile. The walls share one set of three 1K maps.
  At close zoom a sector animates at most one figure per side and instances the rest. The
  overview uses coloured formation markers and turns off directional shadows. The directional
  shadow map is 2048 pixels. The 3D viewport is capped at 810 pixels high with the HUD at native
  resolution.
- **First look:** the first wall and the first soldier are approved by the user before more are built.
