# 1714 current status

Updated 2026-12-17. Shared procedure: [WORKFLOW.md](../WORKFLOW.md). Per-agent activity
and requests: [from Claude](handoff/from-claude.md), [from Codex](handoff/from-codex.md).
Per-unit history lives in git log and the PLAN.md rows, not here.

## Mode
- **Claude only (Codex paused)** since 2026-12-10, chosen by the user: Claude also does every Codex
  task except image generation, which stays queued in Claude's handoff file
  ([modes](../WORKFLOW.md#modes-and-ownership)). Before this the mode was Codex + Claude (default).

## Current state
- P1 done (2026-12-10): DESIGN.md settled (§1–§19), PLAN.md rewritten for the first slice (Besòs front,
  12 Jul–14 Aug 1714). P0 history brief is partial; gaps listed at the end of HISTORY.md.
- P2 done (2026-12-10): Godot project, grey isometric main scene, smoke test, Windows export.
  No gameplay code or assets yet. Local only, not committed.

- P1b done (2026-12-10): HISTORY.md "Slice front research" (wall order, 12–14 Aug, guns, Catalan
  regiments, a text sketch of the front). Bourbon uniforms, ranges and parallel distances unfindable.

- P3 done (2026-12-10): greybox front (Llevant, Santa Clara, 300 m curtain, Portal Nou; ditch, glacis,
  convent, Sant Joan tower) from `data/front.json`; orthographic camera with pan, zoom and limits; the user chose the classic isometric angle.

- P4 done (2026-12-10): clock, speeds, autosave and manual saves (`src/core/`, `data/calendar.json`).
- P5 done (2026-12-10): five resources with daily consumption, shortage and morale rules, collapse
  signal, convoys (none dated yet), mobilisation; keyed ca/en text (`Loc`). Placeholder numbers.

- P6 done (2026-12-10): structures (`src/build/`, `data/structures.json`): placement grid, damage and
  breach, repair, upgrade levels, labour; saved as section `structures`. Grey data only, no views yet.

- P7 done (2026-12-10): siege AI (`src/siege/`, `data/siege.json`): parallels 13 Jul, 16 Jul, 26 Jul
  (third invented), batteries, mine under Portal Nou, assaults on 12 Aug and the night of 13 Aug.
  With no repairs the breaches open 30 Jul (Santa Clara), 2 Aug (curtain), 10 Aug (Portal Nou).
  Combat is not resolved yet: `assault_launched` carries the columns for P8. No visuals.

- P8 done (2026-12-10): defenders and combat (`src/units/`, `src/combat/`, `data/units.json`): squads
  posted by sector, assaults fought in rounds, counterattacks, night-raid sorties, bombardment
  trickle (DESIGN §13). Standing works with their garrisons hold 12 Aug; undefended breaches fall;
  the 170 at Santa Clara lose it on the night of 13 Aug and reserves can retake it.
- P10 done (2026-12-10): the slice is playable end to end (`src/scenario/`, `src/ui/hud.gd`,
  `data/scenarios/slice.json`): HUD, four decrees, win (Santa Clara held after the night of 13 Aug) or
  loss (Santa Clara falls or the city collapses), restart. The slice starts with 900,000 rations
  (no convoy dates are sourced); a city left alone reaches 12 Aug and collapses that day. The HUD is
  list-based for squads; clicking a bastion or the curtain in the 3D view selects that work (chosen 2026-12-10: works only, squads wait for P9 models); its layout was checked in a 1280×720 screenshot, clicks by hand not yet.

- O0 done (2026-12-10): grilled the HUD overload; DESIGN §20 (guided introduction, staged reveal, cards that hold the
  clock, Guided/Full toggle, density pass) and PLAN rows O1–O5 recorded. No code yet.

- P9 done (2026-12-10): user approved the curtain and Coronela. Curtain, bastions, breaches, three
  infantry looks and bronze guns now display in the slice. The map uses instancing, close-up
  animations and overview formation markers. Import and nine headless tests passed. The scenario
  test still emits resource cleanup warnings at exit. An isolated Windows export booted, and its
  four-column fixture measured 7.81 ms p95 at 1280×720 and 12.05 ms at 1920×1080 on the UHD 620.
  At 1080p the 3D view renders at 1440×810 and the HUD stays native. See the [art and test notes](art/source/FIRST-LOOK.md).
  Local changes on `v3` at `c015d0c4`. Art, scene wiring, rendering settings, P9 test and records
  are dirty. A validation export is in `out/p9-validation/windows/`. The prior export is untouched.

- O1 done (2026-12-10, Claude, Codex paused): density pass in `src/ui/hud.gd`. Work orders show only
  with a work selected (nothing is selected at the start), posting only with a squad selected, a raid
  button only once its parallel is being dug; hints are tooltips; decrees sit behind one Decrees
  button (marked "new" when a decree becomes usable); the log shows the last lines and expands; Save,
  Load and Load autosave are in one Menu (F5/F9 stay). `_test_hud_density` and all nine headless
  tests pass; a 1280×720 screenshot was checked. Clicks by hand not tried. Local only, not committed.

- O1b done (2026-12-17, Codex direct assignment). The map opens with resource icons and a closed
  drawer. Work clicks, navigation, resource focus and Escape passed graphical checks in Catalan
  and English at 1280×720. The scenario test covers orders and linked alerts. All nine headless
  tests pass, with existing scenario cleanup warnings. Local changes on `v3` at `fd7e851c`.
  The isolated Windows playtest is under `out/map-hud-validation/windows/`.

## Next action
- **User:** play the slice and check feel, art and HUD (Gate 1).
- **Claude:** A1 (Santa Clara sample), A2 (battlefield) and A3 (units and guns). Resume O2–O5 after art.
