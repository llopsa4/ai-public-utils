# Adventure current status

Updated 2026-12-09. Shared procedure: [WORKFLOW.md](../WORKFLOW.md).
Per-agent activity and requests: [from Claude](handoff/from-claude.md), [from Codex](handoff/from-codex.md).
History: Git history of this file, [CHANGELOG.md](CHANGELOG.md) and [art provenance](art/PROVENANCE.md).

## Checkout
- W03 ran on `v3` at `88ddd387` with uncommitted combat and launcher packaging work.
- Branch `main` at `108d214`, level with `origin/main`. Earlier commits up to `c9f9711` (C7 redraws, docs
  reorganization `3f72ff4`, `eb7c5f5`) are on `main` too. The docs split (2026-11-17) is committed.
- 2026-11-19 (uncommitted): the game moved from `adventure/` to `games/adventure/`, next to `games/kota/` and
  `games/FFCardGame/`. Launch Codex and Claude from `games/adventure/`; the live and preview URLs are now
  `/games/adventure/` and the shared workflow is now `games/WORKFLOW.md` (the old `process/` folder is gone). Old Codex threads still point at the old folder.

## Working on
- **Active mode: Codex + Claude** since 2026-11-20 (user): Codex generates and installs art and does
  routine work; Claude does the rest ([modes](../WORKFLOW.md#modes-and-ownership)). Claude's
  takeovers while Codex was paused are recorded in [handoff/from-claude.md](handoff/from-claude.md).
- **Redrawing paused** by the user (2026-11-17): C7 Ashways (last room) not started, no prompts.
- Local Ashlands Story Board in ignored `private/story-board/` (desktop shortcut
  `Ashlands Story Board.lnk`). User edits in `data/board.json`: preserve them; never reseed.

## Current implementation
- Intro and Chapter 1 rooms through the gallery redrawn at Silas's detail (C7); Ashways still 2px.
  Gallery close-up brass centre still from the pre-C7 socket (follow-up art).
- Kofi prologue: six rooms, eight survivor/wildlife routes, utility arrows, folding bow,
  construction/rite/agreements/robot ending, cancellable archery and save v12. 182 geometric
  placeholder PNGs; approved character rigs remain uninstalled. The temporary runtime grid does not
  replace the approved prologue art composition.
- UI polish (cursors, ceramic regulator and heat warning, viewport fitting, bell actions, battle
  popup footer, resumable Sigrid departure): `art/sources/ui-polish/BRIEF.md`. Debug panel
  Puzzles → Regulator puzzle opens a fresh, prepared gallery replay in the active save.
- Machine workers/routines, remarks, action rings, map fitting, scene labels and stationary ambient
  phrases implemented. Font studies remain separate; game fonts unchanged.

## Latest verification
- W03 passed Windows offline startup from the local Rift 1.0.1 ZIP. Typecheck and 251 fast tests passed. The wider run reached the Tempered Flow win and autosave. The save reload after launcher update was unverified when the user limited acceptance to startup. The published build was not rebuilt.
- C7 gallery r2 installation (Claude): typecheck, 251 fast / 299 art+story+saves+input+crowd+runtime
  tests, art checker and ch1 reference freshness pass; scratch production build checks with zero
  page/HTTP errors, reduced motion only. Evidence: `art/inbox/done/gallery-installation-r2/HANDOFF.md`.
- Browser suites (`test:browser`, `test:release`, `e2e`) have not been run recently.
- Fresh Codex Desktop recovery is unverified (earlier fresh processes discovered skills but file
  readers failed with "registered Core launch requires an installed app").

## Pending and paused
- C7 Ashways redraw paused (above). The discarded 2026-11-11 interaction-effects brief remains
  rejected. Cell-visual browser changes were stopped before a full run. Soft stairs light is an
  intentional placeholder. Oversized verb-icon notices are informational.
- `art/REPLACING.md` and its layout images are stale since `36b31bc` (pre-C7 geometry; found
  2026-11-17): regenerate with `npm run art:guide` when the user asks. The full-catalog
  `art:briefs --check` always lists the chapter-generated briefs as stale (they are overwritten by the
  `--chapter` runs); check those with the chapter commands instead.

### Mara’s walking animation

**MW1–MW4 are complete.** The [local tent review](http://127.0.0.1:4188/) compares the current gait with the 16-frame
rebuild at 85 and 110 logical px/s. Scratch work is on `v3` at `68f39eb6`, under
`tools/releases/out/rift-mara-walk-mw1-mw5/`. Keep [r1](art/inbox/mara-walk/r1/HANDOFF.md)
as a reference.

- **MW1 · Pace comparison setup · Codex.** Read `src/game/Actor.ts`, `src/game/scenes.ts`, and
  `src/game/walk.ts`. In a scratch build, give casual Mara in the tent two movement speeds, **85 and
  110 logical pixels per second**, shared by click-to-walk, keyboard movement, and walks to objects.
  Done when both speeds reach the same endpoints and the 110 version matches current crossing time.
- **MW2 · Rebuilt 2D walk · Codex.** Read the
  [casual source rig](art/sources/characters/mara-casual-layered/rig.json), [layered rig guide](art/LAYERED-RIG.md),
  and the verified Mixamo motion reference documented in the r1 handoff. Produce a **16-frame walk**
  with a **44-logical-pixel step**, contacts at frames 0 and 8, and a clearer transfer of weight
  through the knee, boot, shoulders, and scarf. Done when it loops cleanly in both horizontal
  directions and preserves the installed palette, anchor, and idle art.
- **MW3 · First and settling steps · Codex.** Read `src/game/Actor.ts` and the MW2 candidate.
  Add four first-step poses over the first 22 logical pixels and a settling pose of at most 100 ms.
  Done when short clicks, reversals, keyboard release, and arrivals look grounded while movement
  and interactions respond immediately.
- **MW4 · Playable review · Codex.** Read [TESTING.md](TESTING.md) and the MW1–MW3 evidence.
  Deliver a local page with the current walk and both rebuilt speeds, plus clips of the same tent
  route at actual speed. Run the fast, art, input, and runtime checks in the scratch copy. Done
  when all three builds are playable and the user can choose a pace by feel.
- **MW5 · Review decision · User.** The user found the gait unconvincing and chose to redraw
  casual Mara’s side view. The follow-up attempt was closed after MS3 review.

### Mara’s casual side-view redraw

Closed on 2026-12-09. The user approved the broader MS2 still, rejected the MS3 gait, and
said they would start from scratch. MS4 is canceled. The local delivery remains available
as a record of the attempt.

- **MS1 · Profile brief · Claude Sonnet.** Read [STYLE.md](art/STYLE.md), the existing
  [casual rig](art/sources/characters/mara-casual-layered/rig.json), and its approved artwork.
  Resolve true profile versus slight three-quarter with the user, one question at a time. Write
  `art/inbox/mara-side-view/r1/PROMPTS.md` for one standing drawing, retaining Mara’s identity,
  proportions, casual clothes, scarf, palette and foot anchor. Approval authority is the user.
- **MS2 · Standing redraw · Codex.** Read the MS1 prompt and [PIPELINE.md](art/PIPELINE.md).
  Deliver the standing candidate and a gameplay-size tent preview in `art/inbox/mara-side-view/r1/`.
  The user's approval of that drawing clears it for layering and rigging.
- **MS3 · Mixamo-driven walk · Codex.** Read the approved MS2 art, [LAYERED-RIG.md](art/LAYERED-RIG.md)
  and the [verified Mixamo Soldier Walk reference](art/inbox/mara-walk/r1/HANDOFF.md).
  Sample the **full Mixamo cycle in Blender** and deliver the motion sample and a scratch 2D
  walk driven by its foot contacts, weight shifts and shoulder timing. Review contact, weight
  transfer and passing first in the tent at one pace. Add a toggleable planted-foot marker to
  the scratch tent preview so boot sliding is visible at gameplay size. Adjust the arm swing
  and posture if the motion feels too military. Derive stride and frame count from the adapted
  motion, then build the full loop, first steps and settling pose. Codex handles frame edits
  with Blender and the existing sprite tools. Krita is optional for paint corrections and
  requires no MCP setup. Record the source, sampled timing and adjustments in the redraw handoff.
- **MS4 · Playable review · Codex and user.** Read [TESTING.md](TESTING.md) and MS3’s handoff.
  Deliver a scratch tent preview in both directions. Check short walks, reversals, release and
  arrivals. The user judges the gait first and chooses the pace after that.

## Next action
- **MS1 done (2026-12-09):** slight three-quarter chosen; prompt at `art/inbox/mara-side-view/r1/PROMPTS.md`.
- **Mara walk attempt closed (2026-12-09, `v3` at `68f39eb6`):** the
  [MS3 delivery](art/inbox/mara-side-view/ms3/HANDOFF.md) records the rejected gait and
  previous verification. No active work or approval is pending for this attempt.
- Codex, on return: request C8 in `handoff/from-claude.md`.

## Release decision (2026-12-09)

- **Current engine:** Phaser 3 with Vite and TypeScript (development uses full Phaser; production uses the trimmed build in `src/phaser-custom.cjs`). The Rift keeps this engine for its first desktop release.
- **Release acceptance:** "Windows startup check passed." The package `the-rift-v1.0.1` (ZIP SHA-256 `f65f3e87…c23c`) opened offline from a fresh Windows install with one launcher entry and one executable. Evidence: `tools/releases/out/w03/verification.txt` and the W03 section of [the Codex studio handoff](../studio-handoff/from-codex.md#w03-the-rift-startup). Published as The Rift 1.0.2 on 2026-12-09 (W15).
- **Blocking:** no game tasks block The Rift's first desktop release. The user scoped W03 to startup, so the save reload after launcher update stays unverified and is not a release gate.
