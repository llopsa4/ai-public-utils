# Turtle Tactics art direction

## Settled

- The tactical battlefield uses a top-down view.
- Battlefield units use full-body overhead sprites. Start with one pose per unit and use code-driven movement and attack effects. Use detailed portraits in the squad panel and hideout.
- The first art sample tests one turtle, one pose and one weapon strike at normal gameplay size. Check unit identity, facing, weapon readability, alignment and the combat overlays before expanding the roster.
- The project aims for artwork Codex and Claude can produce in their shared workflow. Claude briefs and reviews the artwork. Codex prepares, validates and installs approved assets.
- **Rendering style:** cel-shaded, with flat colours, one shadow tone and a thick dark outline. No baked-in light direction, so sprites can rotate freely.
- **Scale:** 64 px tiles. The 16 × 12 first map is 1024 × 768 beside the squad panel on a 1920 × 1080 reference canvas, scaled to fit smaller screens. Sprites are drawn at 128 px (2×) and shown at 64 px. A unit fills most of its tile, and its weapon can extend slightly past the edge.
- **Facing:** each unit has one pose drawn facing up. Code rotates it to 8 directions. Guards also show a vision-cone overlay.
- **Palette:** the environment is muted grey-green and brown. Units are saturated. The turtles share one green skin and wear no eye-masks. Each has a painted shell emblem in their own colour, which also tints their portrait frame and HUD: Tide teal `#1fa392` crescent, Brick copper `#b86a32` crossed bars, Cog magenta `#c03a8c` cog, Flip gold `#c9a227` wave ([DESIGN.md](../DESIGN.md#the-squad)). Weir Syndicate enforcers wear dark charcoal with a red accent. Overlays (movement range, vision, hit chance) use their own reserved hues, which no unit or tile uses.

- **Originality:** follow [DESIGN.md](../DESIGN.md#originality). Image prompts and briefs never name an existing franchise, its characters or its artwork, and never ask for a "version" or "interpretation" of one.

## Open

- None.

## Assignments and delivery

Follow the [shared approval procedure](../../WORKFLOW.md#approval). In the brief, give the assignment ID, input references, allowed paths, expected outputs, target dimensions and anchors, poses or facings where applicable, the review checks and who can approve the revision.

Codex supplies an in-game preview or a preview at the intended display scale, then installs the approved revision and records its source in [PROVENANCE.md](PROVENANCE.md).
