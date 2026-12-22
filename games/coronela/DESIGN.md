# Coronela design

Settled decisions only. Proposals stay in the conversation or a handoff file until the user accepts
them. Sections are referenced as `§n` from [PLAN.md](PLAN.md). Settled by grilling with the user on
2026-12-21, one question at a time.

## §1 Genre

- A single-player story-led tactics game: the story is told in scenes between missions, and the
  fighting is **turn-based small-squad tactics** (XCOM-like action points).
- Period actions on a turn: move, fire a musket (slow reload), fix bayonets, melee, take cover in
  rubble, walls and barricades. Exact rules: §15.

## §2 Protagonists

- An **invented squad** of Barcelona citizens in one guild company of the Coronela (invented). The
  roster holds about 6–8 named, invented characters. Their names, trades and arcs are deferred to
  PLAN C1.
- Real figures (Villarroel, Casanova, Bellver, Basset; Berwick on the other side) appear around the
  squad and only do what [HISTORY.md](HISTORY.md) records; anything beyond the record is marked as
  invented. The player never plays a real person.

## §3 Span and structure

- From the summer of 1714 to 11 September 1714: about 6–10 chapters. They run from the trenches
  opening in July, through the sorties and Santa Clara (12–14 August), to the final assault of
  11 September.
- Each chapter is a story scene, then the hub (§7), then a battle, then an aftermath scene. The
  chapter list is deferred to PLAN C1.

## §4 Branching

- **History is fixed.** The siege unfolds as recorded and the city falls on 11 September; the game
  never claims the defenders could have won.
- **Personal outcomes change.** Dialogue choices and battle results change who survives,
  relationships and each character's epilogue.
- **Permadeath:** a squad member who dies in battle stays dead for the rest of the story.

## §5 Story presentation

- **In-engine 3D tableaux** staged in Godot with the same realistic models as the battles. A close
  camera on the characters in a street, a workshop or on the wall, with dialogue boxes and portraits.
  One art pipeline serves story and battles.

## §6 Battles

- **Scale:** 4–6 squad members deployed against about 10–20 enemies in groups (for example
  grenadiers, fusiliers and an officer), with allied Coronela NPCs nearby.
- **Camera:** a tilted perspective camera at about 50–60° that rotates in 90° steps and zooms. Walls
  and roofs fade near units so they are never hidden.

## §7 Hub

- A light hub between chapters: the company's guild workshop in La Ribera (invented location detail).
  The player talks to the squad, tends the wounded, chooses who goes on the next mission and manages
  a little gear (powder, food, bayonets).
- No strategic city layer.

## §8 Look and tone

- **Realistic** rather than stylised: believable materials, proportions, early 18th-century uniforms,
  streets and fortifications. Approach in [art/STYLE.md](art/STYLE.md).
- **Serious and restrained:** respectful of a real tragedy. Wounds and deaths are shown through
  falls, smoke and dialogue, with no gore. Civilian suffering is shown through the story, not as
  spectacle.

## §9 Tools

- Engine: Godot (GDScript, Compatibility renderer). Models authored in Blender or taken from CC0
  libraries (Quaternius, Poly Haven); textures in Krita. Free tools and assets only.
- Vibe coded: the user describes the result and judges it by playing; Codex and Claude do the
  technical work, in Codex + Claude mode.

## §10 Target

- Windows desktop, on the laptop described in [HARDWARE.md](../HARDWARE.md): 60 fps, a render-scale
  setting, and playable at 1280×720.

## §11 Language

- English only. All player-facing text still lives in keyed data files, so other languages can be
  added later without code changes. Historical names keep their Catalan forms (Coronela, Consell de
  Cent, Baluard de Santa Clara).

## §12 Saving

- Autosave at the start of each chapter and each battle; manual saves in the hub; any save can be
  reloaded (no ironman mode).

## §13 First playable slice (Gate 1)

- **One complete chapter:** an intro tableau introducing the squad in La Ribera, the hub, one
  turn-based battle (chapter 2: the 5 August sortie on the Capuchin batteries, §14), and an
  aftermath scene.
- **Gate 1** ends the slice: the user plays it and judges feel, look, readability and historical tone.

## §14 Story (PLAN C1)

Settled by grilling with the user on 2026-12-21 and 2026-12-22, one question at a time. Items marked *invented*
are not in the record.

