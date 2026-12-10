# 1714 design

Settled decisions only. Proposals stay in the conversation or a handoff file until the user accepts
them. Sections are referenced as `§n` from [PLAN.md](PLAN.md).

## §1 Genre

- A single-player base-defense game: the player builds and holds fortifications against attacks.
- Real time with pause and speed controls (pause, 1×, 2×, 4×); orders and building can be given while
  paused.

## §2 Player role

- You command the defenders of Barcelona as their military commander: you place and repair
  fortifications and assign the Coronela, regulars and artillery. You do not command the besiegers.
- The player is an unnamed, fictional commander (invented). Real figures (Villarroel, Casanova,
  Bellver, Basset; Berwick and Verboom on the other side) appear as named officers and advisors and
  only do what [HISTORY.md](HISTORY.md) records; anything beyond the record is marked as invented.
  The player never replaces a real person.

## §3 Scope

- Only the siege of Barcelona, 25 July 1713 to 11 September 1714, on one map: the city, its walls and
  the ground around it. Earlier sieges, Cardona and the rest of Catalonia are out of scope.
- History: the strategic situation is fixed (allies gone, no relief, Berwick's stronger army); the
  outcome is up to the player. Holding past 11 September 1714 gives an "alternate history" ending;
  falling gives the historical one. The game never claims the real defenders could have won.
- Structure: one continuous campaign on the historical calendar (25 Jul 1713 – 11 Sep 1714); quiet
  weeks can be sped through. Fixed historical beats shape the pressure (Berwick takes over 6 Jul 1714,
  trenches open 12–13 Jul, breaches, the assault of 12 Aug, the final assault of 11 Sep). What is built
  and lost carries over, so the game needs saving.

## §4 View

- Isometric: a fixed-angle 3D camera looking down on the battlefield.

## §5 Look

- Realistic rather than stylised: believable materials, proportions, uniforms and early 18th-century
  fortifications. Approach in §17 and [art/STYLE.md](art/STYLE.md).

## §6 Setting

- The War of the Spanish Succession in Catalonia, ending with the siege of Barcelona in 1714.
  Historical facts the game relies on are recorded, with sources, in [HISTORY.md](HISTORY.md).

## §7 Tools and sources

- Engine: Godot. Models authored in Blender or taken from CC0 libraries (Quaternius, Poly Haven).
- Vibe coded: the user describes the result and judges it by playing; Codex and Claude do the
  technical work.

## §8 Target

- Windows desktop, on the laptop described in [HARDWARE.md](../HARDWARE.md).

## §9 Defense loop and resources

- The walls and bastions are historical and fixed: no new bastions. The player can repair breaches and
  damaged walls, build inner defenses (traverses, retrenchments, barricades), place artillery and
  defenders, assign the Coronela battalions, regulars and artillery crews to sectors, and launch
  limited sorties against the trenches.
- Five resources drive it: **food** (soldiers and civilians; running out causes starvation and morale
  loss), **powder and shot**, **materials** (timber, earth, stone, gabions; repairs cost materials and
  labour), **manpower** (fit soldiers and civilian labourers; all men over 14 can be mobilised at a
  cost to morale) and **morale** (lowered by bombardment, hunger and lost sectors, raised by
  victories such as Santa Clara).
- Supplies arrive by sea convoys from Mallorca (arrival dates historical), captured stores and taxes;
  each can be cut off.

## §10 Attackers

- The besiegers are an AI siege that follows the historical plan as its spine: the Popoli blockade
  and bombardment, Berwick's three parallels on the Besòs side, breach batteries, the assault of 12
  Aug and the final assault of 11 Sep. No abstract waves: the pressure is sappers, batteries and
  assault columns.
- The AI adapts inside the plan (where batteries fire, which breach it widens, how many days the works
  take, how hard it assaults); wrecking a parallel costs it days. The attack front stays on the
  Besòs side and the final assault still comes in September.

## §11 Upgrades

- No classic tech tree: the siege lasts about 14 months with period tools. Three kinds of upgrade,
  each traceable to a row in [HISTORY.md](HISTORY.md) or marked invented:
  - **Structure upgrades:** levels per work (earth and timber → stone-faced; palisades; countermine
    galleries; bronze battery with magazine), paid in materials and labour.
  - **Unit training:** Villarroel's daily drill raises Coronela and regular quality, at a cost in
    time and powder.
  - **City decrees:** a short tree of orders from the Consell de Cent and the Tres Comuns (mobilise
    men over 14, rationing, requisition private stores, cast cannon from city bronze, hospitals,
    guild workshops for powder and shot), each with a cost and a trade-off.

## §12 Win and loss

- **Loss:** the attackers take the city core (the Santa Maria del Mar area and the Casa de la
  Ciutat), or morale, food or manpower collapse until the government votes to surrender.
- **11 September** is the climax, played in full real time from the 4:30 salvos along the historical
  timeline. **Win:** repel the assault, holding the core until nightfall with morale above zero;
  the alternate-history ending follows and the game ends there.
- A loss on or after 11 September shows the historical epilogue (13 September, dissolution of the
  institutions, the Ciutadella). An earlier loss is shown as an earlier fall, not as history.

## §13 Units

- The player commands squads, not individual soldiers; hundreds of men are drawn as a few models each
  (also the laptop's budget). Defender types: Coronela companies (named by guild, citizen militia of
  mixed quality, red facings), regular infantry (better trained, fewer), artillery crews (one per gun
  or battery), a small cavalry for sorties, and civilian labour gangs (carry earth, repair, haul
  supplies, tend the wounded).
- The attackers use the same scale: infantry columns, sappers, gun batteries and engineers.

## §14 Language

- Catalan (default) and English. All player-facing text lives in data files keyed by id, so other
  languages can be added without code changes. Historical names keep their Catalan forms (Coronela,
  Consell de Cent, Baluard de Santa Clara).

## §15 Map

- The real 1714 plan of Barcelona, simplified, from period plans (Verboom, Rigaud). Walls, bastions,
  gates, the Besòs-side front and the main streets sit at their historical relative positions. The
  front from Santa Clara to Portal Nou and Llevant is detailed; the rest of the city is simplified
  blocks plus landmarks (Santa Maria del Mar, the Casa de la Ciutat, Sant Pere, Sant Agustí). The
  ground outside, including the trench lines, is playable. Buildings come from a small Blender kit.
  The wall layout is a gap in [HISTORY.md](HISTORY.md) to research before building the map.

## §16 Scripting

- GDScript. Squad-level command keeps unit counts in the low hundreds. Only a measured hot spot may
  move to C# later.

## §17 Art approach

- Realism comes from materials, lighting and layout, not close-up detail (the camera is far).
- Environment: a Blender kit (walls, bastions, houses, ground) with Poly Haven PBR materials and one
  warm directional light with soft shadows.
- People: simple period-correct low-poly bodies built in Blender and instanced per squad; Quaternius
  characters only as a rig and animation base. Faces and hands stay minimal.
- Polygon and texture budgets are set in [art/STYLE.md](art/STYLE.md) after the first measured scene
  (PLAN P9). The first wall and the first soldier go to the user for a look check before more are built.

## §18 Saving

- Autosave at the start of each in-game day and before each historical beat (the 12 August and 11
  September assaults); manual saves in several slots whenever the game is paused; any save can be
  reloaded (no ironman mode).
- A save holds the whole campaign state (structures and damage, units, resources, decrees, siege
  progress, calendar) as plain data files.

## §19 First playable slice

- One front over one month: 12 July to 14 August 1714, from the first parallel to the Santa Clara
  battle. Map: the Besòs-side front only (Santa Clara, the wall to Portal Nou, Llevant, and the ground
  with the three parallels).
- The whole loop in small form: the five resources, repair, inner defenses, placing Coronela, regulars
  and artillery, sorties, the siege AI (sappers, batteries, the 12 August assault), a few structure
  upgrades and decrees, squad-level units.
- Out of the slice: the full 14 months, the city core, the 11 September climax, the epilogues, the
  full upgrade and decree trees.
- **Gate 1** ends the slice: the user plays it; it ends when Santa Clara is held or lost on 13–14
  August.

## Deferred

- The exact camera angle and the approval of the first look: decided by playing in PLAN P3 and P9.
- Numbers (costs, damage, rates, morale effects): tuned in `data/` by playing.
- Spanish and other languages: later, through the keyed text files (§14).
- The city core, the 11 September climax and the epilogues: after Gate 1.
