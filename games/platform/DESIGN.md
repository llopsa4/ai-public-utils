# Platform design

Settled decisions only. Proposals stay in the conversation or a handoff file until the user accepts
them. Sections are referenced as `§n` from [PLAN.md](PLAN.md).

**WW2 pivot, grilled with the user on 2026-12-21.** The game moved from a dark-fantasy knight with a
sword to a WW2 rifleman with firearms, replacing the old game in this folder (it stays in git history).
The structure, movement, menus, saving, map and room layout carry over. Until units P40–P52 are built,
the running game still shows the old theme. Code names such as `Shrine`, `Remains`, `currency` and
`outskirts` stay; only on-screen words change.

## §1 View

- A 3D world seen from the side.
- Movement plane: a strict 2D lane. The hero moves only left/right and up/down; depth is scenery.
- Camera: follows the hero, leading slightly ahead in the running direction. Per-area camera zones
  (pull back, pan) may be added later without changing the lane.

## §2 Tools and sources

- Engine: Godot, scripted in GDScript.
- Models: authored in Blender or taken from Quaternius. Free software and CC0 assets only.
- Vibe coded: the user describes the result and judges it by playing; Codex and Claude do the
  technical work.

## §3 Target

- Windows desktop, on the laptop described in [HARDWARE.md](../HARDWARE.md).

## §4 Genre and tone

- Serious in tone. The game is about combat and player skill, not collecting coins.
- A side-view action platformer in the metroidvania tradition, with roguelike and RPG elements.
- Progression comes from unlocking gear and weapons.
- Setting: the Second World War, northwest Europe, late 1944. An Allied infantryman against German
  forces, among ruined villages, forests, bunker lines and fortifications. Nothing supernatural.
- Respectful: no swastikas and no real unit insignia in the art.
- Violence: small dark blood puffs on hits; no gore or dismemberment. No animals are fought or killed.

## §5 Structure

- One hand-built, interconnected world (not procedurally generated).
- Unlocks (§7), once gained, are permanent and open new paths through the world.
- Death returns the hero to the last aid station and drops the supplies they carried, as a dropped
  pack; reaching the spot where they died recovers it. Dying a second time before recovering it loses
  the old pack. No in-world reason is given for returning.
- Resting at an aid station refills health and ammunition. Resting or dying brings the ordinary
  enemies back; a defeated boss stays down.
- Supplies are the currency and pay for weapon upgrades.
- RPG layer: character levels or stats, plus a gear build.
- Roguelike flavour: field kit. Aid stations sometimes offer a random choice of upgrades, such as an
  extended clip, a faster reload, padded boots or an extra bandage.

## §6 Combat

- **Gun first.** The main attack is the firearm. Aiming is four-way: forward, up, and down in the air.
- **Hero bullets hit instantly,** with a tracer, out to the weapon's range. Walls and cover stop them.
  Range stays inside the camera view.
- **Down shot:** fired in the air at a target or hazard close below, it bounces the hero up (pogo). It
  spends a round.
- **Magazine and reload:** each weapon has a magazine and a reload time. Reserve ammunition is
  unlimited; only grenades are limited. The reload is the risk that balances the gun.
- **Trigger and reload rules:** one press fires one shot (Garand). Firing an empty gun clicks and
  starts the reload. A melee strike or a hit breaks off a reload, which then starts over; a dodge does
  not. Resting or respawning fills the magazine.
- **Melee backup** on its own button: a short, quick strike (rifle butt or bayonet), aimable like the
  gun. It can interrupt a reload, and a down melee also bounces, so an empty magazine never strands
  the hero.
- **Enemy fire is readable:** an orange telegraph, then a visible tracer that travels and can be
  jumped, dodged through or stopped by cover. Difficulty comes from reading and reacting.
- **No attack from off the screen:** an enemy that fires or throws notices the hero, and starts an
  attack, only while he is on the screen.
- **Low cover** is about 1.3 m high: it stops a standing shot both ways, so the hero jumps to fire over
  it.
- A dodge with brief invulnerability frames.
- Taking a hit causes short knockback.
- Later unlock: grenades, a sub-weapon with a limited stock refilled at aid stations.

## §7 Moves and unlocks

- Start: run, jump with variable height, gun, reload and melee (§6), dodge (once in the air as well).
- Unlocks are gear a soldier could carry, in order; each is permanent and gates new paths (§5):
  1. Climbing hook: wall cling and wall jump.
  2. Grenades (§6); they also clear light barricades.
  3. Wire cutters: open paths closed by barbed wire.
  4. Grapple rope: swing from, or pull up to, fixed points.
  5. Demolition charges: break cracked walls and floors.
