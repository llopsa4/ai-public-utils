# Target hardware

The machine every desktop game in this folder is developed and played on. It is the **performance
floor**: a game that holds its frame-rate target here is within spec. Read this before designing
rendering, art resolution, entity counts or memory use. The Steam Deck comparison is in
[STEAM-DECK.md](STEAM-DECK.md).

Applies to the desktop browser games (Adventure, Survival, Dead Woods, Last Perimeter, Turtle
Tactics, FFCardGame). **Kota targets smartphones and tablets and is not covered here**; its own
guides own that target.

Audited 2026-12-08 from Windows (CIM/WMI queries). Rows marked *not measured* are inferred from the
part number, not benchmarked. Re-audit if the hardware changes.

## Specs

| Part | Value |
| --- | --- |
| Machine | HP EliteBook 840 G5 (13.3-class business laptop, thin chassis, passive-limited cooling) |
| OS | Windows 11 Pro, build 26300, 64-bit |
| CPU | Intel Core i7-8550U (Kaby Lake Refresh, 14 nm): 4 cores / 8 threads, 1.8 GHz base, up to 4.0 GHz turbo, 8 MB L3, 15 W TDP |
| GPU | Intel UHD Graphics 620, **integrated only** (no NVIDIA/AMD card): 24 EUs, up to about 1.15 GHz, about 0.44 TFLOPS FP32 (computed: 24 EU x 16 FLOP/clk x 1.15 GHz) |
| VRAM | none dedicated; shares system RAM (Windows reports a 1 GB adapter figure) |
| RAM | 24 GB DDR4-2400 SO-DIMM: 16 GB (Micron) + 8 GB (Kingston), so only the first 16 GB runs dual-channel |
| Memory bandwidth | about 38 GB/s peak dual-channel (computed: 2 x 19.2 GB/s); about 19 GB/s in the single-channel region. The CPU and GPU share it |
| Storage | Samsung PM981a-class 512 GB NVMe SSD (477 GB usable, about 212 GB free) |
| Displays | internal 1920x1080 (shown scaled to 1280x720, i.e. 150% Windows scaling); external 1920x1200 (16:10) and 1920x1080 |
| Refresh rate | Windows reports 120 Hz on the primary display; do not rely on it. Target 60 fps |
| Power | AC plugged in during the audit, Balanced plan. Laptop CPUs boost briefly then throttle under sustained load (*not measured*) |
| Input | keyboard and mouse; no controller or touch is assumed |

Development tools on this machine: Node 24.15.0, npm 11.12.1, Google Chrome 158.0.4370.61.

## What the numbers mean for games

The binding constraint is the **integrated GPU and shared memory bandwidth**, not RAM size or CPU
count. At native 1080p the GPU has about 0.2 GFLOP of shader budget per pixel per second of frame
time at 60 fps; fill rate and overdraw run out long before geometry or entity logic does.

## Performance budgets (proposed defaults)

These are working defaults derived from the specs above, not measured limits. Tighten or relax them
when a game's `?bench` / `?debug` numbers (see each game's `TESTING.md`) show otherwise, and record
the change in that game's own guide, not here.

- **Frame rate:** 60 fps at 1920x1080 on this machine, plugged in. Frame budget is 16.6 ms; aim for
  at most 11 ms of simulation plus render so thermal throttling has headroom.
- **Fill rate first:** keep full-screen translucent layers to 2 or 3 at most; avoid full-screen
  blur, bloom, per-pixel lighting shaders and large soft-edged particle overlays. Prefer cheap
  tinted overlays, baked lighting and small sprites.
- **Render scale:** give every game a render-scale or quality setting (for example 100%, 75%, 50%)
  and keep UI text crisp by drawing it at native resolution. The game must stay playable at 1280x720
  internal resolution.
- **Textures:** budget about 512 MB of decoded GPU texture memory (RGBA is 4 bytes per pixel, so one
  4096x4096 texture is 64 MB). Prefer atlases of 2048x2048 or smaller, batch draw calls, and avoid
  per-frame texture uploads.
- **JavaScript heap:** keep it under about 1 GB and avoid per-frame allocations that cause garbage
  collection hitches. Pool entities and projectiles.
- **CPU:** assume 4 cores / 8 threads at roughly 2.5 to 3.5 GHz sustained; keep simulation on one
  thread unless a worker is clearly justified, and avoid O(n^2) entity loops (use spatial grids).
- **Layouts:** UI must read at 1280x720 and at 16:10 (1920x1200, and the Steam Deck's 1280x800). Do
  not assume 16:9 only.
- **Disk and load:** SSD, so loading is not the constraint; still keep the first-load download of a
  game reasonable because the games ship as static pages.

## Using this file

- A new game's `DESIGN.md` or `DEVELOPMENT.md` should link here for its performance target instead
  of copying numbers. A game with a different target (a mobile game, a headless tool) states its own
  and says why.
- Existing per-game targets (for example Last Perimeter's roughly 500 zombies at 60 fps) stay in
  that game's guide and must hold on this machine.
