# Platform design

Settled decisions only. Proposals stay in the conversation or a handoff file until the user accepts
them. Sections are referenced as `§n` from [PLAN.md](PLAN.md).

## §1 View

- A 3D world seen from the side.
- Movement plane: a strict 2D lane. The hero moves only left/right and up/down; depth is scenery.
- Camera: follows the hero, leading slightly ahead in the running direction. Per-area camera zones
  (pull back, pan) may be added later without changing the lane.

## §2 Tools and sources

- Engine: Godot, scripted in GDScript.
- Models: authored in Blender or taken from Quaternius.
- Vibe coded: the user describes the result and judges it by playing; Codex and Claude do the
  technical work.

## §3 Target

- Windows desktop, on the laptop described in [HARDWARE.md](../HARDWARE.md).

## §4 Genre and tone

- Serious in tone. The game is about combat and player skill, not collecting coins.
- A side-view action platformer in the metroidvania tradition, with roguelike and RPG elements.
- Progression comes from unlocking abilities and weapons.
- Setting: dark fantasy. An original fallen kingdom of crumbling castles, crypts and cursed forests,
  with knights, undead and beasts.

## §5 Structure

- One hand-built, interconnected world (not procedurally generated).
- Abilities, once unlocked, are permanent and open new paths through the world.
- Death returns the hero to the last shrine and drops the currency they carried; reaching the spot
  where they died recovers it. Dying a second time before recovering it loses the old pile.
- Resting at a shrine or dying brings the ordinary enemies back; a defeated boss stays down.
- RPG layer: character levels or stats, plus a gear build.
- Roguelike flavour: random relic or upgrade choices offered at shrines.

## §6 Combat

- Fast and precise: quick melee strikes aimable sideways, up and down; a downward air strike
  bounces the hero off enemies and hazards (pogo).
- A dodge with brief invulnerability frames.
- Taking a hit causes short knockback.
- Enemies telegraph their attacks clearly; difficulty comes from reading and reacting.
- Later unlock: a sub-weapon or spell slot that spends mana (thrown weapons, spells).

## §7 Moves and unlocks

- Start: run, jump with variable height, melee attack (§6), dodge.
- Unlocks, in order; each is permanent and gates new paths (§5):
  1. Wall cling and wall jump.
  2. Air dash.
  3. Double jump.
  4. Spell / sub-weapon slot (§6).
  5. A late breaker ability, such as a ground slam that smashes cracked floors.
- Wall cling: touching a wall while falling clings automatically (no direction held) and slides
  down slowly; holding away from the wall lets go. It restores the air dodge.
  Wall jump: jump off the wall, up and away from it.
- Unlocks are kept in the save slot (§13).

## §8 Weapons

- A few weapon classes, each with its own moveset:
  - Sword: balanced; the starting weapon.
  - Spear: long reach, slower.
  - Twin daggers: very fast, short reach.
  - Greataxe: slow and heavy; breaks enemy guards.
- New classes are found in the world as area or boss rewards.
- Weapons are swapped at shrines.
- Each class has a few upgrade levels, and relics (§5) modify them.

## §9 Hero

- A fallen knight who wakes in the ruined kingdom with no memory, bound to the shrines; this binding
  is the in-world reason for respawning at shrines (§5).
- Silent; the story is told through the world.
- Armored, with a closed or masked helmet (no facial animation). Built from a Quaternius knight base
  with light Blender edits.

## §10 Art style

- Moody lighting under a dark, muted palette. Models began low-poly (Quaternius flat colors); §16 raises
  their detail in a smooth, refined pass with a Standard (low-poly) fallback.
- Strong rim light on the hero and enemies so silhouettes stay readable in combat.
- Layered background fog; glowing accents for shrines, spells and enemy eyes.
- Must hold the frame budget on the integrated GPU in [HARDWARE.md](../HARDWARE.md).

## §11 First playable slice

