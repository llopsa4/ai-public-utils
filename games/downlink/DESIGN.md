# Downlink design

Settled decisions only, grilled with the user on 2026-12-16. Proposals stay in the conversation or a
handoff file until the user accepts them. Sections are referenced as `§n` from [PLAN.md](PLAN.md).

## §1 Concept

- *Downlink* (folder `downlink/`) is a single-player, offline 2D-looking game for the Windows
  desktop: a **roguelite with a squad**, structured like *Hades*, with real-time isometric battles
  and a combat layer inspired by *Final Fantasy XIII* (charge bar, roles, paradigm shifts, Stagger).
- The look is inspired by *Shattered Galaxy*: small, crisp machines seen from a high fixed angle.
  Every unit is a hovering or flying machine, which keeps animation cheap: rotation, thrusters,
  muzzle flashes and explosions, with no legs, wheels or treads.
- **Original game.** Only mechanics and the general look are borrowed. Do not copy names,
  characters, story, factions or UI look from *Shattered Galaxy*, *Hades* or *Final Fantasy XIII*.
  In-game text calls the timer the **charge bar**, never "ATB".

## §2 Setting and premise

- Pilots live aboard a **carrier stuck in orbit** above a planet and fly **drone ships remotely**.
  When a drone is destroyed, the link drops and its pilot wakes aboard the carrier, shaken but
  alive. This is the in-world reason runs reset.
- The **carrier is the story home**: the pilots and Ines live there and speak as radio portraits.
  The playable hub between runs is a **surface forward base** on the planet (§17), where the
  leader drone flies between buildings with its weapons locked. After a link loss, the carrier
  drops a fresh drone at the base.
- **Goal:** a lost colony's signal coming from the planet's core. Each run pushes deeper toward it.
- **Battles happen low over the planet's surface** (canyons, ruined bases, ice fields), never in deep
  space. Shadows on the ground give the isometric view its depth.
- **Machines only in battle.** Humans appear only as dialogue portraits.
- **The carrier operator is Ines Varga** (approved 2026-12-18): a calm, dry veteran in her 50s who
  runs the flight deck and speaks the radio briefings. Look and prompt in `art/STYLE.md`.

## §3 Run structure

- A run has **3 regions**, each **6–8 battle rooms plus a boss**, about 25–35 minutes in total.
  Working region names: the Canyons, the Ice Shelf and the Core.
- After each room the player picks the next **flight route** from 2–3 choices, each showing its
  reward icon: a wingman, a role module, an upgrade, or currency for the hub.
- **Every run starts with the leader ship alone.** The opening room is one ship against three enemy
  fighters (§11).
- Death ends the run and returns the player to the surface base (§17).
- Route choice, rewards and every later mechanic unlock along the §17 ladder, one at a time.

## §4 Squad and wingmen

- The squad is at most **3 ships**: the leader the player flies, plus **2 wingmen**.
- Wingmen are **named pilots with portraits and personalities**, met as room rewards during a run,
  each offering upgrades in their own style (the role the gods play in *Hades*). More pilots appear
  in a run than can be kept, so recruiting means choosing and sometimes swapping one out.
- Between runs the hub unlocks more pilots and deepens each relationship through dialogue.

## §5 Battle control

- **Hybrid control.** The player flies the leader ship directly and dodges in real time, with a
  **dash that gives brief invulnerability**.
- The leader's weapons and abilities **spend charge-bar segments** instead of firing freely; the
  bar refills over time.
- Wingmen are AI-controlled and act according to their current role (§6).

## §6 Roles, paradigms and Stagger

