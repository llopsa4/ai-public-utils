# Red Earth design

Settled decisions only, grilled with the user on 2026-12-09 and 2026-12-10. Proposals stay in the
conversation or a handoff file until the user accepts them. Sections are referenced as `§n` from
[PLAN.md](PLAN.md).

## §1 Concept

- *Red Earth* (folder `stealth/`) is a single-player 3D stealth-action game for the Windows
  desktop. The title refers to the red laterite clay the tunnels are dug into, and to the cause Khai
  ends up joining. It plays like the first *Metal Gear Solid*: a lone infiltrator, a trailing camera,
  guards with alert states, text radio calls, boss fights and in-engine cutscenes.
- **Original game.** Only the mechanics and the general style are borrowed. Do not copy *Metal Gear*
  names, characters, story, locations, or the look of the codec screen or radar. Keep clear of
  *MGS3*'s signature systems: the camouflage index, food and stamina, and wound treatment.
- **Completely silent:** no voice, sound effects or music. Every cue is visual (§9). Adding CC0
  sound effects later is a separate phase that only the user can start.

## §2 Setting and tone

- The Vietnam War, 1968. The US operation in the story is fictional. Real history is the backdrop.
- **First half:** a fictional district north-west of Saigon, based on the Cu Chi and Tay Ninh area.
  It has patches of jungle, rubber plantations, rice paddies, hamlets, and tunnel networks dug into
  red laterite clay.
- **Morally complex.** The villains are the specific US operation and the officers who lied. Ordinary
  American soldiers stay human: frightened conscripts, and a few who help. The Viet Cong have a just
  cause and hard edges: strict cadre discipline, harsh punishment and brutal choices. As the hero rises
  to lead, he has to make those choices himself. The ending is bittersweet, never a clean victory.

## §3 Protagonist

- **Le Van Khai.** He doesn't know where he was born. He grew up an orphan on the streets of Saigon,
  among refugees from the North, and survived by mimicking anyone's accent and manners. That is how he
  passes as a northern cadre.
- **First half: FERRYMAN.** The US hires him secretly because he is deniable: he has no papers and no
  family, and nobody will ask questions if he disappears.
- **Second half: "Tu".** After he defects, Hanh's people name him Tu ("Fourth", a birth-order name),
  and that scene explains the meaning. From then on, the UI and dialogue call him Tu.

## §4 Cast

All names are final, as of 2026-12-10.

- **Major Thomas Hale (US Army).** He runs the operation. In the first half he is Khai's voice on the
  radio, calm and fatherly, and he is the one who lies. He is the final boss, at the US headquarters.
- **Nguyen Thi Hanh, Viet Cong tunnel commander.** The first boss, a duel in the tunnels before the
  defection. The fight always ends with her escaping. Later she vouches for him, warily, and his kill
  record (§6) sets how much she trusts him.
- **Dr. Mai.** She runs the field hospital for war orphans that Khai sabotaged without knowing it.
  She is his conscience, and his radio contact in the second half.
- **Sergeant Cole Barrow (US Special Forces).** The hunter sent to silence Khai when he defects, and
  the second boss: a sniper duel in the jungle.
- **Private Danny Ruiz.** A young American radio operator who quietly leaks the truth about the
  operation. He carries the "ordinary GIs are human" thread, helps Khai once in the second half, and
  his leaked radio logs are the proof at the climax.

## §5 Story structure

- **The lie.** Khai is told he is destroying Viet Cong weapons and supply facilities. The targets are
  really civilian: field hospitals, rice stores and village infrastructure. The aim is to starve the
  population so they stop supporting the Viet Cong. The operation is fictional, though it echoes real
  crop-destruction programmes.
- **The turn.** One of the "supply depots" he sabotages is Dr. Mai's orphan field hospital. Children
  like the one he once was make him defect.
- **Eight areas, in order.**
  - Viet Cong side: jungle approach, village edge, tunnel complex (Hanh), supply depot (the
    hospital and the defection).
  - Barrow's sniper duel comes at the defection.
  - US side: firebase perimeter, airstrip, intelligence compound, final headquarters (Hale).
- **The mirror.** In the first half he infiltrates Viet Cong sites, and in the second half US sites,
  with the same stealth systems.