- One area of 6–8 connected rooms.
- Hero has sword, run, jump and dodge (§6, §7).
- 2–3 enemy types and 1 hazard type.
- One shrine: respawn, death drops currency, recovery at the death spot (§5).
- A miniboss at the end that unlocks wall cling and wall jump, which opens a new path back in the
  area.
- Built in grey boxes first, then the Quaternius knight hero (§9).

## §12 First area: castle outskirts

- Broken ramparts, a courtyard and gatehouse towers outside the fallen castle.
- Enemies:
  - Hollow soldier: shambling undead footman; slow, clearly telegraphed overhead swing.
  - Carrion bat: swoops in an arc; teaches upward strikes and the pogo (§6).
  - Shield sentinel: blocks from the front; beaten from behind or from above.
- Hazard: iron spike pits. Contact costs health and returns the hero to the last safe ledge.
- Miniboss: the Gate Warden, an armored knight with a three-attack pattern; defeating it unlocks
  wall cling and wall jump (§7, §11). It wakes when the hero comes near, never flinches and cycles,
  in a fixed order, each attack telegraphed and followed by an opening:
  - Cleave: a low, wide sweep in front; jump over it or dodge back.
  - Lunge: a long forward thrust; jump over it or dodge through.
  - Slam: leaps to the hero and sends a shockwave along the floor; be in the air when it lands.

## §13 Front end and saving

Settled 2026-12-10 (phase 1 grilling).

- **Saving:** autosave when resting at a shrine, gaining an unlock, defeating a boss and on quit
  (including quit to title). No manual save. Continuing starts at the last shrine rested at, with
  full health.
- **A save holds:** unlocked abilities, defeated bosses, the last shrine rested at, carried
  currency, the dropped remains (place and amount), the map rooms revealed and play time (counted
  only while playing, not paused). Not saved: ordinary enemies, health, the hero's exact position.
  RPG stats and relics join the save when they are designed.
- **Slots:** three. Each shows the area, play time and currency, or "New game" when empty; a used
  slot can be deleted after a confirmation.
- **Main menu:** title over a dark, foggy view of the outskirts; Start (opens the slots), Settings,
  Quit. No credits screen yet.
- **Pause** (Esc, pad Start) stops the game: Resume, Map, Settings, Quit to title (autosaves first).
- **Settings,** saved in their own file apart from the slots:
  - Video: fullscreen or windowed, resolution (at least 1280×720 and 1920×1080), vsync.
  - Audio: master, music and effects volume (placeholders until there is sound).
  - Controls: rebind keyboard keys and gamepad buttons; reset to defaults.
  - Gameplay: screen shake on/off (takes effect once there is shake), hitstop on/off.
- **Map:** rooms are revealed by entering them; drawn as room rectangles with doors, the hero's
  position, the shrine, bosses and the dropped remains. Opened from pause or with Tab / pad Back.
- **Menu look:** text-only menus in a free (OFL) dark-fantasy serif font such as Cinzel or EB
  Garamond, pale text on dark translucent panels, one accent colour for the selection. No painted
  frames or icons yet.

### Steam Deck controls

- The castle outskirts slice is playable from the title screen through quit with the built-in
  controller. Keyboard and mouse remain supported.
- Left stick or D-pad moves left and right and aims strikes up or down. A jumps, B dodges,
  X strikes and Y rests at a shrine. View opens the map and Menu pauses.
- In menus, the left stick and D-pad move focus or change the selected option. A confirms and B
  goes back. Gameplay buttons act in their gameplay context.
- Gameplay button rebinding and reset stay in Controls settings. Prompts show the current binding.

## §14 Phase 2: polishing the first slice

Settled 2026-12-10 (phase 2 grilling). The phase makes the existing castle outskirts slice look,
sound and feel finished; no new areas, enemies, stats or relics.

