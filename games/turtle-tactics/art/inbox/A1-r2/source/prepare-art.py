from math import hypot
from pathlib import Path

from PIL import Image, ImageChops, ImageFilter


SOURCE = Path(__file__).resolve().parent
OUTPUT = SOURCE.parent
SIZE = 160
ANCHOR = 80
RESERVED = {
    "#4aa3ff", "#ffd24a", "#ff5a4a", "#ffffff", "#c43030",
    "#1fa392", "#b86a32", "#c9a227",
}
OUTLINE = (24, 21, 17)
SPRITE_PALETTE = (
    ((14, 11, 7), OUTLINE),
    ((81, 130, 40), (104, 158, 53)),
    ((57, 91, 28), (62, 107, 38)),
    ((56, 55, 31), (74, 76, 43)),
    ((40, 39, 20), (49, 51, 29)),
    ((185, 33, 114), (192, 58, 140)),
    ((152, 86, 39), (168, 102, 57)),
    ((93, 45, 28), (117, 65, 45)),
    ((79, 58, 44), (88, 65, 49)),
)
FX_PALETTE = (
    ((236, 166, 228), (241, 186, 233)),
    ((56, 6, 43), (56, 22, 49)),
)


def fit(image, source_anchor, scale):
    a_x, a_y = source_anchor
    return image.transform(
        (SIZE, SIZE),
        Image.Transform.AFFINE,
        (1 / scale, 0, a_x - ANCHOR / scale, 0, 1 / scale, a_y - ANCHOR / scale),
        resample=Image.Resampling.BICUBIC,
    )


def flatten(image, palette, opacity=1):
    out = Image.new("RGBA", image.size)
    pixels = out.load()
    for y in range(image.height):
        for x in range(image.width):
            r, g, b, alpha = image.getpixel((x, y))
            if alpha < 32:
                continue
            _, color = min(
                palette,
                key=lambda entry: (r - entry[0][0]) ** 2 + (g - entry[0][1]) ** 2 + (b - entry[0][2]) ** 2,
            )
            pixels[x, y] = (*color, round(alpha * opacity))
    return out


def radius(image, body_only=False):
    # This boundary excludes the mallet head and its forward haft.
    # The part of the haft held across the body is counted with the body.
    return max(
        hypot(x - ANCHOR, y - ANCHOR)
        for y in range(SIZE)
        for x in range(SIZE)
        if image.getpixel((x, y))[3] and not (body_only and x >= 99 and y < 47)
    )


def validate(image, size):
    assert image.mode == "RGBA" and image.size == size
    alpha = image.getchannel("A")
    assert alpha.getextrema() == (0, 255)
    assert not any(alpha.getpixel(p) for p in [(0, 0), (size[0] - 1, 0), (0, size[1] - 1), (size[0] - 1, size[1] - 1)])
    colors = {"#%02x%02x%02x" % (r, g, b) for r, g, b, a in image.get_flattened_data() if a}
    assert not colors & RESERVED
    print(f"{size[0]} x {size[1]} RGBA, palette: {', '.join(sorted(colors))}")


def make_sprite():
    source = Image.open(SOURCE / "cog-imagegen.png")
    sprite = flatten(fit(source, (600, 751), 0.099), SPRITE_PALETTE)
    # Reinforce the outer ink contour for half-scale rendering.
    alpha = sprite.getchannel("A")
    rim = ImageChops.lighter(alpha, alpha.filter(ImageFilter.MaxFilter(7)))
    underlay = Image.new("RGBA", sprite.size, (*OUTLINE, 0))
    underlay.paste(sprite, mask=alpha.point(lambda value: 255 if value else 0))
    underlay.putalpha(rim)
    sprite = underlay
    validate(sprite, (SIZE, SIZE))
    body_radius = radius(sprite, body_only=True)
    mallet_radius = radius(sprite)
    print(f"Cog body/held haft: {body_radius:.2f} px. Cog with mallet: {mallet_radius:.2f} px.")
    assert body_radius <= 56 and mallet_radius <= 78
    sprite.save(OUTPUT / "cog.png")


def make_strike():
    source = Image.open(SOURCE / "mallet-strike-imagegen.png")
    strip = Image.new("RGBA", (SIZE * 4, SIZE))
    frames = (
        ((0, 0, 627, 627), (339, 408), 0.25, 1),
        ((627, 0, 1254, 627), (287, 315), 0.235, 1),
        ((0, 627, 627, 1254), (340, 306), 0.235, 0.68),
        ((627, 627, 1254, 1254), (292, 291), 0.235, 0.36),
    )
    for index, (box, anchor, scale, opacity) in enumerate(frames):
        frame = flatten(fit(source.crop(box), anchor, scale), FX_PALETTE, opacity)
        if index == 0:
            # Feather the trailing end where the generated sweep has a flat baseline.
            ramp = Image.linear_gradient("L").rotate(180).resize((SIZE, 11))
            fade = Image.new("L", frame.size, 255)
            fade.paste(ramp, (0, 117))
            fade.paste(0, (0, 128, SIZE, SIZE))
            frame.putalpha(ImageChops.multiply(frame.getchannel("A"), fade))
        radius_px = radius(frame)
        assert radius_px <= 78
        print(f"Strike frame {index + 1}: {radius_px:.2f} px")
        strip.paste(frame, (index * SIZE, 0))
    validate(strip, (SIZE * 4, SIZE))
    strip.save(OUTPUT / "mallet-strike.png")


if __name__ == "__main__":
    make_sprite()
    make_strike()
