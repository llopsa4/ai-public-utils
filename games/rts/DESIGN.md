# Last Perimeter design record

Settled decisions from the user's spec (2026-12-02), design sessions (2026-12-03) and building
view selection (2026-12-04).
Proposals stay out until the user accepts them. Numbers marked *tune* are starting values judged by
the user playing.

## §1 Platform and camera

- Desktop browsers, mouse and keyboard. Phaser 3.90 + Vite + TypeScript, static files on GitHub Pages.
- The map is a north-up square grid. Terrain and figures are drawn directly overhead. People and
  zombies show head, shoulders, arms, carried items and the tips of their feet.
- On 2026-12-04 the user chose **view B for all buildings** to make their roles recognizable during
  play. Each building sprite uses a fixed orthographic view from the south, looking north from about
  60° above horizontal. The roof and south face are visible. The ground axes align with the screen,
  and the square footprint governs placement, picking and movement.
- The player can pan with the keys, screen edge or drag, and zoom. Map orientation stays fixed.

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

- Three resources: **wood, scrap, food**, in one central stock **capped by the Headquarters**. From Phase 2,
  Storage sheds raise the cap (§12).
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

No tents, storage or gates in Phase 1 (Phase 2 adds the Storage shed, Workshop, Spike trap and wall
tiers, §12). Buildings sit on a grid with placement previews and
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
- **Dawn retreat** (settled 2026-12-04): at dawn the night's survivors stop attacking and walk to the
  nearest map edge, where they leave the map (not counted as kills). Towers can still shoot them on the
  way. They go around buildings and break through only when walled in. Any still on the map at
  nightfall attack again.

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

## §12 Phase 2: a lean start and unlocks (settled 2026-12-03)

The run starts with very little; buildings unlock little by little. Still one 10-night run (§3).

- **Start:** Headquarters, Forager's hut and Sawmill can be built; starting stock unchanged.
- **Dawn unlocks** (fixed schedule): dawn 1 Wooden wall and Scavenging post; dawn 2 Watchtower;
  dawn 3 Storage shed; dawn 4 Workshop.
- **Research** at the Workshop unlocks the rest: Spike trap, Palisade (wall tier 2) and Scrap-plated
  wall (tier 3). **Pay the cost up front, then wait** (time *tune*); one research at a time.
- **Workshop:** at most one. While none stands, research pauses and keeps its progress; rebuilding
  resumes it.
- **Research button:** appears in the build bar once a Workshop stands; opens a small panel listing
  the items with cost, time and a Start button; progress shows as a bar on the button. No building
  selection needed.
- **Build bar:** locked buildings are shown greyed with their unlock ("Dawn 2", "Research"); a dawn
  banner announces each unlock.
- **Wall tiers:** Wooden wall → Palisade → Scrap-plated wall, more HP each (*tune*). Existing walls
  are **upgraded in place** by clicking or dragging over them, paying the cost difference per segment;
  new segments are built at the best tier researched. No demolish tool.
- **Spike trap:** one cell, placed in territory, can be dragged as a line. Zombies **walk over it**
  (no blocking, no path cost). Each zombie on it takes damage once a second; each hit wears the trap;
  a worn-out trap is removed; damaged traps heal by day like other buildings. Costs wood and a little
  scrap (*tune*).
- **Storage shed:** 2×2, costs wood, claims a small territory; each adds **+200** to every resource
  cap (Headquarters 400). When one is destroyed the cap drops and **stock above it is lost**.
- **Balance:** wave and stock numbers stay as Gate 1 left them; Gate 2 (the user plays a run) judges
  the lean start before any retuning.

## §13 Godot roguelite

Settled 2026-12-21 for the 3D remake. Sections §1–§12 document the Phaser version.

- **Platform and map.** Godot 4 with the Compatibility renderer. The first playtest targets native
  Windows with mouse and keyboard on [the studio laptop](../HARDWARE.md). Use one hand-built map
  across runs, with variation in attacks and rewards. The high-angle camera keeps north fixed and
  supports pan and zoom. Structures snap to valid cells on a square grid that appears during placement.
- **Preparation.** Build at your own pace. The player starts a wave explicitly. Wave 1 can start
  with or without the barricade. Its attack direction is revealed when the wave begins.
- **Pieces and rewards.** Rewards in the first four waves grant ready-to-place pieces. Unplaced
  pieces can be saved for later building phases within the run. The player must claim one of the
  random offers before starting the next wave. Placement remains optional.
- **Combat.** Headquarters and Watchtowers fire automatically. Zombies choose routes using both
  travel and breach costs, so they can go around a barricade or break through it. The player watches
  Wave 1 and gains a few defensive orders later.
- **Between runs.** Milestones add structures or upgrades to the reward pool for future runs.
  New runs still start with one barricade and first unlock the Watchtower after Wave 1.
- **Run ending.** Survive the final siege to win. Losing headquarters ends the run in defeat.
  Decide the full run length and whether to add a later supply economy after playing the four-wave prototype.

| Wave | New decision |
| --- | --- |
| 1 | Place one optional barricade, then watch headquarters defend. |
| 2 | Surviving Wave 1 grants a Watchtower. Choose where to place it or hold it in reserve. |
| 3 | After Wave 2, choose one of two random build rewards. Place the chosen piece now or save it. |
| 4 | Focus fire unlocks. Order a placed Watchtower to prioritize a zombie in range. |

The [Godot task plan](PLAN.md#godot-four-wave-playtest-future-work) defines the first playable build
and the early horde benchmark.
