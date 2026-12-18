"""Build Platform's sound effects (P19) from CC0 packs into art/audio/sfx/*.ogg.

Run:  python -I art/source/build_sfx.py --src <folder> [--out art/audio/sfx]

<folder> holds one sub-folder per pack, each made by unzipping the pack's zip into it (the layout
that results is the one in PACKS below). Packs and licences are logged in art/PROVENANCE.md.

  rpgpack/       https://opengameart.org/sites/default/files/rpg_sound_pack.zip   (artisticdude, CC0)
  kenney-rpg/    https://opengameart.org/sites/default/files/RPGsounds_Kenney.zip (Kenney, CC0)
  kenney-ui/     https://opengameart.org/sites/default/files/kenney_interfaceSounds.zip (Kenney, CC0)
  rubberduck-hit/ https://opengameart.org/sites/default/files/sfx_breaking_and_falling.zip (rubberduck, CC0)
  starninjas-clash/ https://opengameart.org/sites/default/files/sword_clash_-_starninjas_0.zip (StarNinjas, CC0)

Each clip: layers are mixed (source, gain dB, offset s), mixed down to mono, trimmed where the
signal falls under -40 dB of its peak (5 ms of lead-in kept), capped at `max_len`, faded out, then
scaled so its active part reaches the clip's target RMS (dBFS) with the peak kept under -1.5 dBFS.
The result is written as Ogg Vorbis. Needs numpy and soundfile.
"""
import argparse
import os

import numpy as np
import soundfile as sf

PACKS = {
    "rpg": "rpgpack/x/RPG Sound Pack",
    "krpg": "kenney-rpg/x/OGG",
    "kui": "kenney-ui/x/Audio",
    "dk": "rubberduck-hit/x",
    "clash": "starninjas-clash/x",
}

PEAK_CAP_DB = -1.5

# name: (target RMS dBFS, max length s, [(pack, file, gain dB, offset s), ...])
CLIPS = {
    # Combat
    "strike_1": (-20, 0.35, [("rpg", "battle/swing2.wav", 0, 0)]),
    "strike_2": (-20, 0.35, [("rpg", "battle/swing3.wav", 0, 0)]),
    "strike_3": (-20, 0.35, [("rpg", "battle/swing.wav", 0, 0)]),
    "hit_1": (-15, 0.40, [("krpg", "chop.ogg", 0, 0)]),
    "hit_2": (-15, 0.45, [("dk", "bfh1_hit_07.ogg", 0, 0)]),
    "hit_3": (-15, 0.40, [("dk", "bfh1_hit_08.ogg", 0, 0), ("krpg", "knifeSlice.ogg", -9, 0)]),
    "block_1": (-16, 0.60, [("clash", "sword_clash.5.ogg", 0, 0)]),
    "block_2": (-16, 0.60, [("clash", "sword_clash.2.ogg", 0, 0)]),
    "hurt_1": (-14, 0.60, [("dk", "bfh1_hit_02.ogg", 0, 0), ("rpg", "inventory/chainmail1.wav", -6, 0.02)]),
    "hurt_2": (-14, 0.60, [("dk", "bfh1_hit_06.ogg", 0, 0), ("rpg", "inventory/chainmail2.wav", -6, 0.02)]),
    "telegraph": (-20, 0.40, [("rpg", "battle/sword-unsheathe2.wav", 0, 0)]),
    "death_enemy": (-18, 0.80, [("rpg", "NPC/shade/shade3.wav", 0, 0)]),
    "death_hero": (-15, 1.20, [("rpg", "NPC/shade/shade12.wav", 0, 0)]),
    # Movement
    "dodge": (-22, 0.35, [("krpg", "cloth1.ogg", 0, 0)]),
    "jump": (-25, 0.30, [("krpg", "cloth2.ogg", 0, 0)]),
    "land": (-20, 0.35, [("krpg", "footstep01.ogg", 0, 0), ("rpg", "inventory/armor-light.wav", -9, 0.01)]),
    "wall_cling": (-26, 0.40, [("krpg", "drawKnife3.ogg", 0, 0)]),
    # World
    "shrine_rest": (-19, 2.40, [("rpg", "battle/spell.wav", 0, 0)]),
    "pickup": (-21, 0.40, [("rpg", "inventory/coin3.wav", 0, 0)]),
    # Menus
    "menu_move": (-24, 0.20, [("kui", "pluck_002.ogg", 0, 0)]),
    "menu_confirm": (-19, 0.40, [("kui", "confirmation_003.ogg", 0, 0)]),
    "menu_back": (-23, 0.20, [("kui", "back_002.ogg", 0, 0)]),
}


def load_mono(path):
    data, sr = sf.read(path, always_2d=True)
    return data.mean(axis=1).astype(np.float64), sr


def build(name, spec, src):
    target_rms, max_len, layers = spec
    mixed, sr = None, None
    for pack, rel, gain_db, offset in layers:
        path = os.path.join(src, PACKS[pack], rel)
        samples, layer_sr = load_mono(path)
        if sr is None:
            sr = layer_sr
            mixed = np.zeros(0)
        elif layer_sr != sr:  # linear resample to the first layer's rate
            n = int(round(len(samples) * sr / layer_sr))
            samples = np.interp(np.linspace(0, len(samples) - 1, n), np.arange(len(samples)), samples)
        samples = samples * 10 ** (gain_db / 20)
        start = int(round(offset * sr))
        end = start + len(samples)
        if end > len(mixed):
            mixed = np.pad(mixed, (0, end - len(mixed)))
        mixed[start:end] += samples
    peak = np.abs(mixed).max()
    loud = np.where(np.abs(mixed) > peak * 0.01)[0]  # -40 dB
    first = max(int(loud[0]) - int(0.005 * sr), 0)
    last = int(loud[-1]) + 1
    clip = mixed[first:min(last, first + int(max_len * sr))]
    fade = min(int(0.03 * sr), len(clip) // 2)  # 30 ms out; 2 ms in, against clicks
    clip[len(clip) - fade:] *= np.linspace(1, 0, fade)
    fade_in = min(int(0.002 * sr), len(clip) // 2)
    clip[:fade_in] *= np.linspace(0, 1, fade_in)
    active = clip[np.abs(clip) > np.abs(clip).max() * 0.02]
    rms = np.sqrt((active ** 2).mean())
    gain = 10 ** (target_rms / 20) / rms
    gain = min(gain, 10 ** (PEAK_CAP_DB / 20) / np.abs(clip).max())
    return clip * gain, sr


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--out", default=os.path.join(os.path.dirname(__file__), "..", "audio", "sfx"))
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)
    for name, spec in CLIPS.items():
        clip, sr = build(name, spec, args.src)
        sf.write(os.path.join(args.out, name + ".ogg"), clip, sr, format="OGG", subtype="VORBIS")
        print(f"{name:14s} {len(clip) / sr:5.2f} s  peak {20 * np.log10(np.abs(clip).max()):6.1f} dBFS")


if __name__ == "__main__":
    main()
