# Platform entrypoint

Platform (working title; folder `platform/`) is a single-player **3D platformer seen from the side**
for the Windows desktop, about a WW2 rifleman in northwest Europe in late 1944 (until 2026-12-21 it was
a dark-fantasy knight game). It is built in Godot, with models authored in Blender or taken from
Quaternius. It is vibe coded: the user describes what they want and judges it by playing. Follow the
[repository instructions](../../AGENTS.md) and the shared Codex/Claude [workflow](../WORKFLOW.md)
(modes, ownership, handoff files, approval, session handoff).

## Start of a session (keep it cheap)

1. Read [WORKLOG.md](WORKLOG.md) (mode, current state, next action), your own handoff file and the
   other agent's: [from Claude](handoff/from-claude.md), [from Codex](handoff/from-codex.md).
2. Find your task unit in [PLAN.md](PLAN.md) and read **only** the files it lists.
3. Read [DESIGN.md](DESIGN.md) only by the sections the unit names (`§n`).

## Platform rules

- **DESIGN.md holds settled decisions only.** Proposals stay in the conversation or a handoff file
  until the user accepts them. New substantial ideas, and each new phase, are grilled one question
  at a time.
- **Requests:** [PROMPTING.md](PROMPTING.md) (stages, standing rules, usage-saving rules, templates).
- **Plan:** [PLAN.md](PLAN.md) lists task units in order, each with a model, exact reads, writes and
  a "done when". One unit per session.
- **Ownership** (Codex + Claude mode, per the [workflow](../WORKFLOW.md#modes-and-ownership)): Claude
  owns design, level and puzzle design, new or tricky gameplay code, and art briefs. Codex owns
  Blender production, Quaternius sourcing and cleanup, asset integration, routine wiring, exports and
  verification.
- **Art:** [art/STYLE.md](art/STYLE.md); every outside asset gets a line in
  [art/PROVENANCE.md](art/PROVENANCE.md).
- **Free software and assets only:** Godot, Blender, Quaternius (CC0), Poly Haven (CC0), Krita. No paid
  tools, services or asset stores.
- **Target hardware:** the low-power laptop in [HARDWARE.md](../HARDWARE.md); measure, do not assume.
- **Guides:** [DEVELOPMENT.md](DEVELOPMENT.md) (tools, commands, layout) and [TESTING.md](TESTING.md).
- **Skills:** Claude's is `.claude/skills/platform-content/`; Codex's identical copy is
  `.agents/skills/platform-content/`; keep them identical.
- **Memory:** shared memories about this game start with `platform-`.
- **Independent game.** Platform shares no code, characters, setting or story with any other game in
  this folder, and other games' rules do not apply here.
