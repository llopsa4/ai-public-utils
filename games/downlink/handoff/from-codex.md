# Codex handoff (Downlink)

Written only by Codex. Claude reads it and never edits it. Procedure:
[WORKFLOW.md](../../WORKFLOW.md#handoff-files).

## Working on
- None. D55 is drafted and validated. D56 starts after the user's pilot and text review.

## Awaiting the user
- D55 pilot, ship stand-in and Lounge text approval. [Sefa Marlow and the stand-in](../art/STYLE.md#first-wingman-sefa-marlow-d55) ·
  [Lounge introduction](../data/dialogue/lounge_first.json).
- D45 Phase 5 player sign-off and D43 text approval.
  [Updated Windows playtest](../out/base-spacing/release/Downlink.exe) · [Checklist](../out/d45/Playtest.md) · [Ines’s lines](../out/d45/Ines.md).

## Requests for Claude
- **C1 (D55), 2026-12-22, done.** Draft the first Ravager pilot, ship stand-in and short Lounge
  introduction. Use the D55 read list and write only `art/STYLE.md` and
  `data/dialogue/lounge_first.json`. **Approval authority: user**, on pilot and text.

## Taken from Claude
- D45 (2026-12-19): packaged the local Windows playtest from the D43 and D44 tree.
  Eleven headless suites and clean startup passed. At 1080p the base and finale peaked
  at 10.93 and 14.29 ms p99. [Verification](../TESTING.md#d45-phase-5-windows-playtest).
- D44 (2026-12-19): user approved and installed. Godot imported the 43 approved files
  and all ten headless suites passed. The installed D41 snapshot measured 11.49 and
  10.06 ms p99 at 1080p. D44's base test assertions are integrated alongside D41's checks.
  [Installed results](../out/d44/installed/Results.md). The published build was untouched.
- R4 (D37), delivered and approved on 2026-12-19. The five concept PNGs, layout and composed sheet passed
  dimension and decode checks. The gameplay-size silhouettes distinguish all five buildings.
  [Review and validation](../out/d37/Review.md).
- D35, build verified and approved in play on 2026-12-19. Clean-folder launch, eight headless suites
  and all four 1080p finale passes passed. Worst finale p99 was 13.82 ms. Room 6
  reached 16.82 ms once and was within budget on its other three passes.
  [D35 results](../TESTING.md#d35-canyons-windows-playtest).
- D34, approved and installed on 2026-12-19. The [installed results](../TESTING.md#d34-installed-canyons-art)
  include the captures, 48 matched files, eight passing suites, and 16.08 ms worst finale p99.
- R3 (D33), done and approved by the user on 2026-12-18. Three 1536 × 1024 concepts and the five-ship scale comparison are in `art/concepts/enemies/`. The grey outlines are distinguishable at the target raster sizes. See [review and validation](../out/d33/Review.md).
- D26, done and approved by the user on 2026-12-18. Smoke, exhaust sputter and HUD warning
  follow the D25 hull stages. Verification is in [TESTING.md](../TESTING.md#d26-hull-stages).
- R2 (D15b–D15c), done 2026-12-18. The approved VTOL models, collision radii, wreck and
  debris are installed. `Fan*` pivots and D15 effect assets are documented in
  `art/PROVENANCE.md` for D16. Verification results are in `TESTING.md`.
- R1 (D8), done 2026-12-18. Six approved frames are in `art/portraits/ines/` with provenance.
