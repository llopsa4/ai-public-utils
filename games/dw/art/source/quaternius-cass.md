# Quaternius → Cass · bone map and measurements (CQ1)

## Rebuild Cass

From `games/dw`, run the Cass exporter to regenerate `art/source/cass.blend` and `art/models/cass.glb`, then import the result into Godot.

```powershell
blender --background --factory-startup --python-exit-code 1 --python art/source/export_cass.py
Godot_v4.6.3-stable_win64_console.exe --headless --editor --path . --import
```

## Eli locomotion and prone crawl (CQ9)

Eli uses the same six UAL1 source actions as Cass through the shared retarget profile. Both rigs have the same local bone lengths. The 1.03 leg ratio also applies to Eli, whose height is set on his rig object. His prone crawl and prone idle are authored in Blender. His lure throw keeps its existing clip.

Godot's planted-ankle samples measured 0.012 m of drift for walking (1.47 m stride), 0.049 m for sprinting (5.70 m), and 0.020 m for crouch walking (1.46 m). All three meet the 0.075 m limit used for Cass. The prone crawl uses a 0.50 m stride at Eli's existing 0.8 m/s crawl speed. The rig suite checks the prone poses and planted wrist, and exercises both animation sets. Set `USE_QUATERNIUS_ELI` to `false` in `src/house_world.gd` to restore Eli's authored locomotion, crawl, and fall.

To rebuild only Eli from `games/dw`, run the command below and repeat the Godot import above.

```powershell
blender --background --factory-startup --python-exit-code 1 --python-expr "import sys; sys.path.insert(0, 'art/source'); from export_cast import rebuild; rebuild('Eli')"
```

## Source and measurements

