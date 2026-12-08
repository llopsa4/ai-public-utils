# Turtle Tactics testing

Commands are in [DEVELOPMENT.md](DEVELOPMENT.md). Every unit passes `npm run typecheck && npm test`. Each build unit lists its own check. The checks below are the play checks those units cover.

- **Turns and movement:** verify regular moves, dashes and turn-ending attacks, including an attack spent as the first action.
- **Combat previews:** verify the displayed hit chance uses the same calculation as resolution. Test hit and miss branches with controlled rolls.
- **Concealment:** verify safe movement, a move that reveals the squad (it stops on the first seen tile, marked SEEN in the preview), silencing a witness before the guards' turn, and a mission that starts exposed (`?exposed=1`).
- **First rescue:** play through once without entering combat and once after triggering the alarm. Verify that only existing guards respond to the alarm and that victory requires extracting Sedge and all four turtles. Verify that a spotting guard raises the alarm on their next turn unless downed first, that alerted guards move to hold the pump floor and exit, that a carrier holds one body and can ferry from extraction, that a downed carrier drops their body, and that the mission fails only when no turtle is standing.
- **Roster and persistence:** verify selection of any four available characters, survival after being downed, and campaign recovery between missions. Check that a standalone skirmish leaves campaign state intact.
- **Art and playtest:** at normal play zoom, check unit identity, facing, target, attack result and overlay contrast. The first playtest should show whether melee and ranged approaches each have a reason to exist.
