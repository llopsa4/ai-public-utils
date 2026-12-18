# Slice level spec: the jungle camp and the rice-store tunnel

PLAN unit S9, written by Claude on 2026-12-10. It is the layout S10 builds (DESIGN §18). The
user settled these points in the S9 grilling:

- The sabotage target is a **rice store** in the tunnel. Khai was told it is guerrilla supply.
- A careful first stealth run takes **8–12 minutes**.
- After planting the charge, Khai leaves by a **separate exit shaft**. There is no timer.
- The one radio call happens **in the rice store**.

Status: **approved for S10 on 2026-12-10.**

## Conventions

- Metres, Godot axes: +X east, +Y up, **−Z north**. Points are `[x, y, z]`. A point on the surface
  has y = 0. The tunnel floor is y = −4.
- Each guard route is listed in walking order and **loops back to its first point**, because
  `guard.gd` wraps the index. A back-and-forth route therefore lists its way back explicitly.
  Every leg is a straight line along open ground or a corridor, since guards have no navigation.
- Tuning values in this spec match the data files as of S7. The guerrilla sees 12 m at 42°. The
  sentry sees 13 m at 18°, and his lamp pool lies 6 m ahead with a 2.5 m radius. Calls reach 20 m,
  and a gong reaches 40 m. Khai stands 1.7 m tall, crouches at 1.1 m and crawls at 0.7 m.
- The ids here (`P1`, `S1`, `G1`, `CP1`, …) are the names to use in `data/levels/slice.json` and
  `data/guards.json`, with route ids written `slice_p1` and so on.

## Overview

```
 N (−Z)                                                     tunnel, y = −4 (below and north)
 ┌──────────────────── dense jungle (impassable) ───────────┐
 │ G3                                                        │   T1 landing (20,−48)  CP2, R3
 │ G3   ·P5·····················[TM]·                        │      │ crawl section z −52..−55
 │ G3          H2 (stilts)        H4 cmd hut  C3             │   T2 junction (20,−62)  S1 ◄ facing W
 │ G3  H1 (stilts)   C1             P3 loop    C4           │   ╱ west        │ north     ╲ duct
 │ G3   P4 loop     drill yard       H3 cook, fire, R1       │  T3 rest (8,−64)  │       crawl duct z −72
 │ G3 ditch╫       P2 loop                                    │   P6, A1, R2     │          │
 ├─culvert╫──── hedge 2 m ───[ gate ]──── hedge ───[ gap ]─G2─┤  passage z −78 ──┴──► T4 rice store
 │     ditch    ·P1·································          │                     (32,−80)  S2 ◄ W
 │  rubber rows       G1                     rubber rows      │                        │ exit
 │                     start ▲ CP0                            │                    shaft up (42,−84)
 └───────────────────────── S (+Z) ─────────────────────────┘                     END
```

The play space has three parts, in order:

1. The **jungle approach**, a rubber-plantation edge (z +4 to −13).
2. The **camp**, behind a hedge line (z −14 to −48). There are three ways in.
3. The **tunnel**, four chambers at y = −4 under and north of the camp. It has two routes to the rice
   store and a crawl duct that bypasses its sentry.

Surface bounds are x −32 to 32, z +4 to −50. Dense jungle and trunk clusters close every edge.

## 1. Jungle approach (z +4 to −13)

- **Start:** `[0, 0, 2]`, facing north. **CP0** is at the start.
- **Rubber rows:** trunks 0.4 m wide, in rows every 4 m from x −24 to 24 and z −2 to −10. They give
  cover from sight, but a guard sees between them along a row. Undergrowth on the outer flanks
  (x beyond ±24) blocks movement.
- **G1 tall grass:** x −10 to −4, z −5 to −9. A hiding spot for Khai crawling and for bodies.
- **Irrigation ditch:** 1.4 m wide and 1.2 m deep (floor y = −1.2). It runs north along x = −19
  from z −4 to z −26 and passes under the hedge through the culvert (§2). Crouching in the ditch
  hides Khai from surface sight beyond 3 m. The ditch is a body hiding spot along its length.
