# Art provenance

Record each outside asset's path, creator, source URL, license and modifications when it is added.

## Quaternius characters and animation (S4)

All three packs are by Quaternius, [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).
Each folder keeps its licence file.

- 2026-12-10 · **Universal Animation Library**, Godot Standard GLB.
  [quaternius.com](https://quaternius.com/packs/universalanimationlibrary.html). Copied from
  `../dw/art/quaternius/ual1/` to `quaternius/ual1/`.
- 2026-12-10 · **Universal Animation Library 2**, Standard GLB.
  [quaternius.com](https://quaternius.com/packs/universalanimationlibrary2.html). Copied from
  `../dw/art/quaternius/ual2/` to `quaternius/ual2/`.
- 2026-12-10 · **Universal Base Characters**, free Standard version, from
  [itch.io](https://quaternius.itch.io/universal-base-characters).
  Archive `Universal Base Characters[Standard].zip`, SHA-256
  `FDBF1804C90DFC1EA03E992BFF7DA2DFD1A79318E13270A660180F9308455F40`. Kept in `quaternius/base/`:
  the Superhero male glTF, its dark skin and brown eye textures, and the parted and buzzed hair.
  The normal and roughness maps were left out because the look uses base colour only.

**Changes, by [`source/build_characters.py`](source/build_characters.py):**
- Khai (`models/khai.glb`) uses the body slimmed toward his bones. The guerrilla
  (`models/guerrilla.glb`) keeps the original muscular build.
- The skin texture is reduced to 256×256 and warmed. The clothes are painted over it by body
  region.
- The hair is a flat dark colour.
- The scarf, strap, hat, pouches and belt are original low-poly geometry with an 8×8 palette.
- The UAL1 clips are applied by renaming the bones. Their rest pose matches UAL2 and the body.
- Five clips are authored from library clips:
  - `run`: Jog_Fwd_Loop with most of the bounce and arm swing removed and a forward lean. The
    feet keep the jog's positions.
  - `quiet_walk`: Walk_Loop with a lean and bent arms.
  - `wall_press`: Idle_Loop with the arms placed on the wall.
  - `crawl` and `crawl_idle`: Swim_Fwd_Loop's prone torso, moved the way dw's authored crawl
    moves. The hips sway and lift, the chest twists with each pull, the elbows pull, and the knees
    draw up and out.
- Each model has about 15,800 triangles and 14 clips.

## Generated portraits

- 2026-12-10 · OpenAI ImageGen · [Khai (Le Van Khai, as FERRYMAN), Neutral](STYLE.md#khai-le-van-khai-as-ferryman)
  · `portraits/source/khai_neutral.png` and `portraits/khai_neutral.png`.
- 2026-12-10 · OpenAI ImageGen · [Hale (Major Thomas Hale, US Army), Neutral](STYLE.md#hale-major-thomas-hale-us-army)
  · `portraits/source/hale_neutral.png` and `portraits/hale_neutral.png`.
- 2026-12-10 · OpenAI ImageGen edit · [Khai, Angry](STYLE.md#khai-le-van-khai-as-ferryman)
  · `portraits/source/khai_angry.png` and `portraits/khai_angry.png`.
- 2026-12-10 · OpenAI ImageGen edit · [Khai, Sad](STYLE.md#khai-le-van-khai-as-ferryman)
  · `portraits/source/khai_sad.png` and `portraits/khai_sad.png`.
- 2026-12-10 · OpenAI ImageGen edit · [Hale, Angry](STYLE.md#hale-major-thomas-hale-us-army)
  · `portraits/source/hale_angry.png` and `portraits/hale_angry.png`.
- 2026-12-10 · OpenAI ImageGen edit · [Hale, Sad](STYLE.md#hale-major-thomas-hale-us-army)
  · `portraits/source/hale_sad.png` and `portraits/hale_sad.png`.

The source PNGs preserve ImageGen's native 1254×1254 output. The review PNGs use 128×128
nearest-neighbour sampling, transparency keyed from the flat grey backdrop and 32 opaque colours.
Each expression edit used that character's approved high-resolution neutral as its reference.

## Hale right-facing review revision

- 2026-12-10 · Built-in OpenAI ImageGen edit · Neutral. Keep the approved portrait's shoulder pose,
  crop, uniform and half-smile. Turn Hale's whole head naturally toward the right edge, taking the
  headset with it. `portraits/source/hale_neutral_v2.png` and `portraits/hale_neutral_v2.png`.
- 2026-12-10 · Built-in OpenAI ImageGen edit · Angry. Keep the revised neutral's right-facing pose,
  lighting and wardrobe. Use the original angry portrait for the pressed lips, lowered brows and
  level stare. `portraits/source/hale_angry_v2.png` and `portraits/hale_angry_v2.png`.
- 2026-12-10 · Built-in OpenAI ImageGen edit · Sad. Keep the revised neutral's right-facing pose,
  with the original sad portrait's lowered eyes, heavy lids and set mouth. Use the approved neutral
  as the colour reference. `portraits/source/hale_sad_v2.png` and `portraits/hale_sad_v2.png`.

The three 128×128 review PNGs use nearest-neighbour sampling, binary transparency from the source
alpha and colours drawn from the 32 opaque colours of the previously approved neutral.

- 2026-12-10 · The user approved Hale's right-facing set. The reviewed `_v2` PNGs were installed
  byte-for-byte at `portraits/hale_{neutral,angry,sad}.png` and under `portraits/source/` with the
  same names. The original source PNGs are archived in `portraits/source/hale_v1/` and their
  original 128×128 versions in `portraits/source/hale_v1/128/`.

## Jungle camp and tunnel (S10)

- Quaternius, [Ultimate Nature Pack](https://quaternius.com/packs/ultimatenature.html),
  [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). `Bush_1` and `PalmTree_1`
  were rescaled, recoloured and batched into the camp foliage.
- Quaternius, [Medieval Village Pack](https://quaternius.com/packs/medievalvillage.html),
  [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). `Crate` was rescaled and
  recoloured as camp cover C1. The source GLBs are conversions from the
  [quaternius-showcase archive](https://github.com/trebeljahr/quaternius-showcase/tree/e47a86cdc6a7c57ea8c8e515602953da2e24c50e/public/glb)
  and live in `art/quaternius/slice/`.
- The terrain, ditch, hedge, huts, tunnel, other cover and props were authored for Red Earth.
  `art/source/build_slice.py` combines the geometry and asset derivatives into `art/models/slice.glb`.

## Approved slice visual pass (V6–V10)

- 2026-12-16 · Original Blender surface and foliage work for Red Earth, using the existing
  Quaternius sources above. The revised clothing textures derive from the existing character
  sources in S4. The title backdrop is an in-engine capture of the approved jungle camp.
  The original source packs and approved radio portraits are retained.
