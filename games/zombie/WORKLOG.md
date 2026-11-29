# Dead Woods current status

Updated 2026-11-27 (Z134 raiders drawn apart; Z131 squatter counter; Z130 select keys; Z127 Help tab title and Hold line; Z126 selection line; Z125 Finish check; Z124 Bond scenes; Z120 play audit; Z119 Help panel; Z118 Help text approved; Z117 Cass silent and low; Z115 docs match the game; K4 A17 batch 2 keys and brief; A19 turned-squatter animations installed; Z113 Base 2 debrief and record; Z112 squatter figure wiring; Z111 traps catch raiders; Z110 broken fence + A17 brief; Z109 Mission 2 carry-in; units Z109–Z114 and test stops planned; Z94 Base 2 build; Z106 Finish action; Z105 zombies vs squatters; Z93 Mission 2 build; Z92 Mission 2 design; Z99 raider AI; Z89 Theo bio; Z98 enemy highlight; Z97 food off; Z104 house pieces; Z103 trees + forest border; Z102 ground code; Z101 readability + glitch; Z86 Bios half layout; Z85 Bios page). Shared procedure: [WORKFLOW.md](../WORKFLOW.md). Per-agent
activity and requests: [from Claude](handoff/from-claude.md), [from Codex](handoff/from-codex.md).
Per-unit history lives in git log and the PLAN.md rows, not here.

