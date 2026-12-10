# Odiyan task plan

Written by Claude on 2026-12-10 with the scaffold. Decisions: [DESIGN.md](DESIGN.md). Every open
unit names its model, exact reads, exact writes and a checkable "done when", so each session spends
as little usage as possible. P2–P8 are provisional: P1 rewrites them to match the design.

**To continue in a new session:** say `BUILD task Pn from PLAN.md` (or `continue` for handoff
requests). The agent reads WORKLOG.md, both handoff files, this unit's row and only the files it lists.

## Rules for every unit

- Read only the listed files (DESIGN by section). Do not widen the unit; list follow-ups instead.
- Numbers live in `data/`; grey stand-ins until approved art exists.
- Finish with the import and the headless tests (from P2), then update WORKLOG.md *Next action*
  (≤ 3 lines), mark the row `done (date)` here and update your handoff file. No commit or push unless asked.

## Task units (Phase 0: design and first slice)

Rows are in dependency order; within that, easiest first.

| ID | Unit | Model | Reads | Writes | Done when | Status |
|---|---|---|---|---|---|---|
| P1 | **Grill and DESIGN:** one question at a time through DESIGN's "Open, decided in P1" list | Opus | DESIGN.md, `../HARDWARE.md` | DESIGN.md, art/STYLE.md, PLAN.md rows P2–P8 | every Open item is settled or explicitly deferred; P2–P8 match the decisions | open |
| P2 | **Godot project setup:** `project.godot` (4.6.3, Compatibility), Windows `export_presets.cfg`, grey main scene, `out/.gdignore`, one headless test | Sonnet | DEVELOPMENT.md, TESTING.md; `../dw/project.godot`, `../dw/export_presets.cfg` as patterns | those files, `src/main.tscn`, `tests/smoke_test.gd` | import, headless test and a Windows export all succeed; the window opens to a grey scene | open |
| P3 | **Greybox map and camera:** box walls, cover and doors; camera and controls per DESIGN | Sonnet | DESIGN view section from P1; P2 files | `src/mission/*`, `src/camera/*`, a test | the map is framed and navigable; camera limits tested | open |
| P4 | **Operative movement and orders:** move, crouch or sneak, and the order model from P1 (direct control, click-to-move or queued orders) | Opus — controls feel | DESIGN control and operative sections; P3 exports | `src/operative/*`, `data/operative.json`, tests | movement rules tested headless; **feel gate:** the user plays the greybox and approves the controls | open |
| P5 | **Detection core:** guard vision cones with line of sight, noise, suspicion levels and alarm, drawn on screen | Opus — core system | DESIGN stealth section; P4 exports | `src/stealth/*`, `data/detection.json`, tests | scripted scenarios (seen, hidden behind cover, heard, out of range) pass headless; cones read clearly in game | open |
| P6 | **Guard AI:** patrol routes from data, investigate, search, return | Opus — AI | DESIGN guard section; P5 exports | `src/guards/*`, `data/guards.json`, tests | each state transition is covered by a headless test; guards follow data routes | open |
| P7 | **Operative from Quaternius:** pick a rigged, animated Quaternius character; Blender CLI cleanup and GLB export; idle, walk, sneak clips driven by P4 states; a guard model likewise | Codex | DESIGN operative and art sections, art/STYLE.md, `../dw/art/source/quaternius-cass.md` as pattern | `art/source/*`, `art/models/*`, `art/PROVENANCE.md`, `src/operative/*` and `src/guards/*` (visual only) | the right clip plays per state at gameplay size; provenance recorded; the user approves the look | open |
| P8 | **One complete mission:** objective, extraction, fail on alarm or capture, restart | Sonnet | DESIGN mission section; P3–P7 exports | `src/mission/*`, `data/missions/*`, tests | the mission can be won, lost and restarted; a headless test plays start to extraction with scripted orders | open |
| — | **Gate 1:** the user plays the slice and judges tension, readability and look | user | — | — | verdict recorded in WORKLOG | open |

Implement with: Opus for P1, P4, P5 and P6, Sonnet for P2, P3 and P8, Codex for P7.
