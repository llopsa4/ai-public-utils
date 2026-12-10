# Platform task plan

Written by Claude on 2026-12-10 with the scaffold. Decisions: [DESIGN.md](DESIGN.md). Every open
unit names its model, exact reads, exact writes and a checkable "done when", so each session spends
as little usage as possible. P2–P10 were rewritten by P1 on 2026-12-10 to match the design.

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
| P1 | **Grill and DESIGN:** one question at a time through DESIGN's open list | Opus | DESIGN.md, `../HARDWARE.md` | DESIGN.md, PLAN.md rows P2–P10 | every open item is settled or explicitly deferred; P2–P10 match the decisions | done (2026-12-10) |
| P2 | **Godot project setup:** `project.godot` (4.6.3, Compatibility, GDScript), Windows `export_presets.cfg`, grey main scene, `out/.gdignore`, one headless test | Sonnet | DEVELOPMENT.md, TESTING.md; `../dw/project.godot`, `../dw/export_presets.cfg` as patterns | those files, `src/main.tscn`, `tests/smoke_test.gd` | import, headless test and a Windows export all succeed; the window opens to a grey scene | done (2026-12-10) |
| P3 | **Greybox room and side camera:** one box-built test room, following camera leading in the run direction, stand-in capsule locked to the play plane | Sonnet | DESIGN §1, §11; P2 files | `src/level/*`, `src/camera/*`, `data/camera.json`, a test | the room is framed; the camera leads; the capsule cannot leave the play plane (tested) | done (2026-12-10) |
| P4 | **Movement feel:** run, variable-height jump, coyote time, jump buffer, dodge with i-frames; numbers in `data/` | Opus — controller feel | DESIGN §6, §7; P3 exports | `src/player/*`, `data/player.json`, tests | rules tested headless; **feel gate:** the user plays the room and approves the feel | done (2026-12-10; feel approved) |
| P5 | **Sword combat:** side, up and down strikes, pogo off enemies and spikes, hero health, hit knockback; a training dummy | Opus — combat feel | DESIGN §6, §8 (sword only); P4 exports | `src/combat/*`, `src/player/*`, `data/weapons.json`, tests | hit, pogo, knockback and i-frame rules tested headless; **feel gate:** the user approves hitting the dummy | built 2026-12-10; feel gate pending |
| P6 | **Enemies and spikes:** hollow soldier, carrion bat, shield sentinel (each with a visible telegraph), iron spike pits returning the hero to the last safe ledge | Sonnet | DESIGN §12; P5 exports | `src/enemies/*`, `src/hazards/*`, `data/enemies.json`, tests | each type is placed from data; its behaviour and the spike return are covered by headless tests | done 2026-12-10 |
| P7 | **Shrine and death loop:** shrine rest and respawn, currency drops on death, recovery at the death spot, enemies reset on rest | Sonnet | DESIGN §5; P6 exports | `src/world/*`, `data/world.json`, tests | die → respawn → recover is covered by a headless test with scripted input | done |
| P8 | **Gate Warden and wall jump:** three-attack miniboss; defeat unlocks wall cling and wall jump, saved for the session | Opus — boss and new move | DESIGN §7, §12; P4–P7 exports | `src/enemies/warden*`, `src/player/*`, `data/enemies.json`, `data/player.json`, tests | the boss pattern and the unlock are tested headless; wall jump climbs a test shaft | done |
| P9 | **Hero from Quaternius:** a rigged knight with a closed helm; Blender CLI cleanup and GLB export; idle, run, jump, dodge, attack and hurt clips driven by P4–P5 states | Codex | DESIGN §9, §10, art/STYLE.md; `../dw/art/source/quaternius-cass.md` as pattern | `art/source/*`, `art/models/*`, `art/PROVENANCE.md`, `src/player/*` (visual only) | the knight plays the right clip per state at gameplay size; provenance recorded; the user approves the look | open |
| P10 | **Castle outskirts slice:** 6–8 connected rooms (Claude lays them out in data), shrine, enemies, spikes, Warden, a wall-jump path back; lighting per §10; frame time measured | Opus — level design | DESIGN §10, §11, §12; P3–P9 exports; `../HARDWARE.md` | `src/level/*`, `data/levels/*`, tests | a headless test plays start → Warden → wall-jump path with scripted input; frame time on the laptop within budget | open |
| — | **Gate 1:** the user plays the slice and judges feel and look | user | — | — | verdict recorded in WORKLOG | open |

Implement with: Opus for P4, P5, P8 and P10; Sonnet for P2, P3, P6 and P7; Codex for P9.