- There is no air dash or double jump.
- Wall cling: touching a wall while falling clings automatically (no direction held) and slides
  down slowly; holding away from the wall lets go. It restores the air dodge.
  Wall jump: jump off the wall, up and away from it.
- Unlocks are kept in the save slot (§13).

## §8 Weapons

- Four firearms, each with its own feel. The hero carries one at a time:

  | Weapon | Magazine | Feel |
  |---|---|---|
  | M1 Garand (start) | 8 | balanced, semi-automatic, medium range |
  | Springfield 1903, scoped | 5 | long range, slow, high damage |
  | Thompson | 30 | very fast, short range, low damage per shot |
  | Trench shotgun | set by tuning | slow and heavy, short range, wide spread; breaks enemy shields |

- New weapons are found in the world as area or boss rewards.
- Weapons are swapped at aid stations.
- Each weapon has a few upgrade levels, and field kit (§5) modifies them.
- There is no sidearm.

## §9 Hero

- An unnamed US Army rifleman. Silent; no dialogue. The story is told through the world.
- M1 helmet, olive-drab field jacket, webbing and boots; no facial animation.
- Built from the existing Quaternius knight rig and movement clips: Blender work replaces the armor
  with the uniform and adds aim, fire, reload and melee clips. The guns are modelled in Blender.

## §10 Art style

- Winter dusk: cold blue-grey light, light snow on rubble and roofs, layered smoke and fog, and warm
  light from fires and the aid station lamp. A muted palette.
- Strong rim light on the hero and enemies so silhouettes stay readable in combat.
- Enemy tracers and orange telegraphs must stand out against every background.
- Model detail per §16.
- Must hold the frame budget on the integrated GPU in [HARDWARE.md](../HARDWARE.md).

## §11 First playable slice

- One area of 7 connected rooms, on the layout already built and tested (§12).
- Hero has the M1 Garand, melee, run, jump and dodge (§6, §7). The other weapons, grenades and field
  kit come with later areas.
- Three enemy types, plus barbed wire and mines.
- One aid station: respawn, death drops supplies, recovery at the death spot (§5).
- A miniboss at the end that unlocks the climbing hook, which opens a new path back in the area.
- Built with the old models as stand-ins first, then the WW2 art.

## §12 First area: the ruined village

- The seven rooms keep their layout and collision, with ledges and low cover added for gunfights:

  | Room | Was |
  |---|---|
  | Village road (start, aid station) | Road |
  | Shelled houses | Broken rampart |
  | Church square | Courtyard |
  | Roadblock (boss) | Gatehouse |
  | Bell tower (climb) | Gate tower |
  | Rooftops | Upper rampart |
  | Back alley | Postern walk |

- Enemies, all German soldiers:
  - Rifleman: slow and clearly telegraphed. An aimed shot with a visible aim line at range; a rifle
    butt or bayonet up close.
  - Grenadier: stands on ledges, windows and roofs above the lane and lobs grenades in a telegraphed
    arc whose landing spot is shown. The grenade can be dodged or shot. Teaches the upward shot.
  - Shield soldier: a steel shield stops fire from the front; beaten from behind or from above.
- Hazards: barbed wire and mines. Contact costs health and returns the hero to the last safe ledge.
- Miniboss: the MG 42 gunner at the roadblock; defeating him unlocks the climbing hook (§7). He wakes
  when the hero comes near, never flinches and cycles, in a fixed order, each attack telegraphed and
  followed by an opening:
  - Low burst: a low, sweeping burst in front; jump over it.
  - Shoulder charge: a long rush behind the gun; jump over it or dodge through.
  - Grenade bundle: its blast runs along the floor; be in the air when it goes off.
- Vehicles, artillery and snipers are possible later additions, not part of this area.

## §13 Front end and saving

Settled 2026-12-10 (phase 1 grilling); names and controls updated for the WW2 pivot.

- **Saving:** autosave when resting at an aid station, gaining an unlock, defeating a boss and on quit
  (including quit to title). No manual save. Continuing starts at the last aid station rested
  at, with full health and ammunition.
- **A save holds:** unlocked abilities, defeated bosses, the last aid station rested at, carried
  supplies, the dropped pack (place and amount), the map rooms revealed and play time (counted
  only while playing, not paused). Not saved: ordinary enemies, health, the hero's exact position.
  RPG stats and field kit join the save when they are designed. Saves from the knight game are refused.
