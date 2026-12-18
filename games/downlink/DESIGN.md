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
- The **carrier is the hub** between runs: pilots talk, upgrades are bought, relationships grow.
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
- Death ends the run and returns the player to the carrier.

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

- **Ships:** CC0 low-poly packs (Quaternius, Kenney) restyled in Blender to one palette, with
  thruster glow points, to start. Phase 2 adds a worn-metal material pass and keeps the shapes
  (§13). Signature ships (the leader and each pilot's ship) get custom Blender models later; CC0
  models stay for enemy grunts.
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

Each is grilled when its milestone comes up: hub upgrades and currency; the pilot roster and
personalities; the carrier operator's full voice and arc; enemy types and bosses; Stagger numbers;
final in-game names for the Ravager role and for paradigms (both are *Final Fantasy XIII* terms);
audio; saving; gamepad.

## §13 Phase 2: art pass

Grilled with the user on 2026-12-18. Phase 2 turns the first room (§11) from greybox into finished
art. It adds no scenes, weapons or enemies. Gate 1 (the playtest verdict) is still open alongside
it.

- **Scope:** terrain, combat effects and the whole interface. Ship shapes stay as approved in D6;
  the custom signature leader model stays for later (§9).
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
- **Ships:** a worn-metal material pass (pixel-scale panel and grime textures, slight metallic
  sheen, lower saturation). Teal (friendly) and amber (hostile) remain as accents and glow.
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

- **Interface style, "remote-link console":** the HUD is the pilot's telemetry feed aboard the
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
