# Turtle Tactics current status

Updated 2026-12-03. See the [shared workflow](../WORKFLOW.md) and both handoffs ([Claude](handoff/from-claude.md), [Codex](handoff/from-codex.md)).

## Mode

- **Codex + Claude.**

## Current state

- Project docs initialized locally on `main` at `7be151aa`. Confirmed game decisions are in [DESIGN.md](DESIGN.md).
- Battlefield presentation recorded in [art/STYLE.md](art/STYLE.md): overhead sprites with code-driven motion and detailed portraits off the board.
- The first mission is to free Splinter from a canal pumping station and carry him to extraction. The carrier is limited to movement ([DESIGN.md](DESIGN.md#5-first-mission)).
- The first mission's alarm alerts the guards already on the map.
- Foot Clan blade patrols and ranged lookouts guard the pumping station.
- Splinter's rescue can be completed without entering combat.
- All four turtles deploy for the first mission.
- Splinter and all four turtles must extract to win the first mission.
- The squad enters through a maintenance passage and extracts through a separate exit across the pump floor.
- The turtles start balanced with one signature ability each. The four approved moves are in [DESIGN.md](DESIGN.md#starting-signature-abilities). Specialization is player-chosen later in the campaign.
- T2b closed the first mission's rule gaps: carry-only downed turtles, failure only when no turtle stands, one-body ferrying carriers, alerted guards hold the exit, a raise-alarm turn after being spotted, shuriken for every turtle, ability costs and ranges, and a 16 × 12 first map ([DESIGN.md](DESIGN.md#5-first-mission)).
- Technical setup decided (T3): desktop browsers only, Phaser 3.90 + TypeScript + Vite, published to GitHub Pages like the other games. The game keeps the original TMNT names. Build units B1–B7 in [PLAN.md](PLAN.md#build-units) build the rescue one system at a time.
- The project is at the design stage. Gameplay, art assets and published output are pending.

## Pending decisions

- Sprite scale, palette, facing treatment and rendering style.

## Next action

- Start B1 in [PLAN.md](PLAN.md#build-units) when the user asks for development.
