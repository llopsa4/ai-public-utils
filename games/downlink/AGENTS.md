# Downlink entrypoint

Downlink (folder `downlink/`) is a single-player, offline roguelite for the Windows desktop. Pilots
aboard a carrier stuck in orbit fly drone ships down to a planet's surface, a squad of up to three,
in real-time isometric battles with charge-bar abilities, roles and paradigm shifts. It is built in
Godot with GDScript, with models from Blender and CC0 packs. It is vibe coded: the user describes
what they want and judges it by playing. Follow the [repository instructions](../../AGENTS.md) and
the shared Codex/Claude [workflow](../WORKFLOW.md) (modes, ownership, handoff files, approval,
session handoff).

## Start of a session (keep it cheap)

1. Read [WORKLOG.md](WORKLOG.md) (mode, current state, next action), your own handoff file and the
   other agent's: [from Claude](handoff/from-claude.md), [from Codex](handoff/from-codex.md).
2. Find your task unit in [PLAN.md](PLAN.md) and read **only** the files it lists.
3. Read [DESIGN.md](DESIGN.md) only by the sections the unit names (`§n`).

## Downlink rules

- **DESIGN.md holds settled decisions only.** Proposals stay in the conversation or a handoff file
  until the user accepts them. New substantial ideas, and each new phase, are grilled one question
  at a time.
- **Plan:** [PLAN.md](PLAN.md) lists task units in order, each with a model, exact reads, writes and
  a "done when". One unit per session.
- **Ownership** (Codex + Claude mode, per the [workflow](../WORKFLOW.md#modes-and-ownership)):
  - **Claude:** story, dialogue, pilots, room and encounter design, new or tricky gameplay code
    (flight feel, the charge bar and ability system, enemy AI, later roles, paradigms and Stagger)
    and art prompts.
  - **Codex:** CC0 model sourcing, Blender production, asset integration, portrait generation,
    routine wiring, exports and verification.
- **Original work only (DESIGN §1).** The game borrows mechanics and a general look only. Use no
  names, characters, story, factions or UI look from *Shattered Galaxy*, *Hades* or
  *Final Fantasy XIII*.
- **Machines only in battle (DESIGN §2).** Humans appear only as dialogue portraits.
- **Free software and assets only:** Godot, Blender, CC0 packs (Quaternius, Kenney, Poly Haven),
  Krita. Every outside asset gets a line in `art/PROVENANCE.md`.
- **Target hardware:** the low-power laptop in [HARDWARE.md](../HARDWARE.md). Measure frame times
  rather than assume them.
- **Guides:** `DEVELOPMENT.md` (tools, commands, layout) and `TESTING.md`, both created by PLAN unit
  D1, and `art/STYLE.md`, created by D7.
- **Skills:** Claude's is `.claude/skills/downlink-content/`. Codex's identical copy is
  `.agents/skills/downlink-content/`. Keep them identical.
- **Memory:** shared memories about this game start with `downlink-`.
- **Independent game.** Downlink shares no characters, setting or story with any other game in this
  folder, and other games' rules do not apply here. PLAN units may copy pipeline files from
  `../stealth/` as patterns. Once copied, they belong to this game.
