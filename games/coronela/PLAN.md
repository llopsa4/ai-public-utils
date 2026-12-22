# Coronela task plan

Written by Claude on 2026-12-21 with the scaffold. Decisions: [DESIGN.md](DESIGN.md). Every open
unit names its model, exact reads, exact writes and a checkable "done when", so each session spends
as little usage as possible.

**To continue in a new session:** say `BUILD task Cn from PLAN.md` (or `DESIGN task Cn` for the
grilling units). The agent reads WORKLOG.md, both handoff files, this unit's row and only the files
it lists.

## Rules for every unit

- Read only the listed files (DESIGN by section). Do not widen the unit; list follow-ups instead.
- Numbers live in `data/`; grey stand-ins until approved art exists.
- From C3 on, finish with the import and the headless tests. Then update WORKLOG.md *Next action*
  (three lines or fewer), mark the row `done (date)` here and update your handoff file. No commit or
  push unless asked.
- Grilling units (C1, C2) ask one question at a time and write settled answers only.

## Task units (Phase 1: the first playable slice, DESIGN §13)

Rows are in dependency order; within that, easiest first.

| ID | Unit | Model | Reads | Writes | Done when | Status |
|---|---|---|---|---|---|---|
| S0 | **Scaffold and grill:** folder, md structure, DESIGN §1–§13 | Opus | `../1714/` docs as pattern, `../HARDWARE.md` | all `coronela/*.md`, `../AGENTS.md` row | docs exist, links resolve, no code | done (2026-12-21) |
| C0 | **History brief, summer 1714:** timeline 6 Jul–13 Sep, Coronela companies and trades, La Ribera daily life, sorties, uniforms and weapons of both sides, civilian roles | Sonnet | HISTORY.md (all), `../1714/HISTORY.md` "Gaps still open" | HISTORY.md | each gap row is filled with sources or marked unfindable | done (2026-12-21, two rounds): guild companies, sorties, daily life, 11 Sep sectors, uniforms and weapons filled; remaining gaps listed in HISTORY.md |
| C1 | **Grill the story:** squad roster (6–8 invented characters, trades, arcs), the guild company, chapter list (6–10) tied to dated beats, choice and epilogue points | Opus | DESIGN §2–§4, §8; HISTORY.md timeline | DESIGN.md (new §), PLAN.md | roster and chapter list settled with the user; invented items marked | done (2026-12-22): DESIGN §14 |
| C2 | **Grill the combat rules:** action points, musket fire and reload, bayonet and melee, cover, morale and cohesion, enemy types and their AI, night missions | Opus | DESIGN §1, §6; HISTORY.md weapons rows | DESIGN.md (new §), PLAN.md | rules settled with the user, numbers left to `data/` | done (2026-12-22): DESIGN §15 |
| C3 | **Godot project setup:** `project.godot` (Compatibility), Windows `export_presets.cfg`, grey main scene, `out/.gdignore`, one headless test, render-scale setting | Sonnet | DEVELOPMENT.md, TESTING.md; `../1714/project.godot`, `../1714/export_presets.cfg` as patterns | those files, `src/main.tscn`, `tests/smoke_test.gd` | import, headless test and a Windows export succeed | done (2026-12-22) |
| C4 | **Greybox battle map and camera:** a trench-and-rubble map on a tile grid, tilted camera with 90° rotation, zoom, wall fade near units | Opus — camera | DESIGN §6, §10; C3 files | `src/map/*`, `src/camera/*`, `data/maps/*`, a test | rotation and limits tested; **the user approves the camera** | built (2026-12-22); awaiting the user's camera approval |
| C5 | **Turn-based core:** turns, action points, move, fire, reload, melee, cover, line of sight, simple enemy AI, win and loss | Opus — combat | DESIGN §1, §6 and §15; C4 exports | `src/combat/*`, `data/units.json`, tests | rules tested headless with scripted turns; a greybox battle can be won or lost | open |
| C6 | **Dialogue and tableau system:** keyed English text, dialogue boxes, portraits, choices that set story flags, tableau camera shots | Sonnet | DESIGN §4, §5, §11; C3 files | `src/story/*`, `data/text/*`, `data/scenes/*`, tests | a scripted scene plays and sets flags; every shown string comes from the text files | open |
| C7 | **Hub and saving:** the workshop hub, squad roster with wounds and permadeath, mission team choice, small gear stock, autosave and manual saves | Sonnet (grill gear with the user first) | DESIGN §4, §7, §12; C5 and C6 exports | `src/hub/*`, `src/save/*`, `data/gear.json`, tests | a save round-trips roster, flags and gear; a dead member stays dead | open |
| C8 | **First realistic models:** a Coronela squad member (close-up-ready face and hands for tableaux), a Bourbon grenadier, a rubble-and-trench kit; idle, walk, fire, reload and melee clips from a Quaternius rig base | Codex | DESIGN §5, §8; art/STYLE.md; HISTORY.md uniform rows | `art/source/*`, `art/models/*`, `art/PROVENANCE.md` | the first squad member and the first kit piece are **approved by the user** before more are built; budgets measured and written into art/STYLE.md | open |
| C9 | **The slice chapter:** intro tableau in La Ribera, hub, the 5 Aug Capuchin-batteries sortie battle (§14 ch. 2), aftermath scene, wired end to end | Sonnet | DESIGN §13 and §14; C5–C8 exports | `src/chapters/*`, `data/chapters/*`, tests | the chapter plays end to end and restarts; a headless test plays the battle with scripted orders | open |
| — | **Gate 1:** the user plays the slice and judges feel, look, readability and historical tone | user | — | — | verdict recorded in WORKLOG | open |

Implement with: Opus for C1, C2, C4 and C5; Sonnet for C0, C3, C6, C7 and C9; Codex for C8.
