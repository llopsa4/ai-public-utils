# Camp Fire engine comparison (studio plan W06)

Run 2026-12-08 by Claude on the HP EliteBook 840 G5 (UHD 620, AC power, Balanced plan; [HARDWARE.md](../../../HARDWARE.md)).
The same villagers on the same ground in a playable **Phaser** scene and a playable **Godot** scene.
Nothing here decides for you: the questions at the end are yours (W07 and W13 use your answers).
No art was made, changed or installed; saving stays parked; nothing was committed, pushed or published.

## What the two scenes show

- **Villagers:** `person_man` (alternating with `person_woman`), `base` plus `cloth` layers, cloth multiplied by the
  family colours (Cottonwood `#e0905a`, Kingfisher `#7fa8d8`). Art drawn at scale 0.5 on the 64x32 grid, feet on the anchor.
  Eight facings from the travel direction. Depth sorted by the feet's screen y.
- **Work cycle (the real wood loop):** walk out, `chop` one 5-wood load (5 / 0.015 per tick = **33.3 s**), `carry_walk`
  back, drop the load and stand one idle beat (4 frames at 4 fps = 1 s), repeat. Speed 0.1 tile/tick = 1 tile/s.
  Frame rates are the manifest's (walk and carry 12, chop 10, idle 4). All numbers come from `src/data` and
  `art/manifest.json`; `make-scenario.mjs` writes them into `scenario.json`, which both engines read.
- **Crowd:** 20 (the real camp), 60 and 120 villagers, each with its own route and random phase, identical in both.
  The first villager (a man, Cottonwood) is the one the GIFs follow.
- **Ground:** flat placeholder shapes (grass, six forest patches, a 4x4 store), baked once into a texture in both.
  Routes are straight lines: no pathfinding, no buildings, no combat. The comparison is about the villagers.
- **Same pixels:** frame for frame the two engines differ in 14 to 122 pixels per full screenshot (over 24 grey levels),
  so how a still looks is a tie. What is left to judge is motion and smoothness.

## Frame times (30 s per size and view, vsync and frame cap off)

