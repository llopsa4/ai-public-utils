# Turtle Tactics design

## §1 View and play modes

- Use a top-down battlefield view to keep game art practical for Codex and Claude.
- Include standalone tactical skirmishes, a linked campaign with persistent characters, and a sewer hideout with research and upgrades.

## §2 Deployment and combat

- Each squad can deploy any four available characters. Players can mix turtle ninjas and allies freely.
- All four turtles start with balanced combat kits. The player can choose whether and how to specialize each turtle as the campaign progresses.
- Each turtle starts with one distinct signature ability. Each signature ability costs one action and does not end the turn. After a use, it recharges for one turn before it can be used again.
- Enemy strengths and weaknesses make melee or ranged attacks preferable in different encounters. Squad composition and positioning should give the player ways to respond.
- Every turtle can throw shuriken as a weak ranged attack. It deals less damage and is less accurate than their melee attack, has limited ammunition per mission and ends the turn like any standard attack. Melee stays each turtle's main attack.
- Use XCOM 2–style hit chances. Show the chance before the player commits and roll whether the attack connects.
- A unit starts its turn with two actions. A standard move spends one action, a dash spends both, and a standard attack ends that unit's turn. Abilities may specify exceptions.

### Starting signature abilities

The numbers are first-pass values, to be tuned after the first playtest.

- **Leonardo · Follow My Lead:** signal one ally within 4 tiles and in Leonardo's line of sight to move one tile without spending that ally's action.
- **Raphael · Break Guard:** use his sai to open an adjacent enemy's defense. The next attack against that enemy, by any squad member, gets +20% to hit. The bonus lasts until the end of the squad's next turn.
- **Donatello · Spoof the Radio:** draw one unalerted Foot patrol anywhere on the map toward a tile within 4 tiles of that patrol with a false check-in.
- **Michelangelo · Slip Past:** vault over an adjacent enemy and land on the open tile beyond them. Normal concealment rules apply.

## §3 Concealment

- Use XCOM 2–style squad concealment for missions that begin as infiltrations. A concealed squad can scout and position before triggering combat.
- Being spotted and the alarm are separate events. A guard who spots the squad breaks concealment and becomes alerted. At the start of that guard's next turn they raise the alarm, unless the squad downs them first. Guards who have not seen the squad stay unalerted until the alarm sounds.
- Show detection risks before movement. Missions can start with the squad exposed when the scenario calls for it.

## §4 Downed characters and persistence

- Turtles and allies survive being downed. Recovery can affect availability in subsequent campaign missions.
- The campaign tracks the persistent roster and upgrades between missions.

## §5 First mission

- The first playable mission is to rescue Splinter from a canal pumping station.
- The squad enters concealed through a maintenance passage, frees Splinter at his cell and crosses the pump floor to a separate exit. Cover and gaps in patrol routes give the carrier a way through.
- Two kinds of Foot Clan soldiers guard the station. Blade patrols threaten nearby units. Ranged lookouts cover open lanes and are vulnerable to a close approach.
- All four turtles form the starting squad for this mission.
- Once freed, Splinter must be carried by a squad member to extraction.
- The mission succeeds when Splinter and all four turtles have extracted.
- The mission fails when no turtle is left standing, since one turtle standing can still bring everyone to extraction. There is no turn limit.
- The carrier can move and dash while carrying Splinter. Attacks, shuriken, gadgets and the carrier's own signature ability are unavailable until they set the body down. Allies' signature abilities can still target the carrier.
- A carrier holds one body at a time: Splinter or a downed turtle. Picking up or setting down costs one action. A carrier can leave a body at extraction and go back for another. If the carrier is downed, the body they were carrying drops on their tile.
- A turtle downed during this mission stays down until the mission ends. A squad member must carry the downed turtle to extraction, under the same limits as carrying Splinter.
- When the alarm goes off, only guards already on the map are alerted. The alarm spawns no reinforcements. Alerted guards move to hold the pump floor and the extraction exit, so a squad that goes loud must fight through them while carrying.
- A careful squad can free and extract Splinter without entering combat. The mission remains playable if the squad is detected.

### First-mission map

First-pass layout, to be tuned after the first playtest.

- **Grid:** 16 × 12 tiles.
- **West:** the maintenance passage entry (4 tiles) opens onto a corridor with cover leading to Splinter's cell, north of centre.
- **Centre:** the pump floor, with open lanes and pumps and pipes for cover.
- **East:** the extraction exit (2 tiles).
- **Guards (6):** two blade patrols of two soldiers each, on looping routes through the corridor and across the pump floor, and two ranged lookouts on raised walkways covering the pump-floor lanes.
- **Shuriken:** 3 per turtle.
