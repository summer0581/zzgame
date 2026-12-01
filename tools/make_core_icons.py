#!/usr/bin/env python3
"""Original 32x32 pixel icons for this prototype's cores.

These are drawn for 转运试作. They are not copied from Slotbound or any
other game. The palette matches the in-game gold / cream UI.
"""

import os

import numpy as np
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "ui", "cores")
PREVIEW = os.environ.get("CORE_PREVIEW", "/tmp/core_icons.png")

INK = (28, 18, 36, 255)
GOLD = (232, 176, 48, 255)
GOLD_D = (160, 96, 28, 255)
GOLD_L = (255, 228, 140, 255)
CREAM = (248, 240, 216, 255)
RED = (196, 62, 54, 255)
RED_D = (120, 32, 36, 255)
BLUE = (64, 138, 206, 255)
BLUE_D = (28, 72, 128, 255)
PURPLE = (132, 78, 186, 255)
PURPLE_D = (64, 32, 110, 255)
GREEN = (58, 156, 78, 255)
GREEN_D = (24, 88, 40, 255)
BROWN = (128, 76, 42, 255)
BROWN_D = (72, 40, 24, 255)
WHITE = (255, 250, 240, 255)
SILVER = (196, 206, 216, 255)
SILVER_D = (96, 108, 124, 255)


def canvas():
    return Image.new("RGBA", (32, 32), (0, 0, 0, 0))


def blob(draw, pts, fill):
    draw.polygon(pts, fill=fill)


def disc(draw, cx, cy, r, fill):
    draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=fill)


def rect(draw, x, y, w, h, fill):
    draw.rectangle((x, y, x + w - 1, y + h - 1), fill=fill)


def outline(im):
    src = np.array(im)
    alpha = src[:, :, 3] > 40
    pad = np.pad(alpha, 1, constant_values=False)
    neigh = pad[:-2, 1:-1] | pad[2:, 1:-1] | pad[1:-1, :-2] | pad[1:-1, 2:]
    edge = neigh & ~alpha
    src[edge] = INK
    return Image.fromarray(src, "RGBA")


def goldtooth():
    im = canvas()
    d = ImageDraw.Draw(im)
    # Crown of a molar, then two roots.
    blob(d, [(8, 8), (23, 8), (26, 14), (22, 18), (10, 18), (6, 14)], GOLD)
    rect(d, 10, 9, 5, 4, GOLD_L)
    rect(d, 9, 18, 5, 8, GOLD)
    rect(d, 18, 18, 5, 8, GOLD)
    rect(d, 10, 22, 3, 3, GOLD_D)
    rect(d, 19, 22, 3, 3, GOLD_D)
    rect(d, 14, 16, 4, 3, CREAM)
    return outline(im)


def clock():
    im = canvas()
    d = ImageDraw.Draw(im)
    disc(d, 16, 16, 11, GOLD)
    disc(d, 16, 16, 8, BLUE_D)
    disc(d, 16, 16, 7, BLUE)
    # Hands, pointing up and to the left so it reads as turning back.
    rect(d, 15, 8, 2, 8, CREAM)
    blob(d, [(16, 16), (8, 14), (9, 17), (16, 17)], CREAM)
    disc(d, 16, 16, 2, GOLD_L)
    # Reverse arrow on the rim.
    blob(d, [(24, 6), (29, 8), (24, 11)], RED)
    rect(d, 22, 8, 4, 2, RED)
    return outline(im)


def wildeye():
    im = canvas()
    d = ImageDraw.Draw(im)
    blob(d, [(4, 16), (16, 7), (28, 16), (16, 25)], CREAM)
    blob(d, [(8, 16), (16, 10), (24, 16), (16, 22)], PURPLE)
    disc(d, 16, 16, 3, PURPLE_D)
    # Four-point glint so it reads as the wild eye, not a plain eye.
    blob(d, [(16, 6), (17, 12), (16, 14), (15, 12)], GOLD_L)
    rect(d, 12, 14, 2, 2, WHITE)
    return outline(im)


def purse():
    im = canvas()
    d = ImageDraw.Draw(im)
    blob(d, [(8, 12), (24, 12), (26, 26), (6, 26)], RED)
    rect(d, 10, 14, 12, 3, RED_D)
    rect(d, 14, 8, 4, 6, GOLD_D)
    disc(d, 11, 10, 3, GOLD)
    disc(d, 20, 9, 3, GOLD)
    disc(d, 16, 7, 2, GOLD_L)
    rect(d, 13, 18, 6, 4, GOLD)
    rect(d, 14, 19, 2, 2, GOLD_L)
    return outline(im)


