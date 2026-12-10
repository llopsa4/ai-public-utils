# DW3A · House encounter baseline and visual brief

## Baseline for comparison

Use the DW2 Windows build as the visual reference. The two 1920×1080 stills use the default gameplay zoom with the HUD visible. The exterior shows the original approach. The interior pans to the house after the roof reveal and keeps the same zoom.

- [Approach still](../../out/comparison/before-approach.png)
- [Revealed interior still](../../out/comparison/before-interior.png)
- [Movement and roof reveal](../../out/comparison/before.mp4) · 1280×720, 30 fps, 10.67 seconds
- [Key frames](../../out/comparison/baseline-contact-sheet.jpg)

In the recording, Cass walks at about **0:01**, crouches as Eli runs at **0:02–0:03**, Eli throws the lure at **0:04**, Cass performs the takedown at **0:05–0:06**, and the camera settles on the revealed interior at **0:09–0:10**. The recording uses a controlled takedown setup so the same action can be recaptured. Repeat the sequence with [the capture driver](../../tests/review_capture.gd) in the upgraded build.

The reference shows three things to improve at gameplay size. The limbs visibly separate into simple shapes, the trees share a stepped cone silhouette, and repeated roof, floor, and dirt patterns dominate the material detail.

## Direction for the upgrade

- **Characters.** Give Cass a fitted field jacket, practical boots, a pack, and tied-back dark hair. Give Eli a slimmer runner’s silhouette, warm outerwear, and a smaller trail pack. Give the zombie a slumped shoulder line and a weathered jacket. Their outlines and postures should identify them even in forest shade. Use the approved portraits and [character guide](../../DESIGN-characters.md) as references.
- **Cabin.** Use grain and wear that follow the timber, stagger the roof shingles, and give the chimney a distinct stone surface. Put depth into the threshold, corner trim, and roof eaves. Inside, use worn boards and varied furniture silhouettes. The doorway should read as a passage before and after the roof reveal.
- **Woodland.** Break up tree silhouettes with layered boughs, exposed trunks, and gaps. Use soft path edges, needle litter, and small stones to make the clearing feel uneven. Keep selection rings, vision cones, crates, and bush cover visible against the more varied ground.
- **Lighting.** Use a cool forest edge and warm, desaturated daylight across the approach. Preserve shadow detail on faces and clothing, and keep the open rooms readable when the roof drops away.
- **Motion.** At default gameplay zoom, look for planted feet during straight movement, readable transfers of weight as characters turn or change stance, and an uneven zombie gait. The lure, takedown, and fall each need a readable contact or release followed by recovery. Match the timings to the baseline encounter so the visual comparison also exposes any gameplay timing changes.

Use these same views for the later acceptance review. Keep the 60 fps target on the EliteBook with the HUD at 1080p. A 75% 3D render scale is available if the higher-detail scene needs it.
