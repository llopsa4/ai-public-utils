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
  where they died recovers it.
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

- Low-poly with moody lighting: Quaternius models with their flat colors, under a dark, muted palette.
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
  wall cling and wall jump (§7, §11).

## Deferred

Settled in P1 (2026-12-10) except these, which wait for later phases:

- Story beyond the hero's premise (§9), later areas, their enemies and bosses.
- Relic list, stat and level-up numbers, currency name, weapon upgrade values.
- Map and menu screens, saving.
