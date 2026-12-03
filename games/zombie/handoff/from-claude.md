# Claude handoff (Dead Woods)

Written only by Claude; Codex reads it and never edits it. Procedure:
[WORKFLOW.md](../../WORKFLOW.md#handoff-files).

## Working on
- Z144 (Ctrl to run) done 2026-12-02, uncommitted; no claims held, no art keys. `Survivor.run` (`src/sim/mission.ts`) is the
  order's run flag: `orderMove`, `orderAttack`, `orderTakedown`, `orderOpen`, `orderFinish`, `orderFix`, `orderCook`, `orderTrap`
  and `orderRearm` take a last `run = false`, and the approach code (`approach`, `attack`, `stepWork`, `stepTrapWork`) sets
  `u.running = !!u.run`; Hold and a plain move reset it. New action `run` (`keys.json`, default `CTRL`); `CTRL` is now a
  bindable key (`keyNameOf(17)`, label "Ctrl"), and `ViewInput.runHeld()` polls it. The scenes read it at each click and
  pending order (Intro, Mission, Base); `DoubleClick` and the `dbl` fields are gone (the squad card keeps its own
  double-click). Choices of mine: Lure and the barricade have no walk, so they ignore it; the debug `dw.orders` do not run.
  **The user approved this wording on 2026-12-02:** the Help line "Left-click the ground: walk there. Hold {run} and click: run
  there. Any order can run." (`help.json`) and the Intro hint "...walk there (hold {run} and click to run)." (`intro.json`).
  Typecheck, 675 unit tests (`tests/run.test.ts` is new; the perf benchmark passes only alone) and 6 e2e pass; Chromium (Base 1):
  Ctrl-click ran, a double-click walked. The Keys page has one more row (not checked at 150 % text). Next: Z145.
- Z143 (Cass's voice) done 2026-12-02, uncommitted; no claims held, no art keys. **The user approved every line** (old → new shown first). Changed: Cass's lines in `src/data/story.json` (Intro, Mission 1, rescue, Base 1, hunger, base1Why, base2Leave, m02Meet; the herd warning's last line on all four sides) and her barks, plus the scouts line in `src/data/events.json`. Kept as they were: lines already natural (herd warning 0 and 2, afterGun 1 "You're late. ...Thanks.", afterKnife 2, m01Rescue 14, base1Win 0, afterHold 0). Choice of mine, approved: `afterHold` now ends "And when you say an hour, be back in an hour." Ray, the bios, Help and trait lines untouched; no line count changed. Typecheck and 673 unit tests pass; e2e and Chromium not run. Next: Z144 (Sonnet).
- Z142 (zombies see only ahead) done 2026-12-02, uncommitted; no claims held, no art keys. `zombieSight` gained `angle`
  (60, the user's choice; `enemies.json`, `difficulty.json`, `src/sim/difficulty.ts`); `enemyViewer` (`src/sim/ai.ts`) uses it;
  `huntTownsfolk` (`src/sim/defense.ts`) uses `seesPoint`, so a townsperson behind a zombie is not hunted either;
  `sightPolygon` is deleted and Intro, Mission and Base draw `conePolygon` in the faint grey. A zombie's cone follows its
  facing, which a wandering zombie changes with its route; a zombie standing next to a survivor but looking away does not
  bite until it turns. Five old tests had a zombie facing away from its prey; they now face it (`tests/ai.test.ts` has the new
  cone tests, the Cass-behind-a-zombie case included). **For the user's approval:** the Help line (`help.json`) now reads "Zombies
  see only close by, inside the grey cone in front of each one. They also come to any noise that reaches them." Typecheck,
  673 unit tests and 6 e2e pass; Chromium not run. Next: Z143 (Sonnet, WRITE).
- Z141 (top bar hover) done 2026-12-02, uncommitted; no claims held, no art keys. New `src/data/counters.json` (name and
  line per counter), `counterTip` / `stockDetail` and `Counter.tip` in `src/render/uiview.ts`; `CounterRow`
  (`src/scenes/counters.ts`) keeps each counter's box and shows the `Tooltip` under the pointer (`Tooltip` text is now
  centred); `lootCounters` and the hut's `hutTopBar` set the tips. In the hut a third line gives "18 of 80 · +3 since this
  morning" (morale "70 of 100"). **The user approved this wording on 2026-12-02** (all in `counters.json`): Ammo "Rounds for
  the guns. Each shot uses one."; Food "Eaten at dawn and dusk. The hungry work slower."; Wood "For building, fires at
  night and arrows."; Scrap "For repairs, barricades, traps and buildings."; Medicine "Each one shortens a recovery by a
  day."; Crates "Crates opened out of all in this house."; Zombies "Zombies still standing here."; Squatters "Squatters
  still alive. Put every one down."; Herd "A big herd of zombies is on its way."; Morale "How the camp feels. Low morale
  slows work; at 0 the camp breaks apart."; Day and weather "The day, the time of day, the cold outside and the game
  speed."; Wave night "The next night a big herd comes to the camp." Typecheck, 671 of 672 unit tests (perf benchmark
  passes alone) and Chromium (hut at 100 %, Base 1 at 150 %) pass; Mission 1 and the e2e specs not run. Seen: the
  tooltip stays up if a modal pauses the scene while the pointer is over a counter (not fixed).
- Z140 (cooldown sweep) done 2026-12-02, uncommitted; no claims held, no art keys (the wedge is code-drawn, 62 % dark
  grey). `discharge` (`src/sim/combat.ts`) stores `cooldownMax`; `recoverFraction` and `BarButton.recover`
  (`src/sim/abilities.ts`) give the share of the wait left; `ActionBar.drawSweeps` draws `sweepPolygon`
  (`src/render/sweep.ts`, pure, `tests/sweep.test.ts`). Choice of mine for the user to judge: a survivor has one
  weapon wait, so **all** their weapon buttons sweep together after any shot or swing (they truly cannot use another
  weapon until it ends). Lure has no cooldown now, so nothing else uses it yet; Bond keeps its "used" look. Chromium
  (Base 1, Eli: a pistol shot, then a stick swing) shows the wedge shrinking; typecheck, unit tests (perf
  benchmark only alone) and 6 e2e pass. Next: Z141 (Sonnet, WRITE).
- Z139 (lure without cooldown) done 2026-12-02, uncommitted; no claims held, no art keys. `lureCd` and the
  `cooldown` in `characters.json` are gone; `useLure` (`src/sim/abilities.ts`) sets `MissionState.lure` and first sends
  zombies still walking to the last lure back to wandering, so only the new noise pulls (those inside its radius).
  Changed text for the user: the **approved** Help line now ends "A new lure cancels the last." (was "Ready again after
  10 s."); the selection line always says "lure ready"; the "Lure ready in n s" toast is gone. Typecheck, 666 unit tests
  and 6 e2e pass; no Chromium check. Next: Z140.
- Z138 (Ray's longer bow) done 2026-12-02, uncommitted; no claims held, no art keys. `weapon(id, kind?)` in
  `src/sim/combat.ts` takes a survivor's own `bowRange` (`hunter` 10, `archer` 8 in `characters.json`; the shared bow
  entry stays 8); used by `attack`, `hold` (`mission.ts`) and the Finish arrow (`abilities.ts`). Ray's vision is 9 (June 7),
  so his Hold shoots at 9. Stand-in wording for the user's approval (`traitLine`, `src/sim/traits.ts`): "Ray is a Tracker:
  enemies within 6 tiles of him always show, even behind walls. His bow reaches 10 tiles." Not done: Help has no bow-range
  line; the guards' range is unchanged. Typecheck and 665 unit tests pass; e2e and Chromium not run. Next: Z139 (Sonnet).
- Playtest grill done 2026-12-02, docs only, uncommitted; no claims held, no art keys yet. DESIGN §29 records the
  user's 18 decisions (sight cone only, zombie HP 50, Ctrl-run, no Free fire, group Melee / Ranged bar, cooldown sweep,
  lure without cooldown, Eli's Stick, Ray bow 10, Covering fire, top-bar hover, show usable things, minimap, doors,
  Base 1 prep chain, Cass's voice); `DESIGN-characters.md` has the Cass and Ray voice rule. PLAN rows Z135–Z151.
  **Codex:** A26 (stick, group icons, interact icon, minimap frame) opens after K7; nothing to take yet.
- W1 (winter ground and snow) done 2026-12-01, uncommitted; no claims held. From the dawn of day 23
  (`firstSnowDay` in `src/data/clock.json`, `snowLies` in `src/sim/clock.ts`) the hut re-bakes its ground with
  `snowKey` (`src/render/terrain.ts`): `ground_moss` → `ground_snow`, `ground_path` → `ground_path_snow`, the six
  dirt and leaf patches → `patch_snow_a/b/c` (same sizes as `patch_*_a/b/c`, so a drift lies where the patch fitted).
  Water, floors, scatter, trees, walls and buildings keep their keys; the border ground goes white too. Five new
  `placeholder` keys in the manifest (code stand-ins). The brief is *A25 winter ground (brief, awaiting the user)*
  under *Requests for Codex*. Choices of mine for the user to judge: (1) snow lies all at once from dawn, no snowfall
  particles yet (DESIGN §20 says snowfall is code; not built); (2) the scatter (tufts, ferns, mushrooms) stays on top
  of the snow; (3) a retry from a morning before day 23 brings the moss back. Typecheck, 662 unit tests and a Chromium
  check (day 22 moss, day 23 snow, back to moss) pass.
- H21 (townsfolk figure sheet) done 2026-12-01, uncommitted; no claims held. Manifest figure keys `townsfolk` and
  `townsfolk_cloth` (`layer: "cloth"`) share the 2× atlas group `townsfolk`; 60 grey stand-ins are installed
  (`npm run art:standins`; the cloth ones are a light band over the trunk). Frames per facing: `idle` 1, `walk` 4, `run` 4
  (fleeing), `work` 2, `death` 4 (on the sheet; the game does not play it yet). The cloth layer is drawn over the figure
  in the same cell and frame and tinted per person, so it must be light greys only; skin, hair and boots live in `townsfolk`
  and are never tinted. **A24 can start** once the user opens it (PLAN A24; STYLE *Atlas contract* has the two rows).
- K6 (hut art brief) done 2026-12-01, uncommitted; no claims held. The brief is *A23 batch 1 is open* under
  *Requests for Codex*: the 16 building keys and `ground_water`, first sample `bld_tent`. New stand-in key
  `bld_gate_shut` (manifest), drawn by `src/scenes/hutBuild.ts` while a gate is shut. The townsfolk figure and the
  winter look are split off: the figure needs a code unit first (H21; today it is one tinted capsule, and a tint over
  full-colour art would tint the skin too), and winter waits on W1. The user approved the A23 brief and the H21
  contract and set the first snow on day 23 (DESIGN §28 *Winter*), all 2026-12-01.
- H20 (raider scouts' raid) done 2026-12-01, uncommitted; no claims held, no art keys (raiders use the existing raider
  figure). New `src/sim/raid.ts`, `src/data/raid.json`, `tests/raid.test.ts` (10); `Defense.raid` / `raids` (saved; old
  saves load with none), AI field `aim` (a raider makes for a spot, not the nearest survivor), Base events
  `raidArrives` / `raidOver`, `UnitSprite.destroy` (a raider who leaves the map loses its sprite). The approved lines
  are unchanged; only two choices' effects changed: *Chase them off* no longer costs 3 ammo, it puts 2 scouts in play;
  *Drive them off* no longer costs 6 ammo with a food risk, it plays the raid live. Choices of mine for the user to
  judge: (1) a raid is 5 raiders on Normal, scaled like a wave (×0.7 / ×1.3: Easy 4, Hard 7), from a
  random edge, making for the nearest finished storehouse, else Ray's hut; (2) a raider at the stores for 4 s takes up
  to 6 food, 6 wood, 3 scrap, 3 ammo (no medicine) and walks back out; one killed on the way drops it all back; one
  who reaches the edge is gone with it (no body); (3) raiders shoot the named in gun range and zombies, never chase,
  never shoot townsfolk; townsfolk run from them as from zombies; guards shoot them with the pooled arrows; walls kept
  shut on them are broken through as in Base 2; (4) scouts stand 6 tiles beyond the camp's edge on a random side and
  shoot the named in range; hurt one and both run off the map (no raid follows); left alone 2 minutes they slip away
  and the raid comes 2 days later; (5) a raider killed by a zombie rises 30 s later, as in Mission 2. Stand-in wording
  for the user's approval (`raidLine`, `raidNote` in `src/sim/raid.ts`): "Raiders from the {side}! They are going for
  the stores.", "Raiders in the camp: {n} left. Guard the stores.", "The raiders got away with {list}." / "The
  raiders are beaten. The stores are safe.", "The scouts wait at the {side} edge of the camp.", "Chase off the scouts
  at the {side} edge of the camp.", "The scouts are running off.", "The scouts ran off.", "The scouts slipped away.
  They may come back with friends." Help has no raid entry yet. Next: the T7 playtest (user).
- H19 (first ten events) written 2026-12-01, uncommitted; no claims held, no art keys. **The user approved
  every line** in `src/data/events.json` (2026-12-01). Choices of mine, accepted with them: all numbers; the sample events are
  gone (a hut save from H18 testing that met one no longer loads); new hidden effect `roamers` (`addRoamer`,
  `src/sim/defense.ts`) for Deer in the ford; *Trader at dusk* is titled "A trader with a handcart" (events come at
  any daylight time); events do not check buildings, so with no woodcutter, garden or workshop the `slow` choices cost
  nothing; *Quarrel*'s second choice is a bunk (no tent is built); `sick` and `leave` pick any townsperson, not the one
  in the story; Chase them off and `raider_raid` are cost-only stand-ins until H20. Next: H20 (Opus).
- H18 (event engine) done 2026-12-01, uncommitted; no claims held, no art keys. New `src/data/events.json` (the schema
  is in its notes), `src/sim/events.ts`, `src/scenes/Incident.ts` (registered in `main.ts` after Dialogue),
  `tests/events.test.ts` (8); `HutState.incidents` (saved; old saves get a fresh one), `Builder.incidents` (production
  slows), Base event `incident`, sickness cause `event`. Choices of mine for the user to judge: the event comes between
  1:00 and 5:30 after dawn; one a day, a due follow-up taking the day's place (a random one waits); with the pool spent
  no event comes; the sim itself stands still while an event is open (also under `dw.step`); no way out of the panel
  without choosing; a choice the stores cannot pay is greyed and refused; gains stop at the storage caps; `leave` takes
  the last to arrive. Effects H19 can use: resources, arrows, morale, newcomers (hidden `biteChance`), sick, leave,
  `slow` (a building type's work for some days, unlisted), hidden `risks` with a note shown after, `followUp`. "A
  woodcutter rests", "a watcher" and "June leaves the workshop a day" can be `slow` on that building type; a named
  survivor leaving a post would need a new effect. The two sample events are stand-ins for the engine only; H19
  replaces them. A run that jumps past an event's time on a new day opens it at once (only debug jumps do that).
  Next: H19 (Sonnet, WRITE).
- H17 (Laws panel and the 10 laws) done 2026-12-01, uncommitted; no claims held, no art keys. New `src/data/laws.json`,
  `src/sim/laws.ts` (signing, pairs, the queries the sim asks), `src/sim/lawDays.ts` (dawn and dusk effects),
  `tests/laws.test.ts` (15); `HutState.laws` (`signed`, `graves`, saved; old saves load with none), `Townsperson.waitUntil`
  (Bite check), `Builder.laws`, events `newcomer` and `risen`. A **Laws** button left of People opens a two-column
  panel with a Sign button on each law that can be signed now. The guide's fifth step asks for a first law (day 16:
  "from tomorrow"). Choices of mine for the user to judge: (1) **the hidden Bitten dead rise by default**: a
  townsperson with an unfound bite who dies (killed, or of sickness) rises as a zombie where they fell when night next
  falls; Burn the dead stops it, Burial ground keeps it. Read literally, §28 gives Burial the rising as its cost, but
  then Burn the dead would only cost morale, so I made rising the default. (2) Long shifts: the camp had no overwork
  sickness, so each working townsperson has a 4 % chance a dawn to fall sick from overwork, only under that law.
  (3) Curfew: the walk home starts 1 h (25 s) early; from dusk to dawn no zombie bites a non-guard townsperson outside
  the buildable area. (4) Triage changes only the infirmary: a named survivor's wound needs a dawn less while one is
  staffed, the sick in bed a dawn more. (5) Burn the dead and Burial ground change every death's cost, including a
  turned Bitten. (6) Armed watch: the extra food is taken at dawn, one per guard. (7) Open gate: a newcomer at the
  dawns 2, 4, 6… days after signing. (8) Fireside stories: up to 2 lit pits count, as for the dawn lift. (9) A missed
  signing day is not lost: the next law can be signed any day from 3 days after the last. Stand-in wording for the
  user's approval: every law's panel text, the panel status lines, the guide's law line, alt and Help, and the toasts
  "A newcomer came through the open gate." and "A Bitten body has risen in the camp!". Fireside stories' text still
  needs its careful pass for the Dakota characters. Scavenger's share is stored and does nothing until missions.
  Next: H18 (Opus).
- H16 (Bitten and newcomers) done 2026-12-01, uncommitted; no claims held, no art keys (a turned townsperson is the
  usual zombie). New `src/sim/bitten.ts`, `src/data/bitten.json`, `tests/bitten.test.ts`; `Townsperson.bitten`
  (`newTownsperson` in `src/sim/town.ts` builds every townsperson), `CareReport.turned`, event kind `turned`.
  Choices of mine for the user to judge: 30 % of survived bites leave a bite (one roll a bite; a killing bite none);
  the turn comes a full day (10 min at 1x) after the bite, where they stand, indoors too, and costs morale as a death;
  the infirmary finds a bite only in someone it gives a bed (so only the sick in a staffed infirmary); a found bite
  never turns and the person stays, shown as "bite found" in the People panel (hidden bites never show). Newcomers
  arrive idle at Ray's hut and take a free housing bed like anyone else. Stand-in wording: the toast "Someone hid a
  bite. They have turned inside the camp!" and the note "1 Bitten person turned". Old hut saves load with no bites.
  Typecheck and 619 unit tests pass (no e2e in the row). Next: H17 (Opus).
- H15 (play to night 23) done 2026-12-01, uncommitted: `lastNight` in `clock.json`, a `hutEnd` event on the dawn
  after night 23 moves to the Menu with the `ToBeContinued` card (stand-in line). Typecheck, 611 tests and 6 e2e pass.
- Hut Milestone 2 grilled 2026-12-01, docs only (DESIGN §28 *Laws*, *Events*, *Build order*; PLAN H15–H20, T7). No
  claims, no art keys. Bitten chance from a bite (H16) and the event panel's look are left to Claude's choice for the
  user to judge. Next: H15 (Haiku).
- H13 (guided days 16-17) done 2026-11-30, uncommitted; no claims held, no new art keys (the tent site is a code-drawn
  outline). New `src/sim/guide.ts`, `src/data/guide.json`, `tests/guide.test.ts`; `HutState.guide` (saved);
  `CounterRow.bottom` keeps the objective under a wrapped top bar at 150 %. The user approved the objective and Help lines (2026-11-30).
  Choices of mine: the builders step needs 2; a met step never comes back; after day 17 only the goal line; the tent
  site is a marker at (64, 69), not a pre-placed site, and a tent clicked on it snaps to it. Day 17's first law and
  map board are not built, so the chain has no step for them. Hut Help: Base lines that were wrong here (re-arm,
  1 scrap a barricade, Fix, any death loses) no longer show. Meal and dawn notes, the Save and quit question and the
  loss keys are still unapproved stand-ins. Typecheck, 607 tests, 5 e2e and Chromium pass. Next: T6 playtest (user).
- H12 (dawn saves and difficulty) done 2026-11-30, uncommitted; no claims held, no art keys. `restoreHut`
  (`src/sim/hut.ts`), `Campaign.resume` beside `checkpoint` (the hut's latest dawn), hut multipliers under `hut` in
  `src/data/difficulty.json`, new `tests/hutSave.test.ts` and a fifth e2e in `tests/e2e/story.spec.ts`. Choices of mine
  for the user to judge: food per person x0.8 / x1.2, wood per home x0.7 / x1.3 (rounded, at least 1; fire pits
  unchanged), morale losses only x0.7 / x1.3 (fractions carried over), wound recovery one dawn less / more; roamers and
  production are the same; a wave's size is taken when it arrives. Pause > Restart in the hut reloads this morning (not
  day 16); R on the loss screen restarts from day 16. A resumed camp skips the 'day 16' card. Stand-in wording: the
  Save and quit question and the loss keys. Zombie sight still follows the level, as before (DESIGN §28 does not
  list it). Typecheck, 602 tests and 5 e2e (one at a time) pass. Next: H13 (Sonnet).
- H11 (roamers, guards and night 19) done 2026-11-30, uncommitted; no claims held, no new art keys (guard arrows are a
  code-drawn streak). New `src/sim/defense.ts`, `src/data/defense.json`, `tests/defense.test.ts`. Choices of mine for
  the user to judge (all in `defense.json` and `buildings.json`): roamers from 2:00 on day 16, one every 75 s while
  fewer than 2 + 1 a day are about (8 at most), each walking in from a random edge to near the camp's edge; night 19
  brings 30 (23: 40, 27: 50, 30: 70) from one random edge, told at dusk, 45 s earlier with a well watchtower worker and
  45 s more with Cass leading a watchtower, entering 20 s after nightfall over 40 s; guards are a camp-wide Guards
  count (bottom row, beside Builders) standing just inside the walls on the herd's side (a ring inside the area with
  no walls) plus watchtower workers (+3 range); range 7, 60 % hit (+20 % with Cass leading a watchtower), 30 damage
  (two hits a zombie), one arrow every 2 s; out of arrows they strike an adjacent zombie (10, every 1.5 s) wherever
  they stand, not only at gates; 75 % of the arrows shot since the last dawn come back at dawn. Guards never flee and
  stay out through a wave night; other townsfolk are safe indoors (home or shelter), and zombies see and bite only
  those outdoors (40 HP, healed each dawn; -1 morale a bite survived, -10 a death). Walls are now low palisades:
  `COVER` (block walking, not sight) plus a Base barricade (wall 100 hp, scrap wall 250, gate 150), so the herd
  chews them; a chewed one becomes a site the builders repair at no cost (cancelling it gives nothing back); a gate is
  open by day and shuts from dusk to dawn once nobody stands in it. The named at 0 HP lie where they fell until dawn,
  then are carried to the infirmary or Ray's hut: up after 2 dawns with a staffed infirmary, 4 without, a day less with
  a medicine (used at once), with half their HP. The herd still marches on the nearest named survivor (Base rule), not
  on the townsfolk or buildings. Seen in the Chromium run with nobody given orders: a 25-tile wall line was walked
  round, all five named went down and three of four townsfolk died; 20 zombies were still in camp at dawn and stay
  (the wave is never "beaten" after its night). Not done: difficulty scaling (H12), bites that turn (Milestone 2),
  raiders on wave nights (later nights), a wave-night objective line (H13). Typecheck, 594 tests, 4 e2e (one at a
  time) and the night-19 Chromium run (no console errors) pass. Next: H12 (Sonnet).
- H14 (herd against a long wall) done 2026-11-30, uncommitted; no claims held, no art keys. `approachBlocker` is now
  `approachPlanner` (`src/sim/base.ts`): one flood per connected area and one choice per survivor in it, shared by all
  shut-out zombies in the pass, remade when a blocker breaks. A full barricade ring did stall the herd in Base 1 (the
  new test in `tests/base.test.ts` failed before the fix). The walled-wave benchmark is no longer `todo`: 55 of 60 at
  the wall, mean 10.7 → 0.8 ms, p95 35 → 2.4 ms. Not changed: raiders (`breakIn`, `stepAssault`) still flood once
  each on re-plan ticks, not measured on the 128 map. Typecheck, 583 tests and 4 e2e pass; no eyes-on Chromium check.
  Next: H11 (Opus).
- H10 (leads and People panel) done 2026-11-30, uncommitted; no claims held, no new art keys. New `src/sim/leads.ts`,
  `src/data/leads.json`, `src/sim/people.ts`, `tests/leads.test.ts`. Choices of mine for the user to judge: Ray's
  lodge works at 1.5×; June's workshop makes 6 arrows a wood (not 4); Theo's builders work 1.25× and pay 0.8× (rounded
  up, so a 2-wood wall stays 2); "away" means outside the buildable area (plus 3 tiles), so a direct order inside camp
  keeps the bonus; "wounded" means down at 0 HP (H11 brings the state); assigning a lead walks them to the post once;
  Cass can lead a watchtower now but the effect comes with H11; the People list counts townsfolk by job and health
  instead of one row each. Buildings now store `paid`, so a cancel or demolish never returns more than was paid. Not
  done: Eli's lead (map board), a medic (open roster), no save of leads (the hut restarts on day 16). Seen, not fixed
  (from H7): at 150 % text the action bar covers the builders row while a survivor is selected, and the "Hunting lodge"
  stand-in label is partly hidden behind Ray's hut wall. Typecheck, 582 tests (581 pass, 1 todo H14), 4 e2e (one at a
  time) and Chromium pass. Next: H14 (Sonnet), then H11 (Opus).
- H9 (morale, cold and sickness) done 2026-11-30, uncommitted; no claims held, no new art keys. New `src/sim/morale.ts`,
  `src/data/morale.json`, `tests/morale.test.ts`; infirmary `beds` in `buildings.json`. Choices of mine for the user to
  judge (all in `morale.json`): morale 0-100 from 70; +1 a meal when everyone ate, +1 more with any cooked meal, -1 per
  hungry person a meal; at dawn -1 per cold sleeper (named too), +1 per lit fire pit (two at most), -1 per sick
  person; -10 a death, -3 someone leaving. Below 30 everyone works at 75 % (times hunger's half); below 20 the last
  well townsperson to arrive leaves each night (seen at dawn). Four missed meals in a row (two days) make a
  townsperson sick; after a cold night half the cold townsfolk (rounded up, the longest cold first) fall sick. A
  staffed infirmary has 4 beds: well after 2 dawns in bed, 1 with a medicine (used at once if there is one); with no
  bed a sick townsperson dies at the 3rd dawn. The sick keep their post but do not work and are not given new posts;
  they rest at the bed's spot round the infirmary (it is solid) or at home; drawn at 55 % alpha as a stand-in. The top
  bar reads "Morale 61 (+1) · 2 sick" (trend from after the dawn night, before breakfast); the meal note adds "2 fell
  sick · morale -10"; the loss banner "Morale reached 0: the camp broke apart." Day 16 with no wood: everyone cold,
  two sick, morale 70 to 61 by breakfast. Not done: sickness for the named (they feel hunger and cold in morale only),
  overwork (laws), bites (Milestone 2), the People panel listing the sick (H10), no save of morale or the sick (the hut
  still restarts on day 16). Typecheck, 576 tests (575 pass, 1 todo H14), 4 e2e (one at a time) and Chromium pass.
  Next: H10 (Sonnet).
- H8 (production and food) done 2026-11-30, uncommitted; no claims held, no new art keys. New `src/sim/produce.ts`,
  `src/sim/upkeep.ts`, `src/data/upkeep.json`, `tests/produce.test.ts`; rates added to `buildings.json`. Choices of
  mine for the user to judge: every rate (per worker: lodge 1 food / 80 s, garden 1 food / 120 s, woodcutter 1 wood /
  60 s and a tree per 3 wood, workshop 1 wood → 4 arrows / 90 s; about 8 food or 11 wood a day for two workers), the
  area growing 0.25 tiles a tree up to radius 40 and felling the tree nearest the camp's middle (not near the
  woodcutters), 1 food a meal (0.6 cooked, a cook serves 8), townsfolk eating before the named when short, hungry
  work at half speed, 2 wood a home a night plus 1 for every 4 °C below zero (Ray's hut first, then homes, then fire
  pits), storehouse caps +40 / 60 / 30 / 30 / 5, arrows kept apart from ammo (`state.arrows`, not on the top bar),
  a full store pausing the work, and the note after each meal ("Supper: 9 fed, 9 food · 2 wood for the night",
  stand-in wording until H13). Day 16 as is: 9 eat 18 food a day against 20 + carried, so a lodge or garden is
  needed early. Not done: hunger and cold do nothing to morale or health yet (H9; `missed` and `cold` are kept),
  woodcutters stand at their camp rather than walking to the trees, the panels' "about n a day" ignores hunger,
  no save of the camp. Typecheck, 565 tests (564 pass, 1 todo H14), 4 e2e (one at a time) and Chromium pass.
  Next: H9 (Opus).
- H7 (build menu and builders) done 2026-11-30, uncommitted; no claims held. New `src/data/buildings.json`,
  `src/sim/build.ts`, `src/scenes/hutBuild.ts`, `src/scenes/BuildMenu.ts`, `tests/build.test.ts`. Choices of mine for
  the user to judge: every cost, build time, worker count and footprint in `buildings.json` (square footprints 1-3;
  the cabin is 2 x 2 so an upgrade keeps the tent's footprint), the buildable area (radius 17 round the clearing's
  middle, Ray's hut excluded), a demolish refund of half, builders all on the oldest site, the panel on the right
  middle, and that day 16's townsfolk now start idle (H6's fixed jobs are gone: the player gives posts). Not done:
  the lead slot (H10), output (H8), named survivors helping to build, gates letting townsfolk through but not zombies
  and walls being chewed (H11 / H14), the wall fade for buildings, a 150 % text check of the menu, and a save of the
  camp (the hut still restarts on day 16). For Codex later (K6/A23): 14 stand-in keys `bld_<type>` (env, 2x, cube
  stand-ins sized to the footprint: 256 / 384 px wide for 2 / 3 tiles, anchor on the footprint's centre); sites draw
  the same key at 45 % alpha. Typecheck, 557 tests (556 pass, 1 todo H14), 4 e2e (one at a time) and Chromium pass.
  Next: H8 (Opus).
- H6 (townsfolk walkers) done 2026-11-29, uncommitted; no claims held. New `src/sim/town.ts` + `src/data/town.json`
  (`state.town` on the hut), `src/render/townsfolk.ts`, and `townsfolk` + `shelters` in `hut.json` (the map is
  unchanged). Day 16: four townsfolk with homes inside Ray's hut; out to work from the day's start, home from the first
  tick of dusk, each up to 12 s late by id; one who sees a living zombie within 8 tiles runs (4.5 tiles/s) to a free
  shelter tile in the hut and waits until none has been within 12 tiles for 10 s. Choices of mine for the user to judge:
  the stand-in jobs before H7's buildings (deadwood by the north treeline, water at the ford, snares on the logging
  track, the yard fire; they only stand there), the speeds and radii, and the six cloth tints. Not done: zombies do not
  hunt townsfolk (H11), clicking a townsperson does nothing, townsfolk are not in the save (the hut restarts on day
  16). For Codex later (K6/A23): one stand-in figure key, `townsfolk` (22 × 46 capsule, anchor 0.5 / 0.92, drawn
  with a tint per person; the final wants an animated figure sheet, idle and walk at least, made to take tints).
  Typecheck, 546 tests (545 pass, 1 todo H14), 4 e2e (smoke passed on a rerun alone) and Chromium (morning at work,
  dusk at home) pass. Next: H7 (Opus).
- H5 (resources and top bar) done 2026-11-29, uncommitted; no claims held (released). New `src/sim/stock.ts` (food,
  wood, scrap, ammo, medicine; caps; trend since the last dawn), a top bar at the hut that wraps at large text, and the
  next-wave countdown (nights 19, 23, 27, 30 in `clock.json`). Day 16: carried scrap and ammo, plus the carried food on
  top of 20 food, 30 wood, 1 medicine. Choices of mine for the user to judge: caps 80 / 100 / 60 / 60 / 10 (food, wood,
  scrap, ammo, medicine; a carry above a cap is kept), morale shows a fixed 70 until H9, the trend is "since this
  morning" and hidden at zero, the bar's wording. For Codex later (K6/A23): two stand-in UI keys, `icon_hud_wood` and
  `icon_hud_medicine` (48 × 48, `icon_hud`); only the UI atlas changed. Typecheck, 538 tests (537 pass, 1 todo H14),
  4 e2e and Chromium at 100 / 150 % pass. Next: H6 (Opus).
- H4 (day clock) done 2026-11-29, uncommitted; no claims held, no art keys. New `src/sim/clock.ts` and
  `src/data/clock.json`: days 16–30 from the sim tick, dusk at 4200 and dawn at 6000 ticks of each day, light fades
  (60 s before night, 40 s before morning) drawn with the §20 dusk overlay, temperature per day and night. The hut
  objective line is a stand-in clock ("Ray's hut, day 16 · Night · 1 °C · 1×"); H5's top bar replaces it. Choices of
  mine for the user to judge: speed keys 4 / 5 / 6 (new rebindable actions; a speed key does not unpause), °C and
  the temperature numbers (8 / 1 on day 16 down to −4 / −14 on day 30). Not done: sleet and snow (not in this row);
  no Help line for the speed keys (H13, needs approval). Typecheck, 531 tests (530 pass, 1 todo), 4 e2e and
  Chromium (10 / 20 / 30 ticks a second, pause, dusk, night, day 17, Keys page) pass. Next: H5 (Sonnet).
- H3 (hut stage and map) done 2026-11-29, uncommitted; no claims held. One new stand-in key for Codex later (K6/A23):
  `ground_water` (env, 2x, 128 × 64 diamond, the creek). The map is made by `node scripts/hut-map.mjs` into
  `src/data/hut.json` (128 × 128; Ray's hut reuses the cabin walls and furniture). New `WATER` tile (`w`): blocks
  walking, not sight. The hut runs in the Base scene as a third kind (`HUT`): calm, no food, no checkpoint (dawn saves
  are H12); its objective line "Ray's hut, day 16" and the card "Ray's hut — day 16" are stand-ins until H13. Help
  for the hut reuses the Base 2 entries minus raiders, Finish, window fixing and the Base 2 goal (no new wording).
  Save is v3: v2 saves, the `done` stage and the end page are no longer read; Base 2's win saves `hut` with the scrap
  and ammo left (food carried as is; H5 sets the day-16 stock). Ground baked in ≤ 1024 px pieces for every scene;
  Base 1 screenshot shows no seams. Typecheck, 524 tests (+1 todo) and 4 e2e pass (the old "Base 1 held" e2e went).
- H2 (performance check, 128 × 128) done 2026-11-29, uncommitted; no claims held, no art keys, no game code changed. New
  `tests/perfHut.test.ts` (synthetic hut map; walkers are plain route followers, zombies use the real Base tick). Run
  alone, per tick: ordinary day 0.2 ms, open wave 0.2 ms, 60 chasing 2.6 ms (p95 14 ms of a 16 ms budget); 40 dawn
  routes 7 ms. Walled wave: 8.6 ms mean, p95 22 ms, and 0 of 60 reach the wall: `approachBlocker` tries only the 8
  blocker-side tiles nearest the survivor, all inside a long wall. Row H14 (marked `todo` in the test); whether a full
  barricade ring does this in Base 1 is unchecked (a sealed Base 1 house is chewed normally). Chromium (Intel UHD 620):
  100 figures and 5,000 tree sprites hold 120 Hz; the probe had no sim tick, HUD, fog or cones, and was removed after.
  Townsfolk as zombie prey is not measured (H6). H3 gained a note: bake the 128 ground in pieces. Typecheck, 520 tests
  (519 pass, 1 todo); e2e not rerun.
- Z122 (Y and N in the docs) closed 2026-11-29, no edit: DESIGN §19 already says what `keys.json` holds (Esc, Enter, R, arrows reserved; N is Finish; Y and N only answer the pause question). No code, no commit.
- H1 (day on the prologue cards) done 2026-11-29, uncommitted: `src/data/story.json` cards now read day 12 (Intro, Mission, Base), day 13 (Mission2), days 13–14 (Base2); the journey (day 15) has no card in the build yet, so it is a follow-up. Typecheck, 515 tests and all 5 e2e pass; no eyes-on Chromium check of the Intro card yet. Lowercase "day" kept to match the other cards.
- Z114 (tidy the base screen) done 2026-11-29, uncommitted; no claims held, no art keys. New `src/scenes/baseKind.ts`:
  a `BaseKind` per base (`BASE1`, `BASE2`) holding the map, walls, estate dressing, Finish, weather, hearth, texts
  (objective, edge label, fail banner, quit note, resume toast) and hooks (step, hints, progress, win save, restart
  data); `BaseData` moved there (re-exported from `Base.ts`). `Base.ts` keeps only the start, checkpoint and
  story-event flow branching on Base 2, since those genuinely differ. Nothing behaves differently. New
  `tests/baseKind.test.ts`. Typecheck, 515 unit tests and all 5 e2e pass. Next: the user's T5 playtest, then H1 (Haiku).
- Hut grill done 2026-11-29: DESIGN §28 and PLAN rows H1–H13. For Codex later: K6 (Claude's brief) opens A23, the hut
  art (buildings, the shared townsfolk figure with tints, winter ground and snow). Nothing to take yet.
- Z100 (flow and save) done 2026-11-27, uncommitted; no claims held, no art keys. Code: `src/sim/campaign.ts` (stages
  `mission2`, `base2`, `end`; `toMission2`, `toBase2`, `toEnd`, `replayBase2`; `SCENES` now `{ key, data, card }`; an old
  `done` save reads as `mission2`), `src/sim/bios.ts`, `src/scenes/Menu.ts` (end page, `MenuData`, preview buttons gone),
  `Mission.ts` (Mission 2 win → Base 2), `Base.ts` (wave checkpoint saved, `BaseData.restart`, Base 1 win → `base1Why` →
  Mission 2, Base 2 win → `Hut` card → end page), `story.json` (titles `mission2`, `base2`, `end`; card `Hut`),
  `tests/e2e/story.spec.ts`. Choices of mine for the user to judge: the new titles and the hut card text ("Ray's hut",
  no day); the win is saved at once, so quitting during `base1Why` skips that talk; each scene still adds the
  difficulty's ammo bonus on top of what is carried, as before; Base 2's Pause → Quit note now reads "Continue resumes
  before wave N." Typecheck, 512 unit tests and all 5 e2e pass; the end page and hut card were checked only by e2e,
  not by eye. Next: the user's T3 playtest.
- Z133 (Intro rescue shot, audit 6) done 2026-11-27, uncommitted; no claims held, no art keys. While the rescue zombie
  walks up there is no step line and Eli's attack on it is refused (silently); both come with the freeze. The gun step's
  zombie now has 25 HP (`zombie.hp` in `intro.json`). **Audit 6 was partly wrong:** a frozen shot did not kill; the 60 HP
  zombie took all three rounds and `ammoAfter` then reset the counter to 2. Now one round, 3 → 2. Typecheck, 509 unit
  tests, both e2e specs and Chromium (real clicks, ticks driven by `dw.step`) pass; not yet seen by the user. Claude ran
  it on Sonnet although the row says Opus. Open for the user: the 25 HP choice, and whether a refused early click should
  show a line. Next: Z100 (Opus).
  **Pending:** the Z133 row in `PLAN.md` still lacks its status (Codex holds that file for A22); add it once released.
- Z134 (raiders drawn apart) done 2026-11-27, uncommitted; no claims held, no art keys. New pure `src/render/spread.ts`;
  `Base.ts` draws and picks living raiders at the spread places (figure, shadow, cue, health bar, enemy highlight and
  also Ray's Tracker ring, so it stays under its figure); sim, cones and effects unchanged. Typecheck, 507 unit tests,
  both e2e specs and Chromium (Base 2: a real wave piled, then 4 and 10 on one tile, every one attacked by a real click
  on its figure) pass; not yet seen by the user. Next: Z133 (Opus).
- Z132 (Base 1 win talk, audit 12) done 2026-11-27, uncommitted; no claims held, no art keys. The user approved 9 lines in `base1Win` (Ray and June speak, no eating); the line count in `tests/dialogue.test.ts` is 105. Typecheck and 501 tests pass; e2e not rerun, not checked in Chromium. Cass's approved bio `done` entry still says "Eat, sleep" (unchanged, user to decide). Next: Z134 (Sonnet).
- Z131 (Mission 2 squatter counter, audit 4) done 2026-11-27, uncommitted; no claims held. The Mission 2 HUD shows the
  living squatters. New art key `icon_hud_squatter` (48 × 48, group `icon_hud`) with a grey stand-in; DESIGN §19 names
  it. **Codex: A22 is open** (that icon, user approves it in-game). I ran `art:standins`, which rebuilt the atlases;
  only the UI atlas gained the new cell. Typecheck, both e2e specs and Chromium (Mission 2: 12, then 10 after two
  squatters downed through the debug hook) pass. Unit tests: 500 of 501, one wall-clock perf benchmark over in the
  full run; all 4 perf tests pass alone. Next: Z132 (Sonnet).
- Z130 (select keys for every survivor, audit 7) done 2026-11-27, uncommitted; no claims held, no art keys. New actions
  `select3`–`select5` on F3, F4 and **F6** (user: not F5, the reload key), by roster order. Help's Controls line is
  now one per roster size (two, four, five keys). Keys page rows are tighter so 28 actions fit above the buttons. The
  squad card's key label got a light colour and dark outline (it was unreadable on the portrait). A player who had
  already bound another action to F3, F4 or F6 gets all key bindings reset to default. Typecheck, 501 unit tests,
  both e2e specs (run before the label colour change) and Chromium in Base 1 and Base 2 pass. Next: Z131 (Sonnet).
- Z129 (Mission 2 Debrief cache, audit 5) done 2026-11-27, uncommitted; no claims held, no art keys. `missionResult`
  adds a "Bunker cache" row ("+12 ammo, +12 scrap", read from `m02.cache`) after "Squatters down"; `Debrief.ts` and
  `Mission.ts` are unchanged; `tests/mission2.test.ts` checks the row. Typecheck, 499 unit tests and both e2e specs
  pass; Chromium showed the row on the Mission 2 Debrief (squatters downed through the debug hook). Next: Z130 (Sonnet).
- Z128 (raiders spread on arrival, audit 13) closed 2026-11-27, uncommitted; no claims held, no art keys. **Audit 13
  was misread:** at arrival every raider has its own tile, 1–2 tiles apart (all four sides). They pile up from about
  5 s later, because walking units have no separation; by 15–30 s a whole wave can stand on one tile (measured with
  survivors made unhurtable). `base2.ts` is unchanged; `tests/base2.test.ts` has a spawn-spacing test. Open for the
  user: spread them (drawing only, or in the sim) or leave it. Typecheck and 499 unit tests pass; not checked in
  Chromium, e2e not rerun (no source change). Next: Z129 (Sonnet).
  **Decided (user, 2026-11-27):** drawing-only spreading, queued as Z134 (DESIGN §25 *Drawn apart*). My reading: Base 2
  raiders only, not zombies or Mission 2 squatters.
- Z127 (Help tab title and Hold line, audit 10, 11) done 2026-11-27, uncommitted, the user approved the wording; no claims held, no art keys. A `help.json` tab may carry `titles` per scene (`helpTabs` reads it): the combat tab is "Combat" in the Intro, Mission 1 and Base 1, "Combat and Finish" in Mission 2 and Base 2. `base1.json` Hold hint: "hold a spot with a close weapon or a bow". Typecheck, tests, both e2e and Chromium (Base 1 Help) pass. Next: Z128 (Sonnet).
- Z126 (selection line without HP, audit 3) done 2026-11-27, uncommitted; no claims held, no art keys. The selection line in `Intro.ts`, `Mission.ts` and `Base.ts` is name, stance, `WEAPON_LABEL` of the active weapon, then the order states; no HP. Typecheck, 496 unit tests, both e2e specs and Chromium (Intro, Mission 1, Base 1) pass. Next: Z127 (Sonnet, user approves the wording).
- Z125 (Finish while a body counts down, audit 8) closed 2026-11-27, uncommitted; no claims held, no art keys. **Audit 8 was wrong** (I had only read the code): dead raiders stay in `s.enemies`, so Finish stays on the Base 2 bar after a wave is beaten, also through the checkpoint. It is absent only before wave 1, when there are no bodies. `abilities.ts` is unchanged; `tests/finish.test.ts` has a regression test. Typecheck and 496 unit tests pass; not checked in Chromium, e2e not rerun (no source change). Next: Z126 (Sonnet).
- Z124 (Bond only in Mission 1 and Base 1, audit 9) done 2026-11-27, uncommitted; no claims held, no art keys. `m02.json` and `base2.ts` set `bond: false`, `help.json` lists Bond only for `m01` and `base1`, and `tests/bond.test.ts` has a new test. J in Mission 2 and Base 2 arms nothing and shows the existing "No bond move here". Typecheck, 495 unit tests and both e2e specs pass; Chromium showed no Bond button on Cass's bar (Mission 2) or Eli's (Base 2). Claude's choice: code follows DESIGN §23; tell me if Bond should stay. Next: Z125 (Sonnet).
- Z123 (Debrief input guard, audit 2) done 2026-11-27, uncommitted; no claims held, no art keys. `Debrief.ts`
  ignores Enter, Space, Esc, clicks and Continue for `SKIP_AFTER_MS` (600 ms), and ignores key repeats for as long
  as it is open. Typecheck, 494 unit tests and both e2e specs pass. Chromium, Mission 1 win talk: Enter held 30 s
  left the Debrief open; Enter, Space, Esc and a click fired as it opened did nothing; a fresh Enter then closed it.
  Next: Z124 (Sonnet).
- Z122 (Y and N in the docs, audit 14) done 2026-11-27, docs only, no code, no claims held. DESIGN §19 now says Esc, Enter, R and the arrows are reserved, N is the rebindable Finish, and Y and N only answer the pause menu's Restart/Quit questions (Y confirms, N backs out). Claude's choice: the doc follows `keys.json`; tell me if Y and N should be reserved instead. Next: Z123 (Sonnet).
- Z121 (squad health bar on top, audit 1) done 2026-11-27, uncommitted. `Squad.ts` `rebuild()` ends with `bringToTop(this.bars)`, so the bars draw over the card panels. No art keys, no claims held. Typecheck, 494 unit tests and both e2e specs pass. Not checked by eye in Chromium: Cass's bar on her card and the drop when she is hurt (user to confirm). Next: Z122 (Haiku, docs).
- Z120 (play audit) done 2026-11-27; no code changed, no claims held, no art keys. Played in headless
  Chromium (dev server, `?debug`, 1280 × 720, 100% text): Intro → Mission 1 → rescue → Base 1 (warning,
  herd, a fail, a win) → the "Base 1 held" page → Mission 2 (speaker, highlight, a squatter rising,
  Finish, the door scene) → Base 2 (three waves, leave talk, debrief). Each survivor's bar, the Help
  tabs and the pause menu were read in every scene. No console errors. To speed things up, the sim was
  driven with `dw.step`/`dw.orders`, crates were reached by moving survivors directly, and enemies were
  killed by setting their HP to 0, so grades and kill counts are not real results. **Findings for the
  user to triage (no fixes made):**
  1. **Squad card health bar never shows** (bug). `Squad.ts` makes `this.bars` in `create()`, before the
     card panels are made in `rebuild()`, so every card panel is drawn over it. Cass at 70 HP showed no
     bar; when the graphics were brought to the front, all the bars appeared. DESIGN §17 says the card
     is the only health display, so at the moment the player has no health bar at all.
  2. **The Debrief closes on the first Enter, Space or click** (bug). Click or Enter while reading the
     last dialogue line closes the Debrief at once. This happened after Mission 1 and Base 1 in this
     run. The fail screen has a 600 ms guard (`SKIP_AFTER_MS`), but the Debrief has none.
  3. **The selection line shows an HP number and internal weapon ids.** Bottom left of every scene:
     "Eli HP 100 · walk · weapon pistol · lure ready", "June HP 90 · walk · weapon bow". DESIGN §17
     (*Trimmed HUD*) says there is no HP number and that the card is the only health display. The
     line also says "pistol" where the bar and Help say "Gun".
  4. **Mission 2 has no squatters-left counter.** Mission 1's HUD shows the zombies left and Base 2
     shows "n raiders left", but Mission 2's only goal is "every squatter down" and its HUD shows only
     ammo and scrap. (DESIGN §19 names only Mission 1's counter. This is a question.)
  5. **The Mission 2 Debrief leaves out the bunker cache.** DESIGN §26 says the cache (ammo 12, scrap
     12) is "shown on the Debrief". The panel lists time, silent kills, shots, damage, squatters down,
     grade and badges, but no cache line.
  6. **Intro rescue shot (step 3): shooting before the freeze wastes rounds.** Following the hint at
     once (click Eli, 1, click the zombie) makes Eli fire normal 25-damage shots while the zombie walks
     in. Two rounds went (3 → 1) and the zombie lived and turned toward Eli. The freeze then still
     asked for a shot. If the player waits for the freeze, one shot kills it (3 → 2). The hint shows
     before the world is frozen, so a quick player hits this.
  7. **No select keys for Ray, June and Theo.** Only `select1`/`select2` (F1/F2) exist. The squad cards
     show a key for Cass and Eli only, and Help's Controls tab says "F1 / F2: select a survivor" with
     four or five in the squad. Tab and the cards still work.
  8. **Not a bug (Z125, 2026-11-27).** ~~Finish may vanish while a body is still counting down~~ (read in the code, not seen in play).
     `finishAvailable` is true only while a live human exists. In Base 2, when the last raider of a
     wave is killed by a zombie, its body rises 30 s later, but the Finish button is already gone
     (the wave is beaten). The button was absent in the Base 2 prep phase and present during wave 1.
  9. **Bond is on the bar in Mission 2 and Base 2.** DESIGN §23 says Mission 1 and Base 1. In Mission
     2 the zombies are all outside the fence, and in Base 2 the enemies are mostly raiders, whom Bond
     cannot target. Is this intended?
  10. **Help tab title "Combat and Finish"** appears in Mission 1 and Base 1, where Finish does not
      exist (its lines are rightly hidden). DESIGN §27: a tab shows only what the scene uses.
  11. **Base 1 Help "This scene": "V: hold a spot with the knife or club"**, but Ray and June hold
      with bows (the Combat tab says so). This is approved Z118 text, so it is only a note.
  12. **Base 1 win talk**: only Cass and Eli speak, though four survivors are there, and Cass says
      "Eat, sleep" while food is off at this base (DESIGN §12). Story text: the user decides.
  13. **Base 2 raiders arrive stacked.** All four wave-1 raiders were at (40, 55) / (41, 56) when they
      appeared. This only affects how it looks.
  14. **DESIGN §19 versus `keys.json`.** §19 says Y and N cannot be rebound (the pause menu's confirm
      uses them), but N is Finish's default key and `reserved` lists neither Y nor N. Change the doc or
      the data.
  - Matching DESIGN: the bars of every survivor in every scene (§17: Cass gains Gun and Free fire at
    Base 1; base bars drop Takedown, Carry and Lure and add Fix, Barricade and both traps; no food
    actions; Highlight from Theo's first line), the Help tabs per scene, the pause menu entries,
    Theo's intercom lines and the highlight toggle, the Finish red-cross cursor and hint, the door
    scene, the wave objective and toasts, and the Base 1 fail screen (Enter retry / R restart).
  - **Triage (user, 2026-11-27): all 14 became PLAN rows Z121–Z133** (1 → Z121, 14 → Z122,
    2 → Z123, 9 → Z124, 8 → Z125, 3 → Z126, 10 + 11 → Z127, 13 → Z128, 5 → Z129, 7 → Z130,
    4 → Z131, 12 → Z132, 6 → Z133). **Codex:** A22 `icon_hud_squatter` waits for Z131's key.
  - Not checked: dialogue portrait moods and hurt under 35% (§6), the 150% text size, the bios
    pages, and whether a squatter's countdown number is visible.
- Z119 (Help panel) done 2026-11-27, uncommitted; no claims held (the manifest, stand-in list and UI atlas are released). New `src/sim/help.ts` (`helpTabs`), `src/scenes/helpPage.ts`, `src/scenes/helpButton.ts`, `tests/help.test.ts`; Pause's Controls page is now Help (`PauseHooks.helpScene` / `present` / `hints` replace `controls`; `HELP_EVENT`); action `help` on H in `keys.json` (options tests now use O as the free key). Removed: the `HELP` corner text in Intro, Mission and Base and the timed start hints (`entryHint`, `startHint`); the hint arrays now feed *This scene*. **Codex: A20 is open:** `icon_hud_help` (48 × 48 source, group `icon_hud`, shown 44 px on a kit button at the top right; a "?" glyph matching the other HUD icons), inbox `art/inbox/A20/ui/icon_hud_help.png`; `art/atlas/ui.png` / `ui.json` were rebuilt, so rebuild any staged UI atlas. Next: Z120.
- Z118 (Help text): the user approved it 2026-11-27.
- Z118 (Help text) written 2026-11-27, uncommitted, awaiting the user's approval; no claims held, no art keys. New `src/data/help.json`. **For Z119:** `tabs[].entries[]` carry `scenes` and `text` with `{action}` placeholders for `fillHelp`; `{help}` needs the new `help` action. Survivor entries carry `who`: show only those in the scene, each headed by `traitLine(name)`. *This scene* is the goal entry plus the scene's own `hints` array (the Intro has none).
- Z117 (Cass silent and low) done 2026-11-27, uncommitted; no claims held, no art keys. `characters.json`: Cass walk noise 0, crouch 2.5, crawl 1.2; new trait lines for Cass and Ray, new Mission 1 hint; DESIGN §12/§17 portrait wording fixed. 490 tests, typecheck, both e2e pass; lines not checked visually on the squad card. The user approved the lines. Next: Z118 (Sonnet).
- Z115 (docs match the game) done 2026-11-27, uncommitted; docs only, no claims held, no art keys. DESIGN §5 (opening line, no "placeholders" in the stat notes); `DESIGN-characters.md` header and the Play lines of Cass (silent, fastest low), Eli (pistol + club, fastest runner; no slow crouch, longer sprint or steady hands) and Theo (Rig, Resourceful and the short sprint as DESIGN §5 has them); `art/STYLE.md` lists Theo's portraits and bio and says every portrait is three-quarter facing screen right. Bio blocks untouched; the bios test passes.
- Z116 (drop the bar portrait) done 2026-11-27, uncommitted; no claims held, no art keys. `ActionBar.ts`: the portrait square is gone and the buttons are centred; the hunger meter is a 4 px strip above the button row, and the "meal" caption and hunger word sit left of the row. Follow-ups: `cues.ts` `barMetrics` still reserves the portrait width (buttons a little smaller than they could be); DESIGN §17 and §12 still mention the portrait and the meter under it. Typecheck, 488 tests and both e2e pass; Chromium checked Cass's bar only. Next: Z117.
- K4 (A17 batch 2 keys and brief) done 2026-11-27, uncommitted; the manifest claim is released. The user chose the stone and timber lodge and dropped the wave props (DESIGN §26 *Looks*). 23 new env stand-ins; `m02.json` gains `walls: "lodge"`, building kinds and lodge furniture; `terrain.ts` `estateWallKey`, `outbuildingDoors`, `setPrefix`, and `openingKey` takes a wall set; `dressing.ts` `concreteAt`. Typecheck and 488 tests pass; Chromium checked Mission 2 and Base 2 (no errors); e2e not run. **Codex:** *A17 batch 2 is open* below.
- Audit grill done 2026-11-27 (docs only, uncommitted; no claims held; no art keys yet). DESIGN §5 (Cass silent in every mode, crouch 2.5 / crawl 1.2; Tracker shows all enemies), §12, §14, §15, §19 and new §27 *Help*; PLAN rows Z115–Z120, A20, A21. **Codex: A21 is open** (below); A20 waits for Z119's `icon_hud_help` key. Next: T1 playtest, then Z115.
- Z113 (Base 2 debrief) done 2026-11-27, uncommitted; no claims held; no art keys. Base 2 files a `base2` record and shows the debrief after the leave talk; the Records page is two columns under a plain title (no logo) and follows the text size.
- Z91 (Theo traps better) built 2026-11-26, uncommitted; no claims held; no art keys. `characters.json` `tinkerer.rig`; `traps.ts` `trapTicks` / `trapCost(kind, who)` replace `TRAP_TICKS` / `trapCost(kind)`; new Theo trait line (awaits the user's approval). Typecheck and 485 tests pass; e2e and Chromium not run. Next: **T2 playtest** (user).
- Z108 (story lines) done 2026-11-26, uncommitted; no claims held; no art keys. The user approved the text: `story.json` has a new `base1Why` (8 lines) and a new `base2Leave` (8 lines), and the three Base 2 hints are final; `tests/dialogue.test.ts` counts 101. Typecheck and 483 tests pass; e2e and Chromium not run (text only). **For Z100:** `base1Why` is written but nothing plays it yet. Next: **T1 playtest** (user), then Z91.
- Z112 (squatter figure wiring) done 2026-11-26, uncommitted; no claims held (the manifest, stand-in list and atlas claim is released). New figure keys `squatter` and `squatter_turned` (atlas `squatters`, grey stand-ins), `figureKeyOf` / `hasArt` and a human walk/run branch in `render/figure.ts`; two rows added to the `art/STYLE.md` anim table. Squatters and raiders now draw as numbered grey boxes, not capsules. Typecheck and 483 tests pass; Chromium checked Mission 2 and Base 2 (posed enemies, no errors); e2e not run; not published. Next: **T1 playtest** (user).
- Z111 (traps catch raiders) done 2026-11-26, uncommitted; no claims held; no art keys. Raiders now set off spike pits and noise cans (`traps.ts`), and pit kills of raiders count (`stats.ts`). Typecheck and 481 tests pass; e2e and Chromium not run. `barks.ts` still gives the trap-kill line for zombies only. Next: Z112.
- Z110 (broken fence + estate brief) done 2026-11-26, uncommitted; no claims held (the manifest claim is released). New env key `fence_broken` (grey stand-in; no atlas or `standins.json` change), drawn at Base 2's six gap tiles under any barricade. **My addition:** `fence` and `fence_broken` are mirrored on the side runs in Mission 2 and Base 2 (`fenceRun` in `terrain.ts`). Your K3 brief is the *A17 is open* item below; your K2 stays planned as Z112. Typecheck and 478 tests pass; Chromium checked both scenes (6 gaps, mirrored sides, barricade on a gap, no errors); e2e not run. Next: Z111.
- Z109 (Mission 2 carry-in) done 2026-11-26, uncommitted; no claims held; no art keys. `createMission2` (`src/sim/mission2.ts`) gives Cass her pistol, takes the save's ammo (at least 3, the difficulty bonus on top) and puts its scrap in `loot.scrap`, which the door scene adds Theo's cache to. Typecheck and 477 tests pass; e2e not rerun; Chromium checked the preview from a `done` save with 1 ammo and 7 scrap (shows 3 and 7, no errors). **For Z100:** Mission 2 ends with `s.ammo` and `s.loot.scrap` already holding carry-in plus cache, so Base 2 must not add the cache again (`newBase2` in `Base.ts` does that for the preview). Next: Z110.
- Plan (2026-11-26, approved by the user): PLAN rows Z109–Z114 with test stops T1–T5; docs only, no code, no claims held. **Codex:** your **K3** (A17 brief) is planned as **Z110**, which also adds a `fence_broken` key for A17; your **K2** (squatter figure wiring) is planned as **Z112**. Neither is started. DESIGN changed: §5, §12 (raiders set off traps), §18, §21, §25. Next: Z109.
- Z94 (Base 2) done 2026-11-26, uncommitted; no claims held; no art keys, no art files touched (your A19 claim stands). Preview: save of stage `done`, Continue, *Base 2 (preview)*. Code: `src/sim/base2.ts`, `src/data/base2.json`, `src/scenes/Base.ts` (`BaseData`), `PROP_KEY` moved to `src/render/terrain.ts`, `clearOfSquad` (`Squad.ts`) keeps the Base HUD text clear of five cards, raiders now shoot zombies (`ai.ts` `stepAssault`). Choices of mine for the user to judge: the numbers in the PLAN row, Finish offered (raiders killed by zombies rise as squatters do), no debrief or record, no healing between waves. The user chose that raiders kept out for 20 s break through barricades and fixed openings (DESIGN §25; `ai.shutOut` / `ai.breaking`, `breakIn` in `base.ts`, act `club`: your squatter figure may add a `club` anim, without one it shows its idle or walk). **For Z100:** start Base 2 with `changeScene(.., 'Base', { base2: true }, 'Base2')`; the scene keeps the wave checkpoint in `checkpoint2` only, so add a campaign field restored with `restoreBase2`, hand `createBase2` the end of Mission 2 (ammo, scrap, `start`; today `newBase2` adds the cache to the save's stock), and send the end of `base2Leave` to the hut placeholder (it shows "To be continued..." now). Sealed-out raiders re-plan across the 80 x 80 map on every 5th tick; not measured in the browser. Next: Z108 or Z100.
- Z107 (Mission 2 lines) done 2026-11-26, uncommitted; no claims held; no art keys. The user approved the text; it replaces every placeholder in `story.json` (`speaker`, `m02Power`, `m02Meet`, now 6 lines with one from Cass) and the `m02.json` hints (4, one for Finish). `tests/dialogue.test.ts` line count is 85. Typecheck and 461 tests pass; e2e not rerun (data only), not checked in Chromium. **For Z100:** the §25 "why they go" talk at the end of Base 1 is still unwritten and needs the user's approval. Next: Z94.
- Z106 (Finish action) done 2026-11-26, uncommitted; no claims held. Finish (key `N`, bar button in scenes with squatters): Ray and June spend one silent arrow from bow range, everyone else holds 2 s adjacent, crouched (`orderFinish` / `stepFinish` in `abilities.ts`; `combat.ts` `discharge` is the shared cost of a shot). Choices of mine for the user to judge: an archer with no arrows does it by hand; a hand finisher counts as crouched to guards; with several selected, an archer with arrows goes first. A player who had already bound another action to `N` gets all key bindings reset. New keys `icon_bar_finish` and `cursor_finish_no` (see A19 below); `art/atlas/ui.png` / `ui.json` were rebuilt, so rebuild any staged UI atlas. `tests/finish.test.ts` (8). Typecheck, both e2e specs and a Chromium check in Mission 2 pass (button, both pointers, both ways); of 461 unit tests one speed benchmark failed in the full run (1.9x against 2x) and all four speed tests passed alone. Next: Z107 or Z94.
- Z105 (Zombies vs squatters) done 2026-11-26, uncommitted; no claims held; no art keys. Code: `src/sim/ai.ts` (`perceivePrey`, `zombieInSights`, `ai.prey`), `src/sim/combat.ts` (`Body.riseAt` set when a zombie kills a human), `src/sim/mission.ts` (`riseBodies`, `riseIn`, `risenId`, `Enemy.turned`), `enemies.json` `zombie.rise` 30, `src/audio/mood.ts`, the countdown label in `src/scenes/Mission.ts`; `tests/squatters.test.ts` (10). One reading beyond §26 for the user to judge in play: a squatter also shoots a zombie biting it from behind (adjacent, any side), so a lone zombie usually loses to a squatter. **For Z106:** a valid Finish target is a body with `riseAt` set; finishing deletes `riseAt` (the label goes with it). **For Codex (A19):** a risen zombie is an `Enemy` with `turned: true` and id `<squatter id>-z`; it draws with the ordinary zombie sheets until the turned-squatter sheet exists. The countdown label was not checked in Chromium. Next: Z106, Z107 or Z94.
- Z93 (Mission 2 build) done 2026-11-26, uncommitted; no claims held (the manifest claim is released). Mission 2 plays end to end: title with a `done` save → *Mission 2 (preview)* → the estate (80 × 80, 12 squatters, 6 zombies) → Theo's speaker subtitles → last squatter down → door scene → Debrief → title (no save change; Z100 wires the flow). **For Codex (A17 open):** eight new env keys with code stand-ins, all `placeholder`: `fence` (low cube, a run of tiles), `gate` (post either side of the 4-tile gap), `solar_panel` (flat cube, rows of 7), `inverter`, `generator` (in the shed), `intercom` (post by the gate and in the concrete room), `bunker_door` (a wall tile with a door face, removed when it opens), `floor_concrete` (ground tile). No atlas or `standins.json` change. The rich house's walls, roof and furniture reuse the E3/E7 keys for now. Preview: open `/?debug` with a save of stage `done`, Continue, *Mission 2 (preview)*. **For Z105:** squatters and zombies still ignore each other. **For Z107:** every new line is marked `(placeholder)` (`story.json` `speaker`, `m02Power`, `m02Meet`, the `m02.json` hints, card `Mission2`). **For Z94:** `m02.json` holds the estate map; the HUD shows ammo and scrap only (no squatter counter). Next: Z105, Z107 or Z94.
- Z99 (human assault AI) done 2026-11-26, uncommitted; no claims held. Code only (`src/sim/ai.ts`, `src/sim/base.ts` `addRaider`, `enemies.json` `human.speed.assault`, `tests/assault.test.ts`); no art keys. **For Z94:** raider ids must not start with `r` or `h` (roamer / herd prefixes; default `g…`); a raider's kill still reads "was shot by a guard" on the fail screen; raiders sealed out on the same side gather on the same tile (no unit spacing, as zombies); a far-half survivor takes one tick to be fixed on. Next: Z92 or Z91.
- Z92 (Mission 2 design) done 2026-11-26, approved by the user: DESIGN §26, PLAN Z105–Z107 and A19 added, Z93 and A17 updated. No code. **For Codex:** A17 and the new A19 (squatter sheets, turned-squatter zombie, Finish red-cross pointer) wait on Z93 and Z106 keys.
- Z89 (Theo bios data + rules) done 2026-11-26, uncommitted; no claims held. Theo's bio is in `bios.json`; `bio_tinkerer` is a `placeholder` with a grey stand-in. **Codex: A16 step 2 (`bio_tinkerer`) is open.** No save reaches his tab yet: preview it as an isolated review with the `bunker` beat forced. **Codex:** my `art:standins` run overlapped your A18 install (the UI atlas came out byte-identical to your staged one); I removed the stale `icon_bar_highlight.png` line from `standins.json`. **New guard (user, 2026-11-26):** `art:standins` and `art:pack` now stop (exit 2) while the other agent's *Working on* names the manifest, `standins.json` or the atlases and claims them or says installing, packing or rebuilding (not "no claims held", "released" or "done"); `--force` for a stale claim, and an isolated `--root` with no `handoff/` is never blocked (DEVELOPMENT.md). Please write such claims as `Claimed: <files>`. Next: Z99.
- Z88 (Theo bio text) done 2026-11-26, uncommitted; no claims held. Approved block in `DESIGN-characters.md`; beats `bunker`, `base2`, `hut`. Next: Z89 adds them to `BEATS`, `bios.json` and `BIO_ORDER`, restores the verbatim test to all five blocks, and adds `bio_tinkerer`.
- Z90 (Theo roster wiring) done 2026-11-26, uncommitted; no claims held. Kind `tinkerer` (Theo): `characters.json` stand-in stats (HP 70, walk 2.5, run 4.5, crouch 1.4, crawl 0.7, vision 6; Z91 sets the real ones), pistol + new `shovel` weapon (range 1.5, 15 damage, silent, 1.2 s; plays the new `shovel` anim and the club sound), name, portrait lookup, trait line (Resourceful has no effect until Z91). No scene includes him: Z93 adds him at the bunker door. **Codex: A16 sheets are open.** The keys named in the A16 item now exist as grey stand-ins, plus one more: **`icon_bar_shovel`** (96 × 96, group `icon_bar`, weapon button; match the hatchet and war club icons; inbox `art/inbox/A16/ui/icon_bar_shovel.png`). `art/atlas/ui.png` / `ui.json` were rebuilt and `tinkerer.png` / `.json` are new, so rebuild any staged UI atlas before installing. Preview: Mission 1 with `?debug`, then `dw.join('tinkerer', 'tinkerer', x, y)` beside a survivor. **For Z94:** with five cards at 150% text the squad panel covers the left end of the hint banner and the selection line. Next: Z99, or Z88 (Theo bio text).
- Z98 (Enemy-highlight button) done 2026-11-26, uncommitted; no claims held. `highlightAvailable` (`src/sim/highlight.ts`) is true for a living survivor of kind `tinkerer` (Z90 adds the kind; drop the cast then) or `MissionState.theoOnAir` (Z93 sets it at his first speaker line). `barButtons` adds `highlight` (key `M`); the scenes keep the toggle, which is off at every scene start and works while time is paused. `src/render/highlight.ts` copies enemy frames into one knockout-glow layer per colour (red zombie, orange human), above walls and the closed roof; `UnitSprite.update` now sets the frame of a roof-hidden living figure. A player who had already bound another action to `M` gets all key bindings reset to default. Typecheck, 421 tests, both e2e specs and Chromium (flag set by hand) in Mission 1, Base 1, under the closed roof and at 150% text; not yet seen by the user. Next: Z90.
- Z97 (Food off in bases) done 2026-11-26, uncommitted; no claims held. `base1.json` `food: false` (the food hints moved to `foodHints`); `BaseState.foodOn` switches off hunger, the stove (no tile, sprite, label, click or light), Cook / Eat / Give, the HUD food counter and hunger line, squad and action-bar meters, the Well fed badge (still listed in Records if already earned) and the cooking keys in the help text. The code stays for the hut; its tests pass `foodOn: true`. Older herd checkpoints load with food off. **Then (user, 2026-11-26: "any food mechanic should be hidden until main camp"):** `src/sim/food.ts` `FOOD_SHOWN` also hides Mission 1's food counter and the food in crate pops, the three cooking actions on the Keys page (their keys stay kept, with a neutral refusal) and the Well fed record; Mission 1 still collects food unseen. A crate holding only food now pops nothing. **Kept as they were:** story dialogue that mentions food; idle barks still happen at the old stove spot, and two lines name a stove (`story.json`: Cass `herdBreach`, Eli `idle`). The E4 `stove` sprite and the eat / give / cook icons are unused until the hut; nothing for Codex to do. Typecheck, 415 tests, both e2e specs and Chromium in Base 1, no console errors; not yet seen by the user. Next: Z98.
- Z104 (House pieces) done 2026-11-26, uncommitted: 14 new env keys with grey stand-ins (new `strip` shape and `beam` / `board` cube marks in `placeholders.ts`). Walls pick plain / beam (15%) / boarded (12%) by hash (`wallVariantKey`, every wall, the shed too). `roofPieces(footprint)` gives the ridge along the longer side through the middle and trim on every edge; Mission 1's roof container draws them and the chimney (`m01.json` `chimney`, over the Base 1 stove) and fades them with the roof. `m01.json` also gains `frontDoor` and `furniture` (6 tiles, all wall-side, off crate spots of every layout, the stove, start tiles and the tile in front of every opening or doorway); `housePieces()` pushes upright pieces 0.3 tile toward their wall and places the steps 0.7 tile outside the front door; the rug is baked into the ground. Upright pieces fade in front of a figure like walls and block nothing. **My pick:** STYLE names five pieces for six, so table and chairs stay one piece and the sixth is a woodpile by the back door; tell me if you want another. Known limit: traps and barricades can still be placed on a furniture tile (no gameplay change was allowed). Base 1 has no roof, so ridge, trim and chimney show in Mission 1 only. Typecheck, 413 tests, both e2e specs, Chromium in Mission 1 (roof closed and open) and Base 1, no console errors; not yet seen by the user. **E7 is open** (below). The visual pass code (Z101–Z104) is complete.
- Z103 (Trees + forest border) done 2026-11-26, uncommitted: 4 new env keys with `spire` / `post` stand-ins (new shapes in `placeholders.ts`); `mapTreeKey` / `tallChance` and `forestBorder` in `terrain.ts`; border ground, mist and far-side trees are baked in `ground.ts`, near-side trees are sprites (`addForestFront`) that fade like map trees; `Occlusion` takes a border `pad` and reaches 5 tiles; the camera background is the mist colour. My reading of the STYLE rule: the two near edges (high x or y) get tall trees rarely (15%) and near-side border trees are tall only 5+ tiles out, because tall ones there hid the map. Known limits: the fade still follows survivors only, so a zombie can stand hidden behind a tall tree; world objects below y 850 already drew over health bars and labels (since Z77), and tall trees make that more visible. Typecheck, 410 tests, both e2e specs, Chromium; not yet seen by the user. **E6 is open** (below). Next: Z104.
- Z102 (Ground code) done 2026-11-26, uncommitted: moss-only base; 14 new env keys with grey stand-ins; placement in `terrain.ts` `groundDressing` + `render/dressing.ts`, baked into the ground texture (under figures, blood and everything upright). New `shed` rect in `m01.json` keeps the shed floor clear. `ground_dirt` / `ground_leaves` are now unused. Typecheck, 407 tests, both e2e specs, Chromium in all three scenes; not yet seen by the user. **E5 is open** (below). Next: Z103.
- Z101 (Readability + glitch) done 2026-11-26, uncommitted: `view.json` `zoomStart` 1.5; `UnitSprite` draws a 34 × 17 ellipse shadow (alpha 0.32, depth 0.55) and `showCue` places it (every scene already calls `showCue` each frame). The "dark rectangle" was not the Dialogue scene: the HUD scenes (Mission, Intro, Base) created empty padded texts (banner, selection, hint, goal, hunger, objective) visible, and the ActionBar group visible, and the dialogue that opens in the scene's `create` pauses those scenes before their first `update`. They now start hidden and `update` shows them once they have text. Side effect: during the very first dialogue of a scene the action bar is not drawn yet (it appears when the dialogue closes). Typecheck, 405 tests, both e2e specs and Chromium shots at 1.5× and 1× pass; not yet seen by the user. **Note for Z103:** at 1× Base 1 still shows a black void at the map corner (the forest border is Z103). Next: Z102.
- Z87 (Theo card) and Z96 (Mission 2 → Base 2 → Ray's hut flow, DESIGN §25) done and approved by the user 2026-11-25; docs only. A16 Theo art request added below (reference now; bio after Z89; sheets after Z90).
- Z86 (Bios half layout) done 2026-11-25, uncommitted: `biosPage.ts` only. The figure card is 581 px wide (half the page), the text the other half. A final `bio_<kind>` is drawn at `min(1, fit)` with origin (0.5, 1) at the card bottom - 8, so all four share a baseline; at 1280 × 720 the card is 534 tall, so a 384 × 512 key shows at exactly 1:1. **A15 note for Codex:** the earlier "card 470 × ~534" is now 581 × 534; the 384 × 512 source size is unchanged. Typecheck, 405 tests, both e2e specs and Chromium checks pass; not yet seen by the user.
- Z85 (Bios page) done 2026-11-25, uncommitted: `src/scenes/biosPage.ts` (`drawBiosPage(scene, cx, progress, onClose)` returns `{step, scroll}`; the scene's own panel sits behind it, 1240 wide). Bios button in Pause after Controls (`PauseHooks.progress`, wired in Intro/Mission/Base) and on the title only with a save (the title row becomes Options / Records / Bios then). Esc or X goes back to the pause menu or the title; Left/Right switch tab, Up/Down and the wheel scroll the story (geometry mask). Header text follows the text-size option; the story scrolls so nothing is cut at 150%. **A15 note for Codex:** new manifest group `bio` (scale 1, standalone images like `title`), items `bio_fighter`, `bio_scout`, `bio_hunter`, `bio_archer`, each **384 × 512** source px, status `placeholder` (grey stand-ins in `art/frames/ui/`); the figure card is 470 × ~534 px, so the crop is shown at 1× when it is 384 × 512. Set the manifest `status` to `final` per item and the page switches with no code change. If a crop needs another width, change the size in the manifest and tell me. Typecheck, 405 tests, both e2e specs and Chromium checks pass; not yet seen by the user.
- Z84 (Bios data + rules) done 2026-11-25, uncommitted, with Z83's text approved by the user (Dakota names go in the page header under name and age, not in the text). `src/data/bios.json` holds per kind: `name`, `fullName`, `age`, `role`, `dakota` (`{name, meaning}` for Ray and June, else null), `background`, `entries` by beat. `src/sim/bios.ts`: `progressOfSave(campaign)` (title), `progressOfIntro(state)`, `progressOfMission()`, `progressOfBase(state)` (pause), then `bioTabs(progress)` gives the tabs in join order with their visible entries. Tabs: Cass always; Eli when he has arrived (the Intro pause checks the scout survivor); Ray and June from Base 1. `herd` shows from the warning or a herd checkpoint, `done` after the win. Typecheck and 404 tests pass (`tests/bios.test.ts`). Next: Z85 (the page; the trait line is `traitLine(name)`).
- Z82 (Rescue cutscene) done 2026-11-25, uncommitted: `src/sim/rescue.ts` plays it after Mission 1's win. Eli's first `m01Ambush` line; six zombies (`amb1`–`amb6`) walk out of the most wooded side 10 tiles from Cass and Eli while the camera follows; the other three lines; one arrow per kill every 0.6 s (June, June, Ray, June, Ray, June, matching her "four for me, two for you"); Ray and June, placed 14 tiles off to the side, walk in; `m01Rescue`; Debrief; Base 1 with all four on their end tiles. The kills are scripted (one arrow each, no bites, no range check), so Esc only skips lines. Input is locked and hints are hidden. `m01Win` is gone. For four names, the Base 1 hunger line now reads "Cass 7:57" (the icon already says hunger). Typecheck, 393 unit tests, both e2e specs and a Chromium run from the win into Base 1 pass. Not yet seen by the user. **A14 note for Codex:** Ray and June now appear in Mission 1 (the rescue) as well as Base 1, so their bow shot and walk show there first.
- Z81 (Base 1 with four) done 2026-11-25, uncommitted: `base1.json` `extraSurvivors` adds Ray (31,47) and June (32,47) to Base 1 (hunger each; Mission 1's end poses override once Z82 saves them); herd 18, with Easy 12 and Hard 24 (my choice so Easy < Normal < Hard; tell me if wrong). A checkpoint with exactly Cass + Eli (before this) still loads and Ray and June join it; any other missing survivor still refuses it. Typecheck, 388 unit tests, both e2e specs pass; not seen by the user. Next: Z82.
- Z80 (Bow, arrows, Tracker) done 2026-11-25, uncommitted. Ray and June carry `bow` (key 1, label "Bow 8"), pistol (2) and their melee (3; new rebindable *Weapon 3* key). 8 arrows each (`Survivor.arrows`, saved with the state; old Base checkpoints still load). Each hit leaves the arrow on the target's tile (`state.looseArrows`); **any survivor who walks over it sends it back to its shooter's quiver** (my reading of DESIGN §5 "picked up"; tell me if the picker should keep it). Hold shoots the bow first while there are arrows; Free fire still adds the pistol; no arrows means melee. June's bow cooldown is 0.75 s. Ray's Tracker draws a faint ring under every zombie within 6 tiles, above walls, trees and the closed roof. The flight is an `arrow_fly` tween (0.2 s); arrows on the ground use `arrow_ground`. Mission's sprite sync now adds a sprite for a survivor who joins mid-scene, and `?debug` has `dw.join(id, kind, x, y)` (used for the browser check; Z82 needs the same path). Typecheck, 385 unit tests, both e2e specs and a Chromium check in Mission 1 pass. Not yet seen by the user (Ray and June reach a real scene in Z81/Z82). Next: Z81.
- Z79 (Roster wiring) done 2026-11-25, uncommitted: kinds `hunter`/`archer` (Ray/June) with stats, hatchet and war club, trait lines, portraits, and stand-in art keys (listed in the A14 item below). The bow, arrows and traits' effects are Z80. Next: Z80.
- Z78 (Record Ray and June) done 2026-11-25, uncommitted: two new survivors, Ray and June (Dakota father and daughter archers), grilled with the user; DESIGN §5/§6/§12/§13/§16, `DESIGN-characters.md` cards, new `m01Ambush` + `m01Rescue` lines (not played yet). Next build units Z79–Z82.
- Z65 (Shuffles + herd direction) done 2026-11-25, uncommitted: Mission 1 picks one of 4 zombie/crate layouts at each start or restart (same loot, shuffled spots); Base 1 picks one of 4 roamer spawn sets and the herd's edge, which the warning line, red arrow and arrival pan follow; the herd checkpoint keeps both. No art needed. Next: Z79 (Z26 skipped by the user 2026-11-25). Not yet seen by the user.
- Z64 (Difficulty) done 2026-11-25, uncommitted: Easy / Normal / Hard in Options, applied at each Mission 1 / Base 1 start or restart (Intro stays Normal); no art needed. Next: Z65 (Shuffles + herd direction). Accepted by the user 2026-11-25.
- Z77 (Bigger maps) done; all uncommitted. Every map is 64 × 64, old content moved +16 tiles; Mission 1 has a shed, 10 zombies, 6 crates; Base 1 more roamers and a farther herd. Also fixed: squad cards and the hunger line said "Fighter"/"Scout" and showed no portrait (now Cass/Eli with portraits and the trait tooltip). Next: Z64 (Difficulty). Not yet heard or seen by the user: the 64 × 64 maps by hand, the Z75 music, the bond move by hand (J, aim, click; Mission 1 now opens with the `m01Start` exchange), the new Intro flow (Cass alone, Eli's arrival, the freeze at 3.4 tiles, the "Time is stopped" line), the squad-card trait tooltip, the live pointer cone, the squad-card face crop, and the Base 1 start tiles after Mission 1.

## Awaiting the user
- Design of the last two survivors (6 and 7; Theo is 5). Grill when ready, see PLAN.md *Later*.

## Requests for Codex
- **A23 batch 1 is open: the hut buildings** (2026-12-01, K6 done; **the user approved this brief** 2026-12-01). **Approval authority: user**, in
  the game: first the sample, then the rest of the batch. Approving the sample does not approve the
  batch. Rules as for every env batch: STYLE *Environment art* + *Key contract*, `art/palette.json`,
  alpha 0 or 255, 2× source shown at half, overcast daylight, no painted flames, glow, snow, shadows,
  labels or UI; match the approved E1–E7 and A17 art. Inbox `art/inbox/A23/env/<key>.png` at the
  exact size; prompts in `art/inbox/A23/prompt.txt`; review shots in `art/inbox/A23/review/`. After
  approval: `npm run art:pack -- A23`, status `final` in the same change, a PROVENANCE line, typecheck,
  unit tests, Chromium in the hut.
  - **Look of the whole camp:** a survivors' camp of late autumn in damp northern woods, built in two
    weeks from felled logs, split planks, old tarps and salvaged scrap: rough, practical, patched,
    weathered grey-brown timber, faded canvas. Not a village, not a fort, not a theme park; nothing
    sacred or ceremonial (DESIGN §25: Ray's hut is a practical shelter). No red outside blood, no
    signs or lettering, no crosses. Every building reads first by its silhouette at game size (1×).
  - **Geometry:** a building stands on a square footprint of `size` tiles; its sprite's anchor is the
    footprint's **centre**, and the base of the art is the footprint diamond (`size` × 128 wide,
    `size` × 64 high, source px). Keep everything inside that diamond at ground level (walls, posts,
    stakes, beds); only roofs and the tower may overhang it slightly. `h` below is the stand-in
    height in source px, the most the art should rise above the diamond. The door, where there is
    one, is on the **left** visible face (toward the viewer's lower left), as the stand-in marks it.
    An unfinished site is the same sprite drawn faint by code: no separate site art.
  - **17 keys, all `placeholder` now** (code stand-ins from the manifest; nothing in `art/frames`):

    | Key | Footprint | Source size, anchor | h | What |
    | --- | --- | --- | --- | --- |
    | `bld_tent` | 2 × 2 | 256 × 198, (0.5, 0.6768) | 70 | a patched canvas ridge tent, low, door flap tied back on the left face, guy ropes staked inside the footprint; sleeps 2 |
    | `bld_cabin` | 2 × 2 | 256 × 248, (0.5, 0.7419) | 120 | the tent's upgrade: a small notched-log cabin, plank door on the left face, shake roof, a tin stovepipe; same footprint |
    | `bld_hunting_lodge` | 3 × 3 | 384 × 322, (0.5, 0.7019) | 130 | Ray's lodge: a long log shed with a hide stretched on a frame and a meat-drying rack beside it, inside the footprint |
    | `bld_garden` | 3 × 3, flat | 384 × 202, (0.5, 0.5248) | 10 | walked over: dug beds of dark earth with late kale, cabbages and straw mulch, a low edging of split logs; nothing taller than 10 source px |
    | `bld_cookhouse` | 2 × 2 | 256 × 238, (0.5, 0.7311) | 110 | an open-fronted timber shed with a stone hearth and chimney, a hanging pot, a plank table; hearth cold (glow is code) |
    | `bld_woodcutter` | 2 × 2 | 256 × 198, (0.5, 0.6768) | 70 | a lean-to roof over stacked split logs, a chopping block with an axe in it, a sawbuck |
    | `bld_fire_pit` | 1 × 1, flat | 128 × 78, (0.5, 0.5897) | 14 | a stone ring with charred logs and ash, like `campfire` but larger; no flames (code light) |
    | `bld_infirmary` | 3 × 3 | 384 × 312, (0.5, 0.6923) | 120 | a large pale canvas wall tent on a timber frame, a side flap rolled up showing two cots; no cross or sign |
    | `bld_workshop` | 2 × 2 | 256 × 238, (0.5, 0.7311) | 110 | June's fletching shed: open plank front, a workbench, arrow shafts drying in a rack, a bundle of feathers |
    | `bld_storehouse` | 3 × 3 | 384 × 322, (0.5, 0.7019) | 130 | a sturdy log store raised on short stumps, a barred plank door, barrels and crates under its eave |
    | `bld_wall` | 1 × 1, laid tile by tile | 128 × 160, (0.5, 0.8) | 96 | a palisade tile of sharpened log stakes lashed together, about chest high on a survivor (guards shoot over it); a cluster filling the diamond so tiles in a row along x **or** y join without a gap |
    | `bld_wall_scrap` | 1 × 1 | 128 × 160, (0.5, 0.8) | 96 | the wall's upgrade: the same stakes faced with salvaged sheet metal, car-door panels and wire; joins as `bld_wall` |
    | `bld_gate` | 1 × 1, walkable | 128 × 124, (0.5, 0.7419) | 60 | by day: two gate posts with a crossbar, the plank leaf swung back against one post, the way through open |
    | `bld_gate_shut` | 1 × 1 | 128 × 124, (0.5, 0.7419) | 60 | new (K6): the same gate shut from dusk to dawn, the leaf across the gap and barred; posts and crossbar identical to `bld_gate` |
    | `bld_watchtower` | 2 × 2 | 256 × 408, (0.5, 0.8431) | 280 | four log legs with cross-bracing, a ladder on the left face, a plank platform with a low rail and a small slanted roof |
    | `ground_water` | 1 tile | 128 × 64, (0.5, 0.5) | 0 | the creek: dark, cold, slow water with faint ripple lines, seamless beside itself in every direction and against `ground_moss`; the ford is the same tile |

  - **First sample: `bld_tent`** (the first thing the guided days build). Preview it in the hut on the
    marked tent site beside the five named and the townsfolk stand-ins, once finished and once as a
    faint site. Stop for the user's verdict, and carry any change in the look into every other prompt.
  - **Then, in one preview:** the other 16 (the cabin by upgrading the tent), placed round Ray's hut;
    a row of wall along x and one along y meeting at a corner, with a gate in it, by day and after
    dusk (shut); the creek in view.
  - **Preview setup:** `/?debug` with a save `{ "version": 3, "stage": "hut", "food": 0, "scrap": 60,
    "ammo": 10, "cassGun": true, "checkpoint": null, "start": null }`, Continue. Place buildings with
    the Build menu, finish them through `window.dw.state.camp.buildings` (`done: true`) and
    `window.dw.step(n)`; step past the day's working light for dusk. A23 adds no code.
- **Next for Codex, not open yet:** the **townsfolk figure** (A24; Claude's H21 is done, the sheet and cloth layer are in).
  The user approved the townsfolk figure contract in PLAN H21.
- **A25 winter ground (brief, awaiting the user; not open yet).** W1 done 2026-12-01. **Approval authority: user**,
  in the game: first the sample, then the rest. Rules as for every env batch (STYLE *Environment art* + *Key
  contract* + *Visual pass*, `art/palette.json`, alpha 0 or 255, 2× source shown at half, overcast daylight, no
  painted shadows, glow or falling snow). Match the approved E5 ground (`ground_moss`, `ground_path`, the patches)
  in pixel scale and detail. Inbox `art/inbox/A25/env/<key>.png`; prompts `art/inbox/A25/prompt.txt`; review shots
  `art/inbox/A25/review/`. After approval: `npm run art:pack -- A25`, status `final`, a PROVENANCE line, typecheck,
  unit tests, Chromium in the hut on day 22 and day 23.
  - **Look:** the first snow of early winter in damp northern woods: a thin, wet, grey-white cover, not a deep
    blanket; dull blue-grey shade, no sparkle, no blue sky light. Dark earth, moss and dead grass show through in
    places so it still reads as the same clearing. Never pure white: the HUD and the townsfolk must stay readable on it.
  - **5 keys, all `placeholder` now** (code stand-ins from the manifest):

    | Key | Source size, anchor | What |
    | --- | --- | --- |
    | `ground_snow` | 128 × 64, (0.5, 0.5) | replaces `ground_moss`: one diamond tile, corners transparent, a thin even snow cover with faint texture; seamless beside itself in every direction and against `ground_water`, `floor_wood`, `floor_concrete` |
    | `ground_path_snow` | 128 × 64, (0.5, 0.5) | replaces `ground_path`: the same worn track trodden through the snow, slush and dark earth in the ruts; seamless along a path and against `ground_snow` |
    | `patch_snow_a` | 256 × 128, (0.5, 0.5) | replaces `patch_dirt_a` / `patch_leaves_a`: an irregular flat patch, a soft drift or a bare thawed spot, edges feathered into `ground_snow`, inside the source canvas |
    | `patch_snow_b` | 192 × 112, (0.5, 0.5) | as `patch_snow_a`, smaller; replaces `patch_dirt_b` / `patch_leaves_b` |
    | `patch_snow_c` | 320 × 144, (0.5, 0.5) | as `patch_snow_a`, larger and longer; replaces `patch_dirt_c` / `patch_leaves_c` |

  - **First sample: `ground_snow`** with `ground_path_snow` (the whole camp floor is these two). Preview in the hut
    on day 23 beside the five named, the creek and Ray's hut, at 1× and 1.5×. Stop for the user's verdict, then the
    three patches in one preview.
  - **Preview setup:** `/?debug` with the A23 save, Continue, close the card, then
    `window.dw.state.tick = 7 * 6000 + 1000` (day 23 by day; the ground re-bakes on the next frame). W1 adds the code;
    A25 adds no code.
- **A17 batch 2 is open** (2026-11-27, K4 done; answers your K4). **Approval authority: user**, in
  the game: first the sample, then the rest of the batch. Approving the sample does not approve the
  batch. Rules, references and *the closing* are as in *A17 is open* below (STYLE *Environment art*
  + *Key contract*, `art/palette.json`, alpha 0 or 255, match the approved E1–E7 and A17 art). The
  user chose a **stone and timber lodge** for Theo's house and **dropped the wave props** (DESIGN §26
  *Looks*). The rug is baked into the ground, as `furn_rug` is. Nothing is mirrored except the
  lodge roof ridge and trim, which work like `roof_ridge` and `roof_trim`.
  - **23 keys, all `placeholder` now** (the manifest holds the grey stand-ins; no atlas or
    `standins.json` change):

    | Keys | Source size, anchor | Where | Geometry |
    | --- | --- | --- | --- |
    | `lodge_wall_se`, `lodge_wall_sw` | 128 × 160, (0.5, 0.8) | every wall of Theo's house, outside and in (89 tiles) | the `wall_se` / `wall_sw` cell exactly: 128 × 64 base diamond, 96 source px high; faces line up with each other and the openings |
    | `lodge_door_se_fixed`, `_broken`; `lodge_window_se_fixed`, `_broken`; `lodge_window_sw_fixed`, `_broken` | 128 × 160, (0.5, 0.8) | Base 2's openings (2 doors se; windows se and sw). No lodge door sits in an `sw` wall, so there are no `sw` door keys | as `door_<run>_*` / `window_<run>_*`: fixed = the lodge wall boarded up, broken = a walkable gap with rubble |
    | `lodge_roof_top`, `lodge_roof_ridge`, `lodge_roof_trim` | 128 × 64 (0.5, 0.5); 96 × 64 (0.5, 0.75); 80 × 48 (0.5, 0.5) | Mission 2's closed roof (352 / 22 / 76 copies); the chimney stays `roof_chimney` | the same shapes as `roof_top`, `roof_ridge`, `roof_trim`; ridge and trim drawn as the `se` run and flipped for `sw` |
    | `concrete_wall_se`, `concrete_wall_sw` | 128 × 160, (0.5, 0.8) | the bunker room's inner walls (12 tiles; the house's outer wall stays lodge) | the wall cell; bare poured concrete |
    | `metal_wall_se`, `metal_wall_sw` | 128 × 160, (0.5, 0.8) | the garage (52,42, 7 × 7) and the generator shed (21,43, 5 × 4), 34 tiles | the wall cell; corrugated sheet metal on a low concrete-block footing |
    | `garage_door_sw` | 128 × 160, (0.5, 0.8) | the garage's west doorway, 3 tiles in a row (52,44–46) | an `sw` cell with the wall open: the shutter rolled into a box at the top, side rails, nothing low (walkable); ends cut straight so three join |
    | `shed_door_sw` | 128 × 160, (0.5, 0.8) | the shed's east doorway (25,44) | an `sw` cell: a door frame with the door hanging open against the jamb, the gap walkable |
    | `lodge_bed`, `lodge_sofa` | 128 × 88, (0.5, 0.64) | a bedroom (29,25); the big room (47,37) | the footprint of `furn_bed` |
    | `lodge_table` | 112 × 88, (0.5, 0.68) | the hall (33,35) | as `furn_table` |
    | `lodge_kitchen` | 96 × 112, (0.5, 0.85) | (29,37), against a wall | a counter with a sink and cupboards, waist high |
    | `lodge_shelves` | 80 × 160, (0.5, 0.88) | 3 copies, one in the bunker room | as `furn_shelves` |
    | `lodge_rug` | 160 × 80, (0.5, 0.5) | under the table (34,34), flat | as `furn_rug`: a flat decal, no height |

  - **First sample: `lodge_wall_se`** (it sets the lodge look and has the most copies). Preview in
    Mission 2 on the south front (y 39), with a survivor beside it and the roof open, and in Base 2
    beside a broken lodge window still drawn as a stand-in. Stop for the user's verdict. If the
    verdict changes the look, carry it into every other lodge prompt.
  - **Then, in one preview:** the other 22. In Mission 2, show the closed roof from outside, then
    open it by walking a survivor in to show the furniture and the bunker room, then the garage
    doorway and the shed. In Base 2, show one door and one window broken, and the same two fixed (`X`).
  - **Preview setup:** `/?debug` with a save of stage `done`, Continue, *Mission 2 (preview)* or
    *Base 2 (preview)*. `art/inbox/A17-K4/check-standins.mjs` (dev server on port 5391, output folder
    as its argument) starts both scenes, counts each key's sprites and takes shots. Stand-in
    baseline: Mission 2 lodge walls 56 se + 33 sw, concrete 9 + 3, metal 24 + 10, garage door 3,
    shed door 1, furniture 7 upright; Base 2 the same walls plus lodge door se broken 2, window se
    broken 3, window sw broken 4; no errors. Shots: `art/inbox/A17-K4/review/`.
  - **Paths:** `art/inbox/A17-2/env/<key>.png` at the exact size; prompts in
    `art/inbox/A17-2/prompt.txt`; review shots in `art/inbox/A17-2/review/`. After approval:
    `npm run art:pack -- A17-2`, status `final` in the same change, a PROVENANCE line, typecheck,
    unit tests and a Chromium check in Mission 2 and Base 2. Claim the manifest and atlas first
    (I hold neither).
  - **Prompts** (built-in imagegen, one call per sprite; add *the closing* to each). The **lodge
    look**, shared by every `lodge_*` wall, opening and roof prompt: "a wealthy prepper's stone and
    timber lodge in the woods: a waist-high base of grey fieldstone (#4b5358, #646e73, #818d91) with
    dark mortar, above it dark stained horizontal timber boards (#302724, #45362d, #5e4839), well
    built and only lightly weathered."
    - `lodge_wall_se`: Generate one isolated game sprite of one straight wall section in the lodge
      look, exactly one tile long, running down-right at the 2:1 isometric angle, matching the
      footprint and height of the reference `wall_se.png`: the fieldstone base and the timber
      boards above, a dark timber cap along the top, both ends cut straight so copies join into one
      continuous wall. No window, no door. The closing.
    - `lodge_wall_sw`: the same, running down-left (reference `wall_sw.png`); light from the same
      side as `lodge_wall_se`, not mirrored.
    - `lodge_door_se_fixed`, `lodge_window_se_fixed`, `lodge_window_sw_fixed`: the matching lodge
      wall with a dark timber door or a window, boarded over with nailed planks, faces lined up with
      the lodge wall. `_broken`: the same wall with the door or window smashed open into a walkable
      gap, splintered boards and stone rubble on the ground.
    - `lodge_roof_top`, `_ridge`, `_trim`: a dark grey metal standing-seam roof (#24272a, #363b3f,
      #4b5358) with even seams, in the shapes of `roof_top.png`, `roof_ridge.png`, `roof_trim.png`.
    - `concrete_wall_se`, `_sw`: one wall section of bare poured concrete (#646e73, #818d91,
      #a1adb0) with faint form-tie dots and seams, otherwise as the lodge wall of the same run.
    - `metal_wall_se`, `_sw`: one wall section of corrugated sheet metal (#3b4433, #505b40, #646e73,
      vertical ribs, a few rust streaks #704143) on a low grey concrete-block footing.
    - `garage_door_sw`: one tile of an open garage doorway in the corrugated metal wall, running
      down-left: the roll-up shutter rolled up into a box under the top edge, side rails, the
      opening clear down to the ground; ends cut straight so three copies make one wide doorway.
    - `shed_door_sw`: one tile of the corrugated metal wall, running down-left, with an open
      doorway and a plain metal door hanging open against its frame.
    - `lodge_bed`: a large wooden double bed with a grey wool blanket, slept in. `lodge_sofa`: a worn
      dark leather sofa. `lodge_table`: a long heavy timber dining table with two benches.
      `lodge_kitchen`: a timber kitchen counter with a steel sink and cupboard doors.
      `lodge_shelves`: a tall steel supply rack, mostly emptied, a few cans and a water jug left.
      `lodge_rug`: a flat woven rug in muted rust and grey, seen from above at the isometric angle,
      no height.
- **A21 Cass and Eli portraits** (2026-11-27, open; DESIGN §5, user). **Approval authority: user**, in
  the game (dialogue box and squad cards): first the sample **`portrait_fighter_neutral`**, then the
  rest in one preview. Approving the sample does not approve the batch. Every dialogue portrait must
  share one angle: **three-quarter, head and body turned toward screen right**, like the installed
  Ray, June and Theo portraits (`art/frames/ui/portrait_hunter_*`, `portrait_archer_*`,
  `portrait_tinkerer_*`). Cass's and Eli's current portraits are near-frontal; redraw them at that
  angle, keeping each identity, mood, crop, size and palette as now. Keys: `portrait_fighter_*` and
  `portrait_scout_*` (neutral, afraid, determined, hurt; 256) and `portrait_small_fighter_*`,
  `portrait_small_scout_*` (neutral, hurt; 72). Check the squad-card face crop (`squadPortrait`) still
  frames the face. Inbox `art/inbox/A21/ui/<key>.png`; install with `npm run art:pack -- A21`.
- **A17 is open** (2026-11-26, Z110 done; answers your K3). **Approval authority: user**, in the game:
  first the sample, then the rest of the batch. Approving the sample does not approve the batch.
  Rules: `art/STYLE.md` *Environment art* + *Key contract*; `art/palette.json`, alpha 0 or 255. Match
  the approved E1–E7 art in `art/frames/env/`: same pixel density, chunky hard clusters, no
  dithering, no outline halo, no cast shadows, overcast light.
  - **Batch: nine keys.** `fence`, `fence_broken` (new), `gate`, `solar_panel`, `inverter`,
    `generator`, `intercom`, `bunker_door`, `floor_concrete`. The rest of PLAN row A17 (garage and
    shed looks, the rich house's own walls, roof and furniture, wave props) has no keys yet and is
    **not** in this batch.
  - **Both fence runs:** code now mirrors `fence` and `fence_broken` (flipX) on the east and west
    sides, in Mission 2 and Base 2. Draw only the **se** run (down-right on screen). Keep the left/right
    face contrast weak so the mirrored piece still reads as overcast daylight.
  - **Fence geometry** (128 × 112, anchor 0.5, 0.714; tile centre at (64,80)): the base line runs
    from (32,64) to (96,96), the midpoints of the tile's up-left and down-right edges, so neighbours
    join 64 × 32 px apart. At most 48 source px above that line (waist high: it is cover, not a
    wall). Put a post at the tile centre. The four corners use the same se piece, which leaves a
    half-tile gap toward the side run: show a corner in the sample, and tell me if it needs its own key.
  - **First sample: `fence`** (the riskiest: about 160 copies). Preview in Mission 2 on the north
    run, a side run (mirrored) and one corner, beside a survivor. Stop for the user's verdict.
    If the feedback changes the look, carry it into the other prompts.
  - **Then**, in one preview: the other eight. Mission 2 shows all but `fence_broken`; Base 2 shows
    that at three gaps (north at (40,16), west at (18,36), east at (62,36)), with one barricade built
    on a gap so both read together.
  - **Preview setup:** `/?debug` with a save of stage `done`, Continue, *Mission 2 (preview)* or
    *Base 2 (preview)*. `art/inbox/A17-baseline/check-browser.mjs` already starts both scenes.
  - **Paths:** `art/inbox/A17/env/<key>.png` at the exact size; prompts in `art/inbox/A17/prompt.txt`;
    review shots in `art/inbox/A17/review/`. After approval: `npm run art:pack -- A17`, status
    `final` in the same change, a PROVENANCE line, typecheck, unit tests and a Chromium check in
    Mission 2 and Base 2.
  - **Prompts** (built-in imagegen, one call per sprite). *The closing*, added to every prompt:
    "Crisp hand-crafted native-resolution pixel art with sharp hard-edged pixel clusters, no
    dithering, even soft overcast daylight, serious muted survival game. Fixed 2:1 isometric camera.
    No cast shadow, ground, outline halo, text or scene; one object fully inside the canvas with
    margin and true transparency outside." Style references in `art/frames/env/`: `wall_se.png`,
    `barricade.png`, `cover.png`, `floor_wood.png`.

    `fence`: Generate one isolated game sprite of a straight section of a waist-high security fence
    around a prepper's estate, running down-right at the 2:1 isometric angle and exactly one tile
    long: a dark steel post (#363b3f, #4b5358) in the middle and close-set weathered timber boards
    (#45362d, #5e4839, #785c46) on two rails. Both ends are cut straight so copies join into one
    continuous fence. Sturdy and well built, no barbed wire. The closing.

    `fence_broken`: the same fence section smashed flat: two splintered post stumps at most ankle
    high at the same end points, and boards lying flat along the line, mostly within the tile. Same
    colours. It must read as an open, walkable gap, not as cover. The closing.

    `gate` (48 × 144, anchor 0.5, 0.95): Generate one tall square steel gate post of that fence, dark
    grey (#363b3f, #4b5358, #646e73) with a rust streak (#704143) and an empty hinge bracket. The
    same sprite stands at both sides of the opening, so it is symmetric. The closing.

    `solar_panel` (128 × 96, anchor 0.5, 0.667): Generate one ground-mounted solar panel on a low
    metal frame, tilted, its long edge running down-right, filling most of one isometric tile: dark
    blue-grey cells (#363b3f, #4b5358) in a pale frame (#818d91), several panes cracked and smashed.
    Seven stand in a row, so keep a small gap to the next. The closing.

    `inverter` (56 × 80, anchor 0.5, 0.9): Generate one waist-high weatherproof inverter cabinet on a
    short stand, pale grey (#818d91, #a1adb0), its door bashed in and hanging, cut cables (#24272a).
    No lights, no lettering. The closing.

    `generator` (128 × 112, anchor 0.5, 0.714): Generate one diesel generator on a skid, filling most
    of one isometric tile: a boxy dull olive-grey engine housing (#505b40, #565342) in a steel tube
    frame (#4b5358) with an exhaust pipe and a fuel cap. The closing.

    `intercom` (40 × 112, anchor 0.5, 0.95): Generate one thin metal post carrying a small weathered
    intercom box with a slotted speaker and one button (#646e73, #818d91, #24272a). Battery powered,
    no cable, no screen. The closing.

    `bunker_door` (128 × 160, anchor 0.5, 0.8): Generate one full wall tile with a heavy steel blast
    door set in its left long face, with the same block size, height and face lines as the reference
    `wall_se.png`: concrete (#646e73, #818d91) around a dark riveted door (#363b3f, #4b5358) with a
    wheel handle. Fully opaque. The closing.

    `floor_concrete` (128 × 64, anchor 0.5, 0.5): Generate one flat 2:1 isometric diamond floor tile
    of bare poured concrete (#565342, #646e73, #77745a), low contrast, faint stains and hairline
    cracks, seamless beside copies of itself, no border or edge shading, transparent corners.
- **A19 figures are open** (2026-11-26, Z112 done; answers your K2). **Approval authority: user**, in the
  game: each step below stops for the verdict, and approving a sample does not approve its batch.
  Rules: `art/STYLE.md` *Art spec*, *Drawing rules for every figure* and *Atlas contract*.
  - **Keys** (atlas `squatters`, both): `squatter` (every human enemy: Mission 2 squatters and Base 2
    raiders) and `squatter_turned` (the same person risen: same body and clothes, same letter of the
    **fresh** look of *Zombie decay*). One body for each; no variants.
  - **`squatter`**, per drawn facing (19 frames, 38 in all): `idle` 1; `walk` 4 (patrol, search, a
    raider's advance); `run` 4 (alert); `shot` 3 (pistol: aim, fire, recoil, two-handed like the
    survivors); `club` 3 (the swing that breaks a barricade or door in, in Base 2; the short plain
    club of *Held items*, in the right hand, never stowed on the body); `death` 4. A pistol is in the
    right hand or holstered outside the shot; say which you chose with the sample.
  - **`squatter_turned`**, per drawn facing (26 frames, 52 in all): `idle` 1, `shamble` 6, `reach` 6,
    `lurch` 6, `bite` 3, `death` 4, as every zombie key (limp and lopsided stance included, its own
    way, not one of bodies a/b/c). No weapon.
  - **Looks:** not settled in DESIGN beyond "hostile human squatters"; propose it with the sample. It
    must read apart from the survivors (Cass charcoal and olive, Eli blue-grey and navy) and from the
    zombie crowd at game size. Death rows: the survivor box for `squatter`, the zombie box for
    `squatter_turned`.
  - **Cell:** the sheet is at `scale: 1` with grey stand-ins. Set `atlases.squatters.scale` to 2 in
    the change that packs the first 2x art (128 × 128, anchor (64,112), about 96–100 source px tall);
    the packer redraws the other stand-ins.
  - **Order:** (1) `squatter` `idle_se_0` + `idle_ne_0`; (2) the rest of `squatter`; (3)
    `squatter_turned` idle SE + NE; (4) the rest of it. Until its SE idle is real art, a risen squatter
    keeps drawing as an ordinary crowd zombie (`hasArt` in `src/render/figure.ts`).
  - **Status:** `final` per key in the change that installs its last frame.
  - **Preview setup:** `/?debug` with a save of stage `done`, Continue, *Mission 2 (preview)*;
    *Base 2 (preview)* for raiders. To pose them, freeze `scene.tickOnce`, edit `scene.state`
    (an enemy's `path`, `act = {kind: 'shot'|'club', tick}`, `ai.mode`, `hp = 0`; push an enemy with
    `kind: 'zombie', turned: true` for the risen one) and call `scene.sync(1)`.
  - **Paths:** `art/inbox/A19/<key>/<anim>_<facing>_<n>.png`; install with `npm run art:pack -- A19`.
- **A19 Finish UI** (2026-11-26, done: installed by you; Z106 done). **Approval authority: user**, in the game. Besides the squatter sheets and the turned-squatter zombie in PLAN.md: **`cursor_finish_no`** (32 × 32, group `cursor`, hot spot 16,16): the normal pointer art with a red cross on top, shown while Finish is aimed at anything but a squatter about to turn; its grey stand-in already shows in game. **`icon_bar_finish`** (96 × 96, group `icon_bar`): the Finish button, matching the other bar icons. Inbox: `art/inbox/A19/ui/<key>.png`. Preview: Mission 2 (title with a `done` save, `?debug`); the button is on every survivor's bar there (`N`).
- **A18 Highlight icon** (2026-11-26, open): the key is **`icon_bar_highlight`** (96 × 96, group `icon_bar`), a grey stand-in for now. It is the action-bar toggle for Theo's enemy highlight (DESIGN §5): it shows every enemy as an outline through walls. Match the other `icon_bar` art; suggestion: a pair of glasses, or a figure outline seen through a wall. **Approval authority: user**, in the game. To see it before Theo exists: open `?debug`, set `dw.state.theoOnAir = true` and select a survivor. Inbox: `art/inbox/A18/ui/icon_bar_highlight.png`. `art/atlas/ui.png` and `ui.json` were rebuilt for the stand-in.
- **STOP the old A15 crop task (user, 2026-11-25).** Cancelled: do not finish it, discard any crops,
  install nothing from it, and release any A15 claim. Take the new **A15 Bio figures** item at the
  end of this list instead, starting with the Cass sample.
- Both handoff files were trimmed on 2026-11-24. The art rules from the old C1–C9 briefs now live in
  `art/STYLE.md` (*Drawing rules for every figure*, *Zombie crowd*, *UI art*, *Atlas contract*); that
  file owns the art rules.
- E1 environment probe and A12 Hold icon: done (installed 2026-11-25, see the Codex handoff).
  A key with a file in `art/frames/env/` replaces its grey stand-in in all three scenes; walls and
  trees fade to 40% in front of a survivor, so draw them fully opaque.
- **E2 woods** (2026-11-25, open; answers Codex's K1). **Approval authority: user**, from an in-game
  preview: first the sample, then the rest of the batch. Approving the sample does not approve the
  batch. Rules: `art/STYLE.md` *Environment art* + *Key contract*; palette `art/palette.json`
  (32 colours, alpha 0 or 255). Match the approved E1 art in `art/frames/env/`: same pixel density,
  chunky hard clusters, no dithering, no outline halo, no cast shadows, overcast light.
  - **First sample: `ground_dirt`** (128 × 64, anchor 0.5, 0.5). It is the riskiest piece: the code
    mixes dirt, leaves and moss in hashed patches, so its edges must sit seamlessly beside
    `ground_moss`. Preview it in Mission 1 and Base 1, mixed with the moss, beside Cass and Eli.
    Stop for the user's verdict before drawing the other seven.
  - **Then:** `ground_leaves`, `ground_path`, `tree_b`, `tree_c`, `bush_b`, `tent`, `campfire`, in
    that order, in one preview of all seven (the Intro camp for the tent and campfire, Mission 1 for
    the rest). If the sample's feedback changes the look, carry it into these prompts.
  - **Paths:** `art/inbox/E2/env/<key>.png` at the exact source size; prompts in
    `art/inbox/E2/prompt.txt`; review shots in `art/inbox/E2/review/`. After approval:
    `npm run art:pack -- E2`, set each key's manifest `status` to `final` in the same change, add a
    PROVENANCE line, then typecheck, unit tests and a Chromium render check in all three scenes.
  - **Ground tiles share the E1 moss's edge rule:** the outer ring of every ground tile uses the same
    dark base near `#4b4f49` as `ground_moss`, so any two tiles meet without a seam; each tile's own
    character lives toward the centre. Diamond exactly 2:1, flat, transparent corners.
  - **Prompts** (built-in imagegen, one call per sprite, as for E1):

    `ground_dirt`: Generate a single isolated game sprite, a full 2:1 isometric DIAMOND forest ground
    tile (128x64 source target). Exactly horizontal left/right tips and vertical top/bottom tips,
    straight 2:1 edges, flat top texture with zero visible thickness, transparent exterior. Damp
    northern woods: bare packed earth showing through thin moss, even soft overcast daylight, no
    raised objects or scene. All four edges have the same middle dark grey-green base near #4b4f49,
    shifting toward the centre into irregular low-contrast patches of damp grey-brown earth
    (#45362d, #5e4839, #565342) with a few tiny pebbles (#646e73, #77745a) and sparse moss flecks
    (#3b4433, #505b40). Uniform low contrast for legibility of characters and game overlays. No
    border, no edge shading, no shadows, no puddles, no bright bits or prominent repeat motif. Crisp
    hand-crafted native-resolution pixel art with sharp pixel clusters, serious muted survival game.
    One large diamond centered on canvas with margin. True transparent background.

    `ground_leaves`: the same frame and edge sentences as `ground_dirt`; centre: a loose litter of
    fallen dead leaves and spruce needles, small flat leaf shapes of 2–4 pixel clusters in muted rust
    and brown (#5e4839, #785c46, #957456, #77745a) with a few greyed olive leaves (#697653); no bright
    orange, no single large leaf.

    `ground_path`: the same frame and edge sentences; centre: a worn foot trail of compacted dull
    grey-brown earth (#565342, #5e4839, #77745a, #957456) running tip to tip in both directions (the
    code chains path tiles any way), soft ragged moss margins, a few flat stones, no wheel ruts, no
    footprints. Slightly lighter than `ground_dirt` so the route reads, still low contrast.

    `tree_b`: Generate one isolated game sprite of a single tall northern pine tree, in the same
    style, camera and palette as the approved spruce `tree_a` (foliage #292c24 #3b4433 #505b40 #697653
    #869169, trunk #45362d #5e4839 #646e73). A Scots-pine silhouette, clearly different from the
    spruce: a long bare grey-brown trunk for the lower third, then a few irregular flat-topped clumps
    of needles, one dead bare branch stub. Visible width about 0.45 of its height, source cell
    56x144, trunk foot centre at the placement anchor near the bottom (0.5, 0.92). Fully opaque body.
    No cast shadow, ground, other plants, outline halo, text or scene; one tree fully inside the
    canvas with margin and true transparency outside.

    `tree_c`: as `tree_b`, but a dead or dying birch: a pale weathered trunk (#c0c8c4, #a1adb0,
    #818d91) with dark bark marks (#363b3f), thin bare upper branches and a few sparse clumps of
    faded leaves (#77745a, #697653). Ominous, not cartoonish; same cell and anchor.

    `bush_b`: Generate one isolated game sprite of a single low wide northern-woods juniper or fern
    thicket, in the same style, view and palette as the approved `bush_a` (#292c24 #3b4433 #505b40
    #697653 #869169), clearly a different plant: spiky or frond-like clumps instead of round leaves, a
    little darker and more ragged. Dense silhouette that can hide a crouched figure, about 1.6 times
    as wide as high, lowest fronds a little in front of the ground contact point; source cell 80x52,
    anchor (0.5, 0.75). No berries, flowers, outline halo, cast shadow, ground, props or scene; a
    single plant fully inside the canvas with margin and true transparency.

    `tent`: Generate one isolated game sprite of a small worn two-person ridge tent pitched in the
    woods, 2D pixel art for a fixed 2:1 isometric camera, the ridge running down-right on screen.
    Faded olive-drab canvas (#505b40, #697653, #3b4433) with a few patched, mud-stained panels
    (#565342, #77745a), a dark open flap on the front gable (#24272a), taut guy lines to small pegs, a
    sagging middle. Lived-in, not military-new; no logos or text. Source cell 160x112, footprint
    centre at the anchor (0.5, 0.8), fully opaque. No cast shadow, ground, campfire, people, outline
    halo or scene; one tent fully inside the canvas with margin and true transparency.

    `campfire`: Generate one isolated game sprite of an unlit campfire pit for a fixed 2:1 isometric
    camera: a ring of 7–9 grey stones (#4b5358, #646e73, #818d91) around a small pile of crossed,
    half-burnt logs (#302724, #45362d, #5e4839) with charred ends on a bed of dark ash (#24272a,
    #363b3f). No flames, glow or smoke (the code draws the fire and its light). Source cell 64x48,
    ring centre at the anchor (0.5, 0.7). No cast shadow, ground, outline halo or scene; one fire pit
    fully inside the canvas with margin and true transparency.

- **Maps are 64 × 64 since Z77** (2026-11-25): the Mission 1 house is now at tiles 25–38 × 25–35 and the start at (30, 45); a shed stands at 50–55 × 44–48. Any preview shot framed on old tile numbers needs +16.
- **A13 Bond icon** (2026-11-25, open; Z76 done): the key is **`icon_bar_bond`** (96 × 96, group
  `icon_bar`, like every other bar icon; not `icon_action_bond` as first written), grey stand-in in
  `art/frames/ui/`. Two figures back to back, UI-kit style (DESIGN §23). The button shows on Cass's and
  Eli's bars in Mission 1 and Base 1 and greys out once used. **Approval authority: user**, in the game.

- **E3 house** (2026-11-25): Codex started it on its own, using the *Key contract*. The user approved
  the `floor_wood` sample and the full preview is in progress in `art/inbox/E3-full/`. No Claude brief
  is needed. Roof side faces stay code (STYLE *Key contract*), so E3 is `roof_top` only.
- **E4 props** (2026-11-25, open). Start it **after E3 is installed**, so the preview shows the final
  house. **Approval authority: user**, from an in-game preview: first the sample, then the rest of the
  batch. Approving the sample does not approve the batch. Rules: `art/STYLE.md` *Environment art* +
  *Key contract* (sizes and anchors there and in `art/manifest.json`); palette `art/palette.json`
  (32 colours, alpha 0 or 255). Match the approved E1-E3 art: same pixel density, chunky hard
  clusters, no dithering, no outline halo, no cast shadows, overcast light. Gore is mature and visible
  (STYLE *Gore*), but muted: no red outside blood pixels, no saturated colour.
  - **First sample: `crate_closed`** (64 × 56, anchor 0.5, 0.8). It is the prop seen most often and it
    sets the props' scale against the figures. Preview it in Mission 1 at several crate spots
    (outdoors, the shed, inside the house with the roof opened by the debug hook), beside Cass and
    Eli. Stop for the user's verdict before drawing the rest.
  - **Then**, in one preview: `crate_open`, `stove`, `spike_armed`, `spike_spent`, `noise_can`,
    `barricade`, `body`, `blood_a`, `blood_b`, `blood_c`, `cover`. Show the crates, body and blood in
    Mission 1; the stove (on the E3 wood floor), traps and barricade in Base 1. Set the trap and
    barricade states through the debug hook. `cover` is on no map today: show it on a test tile and
    say so. If the sample's feedback changes the look, carry it into these prompts.
  - **Paths:** `art/inbox/E4/env/<key>.png` at the exact source size; prompts in
    `art/inbox/E4/prompt.txt`; review shots in `art/inbox/E4/review/`. After approval:
    `npm run art:pack -- E4`, set each key's manifest `status` to `final` in the same change, add a
    PROVENANCE line, then typecheck, unit tests and a Chromium render check in Mission 1 and Base 1.
  - **Swaps:** the code swaps `crate_closed` / `crate_open` and `spike_armed` / `spike_spent` in
    place, so each pair shares its footprint and base outline exactly; only the top changes.
  - **Flat pieces** (`spike_*`, `body`, `blood_*`) lie on the ground at 2:1 iso foreshortening, with
    no height or cast shadow. Code draws them under the figures.
  - **Prompts** (built-in imagegen, one call per sprite, as for E1-E3). Shared closing sentence for
    every prompt, called *the closing* below: "Crisp hand-crafted native-resolution pixel art with
    sharp hard-edged pixel clusters, no dithering, even soft overcast daylight, serious muted
    survival game. Fixed 2:1 isometric camera. No cast shadow, ground, outline halo, text or scene;
    one object fully inside the canvas with margin and true transparency outside."

    `crate_closed`: Generate one isolated game sprite of a small closed wooden supply crate for a
    fixed 2:1 isometric camera, about knee-high to a standing survivor. Weathered rough-sawn planks
    (#45362d, #5e4839, #785c46, #957456) with two darker cross battens (#302724), a few dull iron
    corner brackets (#4b5358, #646e73), damp grey at the bottom edge. Lid shut, no labels, stencils
    or logos. Source cell 64x56, footprint centre at the anchor (0.5, 0.8), fully opaque. The closing.

    `crate_open`: the same crate as the approved `crate_closed`, same footprint, outline and planks,
    with the lid pried off and leaning against one side, showing an empty dark interior (#24272a,
    #302724) and a little loose straw (#ad9a67, #77745a). Nothing inside (the code shows the loot).
    Same cell and anchor. The closing.

    `stove`: Generate one isolated game sprite of an old cast-iron wood-burning kitchen stove for a
    fixed 2:1 isometric camera, standing on a cabin floor: a squat iron box on short legs, two round
    hob plates on top, a small firebox door on the front, a short black stovepipe rising from the back.
    Iron in #24272a, #363b3f, #4b5358, #646e73, with faint rust (#5e4839, #785c46). Cold and unlit:
    no flames, glow or smoke (the code draws the fire and its light). Source cell 96x112, foot
    centre at the anchor (0.5, 0.85). No pots, food or furniture. The closing.

    `spike_armed`: Generate one isolated game sprite of a shallow spike-pit trap seen flat on the
    ground at a 2:1 isometric angle: a small oval of freshly dug dark earth (#302724, #45362d) with a
    rim of loose soil (#5e4839, #565342) and 5-7 sharpened wooden stakes (#785c46, #957456, pale cut
    tips #ae8b66) angled upward from inside. Fits well inside one ground tile; source cell 96x48,
    centre at the anchor (0.5, 0.5); low, no tall parts. The closing.

    `spike_spent`: the same pit, outline and rim as the approved `spike_armed`, with most stakes
    snapped or pushed flat and a dark dried stain (#382a2d, #543437) in the pit. Same cell and
    anchor. The closing.

    `noise_can`: Generate one isolated game sprite of an improvised noise trap for a fixed 2:1
    isometric camera: a short stick driven into the ground with a cord strung from it and four or five
    dented tin cans tied on, hanging. Stick #5e4839 #785c46, cord #77745a, cans dull tin (#646e73,
    #818d91, #a1adb0) with a little rust (#785c46). Small and readable; source cell 40x56, the
    stick's foot at the anchor (0.5, 0.85). The closing.

    `barricade`: Generate one isolated game sprite of a makeshift barricade segment for a fixed 2:1
    isometric camera: rough planks and a bent sheet of corrugated scrap metal nailed across two short
    posts, with one plank braced on the ground. Wood #45362d #5e4839 #785c46, metal #4b5358 #646e73
    #818d91 with rust #785c46. About waist-high to a survivor; compact and roughly symmetric, so it
    reads the same whichever way the next segment runs. Source cell 96x64, foot centre at the anchor
    (0.5, 0.8), fully opaque. The closing.

    `body`: Generate one isolated game sprite of a dead zombie lying face down on the ground, seen at
    a 2:1 isometric angle, body running left to right across the canvas: torn, muddied, muted
    clothes (#3b4433, #565342, #45362d), grey decayed skin (#818d91, #646e73), a little dark dried
    blood (#543437, #704143) at the head. One generic body that suits any of the zombie looks; flat
    on the ground, no height or shadow. Source cell 68x28, centre at the anchor (0.5, 0.5). The
    closing.

    `blood_a` / `blood_b` / `blood_c`: Generate one isolated flat ground decal of blood, foreshortened
    2:1 as if lying on the ground, in muted dark reds only (#382a2d, #543437, #704143, #8d5050): no
    bright or saturated red, no puddle highlight. `blood_a` 88x40: a pool with a short smear;
    `blood_b` 64x32: a small splatter with a few drops; `blood_c` 104x44: a long drag smear. Ragged
    hard-edged pixel outlines, centre at the anchor (0.5, 0.5). The closing.

    `cover`: Generate one isolated game sprite of a low cover piece for a fixed 2:1 isometric camera:
    a short stack of split logs and old planks, about knee-high, that a crouched figure can hide
    behind. Wood #302724 #45362d #5e4839 #785c46, a little moss #505b40. Compact and roughly
    symmetric; source cell 88x48, foot centre at the anchor (0.5, 0.8), fully opaque. The closing.

- **A14 Ray and June** (2026-11-25, open after E4 or when the user says). **Approval authority:
  user**, from an in-game preview. Briefs: `DESIGN-characters.md` *Ray Bluestone (`hunter`)* and
  *June Bluestone (`archer`)*, plus its mirror rule and sheet checklist; `art/STYLE.md` figure rules.
  Same frame sets as Cass and Eli (walk, run, crouch, crawl, melee, pistol shot), plus a **bow shot**
  (draw and release, bow in the right hand) for both, a **hatchet** swing for Ray and a **war club**
  swing for June. Portraits in the four moods (neutral, afraid, determined, hurt) like Cass and Eli.
  Two small sprites: `arrow_fly` (an arrow in flight, drawn pointing right; the code rotates it) and `arrow_ground` (an arrow lying on a tile).
  Three bar icons (Z80, 96 × 96, group `icon_bar`, UI-kit style like `icon_bar_club`): `icon_bar_bow`, `icon_bar_hatchet`, `icon_bar_warclub`; grey stand-ins in `art/frames/ui/`.
  Keys (stand-ins installed by Z79, all `placeholder` in `art/manifest.json`): figures `hunter` and `archer` (2x sheets, atlases `hunter`/`archer`; anims `idle` 1, `walk` 4, `run` 4, `crouch` 4, `crawl` 4, `hold` 1, `work` 2, `death` 4, `pistol_shot` 3, `bow_shot` 3, plus `hatchet` 3 for Ray and `club` 3 for June); portraits `portrait_<hunter|archer>_<neutral|afraid|determined|hurt>` 256 and `portrait_small_<hunter|archer>_<neutral|hurt>` 72; env keys `arrow_fly` 48 × 16 and `arrow_ground` 48 × 20 (source px, anchor 0.5, 0.5). Install with `npm run art:pack`, which replaces the stand-ins. Respect notes: no feathers on
  either, no pink or purple on June; her face paint is a red band across the eyes and three black
  chin lines.

- **A15 Bio figures, new generation** (2026-11-25, open now; replaces the cancelled crop brief;
  DESIGN §24). The old crop plan can't give four matching figures: Cass's and Eli's sources are small
  sprites, while Ray's and June's are detailed, and those show the chest pistol. **Approval authority:
  user**, on the Bios page in game: first the sample **`bio_fighter`** (Cass) beside the grey
  placeholders, then `bio_scout`, `bio_hunter`, `bio_archer` in one preview with a shot of every tab.
  Approving the sample does not approve the batch. If the sample's feedback changes the look, carry
  it into the other three prompts.
  - **Rules:** four figures in the **same quality, size and detail**, in the style of the A14 sources
    (`art/inbox/A14-idles-r1/source/ray.png` and `june.png`, front figure): readable faces,
    fabric folds and camo. **No pistol, holster or gun on the chest or anywhere on the body in
    these images.** The cards and the in-game sprites keep it; only the bios leave it out. Pose:
    **three-quarter front, facing down-right like `idle_se`**, neutral stand, arms relaxed, both
    hands empty; bows and arrows only as the quiver on the back. Identity from the
    `DESIGN-characters.md` card and `art/frames/<kind>/idle_se_0.png`, so each still reads as the
    approved character.
  - **Canvas and scale:** each key is 384 × 512 (manifest group `bio`, 1x, standalone), with a
    transparent background (alpha 0 or 255), project palette per `art/STYLE.md`. One shared scale:
    crown to sole is **496 px for Eli and Ray (180 cm), 469 px for Cass (170 cm) and 455 px for June
    (165 cm)**. Soles sit on row 504, and each figure is centred horizontally. June is 15: slighter
    and younger-looking than the adults, not just a shorter adult. Generate large, then downscale
    and normalise like the A14 idles (`A14-idles-r1/source/prepare-idles.py`). The page will show
    these at 1:1 (Claude's Z86 makes the figure card half the page).
  - **Paths:** `art/inbox/A15/bio/<key>.png`; prompts in `art/inbox/A15/prompt.txt`; review shots
    in `art/inbox/A15/review/`. After approval: pack, set each manifest `status` to `final`, add a
    PROVENANCE line, then typecheck, unit tests, and a Chromium check of the Bios page (title with a
    Base 1 save, every tab).
  - **Prompts** (built-in imagegen, one call per figure, with the A14 reference attached). Shared
    closing, called *the closing* below: "Single full-body character, head to boots, standing in a
    relaxed neutral pose, three-quarter front view facing down-right (toward the viewer's right),
    arms hanging naturally at the sides, both hands empty. Detailed hand-crafted pixel art in exactly
    the style, detail and rendering of the attached reference (readable face, fabric folds, worn and
    muddy after 30 days in the woods), even soft overcast light, serious muted survival game. No
    pistol, no holster and no gun anywhere on the chest or body. No weapon in the hands. No cast
    shadow, ground, text, outline halo or scene. One figure fully inside the canvas with margin,
    true transparent background."

    `bio_fighter` (sample): "Cass Mireles, a woman of 34, about 170 cm, lean and strong, square
    shoulders, straight posture. Oval face, olive-brown skin, dark brown eyes, straight brows, level
    mouth, calm. Dark brown hair with a short neat centred fringe and one low braid down the back.
    Charcoal-grey long-sleeve top, sleeves pushed to the forearms. A centred olive chest rig with
    empty pouches (no holster). Plain canvas belt with a centred buckle and two matching ammo
    pouches, one at each hip. Dark olive-drab utility trousers with matching thigh pockets, a matching
    knife sheath on each thigh (handles forward), knee braces on both knees. Dark tan lace-up boots.
    Dark olive, charcoal and tan; dull grey metal; no red." The closing.

    `bio_scout`: "Eli Varga, a man of 24, about 180 cm, wiry and long-limbed, narrow hips, a distance
    runner. Narrow sun-weathered face, light-brown skin, grey-green eyes, short evenly trimmed
    light-brown beard, straight nose. Sandy-brown hair under a centred cap with a single-colour cap
    band. Faded blue-grey running jacket zipped to the collarbone, full sleeves. A centred hydration
    vest with two matching water bottles on the chest and a matching pouch on each side of the zip. A
    heart-rate strap across the chest, no watch. Long dark navy running trousers, trail running
    shoes. Blue-grey, navy, sand." The closing.

    `bio_hunter`: "Ray Bluestone, a Dakota man of 40, about 180 cm, broad and solid, heavy shoulders,
    a slight belly; the same man as the reference. Wide weathered face, high cheekbones, brown skin,
    deep crow's feet, tired brown eyes, a month-old short dark beard, an old scar across the bridge of
    the nose. Black hair greying at both temples in a short braid at the back. Brown-grey woodland
    camo softshell jacket over a grey fleece, zipped to the chest. A headlamp hanging at the neck and
    a small blue-and-white beaded keychain on the zip pull. The quiver of black carbon arrows on his
    back, fletching just showing above one shoulder. Camo pants with knee patches, tall muddy rubber
    boots, black fingerless gloves. Bare head." The closing.

    `bio_archer`: "June Bluestone, a Dakota girl of 15, about 165 cm, slighter and younger than an
    adult, wiry and quick; the same girl as the reference. Round expressive face, brown skin, dark
    eyes, a grin. Face paint: a red ochre band straight across both eyes and cheekbones, and three
    thin black lines down the chin. Long black hair in one thick braid down the back, wrapped in red
    wool with a blue-and-white beaded tie. Beaded blue-and-white earrings. Her dad's oversized camo
    jacket, sleeves rolled to the same height, red and blue ribbon-work trim down the sleeves, over a
    dark grey hoodie. A knife in a porcupine-quill sheath across the front of the belt. The
    rawhide-and-wool quiver on her back, arrows just showing above one shoulder. Camo pants tucked
    into high-top beaded moose-hide moccasins. No pink or purple, no feathers in her hair." The
    closing.

- **A16 Theo art** (2026-11-25, open now for the reference and the sample; DESIGN §5, §25;
  PLAN A16). **Approval authority: user.** Brief: `DESIGN-characters.md` *Theo Nakamura (`tinkerer`)*
  and its approved *Physical description*, plus the mirror rule and sheet checklist; `art/STYLE.md`
  figure rules and *Bio figures*.
  - **Order and gates.** Theo's keys do not exist yet: Claude's Z90 adds the `tinkerer` figure,
    atlas and portrait stand-ins, and Z89 adds `bio_tinkerer`. Until they land, nothing can be
    previewed in the game, so:
    1. **Now:** one detailed reference figure (front three-quarter, like the A14 idle sources) for
       the user to approve as a review shot. Approving it fixes his look; nothing is installed.
    2. **After Z89:** `bio_tinkerer`, approved on the Bios page.
    3. **After Z90:** the sheets and portraits, approved from an in-game preview. **Rig** and any
       extra animation wait for Z91; Claude will add the keys and tell you.
  - **Look (from the approved card):** a man of 31, about 175 cm, thin, narrow shoulders, a little
    stooped, long thin arms; clearly the least fit body on the roster. Narrow face, light skin, dark
    eyes behind **round wire-rimmed glasses worn level**, short even stubble grown over a month, a
    worried line between the brows. Black hair, centre-parted, a bit overgrown and untidy. Charcoal
    zip-up hoodie, hood down, zipped to the chest, sleeves too long and pushed to the same height;
    dark jeans; plain off-white sneakers. Worn and a month dirty, but less weathered than Ray (he was
    indoors). Gear: pistol holster centred on the chest, grip up; small grey backpack centred with a
    coil of wire at its bottom centre; two matching tool pouches at the hips; the folding
    **entrenching shovel** held in the right hand when used, left hand empty in the neutral pose.
    Colour: charcoal, navy, off-white; one orange paracord accent on the zip pull, centred. Mirror
    rule applies: nothing on one side only.
  - **Keys (to come; names fixed now):** figure `tinkerer` (2x sheet, atlas `tinkerer`; anims as
    Cass and Eli: `idle` 1, `walk` 4, `run` 4, `crouch` 4, `crawl` 4, `hold` 1, `work` 2, `death` 4,
    `pistol_shot` 3, plus `shovel` 3, the melee swing); portraits
    `portrait_tinkerer_<neutral|afraid|determined|hurt>` 256 and
    `portrait_small_tinkerer_<neutral|hurt>` 72; `bio_tinkerer` 384 × 512 (group `bio`). His walk
    and run are the slowest on the roster: a slightly awkward, effortful gait, not a soldier's.
  - **Bio figure:** the A15 rules (no pistol or holster in the bio image; three-quarter front facing
    down-right; hands empty; transparent). Shared scale: **175 cm = 482 px crown to sole**, soles
    on row 504, centred. Prompt: "Theo Nakamura, a man of 31, about 175 cm, thin and slightly
    stooped, narrow shoulders, long thin arms, not athletic. Narrow face, light skin, dark eyes
    behind round wire-rimmed glasses, short even stubble, a worried line between the brows. Black
    centre-parted hair, a bit overgrown. Charcoal zip-up hoodie zipped to the chest, hood down,
    sleeves too long and pushed up evenly, an orange paracord zip pull. Small grey backpack on his
    back with a coil of wire at the bottom. Two matching tool pouches at the hips. Dark jeans,
    off-white sneakers. Charcoal, navy, off-white." Then *the closing* from A15.
  - **Paths:** `art/inbox/A16/` (`reference/`, `bio/`, `review/`, `prompt.txt`). After each
    approval: pack, set manifest `status` to `final`, add a PROVENANCE line, typecheck, tests and the
    Chromium check named for that step.
- **E7 is open** (2026-11-26, Z104 done). Keys, all `env`, 2x, source px; stand-ins show the intended footprint. **Walls:** `wall_se_beam`, `wall_se_boarded`, `wall_sw_beam`, `wall_sw_boarded` 128 × 160, anchor (0.5, 0.8), faces exactly on `wall_se` / `wall_sw` (beam: a vertical post on the long face; boarded: weathered logs with a boarded patch). **Roof** (drawn on top of the `roof_top` tiles at roof height, all in the roof container that fades): `roof_ridge` 96 × 64, anchor (0.5, 0.75), one per tile along the ridge, drawn for a ridge running down-right (se) and joining its neighbours 32 × 16 world px apart; `roof_trim` 80 × 48, anchor (0.5, 0.5), one per tile edge, centred on the edge midpoint, also drawn running se. Code mirrors both (flipX) for sw runs, so keep them symmetric under that mirror apart from the run direction. `roof_chimney` 48 × 128, anchor (0.5, 0.9), foot on the roof surface. **Steps:** `house_steps` 96 × 64, anchor (0.5, 0.62), centred 0.7 tile outside the front door, the door's wall face on the sprite's upper-right side. **Furniture** (wall-side; code pushes each 0.3 tile toward its wall, which for all five is up-left or up-right on screen, so draw each centred and seen from the room): `furn_bed` 128 × 88 (0.5, 0.64), `furn_table` (table with chairs) 112 × 88 (0.5, 0.68), `furn_shelves` 80 × 160 (0.5, 0.88), `furn_cupboard` 96 × 160 (0.5, 0.85), `furn_woodpile` 96 × 80 (0.5, 0.7), `furn_rug` 160 × 80 (0.5, 0.5) flat, baked into the floor. All opaque; they block nothing and must not read as cover. Rules, paths and approval as in the E5–E7 item; first sample: the roof ridge on the Mission 1 house. A code test counts env keys, so keep the key names.
- **E6 is open** (2026-11-26, Z103 done). Keys, all `env`, 2x, source px, anchor (0.5, 0.93), trunk foot on the anchor: `tree_pine_a` / `tree_pine_b` 128 × 352, `tree_birch` 112 × 336, `tree_snag` 80 × 320. Opaque (code fades them to 40%), crowns narrow enough that ground shows between neighbours: the stand-ins show the intended silhouette. The same sprites form the border outside the map, where code fades them into mist; draw nothing extra for that. Rules, paths and approval as in the E5–E7 item; first sample: one tall pine in Mission 1 beside the old trees. A code test counts env keys, so keep the key names.
- **E5 is open** (2026-11-26, Z102 done). Keys, all `env`, 2x, source px, anchor x 0.5: `patch_dirt_a` / `patch_leaves_a` 256 × 128, `_b` 192 × 112, `_c` 320 × 144 (anchor y 0.5; irregular ragged edge, alpha 0 or 255, the art staying inside the cell's inscribed ellipse, which placement keeps off paths); `scatter_tuft_a` 40 × 32 and `_b` 48 × 36 (y 0.8); `scatter_fern_a` 64 × 44, `_b` 56 × 40 (y 0.75); `scatter_rocks` 56 × 36 (y 0.7); `scatter_branch` 80 × 32 (y 0.5); `scatter_mushrooms` 32 × 28 (y 0.75); `scatter_stump` 48 × 36 (y 0.7). `ground_path` is redrawn under its existing key. Patches draw over the ground, scatter over patches; all are baked once, never mirrored or rotated.
- **Visual pass E5–E7** (2026-11-26, grilled with the user; E7 **not open yet**). Rules:
  `art/STYLE.md` *Environment art* → *Visual pass*; rows in `PLAN.md`. Each batch opens when its code
  unit (Z102, Z103, Z104) has installed the manifest keys and grey stand-ins; I will mark it open here.
  Approval authority: the user, in the game, first the sample, then the batch. Match the approved
  E1–E4 art (palette, 2× source, alpha 0 or 255, overcast light, no cast shadows).
  - **E5 ground:** a new seamless `ground_path` (worn earth, no star motif), 6 patch decals (3 dirt,
    3 leaf litter, irregular, larger than a tile), 8 scatter pieces (2 tufts, 2 ferns, rocks, branch,
    mushrooms, low stump). Sample: one dirt decal on moss beside a survivor.
  - **E6 tall trees:** 2 pines, 1 birch, 1 dead snag, about 3.5× a survivor's height; E2 trees stay.
    Sample: one tall pine in Mission 1 beside the old trees.
  - **E7 house:** roof ridge + eave trim, chimney, 2 wall variants per direction, porch steps, 6
    wall-side furniture pieces (bed, shelves, table with chairs, cupboard, woodpile, rug). Sample: the ridge on
    the Mission 1 house.

## Taken from Codex
- K4 A17 remaining estate art (2026-11-27), done: the item *A17 batch 2 is open* under *Requests for Codex*.
- K2 A19 figure wiring and brief (2026-11-26), done: the item *A19 figures are open* under *Requests for Codex*.
- K3 A17 estate art brief (2026-11-26), done: the item *A17 is open* under *Requests for Codex*.
- K1 E2 woods brief (2026-11-25), done: the item *E2 woods* under *Requests for Codex* above.
