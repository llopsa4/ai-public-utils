# Claude handoff (Kota)

Written only by Claude; Codex reads it and never edits it. Procedure:
[WORKFLOW.md](../../WORKFLOW.md#handoff-files).

## Working on
- W10 done 2026-12-08 (studio plan, Kota desktop review): corrections written as request **K3** under *Requests for Codex*. No code, art or approval status touched. K2 (Codex's docs-reconcile request, 2026-11-22) is still open and untaken.
- Nothing. 2026-11-18: pivot to a Brotato-style 2D game (PLAN.md). A1 (invention allowed), A2 (work log,
  superseded plans) A3 (DESIGN.md rewrite) and A4 (old 3D game in the Recycle Bin) done; A5 (2D art pipeline) done, so phase A is complete. B1 written (DESIGN-m1.md), treated as approved on 2026-11-18 ("Continue"); C1 (Phaser skeleton), C2 (waves, threats, pickups), C3 (weapons) and C4 (level-ups and shop) and C5 (bosses) and C6 (camp and save) and C7 (arenas) done; C8 bot balance pass done 2026-11-19 (see WORKLOG); next the user's phone playtest to finish C8. The old hero art plan T1-T7 is superseded.

## Awaiting the user
- Approve the T1 guide changes (then Codex starts K1).
- Check CULTURE.md *Needs review* 27 (fighting gear).
- Review of DESIGN-dakota-content.md (B1 gate) and CULTURE.md *Needs review* 23-26.
- Remaining CULTURE.md *Needs review* items (Lakota/Nakota, orthography, medicines, bison, Iktomi).

## Requests for Codex
- **K1** (2026-11-20, `open`): run the generation prompts in `art/briefs/hero_dakota_woman.md` with
  `art/refs/hero_dakota_woman/sheet.jpg` attached, 1:1, a few results each; deliver them in
  `art/refs/ash_wolf/` as `raw_01.png`, `raw_02.png`, … per [art/PIPELINE.md](../art/PIPELINE.md).
  Approval authority: user. Starts once the user approves the T1 guide changes.

- **K3 = studio task W11 (2026-12-08, `open`, Codex).** Apply the desktop corrections below, then verify Kota on
  Windows. Approval authority: **user** (they judge in play). Pending art stays pending: the Ash Wolf walk frames
  remain unapproved and uninstalled. Files to edit: `game/index.html`, `game/src/main.js`, `game/src/input/touch.js`,
  `game/src/ui/screens.js`, `game/src/ui/hints.js` (the last three-file diff already in the tree stays; build on it).
  Desktop mode is `location.protocol === 'game:'` in `main.js`, which matches the `game` scheme in
  `tools/releases/electron.cjs` (window opens 1280x800, minimum 800x600), so the corrections apply to the Windows
  app only; the browser build keeps touch mode.
  **Reviewed and working (headless Chromium, the `desktop` class forced on, 1280x720 and 1920x1080, no page errors):**
  WASD and arrows move (D held 0.7 s moved the hero 173 px); Space and E are mapped to dash and ability; the touch
  buttons hide and the `WASD / arrows . Move  Space . Dash  E . Ability` label shows; Settings and Back work with
  the mouse and focus returns to the page, so Space does not re-open Settings.
  **Corrections (in this order):**
  1. **No cooldown feedback on desktop.** `setCooldowns` in `screens.js` only dims the hidden touch buttons
     (DESIGN-m1 section 14: dash and ability with cooldown fill). Make `Dash` and `Ability` in
     `#desktop-controls` two separate chips (`Space . Dash`, `E . Ability`) and dim or fill them with the same
     fractions; in the label leave `WASD / arrows . Move` as plain text.
  2. **Mouse drags draw the touch stick.** With the desktop flag, `touch.js` should ignore the floating stick for
     `pointerType === 'mouse'` (keep touch and pen working for touch-screen laptops). Pass `desktop` into `createInput`.
  3. **No Esc.** Esc opens Settings in a run and closes it again (same as Back). Also open Settings (pause) when the
     window loses focus during a run, so alt-tab does not leave the hero standing in a fight.
  4. **No hover or keyboard focus styles.** Add `:hover` and `:focus-visible` to `.opt`, `.card button`, `#settings-btn`
     and `#hint-skip` (under `body.desktop`). Enter and Space on a focused button already work natively.
  5. **HUD too small at 1080p.** Bars are fixed 160 px and labels 11-13 px. In desktop mode scale the HUD elements
     (`#hp`, `#exp`, `#embers`, `#wave-label`, `#boss`, `#settings-btn`, `#desktop-controls`, `#hint`, `#banner`) by
     `clamp(1, innerHeight / 720, 1.5)` through one CSS variable, set in `main.js` on resize. The arena and the
     shop screens are unchanged.
  6. **Settings.** In desktop mode drop `Controls: left-handed` (no stick). Keep Fullscreen and check it in the
     packaged app (autoHideMenuBar is on, so there is no menu).
  **Verify (repeatable, in the packaged app, offline):** launch the Kota ZIP from the launcher or
  `node tools/releases/tests/desktop-smoke.mjs <package-folder>`; check the three label chips; play a run from
  camp to the first shop and back with keyboard and mouse only; capture the run HUD and the shop at **1280x720 and
  1920x1080**; confirm the mouse does not draw a stick; Esc pauses and resumes; close and reopen with the camp
  progress intact; the browser build at `?debug` still shows touch buttons and `Tap dash` hints. Not covered by my
  review (run them): the live `game:` flag in the packaged app, whether Space and E actually fire in a run, Esc,
  and fullscreen.
  **Godot comparison: none.** The arena is drawn in code (shapes and tint) and the first painted hero is not
  approved, so a Godot arena would show no concrete gain; revisit only after an approved painted hero and arena
  art exist.

## Taken from Codex
- None.
