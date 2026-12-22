# Coronela current status

Updated 2026-12-22 (C4 built). Shared procedure: [WORKFLOW.md](../WORKFLOW.md). Per-agent activity
and requests: [from Claude](handoff/from-claude.md), [from Codex](handoff/from-codex.md).
Per-unit history lives in git log and the PLAN.md rows, not here.

## Mode
- **Codex + Claude** (default, [modes](../WORKFLOW.md#modes-and-ownership)).

## Current state
- S0 done (2026-12-21): folder scaffolded with the md structure; DESIGN.md §1–§13 settled by
  grilling. Docs only; the Godot project came with C3 (no assets yet). Local only, not committed.
- C0 done (2026-12-21), two rounds: HISTORY.md has the 47 guild companies, postings and fights, the
  real sorties (5 Aug 1714 Capuchin batteries; the Coronela mostly stayed behind the walls), bread
  and pay, the 11 Sep sectors, Catalan and Bourbon coats (Bourbon only at army level), weapons.
  Still unfindable: company coats for 1714, Bourbon regiment facings, hospitals, reload and grenade figures.

## Next action
- C4 built 2026-12-22 (local, not committed): greybox map, camera, wall fade. The user judges the camera;
  tuning is in `data/camera.json`. After approval: C5 turn-based core (Opus). Frame time still needs a
  measurement on an idle machine. Bourbon facings need a source before C8.
