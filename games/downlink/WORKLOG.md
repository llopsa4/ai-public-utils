# Downlink current status

Updated 2026-12-18, after D12 installation. Shared procedure: [WORKFLOW.md](../WORKFLOW.md).
Per-agent activity and requests: [from Claude](handoff/from-claude.md),
[from Codex](handoff/from-codex.md). Per-unit history lives in the git log and the PLAN.md rows, not
here.

## Mode
- **Codex + Claude** (default). Follow the owners in [PLAN.md](PLAN.md).

## Current state
- D1 and D2 are complete. The canyon greybox uses the approved 640×360 default. Import and both
  headless tests passed again on 2026-12-17. The 2026-12-16 1080p benchmark measured 4.78 ms p99
  at that resolution. See [TESTING.md](TESTING.md).
- Downlink is uncommitted on dirty `v3` at `fd7e851c`. The first playable Windows release is
  at `out/d11/release/Downlink.exe`. No published output was rebuilt.

- D3 is complete. The user approved flight on 2026-12-18. The leader flies (WASD with drift, nose to the mouse, Space dash with
  invulnerability) inside invisible room bounds, through rebindable actions in `src/input/`.
  Smoke, render and flight tests pass; 1080p p99 4.55 ms at 640×360.

- D4 is done: left click fires a homing missile for one of three charge segments; hulls, the HUD
  bar and two grey practice targets (stand-ins until D5). All four headless tests pass.

- D5 is complete. The user approved the fighter encounter on 2026-12-18.
- D6 is complete. The user approved both ships, and the main project uses the Blender-restyled
  models. Import, all five headless suites and a standalone Windows launch passed on the
  installed project. The review build measured 7.62 ms p99 at 1080p on the Intel UHD 620.

- D7 is complete. `art/STYLE.md` holds the look, palette, portrait format (six frames) and the
  operator Ines Varga, approved by the user on 2026-12-18, with the portrait prompt.
- D8 is complete. Six approved 512×512 Ines portrait frames are installed. Import, all six
  headless suites, the graphical dialogue test and a standalone Windows launch passed.
- D9 is complete. The user approved the opening briefing text and dialogue box.
- D10 is complete. The title opens the mission. After the briefing, both endings pause combat
  and offer Restart and Quit. Godot import, seven headless suites and a graphical room-flow
  check passed. Captures are under `out/d10/`.
- D11 is complete. A clean-folder title launch and all seven headless suites passed. Three
  1080p combat benchmark passes measured 5.73, 6.61 and 7.71 ms p99 on the Intel UHD 620.

- Phase 2 (art pass) was grilled with the user on 2026-12-18: DESIGN §13, `art/STYLE.md`, PLAN
  rows D12–D16. Gate 1 stays open alongside it.
- D12 is complete. The user approved the canyon and ship finishes. The main project has the
  reviewed canyon scene, models, textures and art sources. Import and all seven headless
  suites passed after installation. The reviewed assets measured up to 8.79 ms p99 at 1080p.
  Captures and raw timings are under `out/d12/`.

## Next action
- **Codex:** D13 interface theme.
- **User:** Gate 1 playtest verdict whenever ready.