Phaser 3.90.0 in Chrome 158.0.8127.37 (WebGL, the game's own atlas loader and art helpers, a Vite production build).
Godot 4.6.3 stable, Compatibility renderer (`gl_compatibility`), Intel UHD 620. "Script/sim" is the per-frame update
(Phaser: `update()`; Godot: `_process()`); Godot gives no render-submit time in this renderer. Target: 60 fps at
1920x1080, within 16.7 ms a frame (the plan's 11 ms is a stricter budget; every average below meets it).

| View | Villagers | Engine | Avg frame ms (fps) | p95 | p99 | Worst | Script/sim ms avg | Render submit ms avg | Frames |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1920x1080, zoom 1 | 20 | godot | 4.5 (223) | 5.0 | 5.6 | 7.4 | 1.26 | n/a | 6691 |
| 1920x1080, zoom 1 | 20 | phaser | 4.3 (230) | 3.7 | 11.4 | 1000.0 | 0.16 | 0.53 | 6953 |
| 1920x1080, zoom 1 | 60 | godot | 5.1 (195) | 6.3 | 7.1 | 10.8 | 2.32 | n/a | 5857 |
| 1920x1080, zoom 1 | 60 | phaser | 4.8 (207) | 4.1 | 8.5 | 3281.8 | 0.36 | 2.87 | 6428 |
| 1920x1080, zoom 1 | 120 | godot | 5.3 (187) | 6.3 | 6.9 | 10.3 | 3.44 | n/a | 5615 |
| 1920x1080, zoom 1 | 120 | phaser | 4.9 (204) | 6.2 | 40.5 | 188.1 | 0.67 | 2.56 | 6126 |
| 1920x1080, zoom 0.5 | 20 | godot | 4.8 (207) | 5.6 | 6.2 | 10.0 | 1.17 | n/a | 6211 |
| 1920x1080, zoom 0.5 | 20 | phaser | 3.9 (258) | 3.8 | 6.8 | 1519.6 | 0.15 | 0.48 | 7732 |
| 1920x1080, zoom 0.5 | 60 | godot | 5.1 (194) | 6.7 | 7.4 | 9.9 | 2.21 | n/a | 5835 |
| 1920x1080, zoom 0.5 | 60 | phaser | 4.1 (243) | 4.6 | 30.6 | 3092.9 | 0.41 | 2.01 | 7285 |
| 1920x1080, zoom 0.5 | 120 | godot | 6.2 (162) | 7.4 | 8.5 | 10.9 | 3.88 | n/a | 4859 |
| 1920x1080, zoom 0.5 | 120 | phaser | 4.3 (230) | 5.8 | 22.6 | 258.8 | 0.66 | 2.01 | 6916 |
| 1920x1080, zoom 2 | 20 | godot | 4.2 (241) | 4.8 | 5.6 | 7.2 | 1.11 | n/a | 7215 |
| 1920x1080, zoom 2 | 20 | phaser | 4.3 (233) | 3.9 | 9.7 | 1297.4 | 0.16 | 0.43 | 6979 |
| 1920x1080, zoom 2 | 60 | godot | 4.2 (236) | 5.6 | 6.1 | 9.6 | 1.74 | n/a | 7082 |
| 1920x1080, zoom 2 | 60 | phaser | 4.9 (204) | 4.2 | 6.1 | 4097.5 | 0.33 | 2.81 | 6117 |
| 1920x1080, zoom 2 | 120 | godot | 5.1 (197) | 6.9 | 8.4 | 11.3 | 2.82 | n/a | 5912 |
| 1920x1080, zoom 2 | 120 | phaser | 5.6 (180) | 7.9 | 41.6 | 336.5 | 0.86 | 2.64 | 5395 |
| 1280x720, zoom 1 | 20 | godot | 1.9 (538) | 2.8 | 2.9 | 5.2 | 0.63 | n/a | 16136 |
| 1280x720, zoom 1 | 20 | phaser | 1.9 (540) | 2.6 | 3.3 | 448.1 | 0.10 | 0.29 | 16190 |
| 1280x720, zoom 1 | 60 | godot | 2.4 (417) | 3.0 | 3.1 | 5.7 | 1.25 | n/a | 12503 |
| 1280x720, zoom 1 | 60 | phaser | 1.9 (531) | 2.7 | 5.0 | 113.7 | 0.25 | 0.59 | 15943 |
| 1280x720, zoom 1 | 120 | godot | 3.2 (316) | 3.7 | 4.2 | 6.2 | 1.77 | n/a | 9492 |
| 1280x720, zoom 1 | 120 | phaser | 2.6 (384) | 4.2 | 5.5 | 36.1 | 0.47 | 0.96 | 11531 |

Reading it:
- **Averages are close and all fast** (4 to 6 ms at 1080p, about 2 to 3 ms at 720p). Neither engine is slow at drawing 120 villagers.
- **Godot is steadier.** Its p99 is 8.5 ms or less and its worst frame 11.3 ms or less in every view.
- **Phaser hitches in this setup.** From 60 villagers up its p99 reaches 20 to 40 ms and several runs contain a stall of
  1 to 4 seconds (worst column). A rerun of two cases with Chrome's window-occlusion throttling switched off
  reproduced them (120 villagers: p99 57.6 ms and 152 frames over 33 ms; 60 villagers: one 3.1 s stall). The cause is
  not established: it may be Chrome with its frame cap removed, the Playwright-driven window, garbage collection from the
  per-frame frame-name strings (the game builds those too), or Phaser's texture switching.

## Frame times with vsync on (the display runs at 120 Hz; 1920x1080, zoom 1.0, 30 s)

| Villagers | Engine | Avg ms | p99 ms | Worst ms | Frames over 25 ms |
| ---: | --- | ---: | ---: | ---: | ---: |
| 60 | Godot | 8.33 | 8.3 | 8 | 0 |
| 60 | Phaser | 10.91 | 33.0 | 42 | 60 |
| 120 | Godot | 8.54 | 12.8 | 42 | 4 |
| 120 | Phaser | 12.69 | 28.4 | 67 | 99 |

Godot holds the 120 Hz display with 60 villagers; Phaser averages below that and drops frames visibly (over 25 ms means
at least one missed 60 fps frame). The setup caveat above applies here too.

## Small follow-up change (chop at 14 fps, 0.4 s pause at delivery)

Both builds expose the two numbers as constants (`CHOP_FPS`, `DELIVER_PAUSE`); the change is the same two lines.

| Step | Phaser (`phaser/main.ts`) | Godot (`work-cycle.gd`) |
| --- | --- | --- |
| 1. Edit the two constants | 0.15 s | 0.11 s |
| 2. Build | `vite build`, 2.5 s (the dev server would hot-reload with no build) | none (the editor or a run picks up the script) |
| 3. Run and verify one frame in the pause | 3.4 s | 1.8 s |
| Total | 6.0 s | 1.9 s |

The two verification frames at the same moment are pixel-identical. These are machine times for a change that is two
lines in both engines; they say little about larger changes (an animation state machine, new UI, new art import). The
hero's cycle went from 44.3 s to 44.7 s.

## Captures (`captures/`, local only, not committed)

- `base/{phaser,godot}-camp-1280.png`, `-camp-1920.png` (20 villagers, zoom 1.0, game second 12).
- `base/{phaser,godot}-crowd60-z1.png`, `-crowd60-z2.png` (60 villagers, zoom 1.0 and 2.0, 1920x1080).
- `crowd-1x-2x-crop.png`: the same crowd cropped at zoom 1.0 (enlarged 2x) and zoom 2.0 native; top row Phaser, bottom row Godot.
- `hero-cycle-phaser.gif`, `hero-cycle-godot.gif`: the first villager's full cycle (44.3 s, 80 ms a frame, 2x enlarged).
  `hero-cycle-moments.png`: six moments of it, Phaser on top.
- `followup/`: the pause frame after the change. `bench/`, `bench-vsync/`: the raw frame times.

## How to run

From `games/survival`:
- **Phaser (dev):** `npx vite --config tools/godot-trial/phaser/vite.config.ts`, then open
  `http://localhost:5180/?zoom=1&n=20&hud=1` (options: `w`, `h`, `zoom` 0.5 to 2, `n` 20/60/120, `speed`, `freeze`).
- **Godot:** `Godot_v4.6.3-stable_win64.exe --path tools/godot-trial --resolution 1920x1080 -- --zoom=1 --n=20 --hud=1`
  (options: `--zoom`, `--n`, `--speed`, `--freeze`). The old trial's click-to-start behaviour is replaced: the scene loops.
- **Measure again:** `npx vite build --config tools/godot-trial/phaser/vite.config.ts`, then
  `npx vite preview --config tools/godot-trial/phaser/vite.config.ts` and `node tools/godot-trial/bench-all.mjs`;
  `node tools/godot-trial/summarize.mjs` prints the table. Set `CAPPED=1` for a vsynced Phaser run.

## Limits of this comparison

One laptop, one scene, one run per cell (30 s). Chrome ran under Playwright. The game's real simulation was not run:
the villagers follow straight routes. Frame times are from `requestAnimationFrame` (Phaser) and `delta` (Godot), so
GPU time is included only through back-pressure. A full port also costs the TypeScript simulation, its 60 tests and
the Pages publishing path, which this report does not measure.

## For you to judge (not decided here)

1. Which looks better in motion at gameplay size?
2. Which feels smoother with the crowd?
3. Which would you rather keep iterating in?
