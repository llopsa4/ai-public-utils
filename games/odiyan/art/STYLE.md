# Odiyan art style

The look is decided in PLAN unit P1; until then only these rules hold.

- **Sources:** models come from Quaternius (CC0) or are authored in Blender; materials from Poly Haven
  (CC0) or painted in Krita. Nothing paid, nothing with an unclear licence.
- **Readable from the game camera:** judge every model at gameplay size from the camera decided in P1.
  Operatives, guards, cover, doors and light and shadow must read at a glance, because stealth
  decisions depend on them.
- **Pipeline:** Codex cleans up and exports models to GLB with repeatable Blender CLI scripts in
  `art/source/`; exported files go to `art/models/`.
- **Budget:** keep polygon counts and textures within the [target laptop](../../HARDWARE.md) budgets.
- **Provenance:** every outside asset gets a line in [PROVENANCE.md](PROVENANCE.md).
- **Approval:** the user approves each new look; passing technical checks is not approval.
