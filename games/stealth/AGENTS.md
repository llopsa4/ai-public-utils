# Red Earth entrypoint

Red Earth (folder `stealth/`) is a single-player, PS1-inspired 3D stealth-action
game for the Windows desktop, in the spirit of the first *Metal Gear Solid*. It is set in the Vietnam
War in 1968: a Saigon street orphan, hired by a secret US operation, turns against it and becomes a
Viet Cong leader. It is built in Godot with GDScript, with models from Blender and Quaternius. It is
vibe coded: the user describes what they want and judges it by playing. Follow the
[repository instructions](../../AGENTS.md) and the shared Codex/Claude [workflow](../WORKFLOW.md)
(modes, ownership, handoff files, approval, session handoff).

## Start of a session (keep it cheap)

1. Read [WORKLOG.md](WORKLOG.md) (mode, current state, next action), your own handoff file and the
   other agent's: [from Claude](handoff/from-claude.md), [from Codex](handoff/from-codex.md).
2. Find your task unit in [PLAN.md](PLAN.md) and read **only** the files it lists.
3. Read [DESIGN.md](DESIGN.md) only by the sections the unit names (`§n`).

## Red Earth rules

- **DESIGN.md holds settled decisions only.** Proposals stay in the conversation or a handoff file
  until the user accepts them. New substantial ideas, and each new phase, are grilled one question
  at a time.
- **Plan:** [PLAN.md](PLAN.md) lists task units in order, each with a model, exact reads, writes and
  a "done when". One unit per session.
- **Ownership** (Codex + Claude mode, per the [workflow](../WORKFLOW.md#modes-and-ownership)):
  - **Claude:** story, dialogue, level design, new or tricky gameplay code (detection, guard AI,
    bosses, the sensor and marking) and art prompts.
  - **Codex:** Quaternius sourcing, Blender production, asset integration, portrait generation,
    routine wiring, exports and verification.
- **Original work only (DESIGN §1).** Use no *Metal Gear* names, characters, story, locations, codec
  or radar look, and none of *MGS3*'s camouflage, food or wound systems.
- **History and tone (DESIGN §2).** The US operation is fictional and the war is real. Keep both
  sides human and morally complex. No side is a faceless evil or a spotless hero.
- **Silent game.** No sound in any unit unless the user starts the sound phase. Every cue is visual
  (DESIGN §9).
- **Free software and assets only:** Godot, Blender, Quaternius (CC0), Poly Haven (CC0), Krita. Every
  outside asset gets a line in `art/PROVENANCE.md`.
- **Target hardware:** the low-power laptop in [HARDWARE.md](../HARDWARE.md). Measure frame times
  rather than assume them.
- **Guides:** `DEVELOPMENT.md` (tools, commands, layout) and `TESTING.md`, both created by PLAN unit
  S1, and `art/STYLE.md`, created by S12.
- **Skills:** Claude's is `.claude/skills/stealth-content/`. Codex's identical copy is
  `.agents/skills/stealth-content/`. Keep them identical.
- **Memory:** shared memories about this game start with `stealth-`.
- **Independent game.** Red Earth shares no characters, setting or story with any other game in
  this folder, and other games' rules do not apply here. That includes Dead Woods' stealth and
  Odiyan. DESIGN §17 allows copying pipeline files from `../dw/`. Once copied, they belong to this
  game.