- **Company:** the squad is one section (6–8 named, *invented* members) of the real **master
  tailors' company**, 3rd company of the 1st battalion (Santíssima Trinitat), whose headquarters
  church is Santa Maria del Mar in La Ribera. The company held the Portal Nou on 12 August 1714
  ([HISTORY.md](HISTORY.md), timeline).
- **Viewpoint:** one *invented* lead, the section leader, frames every scene and makes the dialogue
  choices. The lead can be wounded but never dies before 11 September; every other squad member
  has permadeath (§4).
- **Lead:** an *invented* journeyman tailor in his mid-20s, made corporal of the section because
  older men are gone or sick. He is untested; his arc is learning to lead.
- **Roster arc:** five members in July, growing to eight. Recruits arrive at dated beats, each with
  an introduction scene: an apprentice under the late-August call-up of all men over 14, and a
  survivor of a wiped-out company after 13–14 August. Losses are only partly replaced.
- **Chapters** (nine; eight battles). *Inv.* marks an invented squad presence or action.

  | # | Dates | Chapter | Battle |
  |---|---|---|---|
  | 1 | 14–16 Jul | The traverse | the squad met in La Ribera; hold off a Bourbon probe on the traverse work party (*inv.*) |
  | 2 | 5 Aug | The Capuchin batteries | the real sortie on the batteries in the Capuchin convent, the section attached to regulars (*inv.*); **Gate 1 slice** |
  | 3 | 12 Aug | Portal Nou | dawn mine blast; the tailors hold the gate (recorded) |
  | 4 | 13–14 Aug | Santa Clara | the carpenters' night stand nearby, then the dawn counterattack (*inv.* presence); the survivor recruit joins |
  | 5 | late Aug | Hunger | over-14 call-up, the apprentice joins; a lodgement at a breach (*inv.*) |
  | 6 | 3–6 Sep | The refusal | armistice refused, Villarroel resigns; a night countermine raid on a sap (*inv.*) |
  | 7 | 11 Sep, dawn | The breaches | Portal Nou falls; fighting retreat through the streets |
  | 8 | 11 Sep, morning | Santa Eulàlia | Casanova's counterattack at Sant Pere (*inv.* presence) |
  | 9 | 11–13 Sep | The surrender | no battle; surrender and the epilogues at the Fossar de les Moreres |

- **Squad** (all *invented*; names and arcs may be polished in dialogue work):

  | Joins | Character | Arc |
  |---|---|---|
  | ch. 1 | **Jaume Riera**, 24, journeyman tailor, corporal (lead) | learns to lead |
  | ch. 1 | **Mestre Anton Puig**, 56, master tailor, failing eyes; owns the workshop (the hub) | pride, then handing his legacy to Jaume |
  | ch. 1 | **Isidre Coll**, 38, cloth-cutter, veteran of the 1705–13 war | the only one who knows war; drill versus cynicism |
  | ch. 1 | **Pere Vilanova**, 19, journeyman, hothead | wants the open fight; rival to Jaume |
  | ch. 1 | **Tomàs Serra**, 31, quiet, wife and children under the bombardment | family against duty; a desertion choice (echoes the real 16 Jul desertions) |
  | after ch. 3 | **Josep Mas**, law student from the real siege-time students' company | — (to write) |
  | ch. 4 | **Martí Fuster**, carpenter, survivor of Santa Clara (13 Aug) | — (to write) |
  | ch. 5 | **Bernat**, 14, Puig's apprentice, under the over-14 call-up | — (to write) |

- **Hub character (non-combat):** **Marianna Puig** (*invented*), the master's daughter; runs the
  workshop, digs on the traverse and tends the wounded.
- **Major choices** (smaller dialogue choices that move relationships are written with each chapter):

  | Ch. | Choice | Effect |
  |---|---|---|
  | 4 | hold the post, or go to the carpenters' aid | aiding costs time and risks the squad; Martí joins either way, but his trust in Jaume differs |
  | 5 | share the squad's food with Marianna's neighbours, or keep it | sharing: less gear and strength, more goodwill |
  | 6 | Tomàs tries to slip away to his family: let him go, report him, or talk him back | let go: he leaves the squad and lives |
  | 8 | let Pere charge in the front rank, or refuse | allowed: higher chance of a heroic death; refused: strains the rivalry |
  | 9 | hide the company's flag and arms, or hand them over | sets the tone of Jaume's epilogue |

- **Epilogues:** one card per character, set by survival, relationship with Jaume and story flags,
  grounded in the recorded aftermath: the Coronela disbanded, part of La Ribera razed for the
  Ciutadella (whether the workshop is in that part is *invented*), the dead buried at the Fossar de
  les Moreres.

