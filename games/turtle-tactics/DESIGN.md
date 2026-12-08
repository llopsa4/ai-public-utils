# Turtle Tactics design

## §1 View and play modes

- Use a top-down battlefield view to keep game art practical for Codex and Claude.
- Include standalone tactical skirmishes, a linked campaign with persistent characters, and a hideout with research and upgrades: an abandoned canal boathouse with a dry dock and a workshop loft.

## §2 Deployment and combat

- Each squad can deploy any four available characters. Players can mix turtle ninjas and allies freely.
- All four turtles start with balanced combat kits. The player can choose whether and how to specialize each turtle as the campaign progresses.
- Each turtle starts with one distinct signature ability. Each signature ability costs one action and does not end the turn. After a use, it recharges for one turn before it can be used again.
- Enemy strengths and weaknesses make melee or ranged attacks preferable in different encounters. Squad composition and positioning should give the player ways to respond.
- Every turtle can throw shuriken as a weak ranged attack. It deals less damage and is less accurate than their melee attack, has limited ammunition per mission and ends the turn like any standard attack. Melee stays each turtle's main attack.
- Use XCOM 2–style hit chances. Show the chance before the player commits and roll whether the attack connects.
- A unit starts its turn with two actions. A standard move spends one action, a dash spends both, and a standard attack ends that unit's turn. Abilities may specify exceptions.

### The squad

Four turtle ninjas trained by Sedge, an old river otter. Each is told apart by a painted emblem on the shell in their own colour, which also tints their portrait frame and HUD. They wear no eye-masks. Personalities are first sketches.

| Turtle | Role | Melee weapon | Shell emblem | Personality |
| --- | --- | --- | --- | --- |
| Tide | leader | naginata | teal `#1fa392` crescent | calm and wry |
| Brick | bruiser | tonfa pair | copper `#b86a32` crossed bars | gentle and protective, soft-spoken |
| Cog | tech | war mallet (ōtsuchi) | magenta `#c03a8c` cog | blunt, practical fixer |
| Flip | acrobat | kama pair | gold `#c9a227` wave | quiet and watchful |

### Starting signature abilities

The numbers are first-pass values, to be tuned after the first playtest.

- **Tide · Follow My Lead:** signal one ally within 4 tiles and in Tide's line of sight to move one tile without spending that ally's action.
- **Brick · Break Guard:** use the tonfa to open an adjacent enemy's defense. The next attack against that enemy, by any squad member, gets +20% to hit. The bonus lasts until the end of the squad's next turn.
- **Cog · Spoof the Radio:** draw one unalerted Syndicate patrol anywhere on the map toward a tile within 4 tiles of that patrol with a false check-in.
- **Flip · Slip Past:** vault over an adjacent enemy and land on the open tile beyond them. Normal concealment rules apply.

## §3 Concealment

- Use XCOM 2–style squad concealment for missions that begin as infiltrations. A concealed squad can scout and position before triggering combat.
- Being spotted and the alarm are separate events. A guard who spots the squad breaks concealment and becomes alerted. At the start of that guard's next turn they raise the alarm, unless the squad downs them first. Guards who have not seen the squad stay unalerted until the alarm sounds.
- Show detection risks before movement. Missions can start with the squad exposed when the scenario calls for it.
- **Guard sight (user decision, 2026-12-03):** each guard sees every tile within a radius around them, in all directions, unless walls or cover block the line (the same line a shot uses). There are no facing cones. First-pass radii: blade patrols 2 tiles, lookouts 3 (`src/data/tuning.json`).
- **Spotting on the move:** a turtle passing through any tile an unalerted guard sees is spotted there, and the move stops on that tile. A move cut short costs what was walked. The path preview marks the stop before the player commits.
- **Attacks while concealed:** an attacked guard, hit or missed, is alerted unless downed by that attack, and raises the alarm on their next turn unless downed first. Other guards only notice what they can see. Downing a guard before their turn keeps the takedown quiet.
- **Before the alarm** guards never attack: patrols walk their routes and stop when they spot a turtle; lookouts watch. Raising the alarm spends that guard's turn.

## §4 Downed characters and persistence

- Turtles and allies survive being downed. Recovery can affect availability in subsequent campaign missions.
- The campaign tracks the persistent roster and upgrades between missions.

## §5 First mission

- The first playable mission is to rescue Sedge, the squad's mentor, from a canal pumping station held by the Weir Syndicate.
- The squad enters concealed through a maintenance passage, frees Sedge at her cell and crosses the pump floor to a separate exit. Cover and gaps in patrol routes give the carrier a way through.
- Two kinds of Weir Syndicate enforcers guard the station: human enforcers in charcoal work gear with a red accent. Blade patrols carry machetes; lookouts carry crossbows. Blade patrols threaten nearby units. Ranged lookouts cover open lanes and are vulnerable to a close approach.
- All four turtles form the starting squad for this mission.
- Once freed, Sedge must be carried by a squad member to extraction.
- The mission succeeds when Sedge and all four turtles have extracted.
- The mission fails when no turtle is left standing, since one turtle standing can still bring everyone to extraction. There is no turn limit.
- The carrier can move and dash while carrying Sedge. Attacks, shuriken, gadgets and the carrier's own signature ability are unavailable until they set the body down. Allies' signature abilities can still target the carrier.
- A carrier holds one body at a time: Sedge or a downed turtle. Picking up or setting down costs one action. A carrier can leave a body at extraction and go back for another. If the carrier is downed, the body they were carrying drops on their tile.
- A turtle downed during this mission stays down until the mission ends. A squad member must carry the downed turtle to extraction, under the same limits as carrying Sedge.
- When the alarm goes off, only guards already on the map are alerted. The alarm spawns no reinforcements. Alerted guards move to hold the pump floor and the extraction exit, so a squad that goes loud must fight through them while carrying.
- A careful squad can free and extract Sedge without entering combat. The mission remains playable if the squad is detected.

### First-mission map

First-pass layout, to be tuned after the first playtest.

- **Grid:** 16 × 12 tiles.
- **West:** the maintenance passage entry (4 tiles) opens onto a corridor with cover leading to Sedge's cell, north of centre.
- **Centre:** the pump floor, with open lanes and pumps and pipes for cover.
- **East:** the extraction exit (2 tiles).
- **Guards (6):** two blade patrols of two soldiers each, on looping routes through the corridor and across the pump floor, and two ranged lookouts on raised walkways covering the pump-floor lanes. The corridor pair walks one loop three tiles apart, so the entry starts unseen and the loop has a gap. After the alarm, the corridor pair holds the pump floor's west door and the pump-floor pair holds the exit approach.
- **Shuriken:** 3 per turtle.

## Originality

- Every character, name, look, weapon, place and faction is original to this game. Nothing comes from the Teenage Mutant Ninja Turtles franchise or any other existing one.
- Turtle heroes, ninja skills, shuriken, stealth rescues and hideouts are generic and stay. The franchise's distinctive combination does not come back: its character names, coloured eye-masks per turtle, the katana, sai, bo and nunchaku set, a rat mentor, a sewer lair, a ninja-clan villain, or its catchphrases and personalities (disciplined leader, hot-headed loner, nerdy inventor, party joker).
- Check every new ally, villain, place and art prompt against this list before it is settled.
