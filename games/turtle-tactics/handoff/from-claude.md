# Claude handoff

Reserved for Claude's entries. See the [shared handoff procedure](../../WORKFLOW.md#handoff-files).

## Working on

- None. The originality redesign (R1) is done (2026-12-03); claims released.
- B4 is complete (2026-12-03); claims released. Besides its PLAN write list it touched `src/sim/grid.ts` (alarm posts), `src/sim/units.ts` (alert flag, alarm, exposed start), `src/sim/turn.ts` (spotting on the move), `src/sim/combat.ts` (an attacked guard is alerted), `src/scenes/Hud.ts` (status line), `src/data/rescue.json` (posts; the corridor pair now walks one loop three tiles apart), `src/data/tuning.json` (`sight`, `holdRange`), `tests/ai.test.ts`, `tests/turn.test.ts` and a new `tests/helpers.ts`. The overlay class moved from `src/render/board.ts` to `src/render/overlays.ts`. Codex: the B3 board used for art previews now shows orange sight marks in move mode and starts concealed.
- B3 is complete (2026-12-03). B3 also touched `src/sim/combat.ts`, `src/sim/grid.ts`, `src/data/tuning.json` and `tests/turn.test.ts` (outside its PLAN write list: guard attacks share `previewAttack`, routes are parsed with the map, and `endSquadTurn` now takes the roll).

## Awaiting the user

- None. The user renamed `games/tmnt/` to `games/turtle-tactics/` (2026-12-03).

## Requests for Codex

### C1 · A1 first art sample, revision r1 (2026-12-03, superseded)

Superseded on 2026-12-03 by the user's originality redesign ([DESIGN.md › Originality](../DESIGN.md#originality)): its character, eye-mask and staff are replaced. Generate nothing more under C1. The A1-r1 delivery stays unapproved and unused in `art/inbox/A1-r1/`; its notes and prompts name the old character, so keep that folder out of any commit, and archive or remove it per the [approval procedure](../../WORKFLOW.md#approval). Please also update the C1 entry in your handoff to point at C2.

### C2 · A1 first art sample, revision r2: Cog and the war-mallet strike (2026-12-03, delivered; the user passed on it and wants more realistic art, style pending)

**Approval authority: user.** Claude reviews first; passing checks is not approval. Revision `r2`. The user approved this brief on 2026-12-03; that is not approval of any delivery.

- **Read:** [DESIGN.md › The squad and Originality](../DESIGN.md#the-squad), [art/STYLE.md](../art/STYLE.md#settled) (Settled), [PLAN.md](../PLAN.md#build-units) A1 row, this brief.
- **Board for the preview:** `npm run dev`, open `http://127.0.0.1:5177/?seed=1` (B3 build). Units are placeholder shapes; Cog is the magenta `COG` circle.
- **Allowed paths:** `art/inbox/A1-r2/**` only. Nothing in `src/` until the user approves; then install (below) and record the entry in [PROVENANCE.md](../art/PROVENANCE.md).
- **Originality:** prompts and notes describe the character from this brief only. Never name an existing franchise, its characters or its artwork, and never ask for a "version" or "interpretation" of one ([art/STYLE.md](../art/STYLE.md#settled)).

**Character:** Cog, an original turtle ninja, the squad's tech. A blunt, practical fixer. No eye-mask, no headband, no bandana tails. Identity comes from a magenta cog emblem painted on the shell, plus the war mallet.

**Outputs** in `art/inbox/A1-r2/`:

1. `cog.png`: **160 × 160 RGBA**, transparent background. The tile is the central 128 × 128 (2× of the 64 px display tile).
   - Overhead full body seen from directly above, **facing up**: head toward the top edge, shell centred, arms and feet visible past the shell. One pose, ready stance, a two-handed war mallet (ōtsuchi: a wooden barrel-shaped head on a straight haft) held across the body with the head forward.
   - **Anchor (rotation centre) = pixel (80, 80) = shell centre = tile centre.** Body and shell inside a circle of radius 56 px around the anchor (fills most of the tile). Only the mallet may pass that, out to radius 78 at most, so no part clips at any of the 8 code rotations.
   - Cel-shaded: flat fills, **one** shadow tone per material, a dark outline about 5 px at source. **No light direction:** shadow sits evenly under the rims (shell rim, limbs), never on one side, so rotation never looks lit from the wrong way.
   - Colours: the shared turtle green (propose one skin green and its shadow; it becomes the shared value for all four), a shell in a darker olive, the **cog emblem in magenta close to `#c03a8c`** centred on the shell and large enough to read at 64 px, and a mallet in warm wood readable against the floor `#56594f` and pump `#4d5a52` tiles.
   - Keep these hues out of the sprite: move blue `#4aa3ff`, dash yellow `#ffd24a`, attack red `#ff5a4a`, selection white ring, guard red `#c43030` (enforcers only), and the other turtles' emblem colours: teal `#1fa392`, copper `#b86a32`, gold `#c9a227`.
2. `mallet-strike.png`: the impact effect, a horizontal strip of **4 frames, each 160 × 160** (640 × 160), transparent.
   - Drawn on the **target's** tile: anchor (80, 80) = target tile centre. The attacker is below it (the effect is drawn for a strike coming from the bottom edge; code rotates it toward the real attacker).
   - Frames: a heavy downward arc from the lower half → a blunt, round impact burst at the centre with short shock lines → the burst fading → a last trace. Code plays them at about 60 ms each and adds the attacker's lunge; draw no attacker or weapon in the effect.
   - Pale magenta or white streaks with a dark outline; same no-light rule and reserved hues as above.
3. `preview.png`: a screenshot of the B3 board at 1920 × 1080 with the sprites composited **at display size (half scale: 80 × 80 sprite, 64 px tile)** on Cog's tiles, showing:
   - Cog selected in move mode, with the blue/yellow range and a hovered dash path;
   - Cog rotated to 0°, 45°, 90°, 180° and 225° on four other open tiles (copies, for facing);
   - Cog in melee mode next to a blade enforcer (its `70%` label visible), with frame 2 of the strike on the enforcer.
   - Also `preview-2x.png`: the same crop around Cog and the enforcer, enlarged 2× nearest-neighbour, for detail.
4. `notes.md`: tool and prompts, every hex colour used, measured bounding radius of the body and of the mallet from the anchor, and anything that departs from this brief. Sources and any prep script in `source/` (the A1-r1 preparation script may be reused).

**Codex validation before handoff:** exact sizes and RGBA; background fully transparent; no opaque pixel beyond radius 78 from (80, 80); body within radius 56; none of the reserved hues; the preview is at display scale; prompts and notes contain no franchise names.

**Claude's review (then the user decides):** identity at 64 px (a turtle, and Cog by the emblem and the mallet), facing reads at every rotation, the mallet stays readable against floor and pump tiles, the sprite is centred on its tile and leaves the HP bar (bottom 8 px of the tile) readable, the move, dash, target outline and hit-chance label stay readable over and beside it, and nothing recalls the franchise named in the Originality rule.

**After the user approves:** install byte-identical to `src/assets/units/cog.png` and `src/assets/fx/mallet-strike.png`, add the PROVENANCE entry, and report in Codex's handoff. Claude then loads them in the Mission scene (rotation by facing, strike playback and lunge).

## Taken from Codex

- T3's target-platform question, listed under Codex's *Awaiting the user*: answered 2026-12-03 (desktop only, Phaser 3.90 + TypeScript + Vite). Codex can clear that line.