- **Climax and endings.** One shared climax: Khai defeats Hale and exposes the operation with Ruiz's
  logs. The epilogue is text cards over in-engine shots, in one of two versions:
  - **"Respected"** (few kills): he leads by persuasion, Hanh stands beside him, and his unit helps
    rebuild Dr. Mai's hospital.
  - **"Feared"** (many kills): he leads, but his comrades obey out of fear. Hanh keeps her distance,
    and the last card asks what he has become.

  Either way the war goes on.
- The detailed chapter beats and the boss mechanics come from PLAN unit ST1, after Gate 1. The user
  approves them.

## §6 Kill record

- He can play lethally or non-lethally. The game counts kills separately for the Viet Cong side and
  the US side.
- **Viet Cong kills from the first half** lower his starting trust after the defection. They also
  decide whether some spared guards later appear as comrades who recognise him.
- **Total kills** decide the epilogue, using a threshold the user tunes by playing.
- Only a few story beats react to the record: recognition lines, starting trust, Hanh's distance, and
  the epilogue. There is no branching campaign.

## §7 Camera

- An elevated third-person camera follows Khai's position and looks ahead along its own heading.
  It never turns by itself: the camera-turn buttons (Left and Right arrows, or the right stick on
  a controller) rotate it around him, and movement is relative to where it looks. Each area sets
  its own tilt and distance: lower in tunnels, higher in open jungle.
- **F** toggles a first-person view with mouse-look, for scouting and precise shots.

## §8 Controls

- Keyboard and mouse remain supported alongside the Steam Deck controller. The first playable
  slice supports controller-only play from the title screen through quit.
- **WASD:** move.
- **Shift:** quiet walk.
- **Ctrl:** cycle standing, crouching and crawling.
- Press against a wall by walking into it.
- **Right mouse (held):** raise the weapon. He faces the cursor and aims at it on the ground.
- **Left click:** fire or throw.
- **F:** toggle the first-person view.
- **Left and Right arrows:** turn the camera around Khai.
- All keys can be rebound.

### Steam Deck controls

- Left stick moves. Hold L1 to quiet-walk, press X to cycle stance and Y to toggle first person.
  Walking into a wall still presses Khai against it.
- Hold L2 to aim and press R2 to use the selected weapon or tool. In third person, Khai starts
  aiming in his current facing direction. While L2 is held, point the right stick in the desired
  screen-relative direction. Centering the stick holds the last direction until L2 is released.
  In first person, the right stick looks around with or without L2. In third person, the right
  stick left/right turns the camera while L2 is not held.
- A performs the prompted interaction, including takedowns, body handling and objective actions.
  D-pad left/right cycles equipment. D-pad up toggles the sensor and down toggles the flashlight
  when available.
- Menu pauses. In menus, the left stick and D-pad move focus, A confirms and B goes back. Radio
  screens show how to advance and skip. Gameplay buttons act in their gameplay context.
- The Deck layout and look sensitivity use fixed defaults. Keyboard and mouse retain their
  existing rebinding.

## §9 Stealth and visual feedback

- **Guard states:** patrol, then suspicious (goes to check), then alert (shoots and calls for help),
  then evasion (searches the area), then caution (stays on edge for a while), then back to patrol.
- **Being spotted is not game over.** He can fight, run, or hide until evasion ends, then return to
  stealth.
- **Silence is replaced by visual cues:**
  - noise rings drawn where sounds happen
  - a "?" or "!" marker over the guard
  - a screen flash and a little shake on alert
  - the alert phase and its timer on the HUD
  - the dog's scent trail drawn on the ground (§10)
- **Knocked-out guards** (darted, or knocked out with the knife) wake after a time set in data, about
  60–90 seconds. A guard who wakes up is suspicious and searches the spot, but raises a full alert
  only if he sees Khai. Knocking him out again resets the timer.
- **Found bodies.** A guard who finds a dead body raises a full alert. A guard who finds a
  knocked-out guard wakes him early, and both search the area without a full alert.
- **Dragging bodies.** Khai can drag a body, slowly, and can't use a weapon or crawl while dragging.
  He can drop it in a hiding spot marked in level data: tall grass, under a hut, a ditch or a tunnel
  alcove. A hidden body can't be found.

## §10 Guards

Every guard type uses the shared states in §9.

