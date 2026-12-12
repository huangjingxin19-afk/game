"""Bake native pixel frames for the blower lab. Run with Python + Pillow."""
from math import cos, sin, pi
from pathlib import Path
from PIL import Image, ImageDraw

INK, RIM, SHADE = "#593d33", "#b47350", "#e8b78a"
MILK, LIT, GOLD, FIRE = "#ffebcb", "#fffdf0", "#ffb751", "#e57630"
DIGITS = ("010110010010111", "111001111100111", "111001111001111")


def sprite(size, direction, power, phase):
    image = Image.new("RGBA", (size, size))
    pen = ImageDraw.Draw(image)
    scale = size / 52

    def point(x, y):
        # Keep grips below horizontal barrels and to the right of vertical ones.
        x = x if direction < 2 else 51 - x
        if direction % 2:
            x, y = y, x
        return round((x + .5) * scale - .5), round((y + .5) * scale - .5)

    def box(x, y, w, h, color, r=0):
        a, b = point(x, y), point(x + w - 1, y + h - 1)
        pen.rounded_rectangle((*map(min, a, b), *map(max, a, b)), round(r * scale), color)

    def line(coords, color, width=1):
        pen.line([point(*v) for v in coords], color, max(1, round(width * scale)))

    # Grip, switch, tapering shell and bevels
    box(8, 26, 15, 24, INK, 5)
    box(10, 28, 11, 20, SHADE, 3)
    box(10, 31, 9, 15, MILK, 2)
    box(11, 35, 2, 9, LIT)
    box(17, 33, 8, 9, INK, 2)
    box(19, 34, 5, 6, FIRE, 1)
    box(19, 35, 4, 3, GOLD)
    box(1, 4, 32, 31, INK, 15)
    body = [(15,4),(23,4),(38,8),(46,8),(46,30),(39,30),(23,34),(15,34)]
    pen.polygon([point(*v) for v in body], INK)
    box(3, 6, 28, 27, SHADE, 13)
    pen.polygon([point(x, y + (2 if y < 19 else -2)) for x, y in body], SHADE)
    box(3, 6, 28, 24, MILK, 12)
    pen.polygon([point(x, y + (2 if y < 19 else -5)) for x, y in body], MILK)
    line([(6,15),(7,12),(11,9),(16,8),(22,8),(35,11)], LIT, 2)
    box(41, 6, 10, 27, INK, 3)
    box(42, 8, 7, 23, FIRE, 2)
    box(43, 9, 5, 18, GOLD, 1)
    box(43, 10, 5, 3, LIT)
    box(48, 12, 2, 15, "#954629", 1)
    box(6, 10, 19, 19, RIM, 9)
    box(7, 11, 17, 17, GOLD, 8)
    box(9, 13, 13, 13, "#c56030", 6)
    for i in range(4):
        a = (i + phase / 8) * pi / 2
        blade = [(1,0),(3,-2),(5,-2),(5,1),(4,2),(2,1)]
        pen.polygon([point(15 + u*cos(a)-v*sin(a), 19 + v*cos(a)+u*sin(a))
                     for u, v in blade], LIT)
    box(14, 18, 3, 3, GOLD, 1)
    # Upright instrument panel even when the barrel points up/down.
    cx, cy = point(32.5, 19)
    x, y = cx - 7, cy - 6
    pen.rounded_rectangle((x, y, x+13, y+12), 2, "#493833")
    for i, bit in enumerate(DIGITS[power-1]):
        if bit == "1":
            y0 = y+2+2*(i//3)
            pen.rectangle((x+1+2*(i%3), y0, x+2+2*(i%3), min(y0+1, y+10)), LIT)
    for i in range(3):
        pen.rectangle((x+8+2*i, y+8-2*i, x+8+2*i, y+10),
                      "#50e5cd" if i < power else "#907d68")
    return image


if __name__ == "__main__":
    atlas = Image.new("RGBA", (8*60, 36*60))
    for row, size in enumerate((40, 52, 60)):
        for d in range(4):
            for p in range(3):
                for frame in range(8):
                    atlas.paste(sprite(size, d, p+1, frame),
                                (60*frame, (row*12+d*3+p)*60))
    atlas.save(Path(__file__).resolve().parents[1]/"assets/board_pixel/blower.png")