- **P1 (guerrilla):** route `slice_p1` = `[−22, 0, −11]`, `[22, 0, −11]`, `[−22, 0, −11]`. He walks
  the inside of the hedge line, and his cone sweeps the approach and all three entries in turn.

## 2. The hedge line (z −14) and the three ways in

The hedge is a bamboo-and-thorn barrier 2 m high and 1 m thick. It blocks movement and sight, and
it runs across the whole width.

| Entry | Where | What it asks of the player |
|---|---|---|
| **Gate** | gap x −1 to 3 | Fast and central, but it opens onto the drill yard and P2's loop. |
| **Culvert** | ditch at x −19 | Crawl only (0.8 m high, 3 m long). It is slow and safe, and it comes out by P4's loop. |
| **East gap** | collapsed hedge, x 23 to 25 | Screened by **G2** tall grass (x 22 to 27, z −12 to −20). It opens beside the cook shelter and P3. |

**CP1** is a trigger strip just inside the hedge, across the full width at z −15 to −17. On death,
Khai respawns at the entry he used: gate `[1, 0, −16]`, culvert `[−19, −1.2, −17]` (in the ditch)
or east gap `[24, 0, −17]`.

## 3. The camp (z −16 to −48)

### Structures

| Id | What | Centre and size | Notes |
|---|---|---|---|
| H1 | Sleeping hut on stilts | `[−16, 0, −28]`, 8 × 5 m | The floor is 0.8 m up. Khai can crawl under it, and it is a body hiding spot. |
| H2 | Sleeping hut on stilts | `[−4, 0, −38]`, 8 × 5 m | As H1. |
| H3 | Cook shelter | `[12, 0, −24]`, 6 × 4 m | A roof on posts with no walls, so it is no cover. The fire pit lights a 3 m pool (visual only, no detection effect). **R1** ration lies here at `[14, 0, −23]`. |
| H4 | Command hut | `[16, 0, −38]`, 6 × 6 m | Solid walls and a doorway on its west side. Inside are a table and an unused field radio set. It is cover to walk around, not a hiding spot. |
| Drill yard | Open ground | x −2 to 8, z −18 to −30 | Bare and exposed. |
| C1–C4 | Crates, rice-straw stacks, a woodpile (1.2 m, crouch cover) | C1 `[4, 0, −30]`, C2 `[−10, 0, −22]`, C3 `[23, 0, −30]`, C4 `[8, 0, −43]` | Each is about 2 × 1 m. |
| G3 | Tall grass strip | x −30 to −24, z −18 to −46 | A safe western crawl lane and a body hiding spot. |
| TM | Tunnel mouth | trapdoor at `[20, 0, −46]` | A trapdoor hidden in a bamboo thicket north of H4. Interact while standing or crouching, then climb down to T1. |

### Camp guards

All four are guerrillas. Routes are on y = 0.

| Id | Route `slice_…` | Covers |
|---|---|---|
| P2 | `[1, 0, −18]`, `[1, 0, −30]`, `[−8, 0, −30]`, `[−8, 0, −18]` | The gate and the drill yard. |
| P3 | `[24, 0, −18]`, `[24, 0, −33]`, `[12, 0, −33]`, `[12, 0, −28]`, `[12, 0, −33]`, `[24, 0, −33]` | The east gap, the cook shelter and H4's south side. |
| P4 | `[−22, 0, −20]`, `[−22, 0, −44]`, `[−10, 0, −44]`, `[−10, 0, −24]` | The culvert exit, and the H1 and G3 edge. |
| P5 | `[−8, 0, −46]`, `[26, 0, −46]`, `[−8, 0, −46]` | The north edge and the tunnel mouth. He is the last test before the tunnel. |

### Lines through the camp

These are expected lines for S10 to check for navigability, not rails.

- **West:** culvert, then G3, then under H1 and H2, then the north edge timed against P5, then TM.
- **Centre:** gate, then C2 or C1 timed against P2, then H2's shadow, then TM.
- **East:** east gap behind G2, then around H3 and H4 timed against P3, then TM.

## 4. The tunnel (floor y = −4)

