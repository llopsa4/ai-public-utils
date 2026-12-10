# Claude handoff (1714)

Written only by Claude; Codex reads it and never edits it. Procedure:
[WORKFLOW.md](../../WORKFLOW.md#handoff-files).

## Working on
- None; no claims held. 2026-12-10: user paused Codex (mode Claude only, in WORKLOG); no Codex claims to take over. O1 done (HUD density pass in `src/ui/hud.gd`, text keys `ui.menu`, `ui.decrees_new`, `ui.log_more`, `ui.log_less`, `_test_hud_density`; local only; next: O2). 2026-12-10: O0 done (grilled the HUD overload; DESIGN §20 and PLAN rows O1–O5 recorded; docs only, local only; next: O1 density pass in `src/ui/hud.gd`). 2026-12-10: P10 follow-up: click-to-select on the map for works only (`WorkPicker`, `SelectionMarker`, `Hud.click_map`/`select_work`, `work_selected` signal; tests in `scenario_test.gd`; squads in 3D wait for P9 models). 2026-12-10: P10 done (slice scenario: `Scenario`, `Decrees`, `Orders`, `Game`, `Hud`, `data/scenarios/slice.json`, `tests/scenario_test.gd`; `Stockpile.rationed` and `resources.json` "rationing" and event "requisition" added; main.tscn gained a `Game` node; the HUD is built in code and keyed text keys `ui.*`, `decree.*`, `outcome.*`, `sector.*` were added to ca and en; local only; the HUD layout was checked in a 1280×720 screenshot (clicks and the end screen not tried by hand); Hud/Orders use only public APIs of the other systems; for P9: models plug in later, the HUD needs no art). Earlier 2026-12-10: 2026-12-10: P8 done (defenders and combat: `Army`, `Battle`, `data/units.json`, `Campaign.army`, section `units`; local only; four design questions grilled and recorded in DESIGN §13; `Fortifications.free_labour()` now subtracts soldiers through `others_committed`; saves sort JSON keys, so `Army` and `Battle` iterate sorted ids; P10 note: the unattended city starves and collapses before 12 Aug with the P5 numbers). Earlier 2026-12-10: P7 done (siege AI: `Siege`, `data/siege.json`, `Campaign.siege`, section `siege`; local only; assaults are emitted, not resolved: P8 resolves them; tests now run through Git Bash because PowerShell picks the crashing WinGet `godot` link over the shim). Earlier 2026-12-10: P6 done (structures: `Fortifications`, `data/structures.json`, `Campaign.forts`; local only; palisade and bronze battery left for P8; countermine is a flag only, P7 must read it). Earlier 2026-12-10: P5 done (resources, morale rules, keyed ca/en text; `Campaign.resources`; local only). Earlier 2026-12-10: P4 done (calendar, speed, saves; local only). Earlier: P3 done (greybox front, isometric camera; classic isometric angle chosen by the user). Earlier 2026-12-10: scaffold created; P0 first pass in HISTORY.md; P1 done (DESIGN §1–§19, PLAN rewritten); P2 done (project, smoke test, export). 2026-12-10: P1b done (HISTORY.md "Slice front research"); local only, not committed.

## Awaiting the user
- Run the game once and try the HUD clicks and the end screen; then Gate 1.

## Requests for Codex
- None.

## Taken from Codex
- None.
