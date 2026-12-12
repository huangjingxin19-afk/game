"""Bake the two rigid scissor arms at board pixel scale.

Columns are hinge poses. Rows are below-paper and above-paper passes.
The arms mirror around the same pin, with identical grip geometry and palette.
"""
from math import cos, radians, sin
from pathlib import Path

from PIL import Image, ImageDraw

SIZE = 80
PIVOT = SIZE // 2
INK = "#59463d"
YELLOW = "#f5c752"
LIGHT = "#fff0aa"
GRIP_EDGE = "#d99d3d"


def make_arm(angle, side):
    part = Image.new("RGBA", (SIZE, SIZE))
    pen = ImageDraw.Draw(part)

    def project(x, z):
        u = x * cos(angle) - z * sin(angle)
        height = x * sin(angle) + z * cos(angle)
        return PIVOT + round(u), PIVOT - side * round(0.84 * height)

    def polygon(points, fill, outline=None):
        pen.polygon([project(x, z) for x, z in points], fill, outline)

    # Both ends of the steel blank move as one lever.
    steel = [(-23, 11), (-26, 4), (-13, 1), (-4, -3), (3, -6),
             (16, -6), (25, -4), (29, -2), (26, 0), (6, 3),
             (-2, 4), (-12, 7)]
    polygon(steel, "#b8aea0" if side < 0 else "#a3988c")
    polygon([(-18, 5), (-9, 2), (-4, 2), (-10, 5), (-17, 7)], "#d8cebc")
    # A broad steel face and a narrow bevel stay legible as the blades close.
    polygon([(4, -4), (14, -5), (26, -2), (17, -1), (6, 0)], "#e3ddce")
    polygon([(6, 1), (16, -1), (26, -2), (20, 0), (8, 2)], "#958d80")

    # Restore the silhouette after rounding the bevel onto the pixel grid.
    polygon(steel, None, INK)

    # Moulded grip: the palm end is broad, the neck follows the steel shank.
    polygon([(-37, 11), (-36, 15), (-33, 18), (-29, 19), (-24, 19),
             (-19, 17), (-15, 14), (-12, 10), (-11, 8), (-9, 6),
             (-10, 3), (-14, 4), (-20, 3), (-26, 2), (-31, 3),
             (-35, 6), (-37, 9)], YELLOW, INK)

    # Rounded inner bevel: amber at the recess, a softer edge than the silhouette.
    polygon([(-34, 10), (-32, 14), (-28, 16), (-23, 16), (-19, 14),
             (-17, 11), (-19, 8), (-24, 5), (-29, 5), (-32, 7)], GRIP_EDGE)
    polygon([(-33, 10), (-31, 13), (-27, 15), (-22, 15), (-18, 12),
             (-18, 10), (-22, 7), (-26, 6), (-30, 7)], (0, 0, 0, 0), "#6e5037")
    # The moulding ends before the rivet, leaving a short exposed steel shoulder.
    polygon([(-16, 9), (-12, 6), (-11, 5), (-14, 6)], "#deb04b")
    highlight = [(-34, 13), (-32, 16), (-28, 17), (-24, 17),
                 (-28, 16), (-32, 14)] if side > 0 else [
        (-33, 6), (-30, 4), (-26, 3), (-23, 4), (-28, 5)]
    polygon(highlight, LIGHT)
    return part


def bake():
    atlas = Image.new("RGBA", (SIZE * 17, SIZE * 2))
    for frame in range(17):
        angle = radians(-(2 + frame * 1.5))
        passes = [Image.new("RGBA", (SIZE, SIZE)) for _ in range(2)]
        for side in (-1, 1):
            arm = make_arm(angle, side)
            for y in range(SIZE):
                passes[int(y <= PIVOT)].alpha_composite(
                    arm.crop((0, y, SIZE, y + 1)), (0, y))
        pin = ImageDraw.Draw(passes[1])
        pin.ellipse((37, 37, 43, 43), fill="#ba9460", outline=INK)
        pin.line((40, 42, 42, 41), fill="#946c46")
        pin.line((38, 39, 40, 38), fill="#ffe5ae")
        for row, layer in enumerate(passes):
            atlas.paste(layer, (frame * SIZE, row * SIZE))
    atlas.save(Path(__file__).resolve().parents[1] /
               "assets/board_pixel/scissors_hinge.png")


if __name__ == "__main__":
    bake()
