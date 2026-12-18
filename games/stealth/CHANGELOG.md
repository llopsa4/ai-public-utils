# Changelog

## 2026-12-16

- V6–V10 add weathered camp and tunnel materials, broader tropical foliage, clearer character
  clothing and tunnel lighting, and the restyled title, HUD, and radio to the playable slice.

## 2026-12-13

- S17 wires controller aiming, equipment, flashlight and prompted actions into the full slice.
- S18 completes controller navigation through the briefing, Continue, pause, failure, ending and
  radio, with release required before a held confirm or trigger can act in the next screen.

## 2026-12-11

- S11 adds the slice briefing, the rice-store objective, rations, death and checkpoint restart,
  Continue on the title, and the kill record on the completion screen.

- S10 adds **Play slice** to the title. Khai can enter the jungle camp three ways, take either
  tunnel branch or the crawl duct to the rice store, and climb the far shaft. Eight guards patrol
  or hold their posts, and the draft rice-store radio call plays in the level.

- The third-person camera no longer turns by itself. It follows Khai's position and holds its
  heading while he walks and turns; the Left and Right arrow keys (or the controller's right stick,
  when L2 is not held) rotate it around him at 110°/s (`data/player.json`, `view`). Movement stays
  relative to where the camera looks. The actions `camera_left` and `camera_right` can be rebound.

- S14 adds the radio-call screen. The game pauses and Khai's and Hale's portraits stand on each
  side (Hale turned to face Khai), with the speaker's name and the radio frequency on top and the
  line typing out below. Space, Enter, A or a click finishes the line and then moves on; Esc, B or
  Start skips the call. The slice's one call, in the rice store, is in `data/dialogue/slice.json`
  and plays once when Khai comes within 3 m of its trigger.

- S8 adds Khai's first-half equipment. Hold right mouse to aim at the ground and left click to use
  the selected item: a suppressed pistol, a dart pistol with six darts, the knife, stones that draw
  guards to where they land, and charges with a fuse. Q and E change items, L toggles the
  flashlight and Space is the interaction: take a guard down from behind, drag a body and drop it
  in a hiding spot. Darted or knocked-out guards wake after 60–90 seconds and search. A guard who
  finds a dead body raises the alert; one who finds a knocked-out guard wakes him. The game counts
  kills per side. A plate at the bottom right shows the item, its rounds and the prompt.

## 2026-12-10

- S1 adds a Windows build that opens to a grey 3D startup scene.
- S2 adds a pixel-sharp greybox room with walls, cover, a tunnel mouth, distance fog and a blob shadow.
- S4 replaces the capsule with Khai's Quaternius model: idle, run, quiet walk, crouch, crawl and
  wall press follow his movement. A guerrilla model with the same clips is ready for the guards.
- S5 adds two grey stand-in guards to the greybox. They see Khai within a vision cone drawn on the
  ground; a crouching or crawling Khai is seen only at shorter range, and low cover hides him. They
  hear his footsteps and other noises, which are drawn as rings. They go from patrol to suspicious
  ("?"), alert ("!"), evasion, caution and back to patrol, and alerted guards call nearby guards
  for help. An alert flashes the screen, shakes the camera and shows the phase and its timer.
- S7 adds the HUD. A health bar sits at the top left. The seismic sensor scope sits at the bottom
  left and shows guards that are moving within range as blips, never which way they face; still
  guards give none and a blip fades after the guard stops. The alert panel has the same plate style.
- S3 adds Khai's movement and the follow camera: WASD, quiet walk, stand/crouch/crawl, wall pressing, a first-person toggle on F, per-area camera tilt and distance, and rebindable controls.
- S6 gives the greybox guards the guerrilla model. The patrol is a guerrilla walking a route from
  data. The tunnel sentry holds a tight cone and carries a lamp whose pool of light shows Khai even
  when he crouches or crawls; when he raises the alert he strikes a gong that alerts guards far
  beyond the usual call for help.
- The greybox has a controller-ready title and pause menu. The left stick moves Khai, the right stick looks or aims, and D-pad up toggles the sensor.