Source: [`art/quaternius/ual1/AnimationLibrary_Godot_Standard.glb`](../quaternius/ual1/AnimationLibrary_Godot_Standard.glb), CC0, 6.7 MB. Target: Cass in [`hero_rig.py`](hero_rig.py) (`Figure("Cass")`, built into [`cass.glb`](../models/cass.glb)). Plan: [CQ](../../PLAN.md#cass-quaternius-motion-cq1cq7). Every Cass rebuild will import the 6.7 MB library and convert six clips.

**How measured.** Blender 5.1, background: both GLBs imported with the same importer (both face Blender −Y = Godot +Z), each clip stepped frame by frame at its native 24 fps, bone heads read in world space. All Quaternius lengths are multiplied by **1.03** (Cass's hip joints 0.960 m ÷ Quaternius 0.932 m; leg hip-to-ankle 0.852 ÷ 0.828 = 1.029). "Ankle" is the foot bone head, the bone `cass_rig_test.gd` samples.

## Bone map (Cass ← Quaternius)

Cass's rig names its sides backwards: its `Left*` bones sit at **−X**, the character's anatomical right; Quaternius `.L` sits at +X, the character's left. **Map by side of X, not by name**: `Left*` ← `.R`, `Right*` ← `.L`. (This applies to the shared Eli and Zombie rigs too; the CQ2 contact sheet is the visual proof.)

| Cass | Quaternius | Note |
| --- | --- | --- |
| `Hips` | `DEF-hips` | translation scaled ×1.03; Quaternius `root` stays at the origin (all six clips are in place, root never moves) |
| `Spine` | `DEF-spine.001` + `DEF-spine.002` | combine the two rotations |
| `Chest` | `DEF-spine.003` | |
| `Neck` | `DEF-neck` | |
| `Head` | `DEF-head` | |
| `LeftShoulder`, `LeftUpperArm`, `LeftLowerArm`, `LeftHand` | `DEF-shoulder.R`, `DEF-upper_arm.R`, `DEF-forearm.R`, `DEF-hand.R` | |
| `RightShoulder`, `RightUpperArm`, `RightLowerArm`, `RightHand` | the same four with `.L` | |
| `LeftUpperLeg`, `LeftLowerLeg`, `LeftFoot`, `LeftToes` | `DEF-thigh.R`, `DEF-shin.R`, `DEF-foot.R`, `DEF-toe.R` | |
| `RightUpperLeg`, `RightLowerLeg`, `RightFoot`, `RightToes` | the same four with `.L` | |

That is all 21 Cass bones. Dropped: `root` and the 24 finger bones (`DEF-f_index/middle/ring/pinky.01–.03` and the thumbs, per hand).

## Rest-pose notes (what CQ2 must correct)

| | Quaternius | Cass |
| --- | --- | --- |
| Arms | **T-pose**: upper arm along ±X, level with the shoulders | hang down, about **21° off vertical** (upper arm −0.10 X, −0.26 Z) |
| Hip joints | 0.932 m high, 0.178 m apart | 0.960 m high, 0.208 m apart |
| Thigh / shin | 0.400 / 0.428 m | 0.431 / 0.421 m |
| Ankle height | 0.104 m | 0.108 m |
| Foot (ankle→ball) | pitched about 31° down | about 14° down |
| Hand | extends past the wrist (0.05 m bone) | hangs below the wrist, pitched forward |
| Torso | `hips`→`spine.003` 1.05–1.48 m, neck 1.49 | `Spine` 1.10, `Chest` 1.27, neck 1.49 |

- Copying "rotation relative to each rig's rest pose" is **wrong for the arms**: the Quaternius animations hold the arms down, so a T-pose-to-down delta applied to Cass's already-down arm sends it sideways. Build a Quaternius reference pose with the arm chains rotated to Cass's rest directions and take deltas from that (or aim each Cass arm bone at the posed Quaternius child joint).
- The foot pitch differs by about 17°: take the foot's delta against a rest-corrected reference too, or the soles tilt.
- Legs hang straight in both rests, so thigh and shin deltas transfer directly.
- Scale hips travel by **1.03**; leg proportions are otherwise within 3%.

## Clips at Cass's scale

Hip height is the mean height of the two hip joints. Cass's authored idle is 0.949 m (hips 0.960 minus 0.011).

| Clip (Quaternius) | Length | Hip height mean (range) | Below idle |
| --- | --- | --- | --- |
| `idle` (Idle_Loop) | 2.500 s | 0.919 (0.914–0.924) | — |
| `walk` (Walk_Loop) | 1.333 s | 0.933 (0.908–0.960) | 0.01 |
| `run` (Sprint_Loop) | 0.667 s | 0.893 (0.819–0.955) | 0.03 |
| `crouch_idle` (Crouch_Idle_Loop) | 2.917 s | 0.487 (0.481–0.492) | **0.43** |
| `crouch` (Crouch_Fwd_Loop) | 2.000 s | 0.512 (0.477–0.539) | **0.41** |
| `fall` (Death01) | 2.375 s, one-shot | 0.924 → 0.115 (hips bone 0.065), on the ground from 1.0 s | — |

The deep crouch is **0.43 m** below idle, not the "about 0.4 m" in the plan. Cass's authored crouch is 0.29 below idle (hips 0.67) and her authored crawl has hips at 0.33, so the Quaternius crouch hips (0.49) are only about 0.16 above the crawl. `cass_rig_test.gd` requires the crawl at least 0.27 below the crouch, so it would fail; the crawl hips would have to drop to about **0.22 m** (CQ6 decides; never raise the crouch). The crouch walk also sits 0.18 m lower than the authored crouch walk, so **`crouch_idle` and `crouch` must come from the same source** or the hips jump when Cass starts moving.

## Strides, plant windows and playback ratio

Gait in `figure_motion.gd` is distance-driven: the cycle advances by `distance ÷ stride`, so the clip plays at `Cass speed ÷ natural speed` times its own pace, and the feet stay planted only if `stride` equals the clip's real ground travel. **Natural speed** is the planted ankle's backward speed in the clip (a straight-line fit over its flat-footed window); **stride** is natural speed × cycle length.

| Clip | Natural speed | Stride | Cass speed (`characters.json`) | Playback ratio | Cycle at Cass speed | Authored clip today |
| --- | --- | --- | --- | --- | --- | --- |
| `walk` | **1.1 m/s** (1.08 one foot, 1.16 the other) | **1.47 m** | 3.0 | **2.7×** | 0.49 s | 1.5× (stride 1.24 / 0.62 s) |
| `crouch` | **0.73 m/s** (0.72 one foot; the other 0.69–0.84, uneven) | **1.46 m** | 2.5 | **3.4×** | 0.58 s | 1.3× (stride 1.32 / 0.70 s) |
| `run` | **about 8 m/s** (7–8.4; only 2–3 plant frames at 24 fps) | **about 5.5 m** | 5.0 | **0.6×** | 1.10 s | 1.1× (stride 2.10 / 0.46 s) |

**Gate triggered.** Walk and crouch would play far above 1.5× natural speed; the Quaternius walk is a stroll and the crouch walk a slow creep. Run goes the other way: a sprint played at 0.6× will look floaty. Section "Decision" below.

**Plant windows**, as phase of the source clip (frame ÷ cycle frames). *Flat* = ankle within 8 mm of the floor, drifting in a straight line (line residual ≤ 2 mm); *contact* = heel or toe on the floor, ankle rolling.

| Clip | Cass `LeftFoot` (Quaternius `.R`) | Cass `RightFoot` (Quaternius `.L`) |
| --- | --- | --- |
| `walk` | flat **0.53–0.75** (f17–24), contact 0.50–1.03 | flat **0.03–0.25** (f1–8), contact 0.00–0.53 |
| `crouch` | flat **0.54–0.79** (f26–38), contact 0.50–0.98 | flat 0.17–0.38 (f8–18, 0.84 m/s; before that the speed ramps 0→0.96 m/s, so the foot slides up to 0.05 m inside its own plant), contact 0.00–0.75 |
| `run` | **0.62–0.69** (f10–11; 2 frames) | **0.06–0.19** (f1–3) |

The test samples `LeftFoot` from phase 0.08 to `contact − 0.08`, assuming the plant starts at phase 0. Quaternius's left-foot plant starts at 0.50, so CQ2 should bake `walk` and `crouch` shifted by half a cycle (16 and 24 of their frames): `LeftFoot` then plants at 0.03–0.25 (walk) and 0.04–0.29 (crouch), the flat portion. The run plant is too short for those margins; CQ6 samples it at the two contact frames or skips it.

## Decision (gate, 2026-12-09)

**The user chose option 1: accept the speeds. All six Quaternius clips go ahead.** CQ5 uses the strides above (walk 1.47 m, crouch 1.46 m, run about 5.5 m, to be confirmed against planted-ankle drift in CQ3), and CQ6 lowers the authored crawl hips to about 0.22 m (or loosens the 0.27 m threshold) because the Quaternius crouch sits at 0.49 m. The options offered:

1. **Accept** the speed: feet stay planted (distance-driven), but Cass takes about 4 steps a second walking and 3.4 crouching.
2. **Keep the authored clip** (scope shrinks). `crouch` and `crouch_idle` go together.
3. **Longer stride with foot slide**: at 1.5× the walk needs stride 2.7 m and slides 1.4 m/s (45%) of Cass's 3 m/s.

Changing Cass's speeds in `data/characters.json` would fix the ratios, but it is a gameplay change, outside CQ. The authored-clip switch planned in CQ5 stays the way back if the CQ6 play-through dislikes the look.

## Retarget proof (CQ2, 2026-12-09)

[`quaternius_retarget.py`](quaternius_retarget.py) has `retarget(rig, clip_name, new_name)` and `retarget_many(rig, pairs)` (one library import for several clips; CQ4 should use it). `CLIPS` already lists all six live names with their source action and phase shift (walk and crouch +0.5, `fall` one-shot), so CQ3 only bakes and checks them. Each call bakes at 30 fps into a new action plus a muted NLA track named `new_name`, the way `_animate` does.

**Method.** The library is imported at 30 fps (Walk_Loop is then 40 frames, Crouch_Fwd 60), so source and bake frames match one to one. Each Cass bone takes its source bone's world orientation times a constant offset from a reference pose: the source rest with each T-pose arm chain swung onto Cass's resting upper and lower arm (the hand follows the forearm's swing); everything else uses the rest as is, which also corrects the 17° foot pitch. `Spine` follows `DEF-spine.002`'s world orientation, which already holds `.001`+`.002`. The `Hips` head goes to 1.03 × the midpoint of the source hip joints. Each leg is a two-bone solve: the ankle goes to Cass's hip + 1.03 × (source ankle − source hip), the knee bends toward the source knee, and the thigh and shin keep the source twist. Keys are kept on one quaternion hemisphere.

**Proof** ([`cq2_proof.py`](cq2_proof.py), run with `blender --background --factory-startup --python art/source/cq2_proof.py`; writes only to `out/comparison/`):

| Check | Result |
| --- | --- |
| Leaks | after `retarget_many` the only new datablocks are the 2 baked actions (objects, meshes, armatures, materials, images, collections and node groups unchanged) |
| Facing | the planted foot moves +Y in Blender, so Cass walks toward −Y = Godot +Z, the same as the authored walk |
| Walk `LeftFoot`, flat window 0.03–0.25 | test-style drift **0.012** (stride 1.47, contact 0.33, so samples at 0.08 and 0.25); slip off a straight line 0.004, sideways 0.000, height range 0.008 |
| Same, contact 0.53 (whole CQ1 contact window) | drift 0.086: the window includes heel strike and toe roll, so CQ5/CQ6 should use **contact 0.33** for this walk |
| Measured walk ground travel | 1.53 m per cycle on the left foot, 1.42 on the right (CQ1: 1.47 averaged); CQ5 can use 1.47–1.53 |
| Authored walk, same probe | drift 0.008 (stride 1.24, contact 0.60): the probe agrees with `cass_rig_test.gd` |
| Twist about the bone's own axis, max | forearms 21.5° (authored 5.4°), upper arms 14.6°, hands 3°, spine 1.4°, chest 4.1°: forearm pronation from the source clip, no wrapping in the render |
| Hips | idle 0.915–0.924 (75 frames), walk 0.913–0.961 (40 frames); authored idle 0.944–0.954 |

**Contact sheet:** `out/comparison/cq2-walk.png` (Workbench, 8 phases per row): retargeted walk side, retargeted walk three-quarter, authored walk side, then retargeted idle front/side/three-quarter at two phases beside the authored idle. `out/comparison/cq2-proof.blend` holds Cass with `quaternius_idle` and `quaternius_walk` for scrubbing. **Gate:** approved by the user on 2026-12-09.

## Remaining four clips (CQ3, 2026-12-09)

No change to [`quaternius_retarget.py`](quaternius_retarget.py): `CLIPS` already covered `run`, `crouch_idle`, `crouch` and `fall`, and the retarget handled them as is. [`cq3_proof.py`](cq3_proof.py) (`blender --background --factory-startup --python art/source/cq3_proof.py`; writes only to `out/comparison/`) bakes all six with one `retarget_many` call, measures them and renders `out/comparison/cq3-clips.png` (run side; crouch side and three-quarter; crouch idle and authored crouch; fall in 8 phases) plus `out/comparison/cq3-proof.blend`.

| Check | Result |
| --- | --- |
| Leaks | six clips baked; the only new datablocks are the 6 actions `quaternius_idle`, `_walk`, `_run`, `_crouch_idle`, `_crouch`, `_fall` |
| Hips below authored idle (0.949) | `crouch_idle` **0.463**, `crouch` **0.437** (both well over the 0.24 test threshold); `run` 0.057, `walk` 0.015, `idle` 0.030 |
| Hips, authored for CQ6 | `crawl` 0.330, `crouch` 0.669, `crouch_idle` 0.670; the Quaternius crouch hips (0.486 idle, 0.512 moving) sit 0.16 above the crawl, as CQ1 expected |
| `fall` | one-shot, 73 keys (2.4 s); hips 0.924 at the start, **0.115 at the last key** (lowest 0.106), body lying flat in the sheet from phase 0.6 |
| `crouch` `LeftFoot` plant, stride 1.46, shifted half a cycle | flat window 0.04–0.29: test-style drift **0.009** at contact 0.25 and 0.020 at 0.33 (0.053 at 0.45); slip off a line 0.009, height range 0.002. CQ5/CQ6: stride 1.46, contact **0.25–0.33** |
| `run` plant (unshifted) | short toe plants: `LeftFoot` phase 0.65–0.75, `RightFoot` 0.10–0.20, ankle 0.17–0.23 m high (on the toes) moving 0.27–0.29 m per frame. Ground travel **5.6–5.8 m per cycle** (5.58 right, 5.81 left), so use stride **5.7**, not 5.5; over the two-frame plant, stride 5.5 drifts 0.03. Left plant is at 0.62–0.77, so the `cass_rig_test.gd` sampling (0.08 to contact − 0.08) does not fit; CQ6 samples phases 0.65 and 0.75 for `LeftFoot` |
| Twist about the bone's own axis, max | `run`: forearms 39°/28°, chest 24°, spine 8°; crouch clips: forearms 25°/28°, right hand 24°; `fall`: forearms 66°/125°, hands 80°, left upper arm 67° (the arms flail; no wrapping or spine twist visible in the sheet) |

**Contact sheet** (`out/comparison/cq3-clips.png`): the run leans forward with a long stride and the same facing as the walk; both crouch clips hold the same deep, low pose (so the hips do not jump between `crouch_idle` and `crouch`); no twisted spine or forearms. The `fall` tile at phase 0.4 is clipped by the camera frame, not by the clip. Authored clips are untouched.