Corridors are 1.2 m wide and 1.9 m high unless noted. The walls are red laterite. The light is
dim, apart from the sentries' lamps and a few oil lamps in the chambers (visual only).

| Id | What | Where | Notes |
|---|---|---|---|
| Shaft | Climb down 4 m | `[20, 0, −46]` to `[20, −4, −48]` | A ladder of cut steps. |
| T1 | Landing | `[20, −4, −48]`, 4 × 4 m | **CP2** is here. **R3** ration at `[21.5, −4, −49.5]`. There are no guards. |
| Corridor | T1 to T2 | x 20, z −50 to −59 | **Crawl section** from z −52 to −55, 0.9 m high. |
| T2 | Junction chamber | `[20, −4, −62]`, 6 × 6 m (x 17–23, z −59 to −65) | Exits: south (from T1), west (to T3), north (to the passage at z −78). **A2** is a body alcove at `[17.5, −4, −59.5]`. |
| West branch | T2 to T3 | z −62, x 17 to 11 | |
| T3 | Rest chamber | `[8, −4, −64]`, 6 × 5 m (x 5–11) | Hammocks and water jars. **A1** is a body alcove at `[5.5, −4, −61.5]`. **R2** ration at `[10, −4, −62]`. |
| T3 to passage | Corridor | x 8, z −66.5 to −78 | |
| North corridor | T2 to the passage | x 20, z −65 to −78 | |
| Crawl duct | Bypass to T4 | from `[20, −4, −72]` east to `[30, −4, −72]`, then south into T4's north wall at `[30, −4, −77]` | Crawl only, 0.8 m high and 1 m wide. The opening is a low hole in the north corridor's east wall. |
| Passage | East–west | z −78, x 8 to 28 | **A3** is a body alcove at `[14, −4, −77]`. It ends at T4's west doorway `[28, −4, −80]` by a short dogleg. |
| T4 | Rice store | `[32, −4, −80]`, 8 × 6 m (x 28–36, z −77 to −83) | Rice sacks stacked along the east half, x 33–35.5, z −78 to −82. |
| Exit corridor | T4 to the exit | from T4's east wall at `[36, −4, −81]` east to `[42, −4, −81]`, then north to `[42, −4, −84]` | |
| Exit shaft | Climb up 4 m | `[42, −4, −84]` to `[42, 0, −84]` | It comes out in jungle outside the camp's north-east corner. The surface around it is a small clearing, x 38 to 46 and z −82 to −88, closed by jungle. |

### Tunnel guards

| Id | Type | Placement | Notes |
|---|---|---|---|
| S1 | Tunnel sentry | post `[22, −4, −62]`, facing **west** (`post_yaw_degrees` turns him toward −X) | His tight cone and lamp pool cover the west branch toward T3. The south entry and the north exit lie off the side of his cone, so a quiet crouch or crawl can pass behind his right shoulder to the north corridor. The gong keeps the S6 default offset. |
| S2 | Tunnel sentry | post `[29.5, −4, −80]`, inside T4's west doorway, facing **west** down the dogleg | He covers the end of the passage. Ways past him: the crawl duct (he has his back to the north wall opening), a stone or the dart pistol, or a takedown from the duct side. |
| P6 | Guerrilla | route `slice_p6` = `[8, −4, −64]`, `[8, −4, −78]`, `[24, −4, −78]`, `[8, −4, −78]` | He walks T3 and the passage. Taking the T3 route means timing him or using A1 and A3. |

**Two routes to the rice store, plus the duct:**

- **Past S1:** behind S1, then the north corridor, then either the crawl duct (safe) or the
  passage toward S2.
- **Through T3:** the west branch, through S1's lamp pool unless S1 is dealt with, then T3 and P6,
  then the passage toward S2.

## 5. The objective and the radio call

- **Briefing:** a text card before CP0, outside play. *"Major Hale: a Viet Cong supply store lies
  in the tunnels under a jungle camp. Destroy it with one charge. Exit by the far shaft."* ST1 may
  reword it.
