# 1714 current status

Updated 2026-12-10 (scaffold). Shared procedure: [WORKFLOW.md](../WORKFLOW.md). Per-agent activity
and requests: [from Claude](handoff/from-claude.md), [from Codex](handoff/from-codex.md).
Per-unit history lives in git log and the PLAN.md rows, not here.

## Mode
- **Codex + Claude** since 2026-12-10 (default): Claude designs, researches the history and writes new
  or tricky gameplay code; Codex sources and builds models in Blender and integrates them
  ([modes](../WORKFLOW.md#modes-and-ownership)).

## Current state
- P1 done (2026-12-10): DESIGN.md settled (§1–§19), PLAN.md rewritten for the first slice (Besòs front,
  12 Jul–14 Aug 1714). P0 history brief is partial; gaps listed at the end of HISTORY.md.
- P2 done (2026-12-10): Godot project, grey isometric main scene, smoke test, Windows export.
  No gameplay code or assets yet. Local only, not committed.

- P1b done (2026-12-10): HISTORY.md "Slice front research" (wall order, 12–14 Aug, guns, Catalan
  regiments, a text sketch of the front). Bourbon uniforms, ranges and parallel distances unfindable.

- P3 built (2026-12-10): greybox front (Llevant, Santa Clara, 300 m curtain, Portal Nou; ditch, glacis,
  convent, Sant Joan tower) from `data/front.json`; orthographic camera with pan, zoom and limits.

## Next action
- **User:** run `godot --path .`, press Tab through angles A–D, pick one (P3 gate). Keys: WASD/arrows or
  screen edge to pan, wheel or +/- to zoom, right/middle drag to pan.
- **Sonnet:** P4 (calendar, speed, save) can start.
