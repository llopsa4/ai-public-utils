# Steam Deck comparison

How the [target PC](HARDWARE.md) compares with the Steam Deck, so a game can be designed once for
the PC and still be sensible on a Deck. Deck figures are Valve's published specs; PC figures are in
[HARDWARE.md](HARDWARE.md). Ratios marked *computed* come from those numbers; nothing here was
benchmarked on either device.

## Side by side

| | Target PC (HP EliteBook 840 G5) | Steam Deck LCD | Steam Deck OLED |
| --- | --- | --- | --- |
| CPU | Intel i7-8550U, 4C/8T, 1.8 to 4.0 GHz, 14 nm Skylake-derived cores | AMD custom APU, Zen 2, 4C/8T, 2.4 to 3.5 GHz, 7 nm | same cores, 6 nm |
| GPU | Intel UHD 620, 24 EUs, about 0.44 TFLOPS | AMD RDNA 2, 8 CUs, 1.0 to 1.6 GHz, up to 1.6 TFLOPS | same GPU, 1.6 TFLOPS |
| Power envelope | 15 W CPU+GPU package in a thin chassis | 4 to 15 W APU | 4 to 15 W APU |
| RAM | 24 GB DDR4-2400 (16 GB dual-channel + 8 GB single) | 16 GB LPDDR5-5500 | 16 GB LPDDR5-6400 |
| Memory bandwidth | about 38 GB/s peak (19 GB/s single-channel region) | about 88 GB/s | about 102 GB/s |
| Storage | 512 GB NVMe | 64 GB eMMC, or 256/512 GB NVMe | 512 GB or 1 TB NVMe |
| Screen | 1920x1080 internal, 1920x1200 and 1920x1080 external | 7" 1280x800, 60 Hz, 16:10 | 7.4" 1280x800, 90 Hz, HDR, 16:10 |
| OS | Windows 11 | SteamOS (Linux, games run via Proton) | SteamOS |
| Input | keyboard and mouse | gamepad, touchscreen, trackpads | same |

## Reading the comparison

- **GPU: the Deck is about 3.6 times faster** (computed: 1.6 / 0.44 TFLOPS), with **about 2.3 to 2.7
  times the memory bandwidth** (computed). The target PC is the weakest link for rendering.
- **Pixels: the PC draws about twice as many** (1920x1080 is 2.07 Mpx, 1280x800 is 1.02 Mpx,
  computed). Per pixel, the Deck has roughly **7 times the GPU budget** of this PC at native 1080p.
  A game that holds 60 fps here at 1080p should hold it on a Deck at its native 1280x800 with a
  comfortable margin on the graphics side.
- **CPU: roughly comparable.** The i7-8550U turbos higher (4.0 vs 3.5 GHz) but Zen 2 does more work
  per clock, and both are 4C/8T parts held to about 15 W, so sustained multi-thread throughput should
  be in the same range (*not measured*). Treat CPU-bound simulation, such as a large zombie horde, as
  equal and keep the PC's frame budget as the limit.
- **RAM: the PC has more** (24 vs 16 GB), and the Deck's 16 GB is shared between CPU and GPU like the
  PC's. The budgets in [HARDWARE.md](HARDWARE.md) already fit inside 16 GB.
- **Storage: both are fast NVMe** except the 64 GB Deck eMMC model, which is slower to load.
- **Verdict:** if a game meets the budgets in HARDWARE.md, the Steam Deck is not a performance risk.
  The risks on a Deck are not speed but platform and input (below).

## What changes on a Deck (not performance)

- **Screen:** 16:10 at 1280x800 and a 7-inch panel. Keep UI text and click targets large enough for
  a small screen (the same layout rule as in HARDWARE.md: 1280x720 and 16:10 must read well).
- **Input:** desktop games here assume keyboard and mouse. The Deck can emulate them through its
  trackpads and Steam Input, but point-and-click precision, hover-only interactions and many-key
  shortcuts are awkward. A game that wants Deck-friendly play should offer touch/gamepad input or
  large buttons; this is optional and a per-game decision.
- **Platform:** the games are static web pages, so on a Deck they run in a browser (Chrome or
  Firefox in Desktop Mode, or added to Steam as a non-Steam shortcut). Chromium on Linux uses the
  AMD GPU well; no Windows-only APIs should be used.
- **Refresh rate:** the OLED runs at up to 90 Hz. Drive animation by delta time, never by assuming a
  fixed 60 frames per second.
- **Battery:** the Deck is often played unplugged at 4 to 15 W; lighter rendering saves battery
  even when the frame rate is already fine.

## Sources

Deck specs: [Steam Deck OLED vs LCD internal comparison (PC Gamer)](https://www.pcgamer.com/steam-deck-oled-vs-steam-deck-lcd-internal-comparison/),
[Steam Deck OLED review (Tom's Hardware)](https://www.tomshardware.com/video-games/handheld-gaming/steam-deck-oled),
[Steam Deck (Wikipedia)](https://en.wikipedia.org/wiki/Steam_Deck). Sources disagree on APU codenames
and on whether the GPU clock range starts at 1.0 or 1.6 GHz; 1.6 TFLOPS is the peak figure used above.
