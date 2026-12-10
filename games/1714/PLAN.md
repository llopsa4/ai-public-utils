# 1714 task plan

Written by Claude on 2026-12-10 with the scaffold. Decisions: [DESIGN.md](DESIGN.md). Every open
unit names its model, exact reads, exact writes and a checkable "done when", so each session spends
as little usage as possible. The rows below match the settled design.

**To continue in a new session:** say `BUILD task Pn from PLAN.md` (or `continue` for handoff
requests). The agent reads WORKLOG.md, both handoff files, this unit's row and only the files it lists.

## Rules for every unit

- Read only the listed files (DESIGN by section). Do not widen the unit; list follow-ups instead.
- Numbers live in `data/`; grey stand-ins until approved art exists.
- Finish with the import and the headless tests (from P2), then update WORKLOG.md *Next action*
  (≤ 3 lines), mark the row `done (date)` here and update your handoff file. No commit or push unless asked.

## Task units (Phase 1: the first playable slice, DESIGN §19)

Rows are in dependency order; within that, easiest first. P1 is done; the slice is the Besòs-side
front, 12 July to 14 August 1714.

| ID | Unit | Model | Reads | Writes | Done when | Status |
|---|---|---|---|---|---|---|
| P0 | **History brief:** timeline, forces, people, walls, Coronela | Sonnet | HISTORY.md | HISTORY.md | sourced rows; disputed points marked | partial (2026-12-10): ~70 rows; gaps listed at the end of HISTORY.md |
| P1 | **Grill and DESIGN** | Opus | DESIGN.md | DESIGN.md, art/STYLE.md, PLAN.md | every open item settled or deferred | done (2026-12-10) |
| P1b | **Research the slice front:** wall layout (Santa Clara, Portal Nou, Llevant, curtain, ditch), the three parallels, batteries, 12 Aug and 13–14 Aug detail, Bourbon and Catalan uniforms and weapons, period artillery types and ranges | Sonnet | HISTORY.md "Gaps" section, DESIGN §3, §15, §19 | HISTORY.md | each gap row is filled with sources or marked unfindable; a sketch plan of the slice front is described in text with distances | done (2026-12-10): wall order, 300 m curtain, 100 m breach, 12–14 Aug detail, guns and Catalan regiments sourced; Bourbon uniforms, ranges and parallel distances marked unfindable (HISTORY.md "Slice front research") |
| P2 | **Godot project setup:** `project.godot` (4.6.3, Compatibility), Windows `export_presets.cfg`, grey main scene, `out/.gdignore`, one headless test | Sonnet | DEVELOPMENT.md, TESTING.md; `../dw/project.godot`, `../dw/export_presets.cfg` as patterns | those files, `src/main.tscn`, `tests/smoke_test.gd` | import, headless test and a Windows export succeed; the window opens to a grey scene | done (2026-12-10): import, smoke test and export pass; the window itself not checked by hand |
| P3 | **Greybox front and isometric camera:** ground, the Santa Clara–Portal Nou wall with bastions, pan, zoom and limits | Opus — camera | DESIGN §4, §15, §19; HISTORY.md wall rows from P1b; P2 files | `src/map/*`, `src/camera/*`, a test | the front is framed isometrically; camera limits tested; **the user approves the angle** | built (2026-12-10): `data/front.json`, `data/camera.json`, `src/map/`, `src/camera/`, `tests/front_camera_test.gd`; four candidate angles on Tab; angle approval open |
| P4 | **Calendar, speed and save:** in-game day clock, pause and 1×/2×/4×, autosave per day and before beats, manual slots, plain-data saves | Sonnet | DESIGN §1, §3, §18; P2 files | `src/core/*`, `data/calendar.json`, tests | clock and speed rules tested headless; a save round-trips the state | open |
| P5 | **Resources and text:** five resources with consumption and morale rules; keyed Catalan and English text files | Sonnet | DESIGN §9, §14; P4 exports | `src/resources/*`, `data/resources.json`, `data/text/*`, tests | consumption, shortage and morale effects tested headless; every shown string comes from the text files | open |
| P6 | **Structures: repair, inner defenses, upgrades:** grid placement, damage and repair, barricades and traverses, first upgrade levels | Sonnet | DESIGN §9, §11; P3 and P5 exports | `src/build/*`, `data/structures.json`, tests | placement, cost, repair and upgrade rules tested headless | open |
| P7 | **Siege AI:** sappers advance the three parallels, batteries bombard and open breaches, the assault of 12 Aug; adapts inside the historical plan | Opus — AI | DESIGN §10; HISTORY.md siege rows from P1b; P3 and P6 exports | `src/siege/*`, `data/siege.json`, tests | scripted scenarios pass headless (works advance on schedule, a wrecked parallel costs days, a breach opens, the assault fires on its day) | open |
| P8 | **Defenders and combat:** squads (Coronela companies, regulars, artillery crews, cavalry, labour gangs), orders, sorties, combat, morale | Opus — combat | DESIGN §9, §13; P6 and P7 exports | `src/units/*`, `src/combat/*`, `data/units.json`, tests | combat and order rules tested headless; the 12 Aug assault can be held or lost | open |
| P9 | **First realistic models:** a wall and bastion segment and a Coronela soldier in Blender (low-poly, instanced), a regular and a besieger soldier, a gun; idle, walk and fire clips from a Quaternius rig base | Codex | DESIGN §5, §17; art/STYLE.md; HISTORY.md uniform rows; `../dw/art/source/quaternius-cass.md` as pattern | `art/source/*`, `art/models/*`, `art/PROVENANCE.md`, visual-only scene changes | the first wall and the first soldier are **approved by the user** before more are built; models read at gameplay size and are within the measured budget; provenance recorded | open |
| P10 | **HUD, decrees and the slice scenario:** resources, day and speed bar, selected-unit panel, a few decrees, the 12 Jul–14 Aug scenario, win or loss at Santa Clara, restart | Sonnet | DESIGN §11, §12, §19; P4–P8 exports | `src/ui/*`, `src/scenario/*`, `data/scenarios/*`, tests | the slice can be played end to end and restarted; a headless test plays it with scripted orders | open |
| — | **Gate 1:** the user plays the slice and judges feel, look, readability and historical tone | user | — | — | verdict recorded in WORKLOG | open |

Implement with: Opus for P3, P7 and P8, Sonnet for P1b, P2, P4, P5, P6 and P10, Codex for P9.
