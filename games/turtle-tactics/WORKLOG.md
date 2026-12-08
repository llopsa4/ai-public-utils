# Turtle Tactics current status

Updated 2026-12-03. See the [shared workflow](../WORKFLOW.md) and both handoffs ([Claude](handoff/from-claude.md), [Codex](handoff/from-codex.md)).

## Mode

- **Codex + Claude.**

## Current state

- Project docs initialized locally on `main` at `7be151aa`. Confirmed game decisions are in [DESIGN.md](DESIGN.md).
- Battlefield presentation recorded in [art/STYLE.md](art/STYLE.md): overhead sprites with code-driven motion and detailed portraits off the board.
- The first mission is to free Sedge, the squad's otter mentor, from a canal pumping station and carry her to extraction. The carrier is limited to movement ([DESIGN.md](DESIGN.md#5-first-mission)).
- The first mission's alarm alerts the guards already on the map.
- Weir Syndicate blade patrols (machetes) and crossbow lookouts guard the pumping station.
- Sedge's rescue can be completed without entering combat.
- All four turtles deploy for the first mission.
- Sedge and all four turtles must extract to win the first mission.
- The squad enters through a maintenance passage and extracts through a separate exit across the pump floor.
- The turtles start balanced with one signature ability each. The four approved moves are in [DESIGN.md](DESIGN.md#starting-signature-abilities). Specialization is player-chosen later in the campaign.
- T2b closed the first mission's rule gaps: carry-only downed turtles, failure only when no turtle stands, one-body ferrying carriers, alerted guards hold the exit, a raise-alarm turn after being spotted, shuriken for every turtle, ability costs and ranges, and a 16 × 12 first map ([DESIGN.md](DESIGN.md#5-first-mission)).
- Technical setup decided (T3): desktop browsers only, Phaser 3.90 + TypeScript + Vite, published to GitHub Pages like the other games. Build units B1–B7 in [PLAN.md](PLAN.md#build-units) build the rescue one system at a time.
- Art direction settled (T4): cel-shaded sprites with bold outlines, 64 px tiles (128 px source), one up-facing pose rotated by code, a muted environment with saturated units and one shell-emblem colour per turtle ([art/STYLE.md](art/STYLE.md#settled)). The first art sample (A1) follows B2, so it can be judged on the real board.
- B1 done (2026-12-03): scaffold and the 16 × 12 rescue map (`src/data/rescue.json`) with placeholder shapes for the four turtles and six guards. Typecheck, 6 tests and the production build pass; the map renders at `npm run dev` (port 5177) with no console errors. Nothing is published or committed. Gameplay, art assets and published output are pending.

- B2 done (2026-12-03): two-action turns, move (4 tiles), dash (8 tiles), melee and shuriken on `src/sim` with first-pass numbers in `src/data/tuning.json`; guards stand still and can be downed. The hit chance is shown over every valid target and `previewAttack` is the single function both the display and `resolveAttack` use. Typecheck, 20 tests and the build pass; checked in the browser (dash path preview, shuriken 39% preview and a resolved throw with ammo 3 → 2). Nothing is committed or published. Open numbers to tune: hit chances, hit points, ranges; cover gives no defence bonus yet and blocks shuriken lines.

- B3 done (2026-12-03): the guards' turn (`src/sim/ai.ts`) runs when the squad ends its turn. Blade patrols walk 3 tiles a turn around looping routes in `rescue.json` (patrol A circles the corridor, patrol B rings the pump floor), stop beside a turtle and strike (70%, 2 damage). Lookouts hold their walkway posts and shoot the best turtle in view within 8 tiles (60% − 3% per tile past the first, 2 damage); cover blocks their shots. Guard attacks go through the same `previewAttack`. A turtle at 0 HP is downed, keeps no actions and is ignored by guards; patrols do not stop on bodies. The scene plays the guards' turn back (walks, a lunge or tracer, damage or MISS) with the HUD held until it ends. Until B4 adds concealment every guard is hostile from turn 1. Typecheck, 27 tests and the build pass; checked in the browser at `?seed=1` (patrols looping, a strike and two shots on the bruiser, then the bruiser downed by the south lookout, selection moving on). Nothing is committed or published. Open numbers to tune: guard hit chances and damage, patrol step, lookout range.

- B4 done (2026-12-03): concealment and the alarm (`src/sim/vision.ts`, `src/sim/alarm.ts`, `src/render/overlays.ts`). User decisions: radius sight with line of sight (blades 2, lookouts 3), spotting on any tile of a path, and attacks alerting only the target ([DESIGN.md §3](DESIGN.md#3-concealment)). Reachable tiles a guard sees carry an orange eye mark; a path into view stops at SEEN. Guards do not attack before the alarm. A witness or a surviving attacked guard raises the alarm at the start of the next guards' turn (spending it) unless downed. The alarm alerts all six guards and spawns none; blades then hold posts in `rescue.json` (pump-floor door, exit approach) and strike turtles within 3 steps of the post. The corridor patrol now walks its loop as a pair three tiles apart, so the entry starts unseen. HUD shows Concealed / SPOTTED / ALARM; `?exposed=1` starts after the alarm. Typecheck, 41 tests and the build pass; checked in the browser at `?seed=1` (risk marks, a dash stopped at SEEN, the alarm playback, every guard alerted, blades walking to posts, no console errors). Nothing is committed or published. Open numbers to tune: sight radii, hold range, the posts.

- Originality redesign (R1, 2026-12-03, user decisions): all franchise-derived content is replaced. The squad is Tide (leader, naginata), Brick (bruiser, tonfa), Cog (tech, war mallet) and Flip (acrobat, kama pair), told apart by shell emblems instead of eye-masks. The mentor is Sedge, an old river otter; the enemies are the Weir Syndicate (machete patrols, crossbow lookouts); the hideout is an abandoned canal boathouse. The skills are `turtle-tactics-content`; the user renamed the folder to `games/turtle-tactics/` (done by 2026-12-03). Rules, numbers and the rescue map are unchanged. The old names stay in the already-pushed commit `00b4081a`; history is not rewritten ([DESIGN.md](DESIGN.md#originality)).

## Pending decisions

- The user passed on A1-r2 and requested much more realistic art. Three overhead Cog studies were shown. A replacement style is pending.

## Next action

- A1-r2 delivered on 2026-12-03. See the [Codex handoff](handoff/from-codex.md) for the candidate and review previews. Asset validation, the B3 browser preview, typecheck and all 27 unit tests passed. The preview shows a static strike frame. Runtime playback remains pending.
- Settle the replacement art direction before preparing a new A1 candidate. B4 is done (see Current state); B5 (freeing Sedge, carrying and extraction) when the user asks. Work is local and uncommitted on `main` at `00b4081a`. A1-r2 remains in the inbox as a record. Published output was not rebuilt.