## §15 Combat rules (PLAN C2)

Settled by grilling with the user on 2026-12-22, one question at a time. Every number (hit chances,
damage, nerve, ranges, sight, stock) lives in `data/` and is tuned by playing.

- **Turn:** each unit has **two actions** a turn (move and fire, move twice, reload and fire).
  Firing or a melee attack ends the unit's turn.
- **Musket:** holds **one shot**. Reload costs 1 action, or **both actions with the bayonet fixed**
  (HISTORY.md: a fixed bayonet made reloading harder). Hit chance falls sharply beyond short range;
  point-blank fire is deadly. Shots are single; there is no volley mechanic.
- **Bayonet and melee:** fixing or unfixing the bayonet costs 1 action. Melee is against an adjacent
  enemy and always resolves: the attacker deals damage, then the defender **strikes back** if alive
  and armed with a fixed bayonet or a sword. A musket butt without a bayonet does weak damage.
  Moving before the attack in the same turn gives a **charge bonus**, with a nerve risk if the
  defender holds. Swords (officers, some enemies) are weaker but need no fixing.
- **Cover:** **half** (rubble, low barricades, gabions, a parapet when crouched) and **full** (walls,
  deep parapets, building corners), each lowering the chance to be hit. Cover is **directional**:
  it protects only against fire from the side it faces, so flanking matters. Gabions and barricades
  are **destroyed by fire** (full to half, half to rubble); walls hold. Crouching is automatic (no
  stance action). Each musket shot leaves **powder smoke** on the shooter's tile for one turn; fire
  through smoke is less accurate in both directions.
- **Morale and cohesion:** every unit, both sides, has **nerve**. It drops when hit, shot at
  closely, charged, under artillery or seeing an ally fall; it recovers in cover, beside Jaume, or
  when rallied. States: **steady**; **shaken** (worse aim, cannot charge); **broken** (falls back to
  cover; a broken squad member stays under the player's control but can only choose where to
  retreat and cannot attack). **Cohesion:** a unit beside an ally gains nerve; a lone unit loses it
  faster. **Jaume's Rally** (1 action) restores nerve to adjacent members and can grow with his
  arc. Killing an officer shakes his group; a broken enemy group retreats, so a battle can be won
  by breaking the enemy.
- **Enemy types** (Bourbon, white coats):
  - **Fusilier:** line infantry; fires from cover, advances in groups, fixes bayonets to close.
  - **Grenadier:** tougher, likes melee, leads assaults, throws **grenades**: a grenade lands on a
    tile and bursts at the start of the next enemy turn, so it can be dodged by moving off.
  - **Officer:** sword and pistol; gives his group a nerve bonus and its order.
  - **Sapper or miner:** lightly armed; works objectives (charges, digging) that must be stopped
    (ch. 3 and 6).
  - **Dragoon:** on foot, or mounted on 11 September; first used in ch. 8, not in the slice.
  - **Artillery:** a map hazard, not a unit: marked tiles are hit next turn, telegraphed by a
    whistle and a shadow.
- **Enemy AI:** enemies act in **groups**, each with a mission order (advance, hold or flank) that
  the officer's group follows as a body. Each unit scores its options by hit chance, cover gained
  and exposure to the player's **loaded muskets**, which the AI knows about: it rushes in after the
  squad fires and is wary while it is loaded. Shaken groups take cover; broken groups retreat to
  their map edge.
- **Night** (ch. 4 opening, ch. 6 raid): sight is short and unseen enemies are hidden (fog of war).
  Lanterns, fires and burning buildings light areas, and a unit in light is seen from far; glowing
  slow-matches and fuses show too. **Muzzle flash** reveals the shooter for a turn. Enemies can
  start **unaware** (patrolling or working) so the squad may approach unseen and act first; a shot,
  a grenade or a found body raises the alarm. Nerve is lower at night.
- **Grenades for the squad:** none at the start. After Portal Nou (ch. 3) one member becomes the
  section's grenadier (*invented* beat; who and how is written with that chapter) and carries a
  limited stock per mission, drawn from the hub's gear (§7, C7).

## Deferred

- Arcs for the three later recruits and per-chapter dialogue: written with each chapter (C9 onward).
- Hub gear list and economy: grilled with PLAN C7.
- Art budgets (polygons, textures, close-up faces and hands): set after the first measured scene
  (PLAN C8).
- Numbers (damage, rates, costs): tuned in `data/` by playing.
