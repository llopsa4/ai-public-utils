# Platform art style

The look is settled in [DESIGN §10](../DESIGN.md) (dark muted palette, rim light, fog, glowing accents; model detail per [§16](../DESIGN.md): High and Standard sets); these rules hold for every asset.

- **Sources:** models come from Quaternius (CC0) or are authored in Blender; materials from Poly Haven
  (CC0) or painted in Krita. Nothing paid, nothing with an unclear licence.
- **Seen from the side** (DESIGN §1): judge every model from the game camera at gameplay size. The
  silhouette of the hero, hazards and platform edges must read at a glance.
- **Pipeline:** Codex cleans up and exports models to GLB with repeatable Blender CLI scripts in
  `art/source/`; exported files go to `art/models/`.
- **Budget:** keep polygon counts and textures within the [target laptop](../../HARDWARE.md) budgets.
- **Provenance:** every outside asset gets a line in [PROVENANCE.md](PROVENANCE.md).
- **Approval:** the user approves each new look; passing technical checks is not approval.