- **Radio call** (DESIGN §15, the one call in the slice). It is triggered once, when Khai first
  comes within 3 m of the rice sacks. Gameplay pauses, and the call shows Khai's and Hale's
  portraits. Proposed lines, for the user to approve:
  - **Khai** (neutral): "Major, FERRYMAN. I'm in the store. It's rice. Sacks of it, nothing else."
  - **Hale** (neutral): "It's guerrilla rice, FERRYMAN. Every bowl you leave feeds a rifle. Set the charge."
  - **Khai** (sad): "…Understood."
  - **Hale** (neutral): "Then the far shaft. Don't let them see you leave."
- **Sabotage:** interact at the plant point `[34, −4, −80]` (the middle stack) to set the charge.
  It takes 3 s, and he must stand or crouch, not crawl. Planting completes the objective. It makes
  no noise.
- **End:** a trigger at the top of the exit shaft, `[42, 0, −84]`. If the charge is planted, the
  charge blows (a flash and shake behind and below him, with no sound) and the slice ends with the
  kill-record summary. If it is not planted, the hatch at the top of the exit corridor stays shut
  and a text hint shows: *"The charge first."*

## 6. Checkpoints, rations and body hiding spots

| Kind | Ids |
|---|---|
| Checkpoints (DESIGN §13) | **CP0** at the start, **CP1** at the hedge (respawn at the entry used), **CP2** at T1. Each one saves the kill record and objectives. |
| Rations | **R1** in the cook shelter, **R2** in T3, **R3** at T1. |
| Body hiding spots | **G1**, **G2** and **G3** (tall grass), the **ditch**, under **H1** and **H2**, and the tunnel alcoves **A1**, **A2** and **A3**. Each is a volume in level data. A body dropped inside it is hidden. |

## 7. Camera zones (S3 format)

The default stays `jungle` (tilt 34°, distance 6.2). Zones to add to `data/camera_zones.json`
(the greybox `tunnel` zone stays for the greybox):

```json
[
  { "name": "slice_ditch", "min": [-20.5, -2.0, -26.0], "max": [-17.5, 0.5, -4.0],
    "tilt_degrees": 42.0, "distance": 5.0, "look_ahead": 1.6, "fov": 62.0, "fog": "jungle" },
  { "name": "slice_store", "min": [28.0, -6.0, -83.5], "max": [36.5, -1.5, -76.5],
    "tilt_degrees": 24.0, "distance": 4.4, "look_ahead": 1.2, "fov": 66.0, "fog": "tunnel" },
  { "name": "slice_tunnel", "min": [2.0, -6.0, -88.0], "max": [46.0, -1.5, -46.5],
    "tilt_degrees": 14.0, "distance": 3.4, "look_ahead": 1.2, "fov": 66.0, "fog": "tunnel" }
]
```

`zone_at()` in `follow_camera.gd` returns the first match, so `slice_store` is listed before
`slice_tunnel`, which contains it.

## 8. Pacing (careful first run)

| Section | Expected time |
|---|---|
| Approach and getting through the hedge | 1.5–2.5 min |
| Camp to the tunnel mouth | 3–4 min |
| T1 to T4, the call and the plant | 3–4 min |
| Exit | 0.5 min |
| **Total** | **8–11 min** |

## 9. Notes for S10 and follow-ups

- **Gong reach.** A gong reaches 40 m in 3D. S1's gong reaches most of the north camp (P5 and P3,
  for example), so a tunnel alarm can bring surface guards down the shaft. That fits the design.
  If it feels unfair in play, tune `gong.radius` in data; the layout does not change.
- **Guard count.** Eight guards in all: six patrols (five on the surface and P6) and two sentries.
  At 1080p, measure p99 with all eight on screen paths, per the S10 "done when".
- **Not in the slice:** the lookout (DESIGN §10 lists it, but §18 leaves it out), extra pickups and
  ammunition counts (S8 owns the loadout), and art direction beyond §14 (S10 and `art/STYLE.md`).
- **Ration heal amount** belongs in data with S11.
- **The radio-call lines and the briefing** are proposals here. ST1 or the user can revise them;
  S14 builds the call screen and writes this call.
