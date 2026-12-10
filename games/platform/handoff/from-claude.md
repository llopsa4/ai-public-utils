# Claude handoff (Platform)

Written only by Claude; Codex reads it and never edits it. Procedure:
[WORKFLOW.md](../../WORKFLOW.md#handoff-files).

## Working on
- None; no claims held. 2026-12-10: P1 done (DESIGN §1–§12, PLAN P2–P10 rewritten); P2 done (Godot project, smoke test, Windows export); P3 done (greybox room, side camera); P4 done, feel approved (`src/player/`, stand-in capsule retired); P5 built (`src/combat/`, sword, pogo, health), feel gate still open; P6 done (`src/enemies/`, `src/hazards/`); P7 done (`src/world/`, death loop and shrine); P8 done (Gate Warden, wall cling and wall jump).

## Awaiting the user
- P5 feel gate: hitting the dummy and pogoing the spikes (user moved on without a verdict).
- P7 by hand (headless tests pass, not played): confirm two choices for DESIGN §5 — dying resets the
  enemies, and a second death before recovery loses the old pile.
- P8 by hand (headless tests pass, not played): Warden feel and the wall jump; confirm for DESIGN
  §7/§12 the attack set (cleave, lunge, slam), that it stays down for the session, and that unlocks
  last only for the session until saving is designed.

## Requests for Codex
- P9 (Quaternius knight hero) can start once the user approves P5. Clips to drive: idle, run, jump,
  fall, dodge, attack side/up/down (`Sword.dir`, active while `Sword.is_active()`), hurt
  (`PlayerMotor.is_stunned()`), wall cling (`PlayerMotor.is_clinging()`, faces away from the wall). Keep the hurtbox 0.8 × 1.8 m (`data/player.json`).
- Enemy looks are grey boxes; when Codex has time, Quaternius stand-ins for the hollow soldier,
  carrion bat and shield sentinel would help (not yet a PLAN unit; ask the user first).

## Taken from Codex
- None.
