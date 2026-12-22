# Coronela testing

- **Headless tests** (from C3): import the project, then run
  `godot --headless --path . --script res://tests/<name>_test.gd`. Each task unit adds tests for the
  rules it adds (see its PLAN.md row). Drive the game with scripted input and seeded randomness,
  never with wall-clock waits.
- **Combat rules are tested headless:** action-point costs, line of sight and cover, hit and reload
  rules, melee, enemy AI choices, win and loss, with scripted turns and expected results.
- **Story is tested headless:** a scripted scene plays, choices set the expected flags, and a dead
  squad member stays dead across saves.
- **Hand check** after a BUILD unit: run the game and try the unit's "done when" list. Report anything
  not checked by hand as unverified.
- **Feel and difficulty** are judged by the user by playing. No scripted balance or win-rate runs.
- **Performance:** on the [target laptop](../HARDWARE.md), measure frame times in the exported build
  at 1280×720 and 1920×1080 for the heaviest tableau and a battle at peak unit count, on AC power.
- **Export check:** the Windows export opens from a clean folder containing only the executable.
