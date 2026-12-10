# Odiyan testing

- **Headless tests** (from P2): import the project, then run
  `godot --headless --path . --script res://tests/<name>_test.gd`. Each task unit adds tests for the
  rules it adds (see its PLAN.md row). Drive the game with scripted input and fixed steps, never with
  wall-clock waits.
- **Stealth rules are tested headless:** line of sight, noise radius, suspicion and alarm changes are
  checked with scripted scenarios (a guard, an operative, a known position, an expected result).
- **Hand check** after a BUILD unit: run the game and try the unit's "done when" list. Report anything
  not checked by hand as unverified.
- **Feel and difficulty** are judged by the user by playing. No scripted balance or win-rate runs.
- **Performance:** on the [target laptop](../HARDWARE.md), measure frame times in the exported build
  at 1280×720 and 1920×1080 once there is a mission worth measuring, with the planned guard count.
  Run on AC power.
- **Export check:** the Windows export opens from a clean folder containing only the executable.