def extras():
    im = canvas()
    d = ImageDraw.Draw(im)
    # Two arrows chasing each other: an extra spin.
    disc(d, 16, 16, 10, GREEN_D)
    disc(d, 16, 16, 6, (0, 0, 0, 0))
    # Punch the hole by drawing transparent... ImageDraw doesn't erase.
    # Rebuild: ring via two discs on a fresh image using numpy.
    im = canvas()
    d = ImageDraw.Draw(im)
    disc(d, 16, 17, 11, GREEN)
    arr = np.array(im)
    yy, xx = np.ogrid[:32, :32]
    hole = (xx - 16) ** 2 + (yy - 17) ** 2 <= 5 ** 2
    arr[hole] = (0, 0, 0, 0)
    im = Image.fromarray(arr, "RGBA")
    d = ImageDraw.Draw(im)
    blob(d, [(22, 8), (28, 12), (21, 14)], GOLD_L)
    blob(d, [(10, 22), (6, 16), (13, 16)], GOLD)
    rect(d, 15, 14, 3, 7, CREAM)
    rect(d, 13, 16, 7, 3, CREAM)
    return outline(im)


def magnet():
    im = canvas()
    d = ImageDraw.Draw(im)
    # Horseshoe. Left leg red, right leg blue: two columns pulled together.
    rect(d, 7, 8, 6, 16, RED)
    rect(d, 19, 8, 6, 16, BLUE)
    blob(d, [(7, 8), (13, 8), (13, 12), (19, 12), (19, 8), (25, 8), (25, 14), (7, 14)], SILVER)
    rect(d, 7, 20, 6, 4, SILVER_D)
    rect(d, 19, 20, 6, 4, SILVER_D)
    rect(d, 8, 21, 4, 2, CREAM)
    rect(d, 20, 21, 4, 2, CREAM)
    return outline(im)


def stipend():
    im = canvas()
    d = ImageDraw.Draw(im)
    for i, y in enumerate((18, 13, 8)):
        disc(d, 16, y + 4, 8, GOLD_D)
        disc(d, 16, y + 3, 8, GOLD)
        rect(d, 8, y + 2, 16, 3, GOLD_L)
    # Ribbon across the stack: pay.
    rect(d, 6, 15, 20, 4, RED)
    blob(d, [(6, 15), (6, 19), (3, 22), (6, 20)], RED_D)
    blob(d, [(26, 15), (26, 19), (29, 22), (26, 20)], RED_D)
    return outline(im)


def charm():
    im = canvas()
    d = ImageDraw.Draw(im)
    for cx, cy in ((11, 11), (21, 11), (11, 21), (21, 21)):
        disc(d, cx, cy, 5, GREEN)
        disc(d, cx, cy, 2, GREEN_D)
    disc(d, 16, 16, 3, GOLD)
    disc(d, 16, 16, 1, GOLD_L)
    return outline(im)


def goldbag():
    im = canvas()
    d = ImageDraw.Draw(im)
    blob(d, [(10, 12), (22, 12), (26, 26), (6, 26)], BROWN)
    blob(d, [(12, 8), (20, 8), (18, 13), (14, 13)], BROWN_D)
    rect(d, 14, 11, 4, 3, GOLD_D)
    disc(d, 16, 19, 5, GOLD)
    rect(d, 15, 16, 2, 3, GOLD_L)
    rect(d, 8, 22, 4, 2, BROWN_D)
    return outline(im)


def main():
    os.makedirs(OUT, exist_ok=True)
    icons = [
        ("goldtooth", goldtooth),
        ("clock", clock),
        ("wildeye", wildeye),
        ("purse", purse),
        ("extras", extras),
        ("magnet", magnet),
        ("stipend", stipend),
        ("charm", charm),
        ("goldbag", goldbag),
    ]
    sheet = Image.new("RGBA", (len(icons) * 80, 80), (32, 34, 42, 255))
    for i, (name, fn) in enumerate(icons):
        im = fn()
        im.save(os.path.join(OUT, name + ".png"), "PNG")
        big = im.resize((64, 64), Image.NEAREST)
        sheet.alpha_composite(big, (i * 80 + 8, 8))
    sheet.save(PREVIEW)
    print("wrote", len(icons), "icons to", OUT)


if __name__ == "__main__":
    main()
