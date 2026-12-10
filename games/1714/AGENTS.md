# 1714 entrypoint

1714 (working title; folder `1714/`) is a single-player **isometric base-defense game with a realistic
look**, set in the War of the Spanish Succession in Catalonia that ended with the siege of Barcelona
in 1714. It is for the Windows desktop, built in Godot, with models authored in Blender or taken from
free CC0 libraries. It is vibe coded: the user describes what they want and judges it by playing.
Follow the [repository instructions](../../AGENTS.md) and the shared Codex/Claude
[workflow](../WORKFLOW.md) (modes, ownership, handoff files, approval, session handoff).

## Start of a session (keep it cheap)

1. Read [WORKLOG.md](WORKLOG.md) (mode, current state, next action), your own handoff file and the
   other agent's: [from Claude](handoff/from-claude.md), [from Codex](handoff/from-codex.md).
2. Find your task unit in [PLAN.md](PLAN.md) and read **only** the files it lists.
3. Read [DESIGN.md](DESIGN.md) only by the sections the unit names (`§n`).

## 1714 rules

- **DESIGN.md holds settled decisions only.** Proposals stay in the conversation or a handoff file
  until the user accepts them. New substantial ideas, and each new phase, are grilled one question
  at a time.
- **Requests:** [PROMPTING.md](PROMPTING.md) (stages, standing rules, usage-saving rules, templates).
- **Plan:** [PLAN.md](PLAN.md) lists task units in order, each with a model, exact reads, writes and
  a "done when". One unit per session.
- **History:** [HISTORY.md](HISTORY.md) holds the historical facts the game relies on, each with its
  source. Real events, places and people are portrayed accurately and respectfully; invented
  characters or events are marked as invented in DESIGN.md.
- **Ownership** (Codex + Claude mode, per the [workflow](../WORKFLOW.md#modes-and-ownership)): Claude
  owns design, historical research, siege and wave design, new or tricky gameplay code (enemy
  pathing, siege simulation, defense systems), and art briefs. Codex owns Blender production, asset
  sourcing and cleanup, asset integration, routine wiring, exports and verification.
- **Art:** [art/STYLE.md](art/STYLE.md); every outside asset gets a line in
  [art/PROVENANCE.md](art/PROVENANCE.md).
- **Free software and assets only:** Godot, Blender, Quaternius (CC0), Poly Haven (CC0), Krita. No paid
  tools, services or asset stores.
- **Target hardware:** the low-power laptop in [HARDWARE.md](../HARDWARE.md); measure, do not assume.
- **Guides:** [DEVELOPMENT.md](DEVELOPMENT.md) (tools, commands, layout) and [TESTING.md](TESTING.md).
- **Skills:** Claude's is `.claude/skills/1714-content/`; Codex's identical copy is
  `.agents/skills/1714-content/`; keep them identical.
- **Memory:** shared memories about this game start with `1714-`.
- **Independent game.** 1714 shares no code, characters, setting or story with any other game in this
  folder (including Last Perimeter and Survival), and other games' rules do not apply here.
