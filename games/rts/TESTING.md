# Last Perimeter testing

- **Unit tests** (`npm test`): everything in `src/sim/` and the pure render maths (camera, figure
  poses, LOD). Each task unit adds tests for the rules it adds (see its PLAN.md row). Drive the sim
  with its step function, never with timers.
- **Typecheck** (`npm run typecheck`) before every finish.
- **Performance** (from R4): `tests/perf.test.ts` times sim ticks for 500 and 2,500 zombies against a
  budget kept in the file; wall-clock timings, so rerun alone before suspecting code. In the browser,
  `?bench` reports FPS, frame time and sim time for 100, 500, 1,000 and 2,500 zombies; the user judges
  the result on their own PC. No scripted balance or win-rate runs: difficulty is judged by playing.
- **Unit tests only while working (user's rule, 2026-12-03):** do not run the end-to-end specs
  (`npm run e2e`) after each unit; run `npm test` and the typecheck. Run e2e only when the user asks.
  A unit may still add or update e2e specs; they are just not run by default.
- **Smoke test** (`npm run e2e`, on request only): Playwright starts its own dev server on port 5186, opens `/?debug`,
  starts a run, advances with `window.lp.step(n)` and fails on any console error. A tab driven by
  automation may throttle frames, so use `lp.step`.
- **Hand check** after a BUILD unit: `npm run dev`, open http://127.0.0.1:5176/, try the unit's
  "done when" list. Report anything not checked in the browser as unverified.
- **Published build:** after `npm run publish`, serve the repository root with any static file server
  and open `/games/rts/` to confirm the relative `build/` paths.
