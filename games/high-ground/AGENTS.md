# High Ground entry point

High Ground is a standalone 3D isometric squad survivor for Windows. The player starts with the wheeled Booster Trike, recruits more machines during the run, and switches between piloting one unit and moving the squad. Follow the [repository instructions](../../AGENTS.md), the [games index](../AGENTS.md) and the [shared Codex and Claude workflow](../WORKFLOW.md).

## Start a session

1. Read [WORKLOG.md](WORKLOG.md) and both handoffs ([Claude](handoff/from-claude.md), [Codex](handoff/from-codex.md)).
2. Find the requested unit in [PLAN.md](PLAN.md). Read only its listed inputs and the named sections of [DESIGN.md](DESIGN.md).
3. Use [PROMPTING.md](PROMPTING.md) to identify the work stage. Complete one unit per session and leave its verification and next action for the next agent.

## Project guides

- [DESIGN.md](DESIGN.md) records settled behavior and labels prototype tuning defaults. Grill substantial open decisions one question at a time.
- [DEVELOPMENT.md](DEVELOPMENT.md) owns the runtime setup, commands and layout. [TESTING.md](TESTING.md) owns acceptance checks and benchmark results. Use the shared [laptop budget](../HARDWARE.md).
- [art/STYLE.md](art/STYLE.md) owns placeholder presentation and later art approval. Record any outside art in [art/PROVENANCE.md](art/PROVENANCE.md).
- The two `high-ground-content` skill files in `.agents/skills/` and `.claude/skills/` are identical pointers to this entry.
- High Ground is independent of Downlink and the other games. Their files may be read as patterns where a unit names them. Prefix High Ground-specific shared memory with `high-ground-`.
