"""Build the transparent Canyon scorch decal. Requires Pillow and NumPy."""

from pathlib import Path

import numpy as np
from PIL import Image


def build():
    size = 48
    rng = np.random.default_rng(815)
    y, x = np.mgrid[-1:1:complex(size), -1:1:complex(size)]
    rng_state = rng.random((7, 7), dtype=np.float32)
    coarse = np.asarray(Image.fromarray(rng_state).resize((size, size), Image.Resampling.BICUBIC))
    grain = rng.random((size, size))
    angle = np.arctan2(y, x)
    radius = np.hypot(x * 0.94 + y * 0.12, y * 1.11)
    radius += 0.065 * np.cos(angle * 5 + 0.7) + 0.086 * np.sin(angle * 9 + 1.1)
    radius += (coarse - 0.5) * 0.36
    stain = np.clip((0.82 - radius) / 0.64, 0, 1) ** 1.45
    soot = np.clip((0.43 - radius) / 0.43, 0, 1)
    flecks = (grain > 0.94) * np.clip((0.82 - radius) / 0.55, 0, 1) * 50
    pixels = np.empty((size, size, 4), dtype=np.uint8)
    pixels[:, :, :3] = (32, 23, 20) + (coarse * 23 + grain * 12)[:, :, None]
    pixels[:, :, 3] = np.clip(stain * (105 + 53 * grain) + 72 * soot + flecks, 0, 218)
    pixels[[0, -1], :, 3] = 0
    pixels[:, [0, -1], 3] = 0
    output = Path(__file__).resolve().parents[2] / "effects" / "scorch.png"
    output.parent.mkdir(exist_ok=True)
    Image.fromarray(pixels).save(output)


if __name__ == "__main__":
    build()