## Mode
- **Codex + Claude** since 2026-11-22 (user): Claude builds code and grey stand-ins; Codex generates
  and installs all art ([modes](../WORKFLOW.md#modes-and-ownership)).

## Current state
- E7 house art is approved and installed locally. All 14 final PNGs match the approved preview. The isolated pack, checkout typecheck, 425 unit tests, and Chromium in Mission 1 and Base 1 passed. Installed preview at http://127.0.0.1:5305/.
- Playable slice: New Game → Intro (tutorial) → Mission 1 (house in the woods) → Base 1 (fix, cook,
  traps, 18-zombie herd, herd checkpoint), all on 64 × 64 maps (Z77) → "To be continued", with saves (v2), pause menu, options,
  key rebinding, squad panel, Commandos-style mouse, code-made audio and adaptive ambience.
- Art installed locally and final: Cass, Eli, the nine zombie sheets (fresh, decayed, rotting), the
  UI kit, icons, portraits, title background and logo (A1–A11), the A12 Hold and A13 Bond icons,
  the 35 E1–E4 environment sprites, and A14 Ray and June animations, portraits, weapon icons and arrows.
- Balance is judged by the user playing; the scripted balance bot was removed on 2026-11-25 (user).
- A12 passed art packing, typecheck, 321 unit tests and a Chromium check in Mission 1. Both e2e
  specs passed at Z63. Gate 3 (playtest) passed
  2026-11-24. The installed E1 batch passed art packing, typecheck and Chromium rendering checks in
  all three world scenes. Hand play remains pending.
- A13's installed icon and UI atlas match the approved preview byte-for-byte. Typecheck, 349 unit tests and Chromium rendering in Mission 1 and Base 1 passed.
- Z64 Difficulty: Easy / Normal / Hard in Options. Typecheck, 357 unit tests and both e2e specs pass; the user accepted it on 2026-11-25.
- Z65 Shuffles + herd direction: 4 Mission 1 layouts, 4 Base 1 roamer layouts, herd from any edge with its own warning line and arrow. Typecheck, 366 unit tests and both e2e specs pass; not yet seen by the user.
- Z79 Roster wiring: Ray and June exist as survivor kinds with stand-in art (not yet in any scene). Typecheck and 373 unit tests pass.
- Z80 Bow, arrows, Tracker: the bow (8 arrows each, dropped and picked up), Weapon 3 key, Hold bow-first, Quick draw, Tracker rings. Typecheck, 385 unit tests, both e2e specs and a Chromium check in Mission 1 (Ray added through `dw.join`) pass; not yet seen by the user.
- Z81 Base 1 with four: Ray and June join Cass and Eli in Base 1 (stand-in art, usual tiles until Z82 hands poses), herd 18 (Easy 12, Hard 24). Typecheck, 388 unit tests and both e2e specs pass; not yet seen by the user.
- Z82 Rescue cutscene: after Mission 1, six zombies, arrows from Ray and June, their walk-in and `m01Rescue`; Base 1 starts with all four on their end tiles. Typecheck, 393 unit tests, both e2e specs and a Chromium run from the win into Base 1 pass; not yet seen by the user.
- Z101 Readability + glitch: the camera starts at 1.5× (wheel still zooms out to 1×); every survivor, zombie and human has a code-drawn contact shadow; the dark rectangle during `m01Start` is gone (empty padded HUD texts and the action bar now start hidden). Typecheck, 405 unit tests, both e2e specs and Chromium checks in Mission 1, Base 1 and the Intro pass; not yet seen by the user.
- Z102 Ground code and E5 art: moss ground with dirt and leaf-litter decals and small scatter pieces placed by a stable hash. The user approved the finished sprites, including a worn-earth path tile. The 15 installed PNGs match the approved preview, and Chromium verified them in Intro, Mission 1 and Base 1.
- Z103 Trees + forest border and E6 art: two tall pines, a leafy birch and a dead snag appear along the far treeline and in thick woods. Each map has a 10-tile decorative forest border that fades into grey mist. All four installed PNGs match the approved preview. Chromium verified tree occlusion and border mist in Intro, Mission 1 and Base 1.
- Z86 Bios half layout: the figure card is half the page, text the other half; a final `bio_<kind>` shows 1:1 on a shared baseline. Typecheck, 405 tests, both e2e specs and Chromium checks (100 / 125 / 150%) pass; not yet seen by the user.
- Z85 Bios page: a Bios button in Pause and on the title (with a save); tabs, figure (idle frame scaled up until `bio_<kind>` is final), header and scrolling story. Typecheck, 405 unit tests, both e2e specs and Chromium checks pass; not yet seen by the user.
- E3 installation matches the 12 approved sprite hashes. Typecheck, 366 unit tests and Chromium rendering in Mission 1 and Base 1 passed.
- E4 installation matches the 12 approved hashes. Typecheck, art tests and Chromium in Mission 1 and Base 1 passed. The full suite during Z81 work had 381 passes and seven gameplay failures. A focused simulation rerun had six failures as Z81 work continued. See the Codex handoff for logs.
- A14 installation matches the reviewed 149 assets and all six atlas files. Typecheck, 393 unit tests and Chromium checks in Base 1 and the Mission 1 rescue passed.
- Local playtest preview opened at http://127.0.0.1:5175/. Typecheck and both Chromium e2e specs passed again. Mission 1 balance and the rescue still await hand play.
- Git: everything from Bios (Z83) through Z106, with the E5–E7, A15, A16 and A18 art, and the rebuilt published output are committed and pushed to `main` (2026-11-26, user request); this supersedes older "uncommitted" notes below and in the handoffs.

## Pending decisions
- The 7-character roster: Cass, Eli, Ray and June are settled (Ray and June grilled 2026-11-25,
  Z78); three more are still to design (PLAN.md *Later*).
- Improvements grilled 2026-11-24 (no new chapters or scenes): DESIGN §20–22, STYLE *Environment
  art*, PLAN rows Z58–Z65 + E1–E4.
- Feedback grilled 2026-11-25 (new Intro start, tutorial pause, music, font, cones, HUD, names,
  traits, bond technique, 64 × 64 maps): DESIGN §5–§19 + §23, PLAN rows Z66–Z77 + A12, A13.

## Next action
- Claude: Hut grill done 2026-11-29 (user approved): DESIGN §28 (Frostpunk-style camp, days 16–30; prologue days 12–15) and PLAN rows H1–H13, K6, A23, T6. Order: Z114 → H1 (Haiku) → H2 perf check → H3…H13. Nothing built yet.
- Claude: Z100 (flow and save) done 2026-11-27, uncommitted: Base 1 → Mission 2 → Base 2 → Ray's hut card → end page (Replay Base 2, Menu), every stage and the Base 2 wave checkpoint saved; an old "Base 1 held" save Continues into Mission 2. Typecheck, 512 tests and all 5 e2e (new `story.spec.ts`) pass. Next: the user's **T3 playtest** (and the open T1, T2).
- Claude: Z133 (Intro rescue shot) done 2026-11-27, uncommitted: no step line or Eli shot before the freeze; the rescue zombie dies to one round (25 HP). Typecheck, 509 tests, both e2e and Chromium pass. Next: Z100 (Opus).
- Codex: A22 is approved and installed locally on `main` at `0a4037b0`. The icon and UI atlas match the preview by SHA-256. Typecheck, 17 focused unit tests and Chromium at 100% and 150% text passed. The checkout is dirty with earlier changes and this installation. Local game at http://127.0.0.1:5399/. Published output was not rebuilt.
- Claude: Z134 (raiders drawn apart) done 2026-11-27, uncommitted. Typecheck, 507 tests, both e2e and Chromium (Base 2 wave) pass. Next: Z133 (Opus).
- Claude: Z132 (Base 1 win talk, audit 12) done 2026-11-27, uncommitted, the user approved the lines. Typecheck and 501 tests pass. Next: Z134 (Sonnet), then Z133 (Opus).
- Claude: Z131 (Mission 2 squatter counter, audit 4) done 2026-11-27, uncommitted. Typecheck, both e2e and Chromium pass; unit tests 500 of 501, the perf benchmarks pass alone. Next: Z132 (Sonnet, user approves the lines).
- Claude: Z130 (select keys, audit 7) done 2026-11-27, uncommitted: F1–F4 and F6 select Cass, Eli, Ray, June, Theo. Typecheck, 501 tests, both e2e and Chromium (Base 1, Base 2) pass. Next: Z131 (Sonnet).
- Claude: Z129 (Mission 2 Debrief cache row, audit 5) done 2026-11-27, uncommitted. Typecheck, 499 tests, both e2e and Chromium pass. Next: Z130 (Sonnet).
- Claude: Z128 (audit 13) closed 2026-11-27, uncommitted: raiders already arrive on separate tiles (regression test only); they stack a few seconds later while walking, the user chose drawing-only spreading (new row Z134, after Z132). Typecheck and 499 tests pass. Next: Z129 (Sonnet).
- Claude: Z127 (Help tab title and Hold line, audit 10, 11) done 2026-11-27, uncommitted, the user approved the wording. Typecheck, tests, both e2e and Chromium (Base 1 Help) pass. Next: Z128 (Sonnet).
- Claude: Z126 (selection line without HP, audit 3) done 2026-11-27, uncommitted: Intro, Missions and Bases show name, stance and the weapon's player label ("Eli · walk · Gun · lure ready"). Typecheck, 496 tests, both e2e and Chromium (Intro, Mission 1, Base 1) pass. Next: Z127 (Sonnet).
- Claude: Z125 (audit 8) closed 2026-11-27, uncommitted: not reproduced, Finish already stays while bodies count down; a regression test only. Typecheck and 496 tests pass. Next: Z126 (Sonnet).
- Claude: Z124 (Bond only in Mission 1 and Base 1, audit 9) done 2026-11-27, uncommitted: Mission 2 and Base 2 have no Bond button, move or Help line. Typecheck, 495 tests, both e2e and Chromium pass. Next: Z125 (Sonnet).
- Claude: Z123 (Debrief input guard, audit 2) done 2026-11-27, uncommitted. Typecheck, 494 tests, both e2e and a Chromium run of Mission 1's win pass. Next: Z124 (Sonnet).
- Claude: Z121 (squad health bar on top, audit 1) done 2026-11-27, uncommitted: `Squad.ts` `rebuild()` brings the bars to the front. Typecheck, 494 tests and both e2e pass; the bar on Cass's card is not yet seen in play. Z122 (Y and N in the docs) done 2026-11-27, docs only: DESIGN §19 now matches `keys.json` (N is the rebindable Finish, Y and N only answer the pause menu's questions). Next: Z123 (Sonnet).
- Claude: Z120 (play audit) done 2026-11-27, docs only. 14 numbered findings are in `handoff/from-claude.md`. The main ones: the squad card health bar is hidden under the card, the Debrief closes on the first Enter, the selection line shows HP, Mission 2 has no squatter count and its Debrief has no cache line. The user made all 14 into rows Z121–Z133, ordered easiest first. Next: Z121 (Haiku), then Z100 after Z133. **Codex:** A22 (`icon_hud_squatter`) opens with Z131.
- Claude: Z119 (Help panel) done 2026-11-27, uncommitted; the user approved the Z118 text. H and the "?" button open Help (paused) in every playable scene; the corner key list and the timed start hints are gone. Typecheck, 494 tests, both e2e and Chromium (five scenes, 100% and 150%) pass; not yet seen by the user. Next: Z120 play audit (Opus).
- Codex: A20 Help icon and all 12 A21 Cass and Eli portraits are approved and installed locally on `main` at `0a4037b0`. All 13 PNGs match the previews by SHA-256. The UI atlas changed only in those 13 cells. Checkout typecheck, 31 focused Help, UI and options tests, and Chromium checks at 100% and 150% text passed. The broader unit run was stopped before completion. Local game at http://127.0.0.1:5399/. The checkout remains dirty with earlier work and this installation. Published output was not rebuilt.
- Claude: Z118 Help text written 2026-11-27 (`src/data/help.json`), uncommitted, **awaiting the user's approval**. Then Z119 (Opus).
- Claude: K4 done 2026-11-27, uncommitted: 23 A17 batch 2 stand-ins (lodge walls, openings, roof and furniture; concrete bunker-room walls; metal garage and shed with doorways). The user chose the stone and timber lodge and dropped the wave props. **Codex:** all 23 sprites are approved and installed locally.
- Claude: audit grill done 2026-11-27 (docs only): DESIGN §27 *Help*, Cass silent and fastest low, rows Z115–Z120, A20, A21. Order after **T1**: Z115 → Z116 → Z117 → Z118 (user approves the Help text) → Z119 → Z120 play audit. Codex: A21 (Cass and Eli portraits) is open.
- Claude: Z116 (drop the bar portrait) done 2026-11-27, uncommitted; 488 tests, both e2e pass. Next: Z117 (Cass silent and low). DESIGN §17 and §12 still describe the portrait meter: update them with Z117's docs pass or on the user's word.
- Claude: Z117 (Cass silent and low) done 2026-11-27, uncommitted; 490 tests, both e2e pass. The user approved the trait lines and the Mission 1 hint. DESIGN §12 and §17 no longer mention the bar portrait. Next: Z118 (Help text).
- Claude: Z113 (Base 2 debrief and record) is done and uncommitted (487 tests, both e2e). The next Claude unit is Z100 (flow and save, Opus). The **T1** and **T2** playtests (user) are still open.
- Claude: Z91 (Theo traps better) is built and uncommitted (485 tests). Open: the user's approval of Theo's trait line, then **T2 playtest** (Base 2 with Theo trapping).
- Claude: Z108 is done and uncommitted (story lines approved; 483 tests). **T1 playtest** (user) is still open and its findings come first; the next Claude unit is Z91 (Theo traps better). `base1Why` waits for Z100 to play it.
- The visual pass is complete (DESIGN §20, STYLE *Visual pass*, PLAN Z101–Z104 and E5–E7).
- Claude: Z109–Z112 are done locally. Next is the user's **T1 playtest** in Mission 2 and Base 2.
- Codex: A19's approved living squatter idles are installed locally on `main` at `0a4037b0`. Typecheck, all 483 unit tests with two workers, and Chromium in Mission 2 and Base 2 passed. The game is available at http://127.0.0.1:53233/. Published output was not rebuilt.
- Claude: Z94 (Base 2) and Z107 are done and uncommitted; 474 tests and both e2e passed at Z94.
- Not yet confirmed by the user in play: Z65, Z78–Z82, Bios, Z97–Z98, Mission 2 (Z93, Z105–Z107) and Base 2 (Z94).
- Codex: A18 enemy-highlight icon is approved and installed locally. The isolated art pack, checkout typecheck, all 425 unit tests and the Chromium Mission 1 toggle check passed.
- Codex: E6 and Theo's approved A16 Bios figure are installed locally. The Bios unit suite passed 436 of 437, and all four performance tests passed on the focused rerun. Theo's larger backpack, solar panel and idle revision 2 are approved. The full 67-file gameplay batch is approved and installed. All 67 assets and both atlas pairs match the preview. Typecheck, 437 unit tests at install time and Chromium in Mission 1 passed. Checkout changes are local and uncommitted on `main` at `cff7f580`. Published output was not rebuilt.
- Codex: A19's Finish button and red-cross cursor are installed locally. Both PNGs match the approved preview. Typecheck, 16 scoped tests and Chromium in Mission 2 passed. Published output was not rebuilt.
- Codex: A17 batch 2 installed locally on `main` at `0a4037b0` after user approval. The 23 PNGs and their manifest entries, plus the records in PLAN, CHANGELOG, PROVENANCE and the Codex handoff, are uncommitted. Typecheck and Chromium in Mission 2 and Base 2 passed. The full unit run passed 489 of 490. All four performance tests passed on the isolated rerun. The checkout is at http://127.0.0.1:5394/ and evidence is in `art/inbox/A17-2-install/review/`. Published output was not rebuilt.
- Codex: The nine approved A17 estate sprites are installed locally and marked final. They match the reviewed files byte for byte. Typecheck, all 483 unit tests and Chromium in Mission 2 and Base 2 passed after installation. Local game at http://127.0.0.1:53233/. The sprite, manifest and documentation changes are uncommitted on `main` at `0a4037b0`. Published output was not rebuilt.
- Codex: A19's living squatter sheet is approved and installed locally. All 38 PNGs and both atlas files match the reviewed batch by SHA-256. Typecheck, all 487 unit tests and Chromium in Mission 2 and Base 2 passed. Local game at http://127.0.0.1:53236/. The frames, atlas, manifest, stand-in list and records are uncommitted on `main` at `0a4037b0`. Published output was not rebuilt.
- Codex: A19 is complete. The 50 approved turned-squatter animations are installed locally with final manifest status. All 52 frames and both atlas files match the approved preview. Typecheck, all 487 unit tests and 208 posed sprite views in Chromium across Mission 2 and Base 2 passed. Playtest checkout at http://127.0.0.1:53238/. The art, atlas, manifest, stand-in list and records are uncommitted on `main` at `0a4037b0`. Published output was not rebuilt. T1 and T2 still await player testing.