- **Viet Cong side:**
  - **Guerrilla patrol.** Walks set routes with a rifle and checks noises.
  - **Tunnel sentry.** Stands still and covers a tight cone, carries a lamp, and can sound a gong for
    the alarm.
  - **Lookout.** Up in a tree or on a platform, with a long view but a slow reaction.
- **US side:**
  - **GI patrol.** Moves in pairs, so taking one down alerts the other unless both are handled.
  - **Searchlight or flare post.** Lights up whole areas on alert.
  - **Dog handler.** The dog follows Khai's trail, drawn on the ground as a scent trail.

## §11 Awareness

- **First half: seismic sensor.** The US issues him a handheld sensor, inspired by the real Igloo
  White sensors. It shows movement within range as blips, but not which way enemies are facing.
- **Second half: scouts.** He loses the sensor when he defects. He can mark guards he has observed,
  and Viet Cong scouts and local knowledge reveal routes and tunnels.
- The visual cues in §9 apply throughout.

## §12 Equipment

- **First half (US-issued):**
  - a suppressed .22 pistol of the kind special forces used then
  - a sedative dart pistol with limited ammunition (non-lethal)
  - a knife, for lethal or knockout takedowns
  - explosive charges for the sabotage objectives
  - the seismic sensor
  - a flashlight for the tunnels
  - stones to throw as distractions
- **Second half (Viet Cong and improvised):**
  - he loses the US equipment
  - a crossbow, silent, with lethal or sedative-tipped bolts
  - a captured rifle, which is loud and draws attention
  - homemade tripwire noisemakers and snares to lure and trap patrols
  - scout marking (§11)

## §13 Health, failure and saving

- A health bar, and rations he picks up to heal.
- Death returns him to the last checkpoint. Checkpoints sit at each area's entrance and at one or two
  points inside it. The kill record and objectives roll back to that checkpoint.
- Saving is automatic, at checkpoints only. "Continue" on the title screen resumes from the last one.
- One difficulty level, tuned by the user's own playing. There is no automated balance testing.

## §14 Look

PS1-inspired, not a strict copy. The choices favour readability and low build cost.

- **Resolution:** the 3D renders at 854×480 and is upscaled to the window without smoothing.
- **Kept:**
  - low-poly models
  - low-resolution textures with nearest filtering
  - per-vertex lighting
  - distance fog: humid haze in the jungle, darkness in the tunnels
  - blob shadows
  - a limited palette for each area
- **Dropped:** vertex wobble, affine texture warping and 15-bit dithering.
- **No strict polygon budgets.** Quaternius models are used as they come, within the laptop
  budget in [HARDWARE.md](../HARDWARE.md).

## §15 Radio calls and cutscenes

- **Radio calls:** a paused split screen with a portrait on each side, text typed out character by
  character, and the speaker's name and the radio frequency shown.
- **Portraits:** painted pixel-style, about 3 expressions per main character (neutral, angry, sad).
  Claude writes the prompts, Codex generates them, and the user approves them.
- **Cutscenes:** in-engine, using the game camera with scripted cuts and text boxes. No pre-rendered
  video.

## §16 Text

- English only. Vietnamese names are written without tone marks (Le Van Khai, Nguyen Thi Hanh, Tu),
  and the text uses no Vietnamese words or forms of address.
- Dialogue lives in data files.

## §17 Technology

- Godot 4 with GDScript, Windows desktop export, the laptop in [HARDWARE.md](../HARDWARE.md) as the
  target.
- Models from Blender or from Quaternius (CC0). Animation from the Quaternius Universal Animation
  Library, not Mixamo.
- Pipeline files may be copied from Dead Woods 3D (`../dw/`): Quaternius files with their licence,
  and the Blender and retarget scripts as starting points. The copies are owned here, and nothing
  depends on `dw/` at run time.

## §18 Scope

- **Full game:** about 2 hours, 8 areas and 3 bosses (§5).
- **First milestone (vertical slice):** one Viet Cong area, a jungle camp that leads into a tunnel,
  with no boss. It includes:
  - the §14 look
  - movement, crouching, crawling and pressing against walls
  - the guerrilla patrol and the tunnel sentry
  - the seismic sensor and the alert states
  - lethal and non-lethal takedowns, with the kill record
  - one sabotage objective
  - checkpoints
  - one radio call with portraits
