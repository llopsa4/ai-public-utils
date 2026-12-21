"""Draw the autocannon's pixel-size flipbooks. Requires Pillow."""

from pathlib import Path

from PIL import Image, ImageDraw


OUTPUT = Path(__file__).resolve().parents[2] / "effects"
CELL = 16


def muzzle(frame):
    image = Image.new("RGBA", (CELL, CELL))
    draw = ImageDraw.Draw(image)
    if frame == 0:
        draw.polygon([(2, 8), (6, 6), (7, 3), (9, 6), (14, 8), (9, 9),
                      (8, 13), (6, 9)], fill="#39d0bc")
        draw.polygon([(4, 8), (7, 6), (11, 8), (8, 10)], fill="#d9fff3")
    elif frame == 1:
        draw.polygon([(4, 8), (7, 6), (11, 8), (8, 10)], fill="#6de5cf")
        draw.rectangle((7, 7, 8, 8), fill="#f3ffdc")
    else:
        draw.line((6, 8, 9, 8), fill=(113, 236, 213, 160))
    return image


def impact(frame):
    image = Image.new("RGBA", (CELL, CELL))
    draw = ImageDraw.Draw(image)
    if frame == 0:
        draw.ellipse((6, 6, 10, 10), fill="#ffefaf")
    for dx, dy in [(-2, -1), (-1, 2), (0, -2), (1, -2), (2, 0), (2, 1)]:
        distance = 1 + frame
        x, y = 8 + dx * distance, 8 + dy * distance
        color = (255, 207 - 16 * frame, 104 - 12 * frame, 255 - 43 * frame)
        draw.line((x, y, x - dx // 2, y - dy // 2), fill=color)
    return image


def save(name, count, make_frame):
    atlas = Image.new("RGBA", (CELL * count, CELL))
    for number in range(count):
        atlas.paste(make_frame(number), (CELL * number, 0))
    atlas.save(OUTPUT / f"autocannon_{name}.png", optimize=True)


if __name__ == "__main__":
    save("muzzle", 3, muzzle)
    save("impact", 4, impact)
