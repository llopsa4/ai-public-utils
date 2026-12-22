# Coronela art style

Realistic (DESIGN §8), shown in two distances: close tableau shots for the story (DESIGN §5) and the
tilted battle camera (DESIGN §6). These rules hold.

- **Realistic and period-accurate:** early 18th-century streets, workshops, rubble, trenches,
  uniforms and weapons follow references recorded in [HISTORY.md](../HISTORY.md). No anachronisms.
- **Two distances, one model set:** every character must hold up in a close tableau shot (face,
  hands, costume folds) and still read at battle zoom. Realism comes mostly from materials and
  lighting; faces and hands get more care than in a far-camera game.
- **Readable in battle:** squad members, enemies and allies must be told apart at a glance (coat
  colour, silhouette, a team marker if needed); cover and line of sight must read clearly.
- **Tone** (DESIGN §8): serious and restrained; no blood or gore. Damage shows as smoke, dust,
  rubble and fallen figures.
- **Sources:** models are authored in Blender or taken from Quaternius (CC0) and reworked to the
  realistic look; materials and HDRIs from Poly Haven (CC0) or painted in Krita. Nothing paid,
  nothing with an unclear licence.
- **Pipeline:** Codex cleans up and exports models to GLB with repeatable Blender CLI scripts in
  `art/source/`; exported files go to `art/models/`.
- **Budget:** realism must fit the [target laptop](../../HARDWARE.md). Polygon, texture and light
  budgets for tableaux and battles are measured and written here after PLAN C8.
- **Provenance:** every outside asset gets a line in [PROVENANCE.md](PROVENANCE.md).
- **Approval:** the user approves each new look; passing technical checks is not approval. The first
  squad member and the first kit piece are approved before more are built.
