# Platform testing

- **Headless tests** (from P2): import the project, then run
  `godot --headless --path . --script res://tests/<name>_test.gd`. Each task unit adds tests for the
  rules it adds (see its PLAN.md row). Drive the game with scripted input and fixed steps, never with
  wall-clock waits.
- **Hand check** after a BUILD unit: run the game and try the unit's "done when" list. Report anything
  not checked by hand as unverified.
- **Feel and difficulty** are judged by the user by playing. No scripted balance or win-rate runs.
- **Performance:** on the [target laptop](../HARDWARE.md), measure frame times in the exported build
  at 1280×720 and 1920×1080 once there is a level worth measuring. Run on AC power.
- **Export check:** the Windows export opens from a clean folder containing only the executable
  (export into a fresh empty folder, run it from there). It opens to the title; settings and saves
  land in `%APPDATA%/Platform` (`settings.json`, `saves/slot_<n>.json`); a save survives a restart.
  Drive the real window with key presses only while it is the foreground window, close it with
  `CloseMainWindow()` (that triggers the window-close autosave), and delete the files you created
  afterwards. Record frame times from `-- --measure` runs at 1280×720 and `--fullscreen`.
