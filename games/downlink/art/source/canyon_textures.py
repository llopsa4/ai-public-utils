"""Prepare the canyon's small, color-graded textures from the local CC0 source maps."""

from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter, ImageOps


SOURCE = Path(__file__).parent
RAW = SOURCE / "polyhaven"
BAKED = SOURCE / "canyon_bakes"
BAKED.mkdir(exist_ok=True)
RNG = np.random.default_rng(1282)


def image_gray(path, size):
    with Image.open(path) as source:
        image = ImageOps.grayscale(source).resize(size, Image.Resampling.LANCZOS)
        return np.asarray(image, dtype=np.float32) / 255.0


def noise(width, height, columns, rows):
    values = (255 * RNG.random((rows, columns))).astype("uint8")
    image = Image.fromarray(values).resize((width, height), Image.Resampling.BICUBIC)
    return np.asarray(image, dtype=np.float32) / 255.0 - 0.5


def save_shaded(filename, shade, dark, light):
    depth = np.clip(shade, 0, 1)[..., None]
    rgb = np.asarray(dark) + depth * (np.asarray(light) - np.asarray(dark))
    Image.fromarray(np.round(rgb).astype("uint8")).save(BAKED / filename)


def tile(name, tile_width, tile_height, width, height):
    gray = image_gray(RAW / f"{name}.jpg", (tile_width, tile_height))
    return np.tile(gray, (height // tile_height + 1, width // tile_width + 1))[:height, :width]


def ground():
    width, height = 768, 672
    y, x = np.indices((height, width), dtype=np.float32)
    u = -15.0 + 30.0 * x / (width - 1)
    v = -14.0 + 28.0 * y / (height - 1)
    trail = tile("rocky_trail_02", 192, 168, width, height)
    gravel = tile("rock_ground", 96, 84, width, height)
    broad = noise(width, height, 12, 9)
    grain = noise(width, height, 96, 92)
    channels = (
        np.exp(-((u + 2.4 + 0.26 * v + 1.65 * np.sin(v * .43)) / 1.8) ** 2)
        + 0.62 * np.exp(-((v - 3.9 - .25 * u - 1.1 * np.cos(u * .4)) / 1.12) ** 2)
    )
    scree = np.clip((-v - 7.2) / 4.7, 0, 1) + np.clip((abs(u) - 8.5) / 8.0, 0, .28)
    weight = np.clip(0.36 + broad * .5 + channels * .43 + scree * .43, .14, .87)
    shade = .47 + (trail - .45) * .73 * (1 - weight) + (gravel - .46) * weight * .64
    shade += broad * .31 + grain * .14 - channels * .082 - scree * .053
    # A shallow basin, broken rim and down-sun edge are baked into the surface, clear of collision.
    for cu, cv, ru, rv in [(-8.8, 2.2, 1.9, 1.45), (3.3, -3.1, 1.2, 1.05), (7.8, 6.4, 1.6, 1.35)]:
        dx, dy = (u - cu) / ru, (v - cv) / rv
        distance = np.hypot(dx, dy) + broad * .17 + grain * .055
        rim = np.exp(-((distance - .93) / .12) ** 2)
        interior = np.clip(1.0 - distance * .97, 0, 1) ** .68
        shade += rim * (.057 + np.clip(dx * .10 - dy * .12, -.11, .13))
        shade -= interior * .34
    save_shaded("floor.png", shade, (72, 49, 39), (168, 130, 102))

    dry_silt = .48 + (gravel - .46) * .42 + broad * .40
    dry_silt -= np.exp(-((v - 12.6 - 1.3 * np.sin(u * .45)) / .68) ** 2) * .21
    save_shaded("riverbed.png", dry_silt, (50, 49, 48), (133, 124, 107))


def cliff():
    size = 256
    stone = image_gray(RAW / "rock_face.jpg", (size, size))
    y, x = np.indices((size, size), dtype=np.float32)
    broad = noise(size, size, 15, 11)
    layers = np.sin(y * .31 + np.sin(x * 2 * np.pi / size) * .68 + broad * .60)
    thin = np.sin(y * .75 + broad * .7)
    shade = .51 + (stone - .45) * .50 + broad * .14 + layers * .075 + thin * .032
    save_shaded("cliff.png", shade, (63, 42, 34), (172, 124, 91))


def cover(name):
    size = (128, 128)
    folder = RAW / name / "textures"
    diffuse = image_gray(folder / f"{name}_diff_1k.jpg", size)
    with Image.open(folder / f"{name}_arm_1k.jpg") as packed:
        ao = np.asarray(packed.resize(size, Image.Resampling.LANCZOS), dtype=np.float32)[:, :, 0] / 255.0
    shade = .47 + (diffuse - .44) * .64 - (1 - ao) * .24
    save_shaded(f"{name}.png", shade, (67, 45, 37), (172, 125, 95))


def metal():
    size = 64
    variation = noise(size, size, 8, 8) * .12 + noise(size, size, 32, 24) * .075
    panels = Image.new("L", (size, size), 225)
    from PIL import ImageDraw
    draw = ImageDraw.Draw(panels)
    for x0, y0, x1, y1 in [(0, 0, 37, 26), (39, 0, 63, 26), (0, 28, 19, 63), (21, 28, 63, 63)]:
        draw.rectangle((x0, y0, x1, y1), outline=190)
        draw.point([(x0 + 2, y0 + 2), (x1 - 2, y1 - 2)], fill=147)
    shade = np.asarray(panels.filter(ImageFilter.GaussianBlur(.25)), dtype=np.float32) / 255.0
    shade += variation
    for name, dark, light in (
        ("ceramic", (72, 77, 80), (174, 178, 173)),
        ("graphite", (25, 30, 34), (93, 107, 114)),
        ("teal", (26, 54, 60), (76, 158, 163)),
        ("amber", (76, 39, 27), (220, 123, 69)),
    ):
        save_shaded(f"ship_{name}.png", shade, dark, light)


if __name__ == "__main__":
    ground()
    cliff()
    cover("boulder_01")
    cover("rock_09")
    metal()