- **Scope, all four:** combat effects, level look, enemy and boss models, sound and music.
- **Combat effects:** hit sparks, a visible slash trail, screen shake (the §13 setting finally takes
  effect), and death and rest effects. Procedural (particles, meshes); no new asset files.
- **Level look:** the grey boxes keep their collision and layout; they gain CC0 materials (Poly Haven)
  and kit pieces (ramparts, arches, props) in the §10 dark-fantasy style, shown first as preview images.
- **Enemy and boss models:** the hollow soldier, carrion bat, shield sentinel and Gate Warden become
  animated Quaternius-based (or Blender) models with a rim light (§10); hurtboxes and attack timings
  in `data/` stay as they are.
- **Audio:** free CC0 sound effects (combat, movement, shrine, menus) on the Effects bus and a looping
  track on the Music bus for the title, the outskirts and the Gate Warden fight. Sources are logged in
  `art/PROVENANCE.md`.
- **Review:** each asset group (level look, enemies) is approved by the user from preview images before
  it is installed, as the knight was. Sound and effects are judged by playing.
- **Budget:** the slice must stay within the §10 frame budget; frame time is re-measured at the end.

## §15 Difficulty

Settled 2026-12-11 (grilled with the user). Normal is the game as tuned so far.

- **Three presets:** Story, Normal and Hard. No individual sliders and no adaptive difficulty.
- **Chosen per save slot:** picked when a new slot starts (Normal preselected), stored in that slot's
  save, and changeable at any time, with no penalty, from Settings or the pause menu.
- **What a preset changes:**

  | | Story | Normal | Hard |
  |---|---|---|---|
  | Damage the hero takes | ×0.5 | ×1 | ×2 |
  | Enemy and boss health (rounded up) | ×0.6 | ×1 | ×1.5 |
  | Windup (telegraph) length | ×1.5 | ×1 | ×0.8 |
  | On death | keeps currency | drops Remains | drops Remains |

  Examples: Gate Warden health 9 / 14 / 21; hollow soldier 2 / 3 / 5. Halved damage means the
  hero's health counts in half points; the HUD shows half squares.
- **Tuning:** the multipliers live in a data file, tuned by playing. Attack active and recovery
  times, speeds and reach are not changed by any preset.

## §16 Model detail

Grilled with the user on 2026-12-11. The first slice read as too low-poly; the user wants more polygons.

- **Scope:** the knight, the three enemies, the Gate Warden and the castle kit together, one shared
  target level of detail.
- **Method: smooth and refined.** Keep every approved design, rig and clip. In Blender, subdivide and
  smooth the existing meshes, add bevels, and model real armor plates, straps, chain, rivets, blade
  edges and carved stone detail on top. Rigs and animation clips carry over unchanged, so no feel or
  design approval is repeated. A full realistic rebuild is **not** decided: after the user plays the
  refined models, they may ask for it as a later phase.
- **Free sources only** (§2): Blender work on the existing Quaternius and kit meshes; no paid generator.
- **Two sets ship:** the detailed models (High) and today's low-poly models (Standard), chosen by a
  Model detail row (High / Standard) in the Video settings, stored in `user://settings.json`. The
  default is whichever holds the frame-time aim at 1080p on the target laptop, measured; otherwise
  High is offered but Standard is the default. The detail setting only swaps the models: hurtboxes,
  collision, timers and animation are identical.
- **Proposed triangle budgets** (tuned by measurement, not promises): knight up to 30k; each enemy up
  to 20k; Gate Warden up to 30k; carrion bat up to 12k; the visible castle kit up to 150k in total.
- **Approval:** the user approves each new look from game-camera captures (`art/STYLE.md`).

## Deferred

Settled in P1 (2026-12-10) except these, which wait for later phases:

- Story beyond the hero's premise (§9), later areas, their enemies and bosses.
- Relic list, stat and level-up numbers, currency name, weapon upgrade values.
- Credits screen; painted menu art. (Sound and music moved into §14.)
