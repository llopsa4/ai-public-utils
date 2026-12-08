# Turtle Tactics development

## Local setup

Target: desktop browsers with mouse and keyboard. No touch support is planned. Stack: Phaser 3.90, TypeScript and Vite, matching the other desktop games. Needs Node >= 22.12. The game publishes to GitHub Pages like the other games, at `games/turtle-tactics/`.

| Command | What it does |
| --- | --- |
| `npm install` | install dependencies (once) |
| `npm run dev` | dev server at http://127.0.0.1:5177/ |
| `npm run typecheck` | `tsc --noEmit` |
| `npm test` | unit tests (`tests/**/*.test.ts`, Node's test runner via tsx) |
| `npm run build` | Vite build into `dist/` (git-ignored) |
| `npm run publish` | build, then write `index.html` and `build/` in this folder, which GitHub Pages serves. Commit them only when the user asks |

Run `npm run typecheck && npm test` before finishing a task.

## Layout

- `src/sim/`: game rules, pure TypeScript, **no Phaser import**: grid, turns, combat and hit chances, guard AI, vision and the alarm, carrying, abilities and mission state. Seeded RNG, so tests can force hits and misses.
- `src/render/`: board drawing and overlays (movement range, detection risk, hit chance).
- `src/scenes/`: Phaser scenes. They draw and send orders, and never hold game rules.
- `src/data/`: mission and tuning data as JSON (the rescue map, patrol routes, ability numbers).
- `tests/`: unit tests for `src/sim/`.
- Board scale: 64 px tiles on a 1920 × 1080 reference canvas, scaled to fit the window ([art/STYLE.md](art/STYLE.md#settled)). Keep the tile size in one constant.
- `src/index.html` is the source page. `npm run publish` writes the served `index.html` and `build/` here.

## Shared checkout

Follow the [shared checkout workflow](../WORKFLOW.md#shared-checkout-coordination). Check both handoffs and the working diff before editing. Claim the specific files for your unit in your own handoff. Release the claim when finished.