- **Slots:** three. Each shows the area, play time and supplies, or "New game" when empty; a used
  slot can be deleted after a confirmation.
- **Main menu:** title over a dark, foggy view of the village; Start (opens the slots), Settings,
  Quit. No credits screen yet.
- **Pause** (Esc, pad Start) stops the game: Resume, Map, Settings, Quit to title (autosaves first).
- **Settings,** saved in their own file apart from the slots:
  - Video: fullscreen or windowed, resolution (at least 1280×720 and 1920×1080), vsync.
  - Audio: master, music and effects volume (placeholders until there is sound).
  - Controls: rebind keyboard keys and gamepad buttons; reset to defaults.
  - Gameplay: screen shake on/off (takes effect once there is shake), hitstop on/off.
- **Map:** rooms are revealed by entering them; drawn as room rectangles with doors, the hero's
  position, the aid station, bosses and the dropped pack. Opened from pause or with Tab / pad Back.
- **Menu look:** text-only menus in EB Garamond (OFL), pale text on dark translucent panels, one accent colour for the selection. No painted
  frames or icons yet.

### Steam Deck controls

- The first slice is playable from the title screen through quit with the built-in
  controller. Keyboard and mouse remain supported.
- Left stick or D-pad moves left and right and aims up or down. A jumps, B dodges, X fires,
  RB strikes (melee), LB reloads and Y rests at an aid station. View opens the map and Menu pauses.
- Keyboard: J or X fires, K or C strikes, R reloads; the rest is unchanged.
- In menus, the left stick and D-pad move focus or change the selected option. A confirms and B
  goes back. Gameplay buttons act in their gameplay context.
- Gameplay button rebinding and reset stay in Controls settings. Prompts show the current binding.

## §14 Effects, sound and review

Phase 2 (2026-12-10) polished the old slice; what carries over to the WW2 game:

- **Combat effects** are procedural (particles, meshes), with no new asset files: muzzle flash, tracers,
  dust on walls, blood puffs, sparks on shields, screen shake, and death and rest effects.
- **Audio:** free CC0 sound effects on the Effects bus and looping tracks on the Music bus for the
  title, the village and the boss fight, replaced with WW2-fitting ones. Sources are logged in
  `art/PROVENANCE.md`.
- **Review:** the user approves each art group (hero, enemies, village) from preview images before it is
  installed. Sound, effects and feel are judged by playing.
- **Budget:** the slice must stay within the §10 frame budget; frame time is re-measured at the end.

## §15 Difficulty

Settled 2026-12-11 (grilled with the user). Normal is the game as tuned by playing.

- **Three presets:** Story, Normal and Hard. No individual sliders and no adaptive difficulty.
- **Chosen per save slot:** picked when a new slot starts (Normal preselected), stored in that slot's
  save, and changeable at any time, with no penalty, from Settings or the pause menu.
- **What a preset changes:**

  | | Story | Normal | Hard |
  |---|---|---|---|
  | Damage the hero takes | ×0.5 | ×1 | ×2 |
  | Enemy and boss health (rounded up) | ×0.6 | ×1 | ×1.5 |
  | Windup (telegraph) length | ×1.5 | ×1 | ×0.8 |
  | On death | keeps supplies | drops the pack | drops the pack |

  Example: a base health of 14 becomes 9 / 14 / 21. Halved damage means the
  hero's health counts in half points; the HUD shows half squares.
- **Tuning:** the multipliers live in a data file, tuned by playing. Attack active and recovery
  times, speeds, reach, magazines and reloads are not changed by any preset.

## §16 Model detail

Settled 2026-12-21, replacing the two-set plan of 2026-12-11.

- **Built once, detailed.** Each WW2 model is made a single time at a smooth, refined level of detail:
  subdivided and bevelled forms with modelled straps, pouches, buckles and gun parts. The earlier
  low-poly look was too simple for the user.
- **Budgets** (tuned by measurement, not promises): hero about 12k triangles; the art brief (P47) sets
  the rest.
- **One set by default.** The Model detail setting (High / Standard) stays only if the final
  measurement shows a lighter set is needed on the target laptop.
- **Approval:** the user approves each new look from game-camera captures (`art/STYLE.md`).

## Deferred

These wait for later phases:

- Story beyond the hero's premise (§9), later areas, their enemies and bosses.
- Field kit list, stat and level-up numbers, weapon upgrade values.
- Tuning and placement of the Springfield, Thompson, shotgun and unlocks 2–5.
- Credits screen; painted menu art; the game's final title.