- **Core roles, first:** Striker (heavy single-target damage that keeps an enemy's Stagger gauge
  from draining), Ravager (rapid hits that fill an enemy's Stagger gauge fast), Bulwark
  (draws fire, shields, absorbs damage) and Mender (repair drones that heal squad hull).
- **Later roles:** Relay (squad buffs) and Jammer (enemy debuffs), after the core loop is fun.
- Each pilot can take **2–3 roles**.
- A **paradigm** is one role per ship. A **paradigm shift** (one key) changes every ship's role at
  once, **including the leader's**: the leader carries a weapon module per role it has, and the shift
  changes its active weapons (Striker missiles, Ravager autocannon, Bulwark shield projector, Mender
  repair beam). Charge-bar segments go to the current role's abilities.
- The leader gains roles during a run as room rewards, the same way wingmen join.
- With one ship there are no paradigms. Paradigms appear once a wingman joins.
- Enemies have a **Stagger gauge**. Its numbers are grilled when Stagger is built (§12).

## §7 Controls

- **The nose follows the keys (user, 2026-12-18):** the ship turns to point where you fly, at
  180° per second, so a full reversal takes 1 second. Weapons still aim at the mouse cursor, and
  the nose does not follow it.
- **Keyboard and mouse first:** WASD to fly, the mouse to aim weapons, left click for the primary weapon,
  right click for the role ability, Space to dash, Tab or the scroll wheel to choose a paradigm.
- All input goes through **named, rebindable input actions** from the start, so a gamepad can be
  added later as mapping only.

## §8 Look and rendering

- **Real 3D in Godot with a fixed isometric camera.** Smooth rotation, free recolors and attachments,
  dynamic lighting and ground shadows.
- **Pixelated look:** the 3D renders at a low internal resolution and is upscaled without smoothing,
  close to *Shattered Galaxy*'s crisp machines. D2 sets the internal resolution to 640×360,
  which scales 3× at 1920×1080.
- Must stay within the [HARDWARE.md](../HARDWARE.md) budget on the laptop's integrated graphics.
- **Realistic, pre-rendered feel (user, 2026-12-18):** terrain follows *Shattered Galaxy*'s
  approach (painted-looking textured ground and cliffs, muted realistic colours), and ships get worn
  metal materials to match. Details in §13.

## §9 Art sources

- **Ships:** the first playable used CC0 Kenney ships restyled in Blender. Phase 2 replaces the
  leader and the enemy fighter with original Blender models of realistic VTOL drones, built from
  a concept the user approves (§13). Later pilots' signature ships get custom models the same way.
  CC0 parts and models remain allowed, with provenance.
- **Terrain and effects:** Poly Haven CC0 textures and scanned rocks, scripted Blender cliffs,
  Kenney Space Kit parts as wreckage, Blender-rendered effect flipbooks (§13).
- **Portraits:** generated painted pilots with mood variants (neutral, worried, angry) and a talking
  mouth frame, following one style sheet (`art/STYLE.md`) so they read as a set, shown slightly
  pixelated. Placeholders until the user approves.
- Every outside asset is logged in `art/PROVENANCE.md`.

## §10 Platform and tech

- Windows desktop, Godot with **GDScript**, the same Godot version and renderer as `../stealth/`
  (4.6.3, Compatibility, at the time of writing). Models from Blender.
- Headless tests for the rules; the user judges feel by playing.

## §11 First playable

- **One room** over a Canyons patch: flat terrain, a few low-poly rocks as cover, the fixed
  isometric camera with the pixelated look.
- **The leader ship:** WASD flight and a dash with brief invulnerability. Its **only weapon is a
  missile launcher**: each missile spends one segment of a **3-segment charge bar** that refills over
  time.
- **Three enemy fighters** that circle, strafe and fire slow, dodgeable projectiles. Each has a hull
  bar.
- **A short radio briefing** at the start: a portrait (placeholder) and 2–3 lines of text.
- **Room clear** when all three are destroyed; **Link lost** when the leader is destroyed. Both
  offer a restart.
- **Out of scope:** the hub, wingmen, paradigms, Stagger, upgrades, route choice and saving.

## §12 Decided later

Each is grilled when its milestone comes up: Fabricator, Armory and Garage prices and upgrade
lists (the buildings and currencies are in §17); the pilot roster and personalities; the carrier
operator's full voice and arc; enemy types and bosses; Stagger numbers; final in-game names for the
Ravager role and for paradigms (both are *Final Fantasy XIII* terms); audio; gamepad. Saving and
the Fabricator's list and prices were settled in §19.

## §13 Phase 2: art pass

Grilled with the user on 2026-12-18. Phase 2 turns the first room (§11) from greybox into finished
art. It adds no scenes, weapons or enemies. Gate 1 (the playtest verdict) passed on 2026-12-18:
the user judged the look, the flight feel and the charge-bar missile good.

- **Scope:** terrain, combat effects, the whole interface and, added on 2026-12-18, new ship
  models (see *Ships*).
- **Room framing:** a canyon floor with cliff walls along the two far edges (top-left and
  top-right on screen) and a drop to a lower riverbed along the two near edges. Nothing stands
  between the camera and the ships. The cliffs make the room bounds visible.
- **Terrain look (like *Shattered Galaxy*):** painted-looking textures at about one texel per
  screen pixel at 640×360, muted realistic colours (Canyons: dusty ochre and rust), and scatter of
  craters, loose rocks and wrecked machine parts. No plants: the planet is dead.
- **Terrain sources:** Poly Haven CC0 photo textures (ground, gravel, cracked rock, cliff strata),
  shrunk to pixel scale and reduced to the Canyons palette by script. Cliffs are modular segments
  (straight, corner, slope) built by a Blender script. Rocks are Poly Haven CC0 scans, decimated to
  low poly with the texture baked on. Wreckage is Kenney Space Kit parts, broken up, scorched and
  dulled.
- **Light:** a mid-afternoon sun at about 45°, warm but not golden, medium shadows, cool shadow
  fill and a light dust haze. Amber enemies and bolts must stay readable against the ground.
- **Ships (redesign grilled with the user on 2026-12-18, closer to *Shattered Galaxy*):**
  - **Forms:** realistic silhouettes and more visible detail. Ships are **realistic VTOL drones**
    (ducted fans or tilt-nacelles, sensor turrets, weapon pylons), so their hover is believable.
    They are original designs, copied from no real aircraft and from nothing in *Shattered
    Galaxy*.
  - **Shading:** the worn-metal treatment and current lighting stay. Smooth pre-rendered shading
    was not chosen.
  - **Pipeline:** concept first. Claude writes the brief, Codex generates a concept sheet, the
    user approves it, and Codex builds both ships as original low-poly Blender models.
  - **Size:** about **1.4× bigger** than D6, about 28 px tall at 640×360. Hitboxes grow with
    them; fighter ranges are re-checked in the playtest.
  - **Colours:** muted military, **two base tones.** Friendly ships are cool blue-grey gunmetal
    with small teal markings and teal lights. Enemies are dark olive-grey with small amber
    markings and amber lights.
  - **Timing:** after D15 and before D16. The new fighter also replaces D15's wreck and debris,
    and D16 wires effects onto the final ships.
- **Effects:** Blender-rendered flipbooks on camera-facing billboards for explosions and impacts;
  Godot particles for continuous effects (trails, exhaust, dash, dust). The event list:

  | Event | Effect |
  |---|---|
  | Missile | small model, amber-white exhaust flare, grey smoke trail |
  | Enemy bolt | glowing amber slug with a short fading tail |
  | Missile hit | flipbook explosion, ground scorch decal that fades over about 10 s, short camera shake |
  | Bolt hits the leader | white hull flash, spark burst, tiny shake |
  | Fighter destroyed | larger flipbook explosion, flying debris chunks, a smoking wreck that stays for the rest of the room |
  | Leader destroyed | the same explosion, then a short teal static burst ("link lost") before the end screen |
  | Dash | short teal afterimage streak and a ground dust puff |
  | Thrusters | glow points plus faint particle exhaust that grows with speed |
  | Fast low hover | dust kicked up under the ship |

- **Phase 2 interface baseline (§16 defines its successor):** the HUD is the pilot's telemetry feed aboard the
  carrier. Graphite panels, thin teal edge lines, a faint scanline texture, corner brackets instead
  of full boxes; hostile information in amber. The charge bar is teal. Original: no *Shattered
  Galaxy* UI look (§1).
- **Text and HUD:** everything (HUD, hull bars, dialogue box, menus) sits on the 640×360 grid and
  scales with it, using a CC0 pixel font from Kenney's font pack. The cursor is a teal pixel reticle.
- **Title screen:** the finished room live in-engine as the backdrop (the leader hovering over a
  smoking wreck, dust drifting), with a pixel *DOWNLINK* logo and Play and Quit in a console panel.
- **Approvals:** a look-target still first (terrain, light and ship materials, no effects or
  interface); the user approves or redirects it before the other units. Each later unit ends with
  a capture or a build for the user. Every unit keeps p99 at or under 16.7 ms at 1080p on the
  laptop.

## §14 Canyons landmark pass

Discarded on 2026-12-18 after review. The game uses the existing canyon.

- A dead relay mast on the far rim gives the first battlefield a recognizable silhouette. A
  snapped cable hangs down the cliff, and a pale dry wash leads the eye toward the relay.
- Vary the cliff ridgeline around the mast. Keep the existing cover positions, flight bounds,
  camera and lighting. Keep the relay and cable out of the ships' silhouettes.
- Review a matched 640×360 before-and-after with the same ship poses before installing the art.
  The user approves when the canyon is recognizable at a glance and the drones remain easy to spot.

## §15 Combat HUD readability

D19–D20 baseline. §16 defines the successor interface.

- The bottom console gives the three missile charge cells the most space. Empty, recharging and
  ready cells each have a distinct appearance. A short flash marks the transition to ready.
- A small teal notch on the aiming reticle shows when at least one missile charge is ready.
- A shorter, thicker hull bar sits beside the charge. At critical hull, a steady amber warning
  icon beside the bar gives the warning a distinct shape.
- Hostile hull bars stay visible. Full bars use muted amber and damaged bars use brighter amber.
  Keep the dark backing against terrain and combat effects.
- Review matched 640×360 before-and-after stills and a short combat clip. The clip shows the last
  charge spent, the reticle notch returning on recharge, and a hit triggering the critical-hull icon.

## §16 Glass cockpit interface

Approved on 2026-12-18 for the next interface pass. The player sees the carrier pilot's
full-screen drone-control display. Translucent instruments frame the live feed on the edges,
leaving the center clear for flight and aiming. The display has no drawn bezel or physical
controls.

- **Combat instruments.** Keep hull, missile charge, and dash status visible along the edges.
  Show actual drone heading and ground speed in a compact instrument. Preserve the distinctions
  between empty, recharging and ready missile charge, and keep hostile hull bars readable.
- **Target details.** When the reticle passes near a hostile, an edge card shows its type, hull
  percentage and distance from the player's drone. The card lingers briefly when the reticle
  moves away. The card is telemetry only and leaves the existing aim and missile behavior intact.
- **Warnings.** A shared strip at the top shows an amber icon and `HULL CRITICAL` at 33% hull or
  below, matching the crippled stage in §17. Routine updates stay in their
  own panels.
- **Title, briefing and results.** Use the same glass treatment with crisp, non-pixel text and UI.
  Keep the live canyon behind the title, Ines's portrait in the briefing, and the final mission
  view behind both result screens. Give longer text a darker backing.
- **Scope.** The 640×360 scene keeps its existing look. The interface renders sharply at the
  window's output resolution. Mouse and keyboard, flight, aiming and targeting stay as they play
  today. The Steam Deck reference sets the feel and the 1280×800 readability check. A tactical
  map and controller support are outside this pass.
- **Review.** Play an isolated candidate at 1280×800 and 1920×1080 before installing the approved
  revision. Review combat, the title, briefing, Room clear, and Link lost at both sizes.
  See [PLAN.md](PLAN.md#glass-cockpit-interface-design-16).

## §17 Roadmap: base, vehicles and onboarding

Grilled with the user on 2026-12-18. Each phase below is grilled in detail when it starts.

- **Surface forward base (the hub).** Between runs the player flies the leader drone around a
  machine-run base on the planet, among its buildings. No shooting is allowed there: weapons are
  locked. Flying up to a building opens its panel. The carrier stays the story home (§2). Buildings
  that are not open yet stand dark and sealed. The five buildings:

  | Building | Job | Opens |
  |---|---|---|
  | Launch pad | start a run by flying onto it; Ines's briefings | from the start |
  | Fabricator | permanent upgrades (hull, charge refill, dash cooldown, repair between rooms) | first link loss |
  | Armory | unlock weapon variants into the run's reward pool; choose the starting weapon | run 2, with the second weapon |
  | Lounge | the radio room: talk to pilots, deepen relationships, unlock new wingmen | first wingman |
  | Garage | choose the chassis for the next run; unlock chassis classes and VTOL variants | first Canyons boss kill |

- **Currencies.** **Salvage** is common and kept after death. The Fabricator and Armory spend
  it, and it arrives with the Fabricator. **Cores** are rare and come from bosses and elite routes.
  The Garage and new Lounge pilots spend them, and they arrive with the first boss kill.
- **Damage stages, for every ship (leader, wingmen and enemies).** Above 66% hull the ship is
  *intact*. From 66% down to 34% it is *damaged*: −15% top speed and acceleration and a thin smoke
  trail. At 33% or below it is *crippled*: −30%, heavy smoke and a sputtering thruster. The dash is
  unaffected. Repairs restore the stage. `HULL CRITICAL` moves to 33%.
- **Chassis classes (all hover, §1 holds).**
  - **Skimmer (bike-like):** the fastest, with tight turns, a light hull and a short dash. It
    must fly around rocks.
  - **Hover-carrier (car-like):** slow, with a big hull and the most weapon slots. It must fly
    around rocks.
  - **VTOL (today's ship):** balanced. It is the only class that flies over cover.

  Light, medium and heavy versions can also become VTOL variants. Weapon slots are 2 for the
  Skimmer, 3 for the VTOL and 4 for the Hover-carrier.
- **Weapons are role modules (§6).** The Armory adds variants within a role:
  - **Striker:** missiles, then a railgun with a charged shot.
  - **Ravager:** the autocannon, then a scatter or flak gun.
  - **Bulwark:** a shield projector.
  - **Mender:** a repair beam.

  When flying solo, switching weapons uses the paradigm key (Tab or scroll). Once wingmen join,
  the same key also shifts the squad.
- **Wingmen fly a fixed signature chassis** that matches their personality (§9), so recruiting
  also sets the squad's speed and toughness mix.
- **Onboarding ladder.** Unlocks are permanent across runs and arrive one at a time. Ines
  introduces each in one or two lines. Every run still starts with the leader alone (§3).
  1. Flight, dash, missiles and damage stages.
  2. Route choice from room 4 of run 1, with upgrade and Salvage rewards.
  3. The first link loss opens the base with the Fabricator.
  4. From run 2, the autocannon can appear as a reward, which teaches weapon switching.
  5. After 8 rooms cleared in total, the first wingman appears as a route reward and the Lounge
     opens.
  6. Paradigm shifts start once the leader holds a second role and has a wingman.
  7. The first Canyons boss kill opens the Garage, with the Skimmer first and the Hover-carrier
     later.
  8. Stagger arrives in region 2, the Ice Shelf.
- **Phase order.** Phases are ordered easiest first. Each is grilled when it starts.
  - **Phase 3:** damage stages.
  - **Phase 4:** a Canyons run: a room chain over the existing canyon, route choice, rewards, and
    the autocannon with weapon switching.
  - **Phase 5:** the surface base, with the Launch pad, Fabricator, Salvage, the unlock ladder and
    saving. Grilled on 2026-12-19: §19.
  - **Phase 6:** the squad: the first wingman, the Lounge, wingman AI and paradigm shifts.
  - **Phase 7:** the Canyons boss, Cores, the Garage, and the Skimmer and Hover-carrier.
  - **Phase 8:** Armory variants, the Ice Shelf and Stagger.

## §18 Phase 4: the Canyons run

Grilled with the user on 2026-12-18. Phase 4 turns the single room into a full region run over the
existing canyon. Rows D27–D35 in [PLAN.md](PLAN.md).

- **Run length.** Seven rooms. Rooms 1–6 are regular fights. Room 7 is a stand-in finale with two
  waves, and clearing it shows **"Canyons clear"** and returns to the title. The Phase 7 boss
  later takes over room 7. "Link lost" in any room offers Restart, which begins again at room 1.
  Hull carries over between rooms, and the charge bar refills at the start of each room.
- **Room variety.** Rooms are defined in data. Each sets its fighter count (2–5), entry sides, an
  optional second wave, one of 3–4 cover-rock layouts and its enemy mix.
- **Arena size.** Every combat room has five times its original playable floor area. The isometric
  camera follows the leader at the original zoom. Cover locations, wave entries and exits spread
  across the larger floor. Markers point toward off-screen enemies and exits.
- **Debug panel.** F9 opens the current room's debug controls. Destroy all enemies clears that
  room's waves through the normal kill, Salvage and room-clear flow. The surface base shows the
  panel with the enemy action disabled.
- **Enemies.** Each new enemy debuts alone, then mixes into later rooms:

  | Debut | Enemy | Behaviour |
  |---|---|---|
  | rooms 1–2 | Fighter (existing) | circles and strafes (§11) |
  | room 3 | **Gun turret** | a stationary emplacement on the canyon floor (the only non-hovering enemy) that fires when it can see you; rocks block it |
  | room 5 | **Interceptor** | fast and fragile; chases with quick bursts. In a straight chase at cruising speed an intact interceptor gains on a crippled leader. An intact or moderately damaged leader can pull away. |
  | room 7 | **Heavy gunship** | slow, with a big hull and wide spread shots; anchors the finale |

  All enemies are dark olive-grey with amber lights (§13).
- **Gunship warning.** The gunship brakes for 0.2 s, then stops and locks its aim for 0.7 s.
  The sponsons light and five amber lines show the bolt lanes, ending at cover or maximum range.
  The volley follows those lanes, with alternate volleys turned by half a gap. It fires every
  2.8 s when it has a target and resumes drifting after each shot.
- **Progress before saving.** The run count, the rooms cleared in total and the unlocks persist
  while the game is open and reset when it quits. The §17 ladder plays out within a session.
  Phase 5 writes the same state to disk.
- **Rewards.** The §17 ladder holds: route choice starts at room 4 of run 1, and the autocannon
  is offered from run 2. Salvage joins in Phase 5.
  - **Upgrade:** pick 1 of 3 boosts that last for this run, such as +20% hull, faster charge
    refill, missile damage or a shorter dash cooldown.
  - **Repair:** restores 40% hull.
  - **New weapon:** the autocannon, offered from run 2 and at most once per run.
- **Route choice by exit beacon.** When a room is cleared, beacons light up at fixed spots chosen
  for that room near its combat area. Rooms 1–3 have one beacon and rooms 4–6 have two. Room 7 ends
  at the report. Compare the rewards before flying into a beacon. An Upgrade preview shows the same
  three options as the selection panel that opens on entry. Flying into a beacon commits the route.
- **Autocannon (Ravager, §6).**
  - **Fire:** hold left click for about 8 rounds a second. The rounds are fast, fly straight with
    no homing, deal little damage each, and are stopped by rocks.
  - **Cost:** it drains the shared 3-segment charge bar at one segment per about 1.2 s of fire.
  - **Switching:** Tab or the scroll wheel swaps missiles and autocannon, taking about 0.3 s. The
    HUD shows the active weapon beside the charge cells, and Ines explains the swap the first
    time.
  - Right click stays unused in Phase 4.
- **Ines** introduces each new mechanic and enemy debut in one or two lines, and closes the run
  with a "Canyons clear" line.
- **Art.** New enemies start as grey stand-ins with final sizes and hitboxes, so gameplay never
  waits. Claude writes one concept brief for all three, Codex generates the sheet and the user
  approves it. Codex then builds the Blender models, the beacons and the autocannon effects
  (tracer, muzzle flash, impact sparks). Every unit keeps p99 at or under 16.7 ms at 1080p on the
  laptop, measured in the busiest finale.

## §19 Phase 5: the surface base

Grilled with the user on 2026-12-19. Phase 5 adds the playable hub (§17), Salvage, the
Fabricator and saving. Rows D36–D45 in [PLAN.md](PLAN.md). Where this section differs from §17 or
§18, this section wins.

- **First run, then the base.** A new game goes straight into run 1, as in Phase 4. The base
  first appears when that run ends, whether in Link lost or Canyons clear, and the Fabricator opens
  on that first arrival (this replaces §17's "first link loss"). From then on, runs start from the
  Launch pad.
- **End of a run.** Both endings show a run report over the final mission view: the heading (LINK
  LOST or CANYONS CLEAR), rooms cleared, enemies destroyed and Salvage recovered this run. The report
  shows the Salvage balance and the cheapest available Fabricator rank, with the shortfall if any.
  Its button is **Return to base**. The teal link-lost static stays. Restart is gone, and "Canyons clear"
  no longer returns to the title (§18).
- **Salvage.**
  - Counted automatically per kill, with no pickups: fighter 3, turret 4, interceptor 4,
    gunship 15. A full Canyons run (29 enemies) pays about 125.
  - A **Salvage** route reward (a lump of 25) joins the §18 route pool.
  - A Salvage counter is on the combat HUD from run 1. All Salvage is kept on both endings.
- **Fabricator.** Four tracks of three ranks each, bought one rank at a time with no refunds.
  Ranks cost 30, 60 and 100 Salvage (190 per track, 760 in all). They stack with the §18 run-only
  boosts.

  | Track | Per rank |
  |---|---|
  | Hull plating | +10% max hull |
  | Charge cells | −8% charge refill time |
  | Dash coils | −10% dash cooldown |
  | Field repair | +5% hull restored at the start of each room |

- **The base.**
  - The base uses the battle camera and the same fivefold playable area as the combat rooms.
    Its five buildings spread across the canyon shelf, with off-screen markers for the launch
    pad and the open Fabricator.
  - Weapons are locked: the cockpit shows a dim `WEAPONS LOCKED` tag in place of the charge
    cells, and a click does nothing. Hull, dash and the Salvage counter stay. A new drone starts at
    full hull.
  - Near a building, a floating name tag shows its name, or SEALED.
  - Flying close to the Fabricator's door opens its glass panel and holds the drone still. Esc or
    Close shuts it and nudges the drone back out of the zone.
  - The panel, in the reward-panel style, shows Salvage at the top and, per track: name, per-rank
    effect, three rank pips, the next cost and rank, and a purchase button, greyed when you can't afford it, with MAX
    when the track is full.
  - **Launch pad:** fly to the pad to start each new run from the base. Hovering on it fills a 1.5 s
    ring. Flying off cancels it. A full ring fades to room 1.
  - The Armory, Lounge and Garage stand dark and sealed through Phase 5. The autocannon stays the
    run-2 route reward. The Armory opens in Phase 8.
- **Saving.**
  - One automatic save, a versioned JSON file in `user://`. It holds the run count, rooms cleared,
    unlocks, lines heard, Salvage and Fabricator ranks.
  - It is written after each room clear, each purchase and each return to the base. A small
    "saved" mark flashes briefly.
  - The title shows **Continue** (when a save exists), **New game** (asks for confirmation before
    erasing a save) and **Quit**. Continue puts you at the base, or starts run 1 if no run has
    ended yet.
  - A run cannot be resumed. Quitting mid-run, by the menu or by closing the window, counts as a
    link drop on the next launch. The Salvage and rooms cleared are kept and the run counts as
    ended.
  - A save that can't be read is kept as a `.bak`, and a fresh save starts.
- **Pause menu.** Esc pauses with a glass panel. During a run it offers Resume, Abandon run and
  Quit to title. Abandon run and Quit to title count as a link drop. At the base it offers Resume
  and Quit to title. While a dialogue is open, Esc still skips it.
- **Ines.** Each line plays once per save.
  - **First arrival at the base:** two or three lines, with a version for Link lost and one for
    Canyons clear. She points out the Fabricator and explains that Salvage is kept.
  - **First Fabricator panel:** one line about permanent upgrades.
  - **Launches:** the full opening briefing plays on run 1 only. Each later launch plays one short
    line from a pool of about five, never the same line twice in a row.
  - She says nothing about Salvage during run 1.
- **Art.**
  - Grey stand-ins at final size and footprint come first.
  - Claude writes one concept brief for the five buildings and a top-down layout sketch, in the
    drones' worn military style. Codex generates one sheet, the user approves it, and Codex builds
    the Blender models.
  - A lit building has teal friendly lights. A sealed one has closed blast shutters, no lights and
    a little dust drift. Opening raises the shutter and lights it, with no extra model.
  - Same mid-afternoon light as the battles. The title backdrop stays the canyon.
- **Sign-off.**
  - The user approves the concept sheet and Ines's new lines.
  - The user then plays a Windows build and checks four things: a new game reaches the base after
    run 1, a Fabricator rank is felt in the next run, Continue after a mid-run quit keeps Salvage
    and ranks, and the Salvage pacing over a few runs.
  - The 16.7 ms p99 budget at 1080p on the laptop holds at the base and in the finale.

## §20 Phase 6: first playable wingman

- **Recruitment.** Every run starts solo. After eight total room clears, the first clear in a room
  with two exits offers Recruit alongside one normal reward. The eighth clear can qualify. Recruit
  appears once per eligible run. Taking the other route leaves the player solo for that run, and
  Recruit becomes available again on a later run. A finale clear has no exit beacon.
- **Combat.** The first pilot flies an AI-controlled Ravager with an autocannon. The wingman stays
  near the leader and prioritizes the last enemy the leader hit while that enemy is alive, in range
  and visible. Otherwise the wingman fires at a nearby enemy it can see and reach with its weapon.
  When the leader pulls away, the wingman breaks off and rejoins.
- **Hull and loss.** The wingman's hull carries between rooms and uses the existing damage stages.
  Repair restores up to 40% of each surviving drone's own max hull. The route preview shows both
  gains while both drones are active. A destroyed wingman stays out for the rest of the run. The
  leader can finish solo, and the pilot can be recruited on a later run.
- **Lounge.** First recruitment permanently opens the Lounge. The first playtest includes a short
  introduction from the pilot there. A new run still begins with the leader flying alone.
- **Playtest scope.** Play recruitment, combat, repair and loss with the Ravager as the wingman's
  only active role. Squad-wide paradigm shifts follow this playtest. The playtest should show
  whether the wingman contributes to a fight and responds when the leader retreats.
