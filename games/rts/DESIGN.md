# Last Perimeter design record

Settled decisions only, from the user's spec (2026-12-02) and the grilling session of 2026-12-03.
Proposals stay out until the user accepts them. Numbers marked *tune* are starting values judged by
the user playing.

## §1 Platform and camera

- Desktop browsers, mouse and keyboard. Phaser 3.90 + Vite + TypeScript, static files on GitHub Pages.
- **True 90° overhead orthographic camera**, as if seen from a drone directly above. Non-negotiable.
  No isometric or perspective projection, no angled views, no visible building façades, no
  directional sprite sheets, no art that needs several viewing angles.
- Buildings show their rooftops and footprints. People and zombies show head, shoulders, arms,
  carried items and the tips of their feet.
- Camera: pan (keys, screen edge, drag) and zoom; rotation never changes the projection.

## §2 Identity and setting

- A separate game: nothing shared with Dead Woods or any other game in this repository.
- A **fictional temperate region** (name to be chosen): forests, farmland, small towns, an
  industrial river valley and a military base. No real places presented as real.
- Look: realistic, gritty and atmospheric; muted greens, concrete greys, earth tones, rust, warm
  artificial light. No cartoon or neon look.

## §3 Phase 1 goal and time

- **Win:** survive **10 nights**. **Lose:** the Headquarters is destroyed. Restart from the end screen.
- **Day 2 minutes, night 1 minute** at 1× (*tune*), so a run lasts about 30 minutes.
- Pause and 1× / 2× / 3× speed. Building is allowed at any time, paused included.

## §4 Resources (Phase 1)

- Three resources: **wood, scrap, food**, in one central stock **capped by the Headquarters**.
- **Buildings gather automatically** from the cells in range of them; no worker units in Phase 1.
- **Food is upkeep:** the Headquarters and each Watchtower eat food each day. With no food,
  Watchtowers stop firing until food returns.

## §5 Buildings (Phase 1)

| Building | Role |
|---|---|
| Headquarters | Starting building; light defence; eats food; sets the stock cap; its loss ends the run |
| Sawmill | Produces wood from tree cells in range |
| Scavenging post | Produces scrap from ruin cells in range |
| Forager's hut | Produces food from forest and field cells in range |
| Wooden wall | One cell per segment; placed by dragging a line |
| Watchtower | Shoots zombies; eats food; costs scrap |

No tents, storage or gates in Phase 1. Buildings sit on a grid with placement previews and
valid/invalid indicators; costs, health and production rates are *tune*.

## §6 Territory and repair

- **Territory:** the Headquarters claims a radius; each building extends it. Building is allowed only
  inside the territory, which is shown while placing.
- **Repair:** damaged buildings regain health **automatically in daylight**, paying wood or scrap
  from stock as they heal. No repair button.

## §7 Zombies (Phase 1)

- **Night waves** enter from **one or two map edges**; the edges are announced at dusk. Waves grow
  each night.
- A **few wanderers** roam during the day.
- Zombies move around obstacles, attack buildings in their way, and favour weak points of the
  defence. No player-controlled fighting units in Phase 1 (they arrive with Barracks, Era 3).
- **Weak points = breach cost** (settled 2026-12-03): on the shared path map a building is not a wall
  but a costly cell whose cost follows its remaining HP. The horde takes the cheapest route: an open gap
  if the detour is short, otherwise the weakest building. A zombie whose next step is a building stops
  and hits it; damaged walls get cheaper, so the crowd piles onto a breach. The path map is rebuilt at
  most about once a second for HP changes (*tune*), and at once when a building is placed or destroyed.

## §8 Map (Phase 1)

- **One handmade map stored as data**, with forest, a river, a ruined hamlet and roads. Seeded map
  generation is Phase 4 work.

## §9 Performance targets

- Phase 1 hordes peak at **about 500 zombies at 60 fps** on a desktop browser.
- A **`?bench` scene** measures 100, 500, 1,000 and 2,500 zombies (FPS, frame time, sim time,
  entity count). 5,000 is a Phase 4 target.
- Required from the start: simulation separate from drawing, fixed-timestep simulation with
  interpolated drawing, shared flow fields (never per-zombie full-map A*), a spatial hash for
  neighbours (never all-pairs checks), pooled sprites, viewport culling.

## §10 Procedural figures

- Zombies (and later survivors) are **multipart figures**: head, torso and shoulders, two arms, two
  feet, optional clothing and accessory layers. Each part is a static image moved in code.
- Walking is generated mathematically: alternating limbs, body sway, a per-figure phase. States:
  idle, walk, run, attack, stagger, die (crawl later).
- Variants change proportions, clothes, colours, speed, limb pose and irregularity, never the
  animation system.
- Levels of detail: near figures get full multipart animation, middle ones a simpler version, far
  ones a single sprite, off-screen ones nothing.
- Buildings are static textures with optional moving parts (a turning tower, smoke, damage overlays,
  construction progress).

## §11 Long-term direction (not yet settled in detail)

The spec's eras (1 Emergency survival → 8 Reclamation), research branches, resource chains, noise,
persistent infected population, power, industry, medicine and multiple settlements are the
**direction** of the game. Each later phase is grilled before it gets a design section here. Content
(buildings, resources, technologies, zombie types, weapons) is defined in data, never hardcoded.
