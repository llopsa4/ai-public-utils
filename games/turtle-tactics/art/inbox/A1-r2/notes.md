# A1-r2 · Cog and the war-mallet strike

Built-in OpenAI ImageGen produced the transparent source art in `source/`. `prepare-art.py` anchors and resizes each asset, flattens the colours, reinforces Cog's outer contour and fades the trailing strike frames. `preview.mjs` uses headless Edge and the seed-1 B3 board, with a temporary art overlay inside the preview browser.

## Validation

- `cog.png` is 160 × 160 RGBA. The shell's emblem center was used to align the shell to (80, 80). From this point, the body and held portion of the haft reach 55.00 px. The full sprite reaches 77.39 px at the mallet head. These measurements include all nontransparent edge pixels.
- `mallet-strike.png` is 640 × 160 RGBA, four 160 × 160 frames in play order with per-frame anchor (80, 80). The maximum nontransparent radii are 59.67, 49.52, 42.45 and 24.33 px.
- Both assets have transparent backgrounds. Visible pixels use the exact colours below. The reserved UI and unit colours are absent.
- `preview.png` is 1920 × 1080 with 64 px tiles and 80 px displayed sprites. Selected Cog is at 0°. The floor and pump samples show 45°, 90°, 180° and 225°. A real pointer hover shows a dash route. The inset shows the B3 blade target outline and 70% chance at native scale with frame 2 over the enforcer. `preview-2x.png` is the same inset crop enlarged by nearest neighbour.
- The exterior ink contour was reinforced for 80 px display. Some internal lines are thinner than the approximately 5 px source target. The melee inset shows a still of the strike. The in-game animation and lunge are pending the approved installation and runtime integration.

## Asset palette

- Ink `#181511`
- Shared skin proposal `#689e35`, shadow `#3e6b26`
- Olive shell `#4a4c2b`, shadow `#31331d`
- Emblem `#c03a8c`
- Mallet wood `#a86639`, dark wood `#75412d`, bands and wraps `#584131`
- Strike `#f1bae9`, ink `#381631`

## ImageGen prompts

### Cog

Use case: stylized-concept. A single isolated original 2D game sprite of Cog, a practical turtle ninja tech. True orthographic nadir, straight down on the exact top of the shell and skull: no horizon or face-on perspective. North/up is forward. Full body and hands/feet visible around the centered near-round dark olive shell. Keep head and feet compact and about equally distant from shell center. Two green hands grip one straight warm-wood haft held across the front of the body on a slight diagonal. The forward end is a short chunky wooden barrel-shaped war-mallet head mounted crosswise, with dark brown barrel bands, unmistakably a mallet. Keep the whole wooden weapon compact; its head alone can project beyond the footprint, at about one o'clock. One large flat magenta (#c03a8c) painted cogwheel emblem, centered on top of the shell, legible at thumbnail size. The head is bare green, with no headgear, mask, bandana, or tails. Simple readable shapes, flat greens and dark olives and warm brown, bold deep near-black contours, and only one shadow color per material. Ambient flat lighting, evenly darken the inset rim all around; no direction, gloss, highlights, textures, or cast shadow. No bright UI blue, pure white, yellow, red, teal, copper or gold. Center the shell precisely on the center of the square; body fits inside an imaginary circle of radius 35% of the square's width. Weapon fits inside a radius of 48%. Isolated on actual transparent background, no ground, no other elements, no text.

### Mallet strike

Use case: stylized-concept. Source art for an overhead game strike animation. Exactly four distinct transparent vignettes in one evenly spaced 2 by 2 square contact sheet, each centered in its own quadrant and with generous clear margins. Read left to right then top to bottom. Same visual vocabulary across all four: pale lavender-magenta (#efbaec) solid chunky cel shapes bound by a dark plum outline, blank transparent space everywhere else, no words. A blunt impact from an unseen attacker to the SOUTH (bottom) of the target center. Upper left: a thick sweeping curved motion stroke from the lower half toward the center (one downward swing as seen straight overhead), with a couple of short speed strokes. Upper right: round blunt nearly circular comic impact burst centered exactly at the target, with short, mostly radial thick shock marks, broad but simple and modest in radius. Lower left: the burst fading into a smaller mostly broken ring, a handful of fading strokes. Lower right: a couple of tiny fading sparks which form a last trace. Flat fills, dark clean outlines, extremely simple readable shapes at 80 pixels. No bright blues, red, yellow, teal, copper or gold. No characters, weapons, debris, glow, directional lighting, gradients, frames, or other objects. Actual transparent background.
