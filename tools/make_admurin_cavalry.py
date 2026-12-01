#!/usr/bin/env python3
"""Pack Admurin's Horse Rider atlases into the sheets the game loads.

The source pack is NOT stored in this repo. Point HORSE_PACK at the extracted
PixelHorse_V1.0 directory (the itch download). Official complete atlases stay
64x64 cells. This script never crops a horse into a smaller homemade frame.

Native frames all face the same way (head toward +x). The west row is a
mirror of the whole finished frame, so the saddle stays on the horse.
Weapons are drawn on the rider after the official frame is copied.
"""
from pathlib import Path
import os
from PIL import Image, ImageDraw, ImageOps

ROOT = Path(__file__).resolve().parents[1]
CHAR = ROOT / "assets" / "characters"
PACK = Path(os.environ.get(
    "HORSE_PACK",
    "/tmp/pixelhorse/PixelHorse_V1.0",
))

CELL = 64
# Official Horse Rider I complete atlas, row, col. Confirmed non-empty.
IDLE = [(0, 6), (1, 0), (1, 1)]
RUN = [(1, 4), (1, 5), (1, 6)]
RAISE = [(3, 2), (3, 3), (3, 4), (3, 5)]
STOP = [(2, 3), (2, 4)]
OFF = [(4, 5), (4, 6), (5, 0)]
ORDER = IDLE + RUN + RAISE + STOP + OFF

K = (16, 14, 16, 255)
WOOD = (122, 74, 36, 255)
WOOD_D = (72, 42, 18, 255)
STEEL = (214, 216, 222, 255)
STEEL_D = (96, 102, 114, 255)
GOLD = (232, 186, 64, 255)
RED = (176, 42, 40, 255)
RED_D = (110, 24, 28, 255)


def load_atlas(name):
    path = PACK / name
    im = Image.open(path).convert("RGBA")
    if im.size != (448, 384):
        raise SystemExit(f"unexpected atlas size {im.size} for {path}")
    return im


def cell(atlas, row, col):
    x, y = col * CELL, row * CELL
    fr = atlas.crop((x, y, x + CELL, y + CELL))
    if fr.getbbox() is None:
        raise SystemExit(f"empty cell {row},{col}")
    return fr


def is_outline(p):
    r, g, b, a = p
    return a > 20 and r < 48 and g < 48 and b < 56


def is_skin(p):
    r, g, b, a = p
    return a > 20 and r > 145 and b > 95 and abs(g - b) < 45 and r > g


def is_horse_body(p):
    """Tan, brown, or maroon of the mount. Leaves the rider's skin and outlines."""
    r, g, b, a = p
    if a < 20 or is_outline(p) or is_skin(p):
        return False
    if b >= 115:
        return False
    return r > 55 and (r - b) > 18 and g < r + 10


def recolor(frame, mode):
    if mode == "keep":
        return frame
    out = frame.copy()
    px = out.load()
    for y in range(CELL):
        for x in range(CELL):
            p = px[x, y]
            if not is_horse_body(p):
                continue
            r, g, b, a = p
            if mode == "grey":
                lum = r * 0.35 + g * 0.45 + b * 0.20
                px[x, y] = (int(lum * 0.78), int(lum * 0.82), int(min(255, lum * 0.92)), a)
            elif mode == "dark":
                px[x, y] = (int(r * 0.48), int(g * 0.42), int(b * 0.40), a)
            elif mode == "pale":
                px[x, y] = (
                    min(255, int(r * 1.08 + 28)),
                    min(255, int(g * 1.05 + 22)),
                    min(255, int(b * 0.95 + 18)),
                    a,
                )
            elif mode == "crimson_rider":
                # Only the upper rider (helmet / coat), never the mount below.
                if y < 34 and r > 90 and g > 60:
                    px[x, y] = (min(210, int(r * 0.85 + 40)), int(g * 0.35), int(b * 0.32), a)
    return out


WOOD_HI = (176, 118, 62, 255)
STEEL_HI = (236, 238, 242, 255)
GOLD_D = (150, 96, 28, 255)

# Grip, tip, and banner-pole top, per packed frame.
# 0-2 idle, 3-5 run, 6-9 raise (lift, high, thrust, follow), 10-11 hurt.
# Death frames keep the official rider and get no extra weapon.
POSES = {
    0: ((36, 32), (58, 27), (25, 14)),
    1: ((36, 31), (58, 26), (25, 13)),
    2: ((37, 32), (59, 27), (26, 14)),
    3: ((37, 31), (60, 26), (26, 13)),
    4: ((38, 32), (60, 27), (27, 14)),
    5: ((37, 30), (59, 25), (26, 12)),
    6: ((33, 32), (46, 16), (22, 16)),
    7: ((29, 31), (36, 11), (20, 14)),
    8: ((26, 29), (61, 20), (19, 13)),
    9: ((28, 31), (62, 25), (21, 15)),
    10: ((34, 33), (50, 30), (24, 17)),
    11: ((33, 34), (48, 31), (23, 18)),
}


def stamp(px, x, y, color):
    x, y = int(x), int(y)
    if color and 0 <= x < CELL and 0 <= y < CELL:
        px[x, y] = color


def paint_local(px, origin, ux, uy, spec):
    pxu, pyu = -uy, ux
    ox, oy = origin
    for lx, ly, col in spec:
        stamp(px, round(ox + ux * lx + pxu * ly), round(oy + uy * lx + pyu * ly), col)


def direction(grip, tip):
    dx, dy = tip[0] - grip[0], tip[1] - grip[1]
    length = (dx * dx + dy * dy) ** 0.5
    if length < 1:
        return 1.0, 0.0, 1.0
    return dx / length, dy / length, length


def lance_pixels(length, kind):
    """kind: plain, long, barbed. Local +x runs from the hand toward the point."""
    pix = []
    head = 8 if kind == "barbed" else 7
    shaft = max(4, int(length) - head)
    thick = (-1, 0, 1, 2) if kind == "barbed" else (-1, 0, 1)
    for i in range(shaft):
        for ly in thick:
            edge = ly in (thick[0], thick[-1])
            if kind == "long" and i in (3, 4) and not edge:
                col = GOLD if i == 3 else GOLD_D
            elif edge:
                col = K
            elif ly == thick[1]:
                col = WOOD_HI
            else:
                col = WOOD_D if i % 4 == 0 else WOOD
            pix.append((i, ly, col))
    tip = shaft + head - 1
    wings = 3 if kind == "barbed" else 2
    for n, ly_span, col in (
        (0, (0,), STEEL_HI),
        (1, (-1, 0, 1), STEEL_HI),
        (2, (-2, -1, 0, 1, 2), STEEL),
        (3, tuple(range(-wings, wings + 1)), STEEL),
        (4, (-2, -1, 0, 1, 2), STEEL_D),
        (5, (-1, 0, 1), STEEL_D),
    ):
        for ly in ly_span:
            pix.append((tip - n, ly, col))
    for ly in range(-wings - 1, wings + 2):
        pix.append((tip - 3, ly, K))
    pix.append((tip + 1, 0, K))
    if kind == "barbed":
        for ly, back in ((-3, 2), (3, 2), (-3, 3), (3, 3)):
            pix.append((tip - 3 - back, ly, STEEL_D if back == 2 else K))
    if kind == "long":
        # A short pennon under the head.
        for i, col in ((tip - 2, RED), (tip - 1, RED), (tip - 2, RED_D)):
            pix.append((i, 3, col))
        pix.append((tip - 3, 3, K))
        pix.append((tip - 1, 4, RED_D))
    return pix


def hammer_pixels(length, huge):
    pix = []
    haft = max(5, int(length) - (5 if huge else 4))
    for i in range(haft):
        pix.append((i, -1, K))
        pix.append((i, 2, K))
        pix.append((i, 0, WOOD))
        pix.append((i, 1, WOOD_HI if i % 3 else WOOD_D))
    half = 6 if huge else 4
    face = 4 if huge else 3
    for ly in range(-half - 1, half + 2):
        for t in range(-1, face + 2):
            pix.append((haft + t, ly, K))
    for ly in range(-half, half + 1):
        for t in range(face + 1):
            if huge and ly in (-half, -1, half):
                col = STEEL_D
            elif ly < 0:
                col = STEEL_HI
            elif ly > half - 2:
                col = STEEL_D
            else:
                col = STEEL
            pix.append((haft + t, ly, col))
    # Peen on the back of the head, opposite the striking face.
    pix.append((haft - 2, 0, STEEL))
    pix.append((haft - 2, 1, STEEL_D))
    pix.append((haft - 3, 0, K))
    pix.append((haft - 3, 1, K))
    if huge:
        for ly in (-half + 1, 0, half - 1):
            pix.append((haft + face, ly, STEEL_HI))
            pix.append((haft, ly, STEEL_D))
    return pix


def draw_along(px, grip, tip, pixels):
    ux, uy, _ = direction(grip, tip)
    paint_local(px, grip, ux, uy, pixels)


def draw_banner(px, top, color):
    x, y = top
    cloth = color
    fold = tuple(max(0, c - 55) if i < 3 else c for i, c in enumerate(color))
    light = tuple(min(255, c + 36) if i < 3 else c for i, c in enumerate(color))
    for i in range(17):
        stamp(px, x, y + i, WOOD_D if i % 4 == 0 else WOOD)
        stamp(px, x + 1, y + i, K)
    stamp(px, x, y - 1, GOLD)
    stamp(px, x + 1, y - 1, GOLD_D)
    # Cloth flies backward (left on an east-facing frame).
    # Forked fly so the cloth does not read as a sign board.
    for dy in range(12):
        width = 11
        if dy < 2:
            width = 8 + dy
        elif dy >= 9:
            width = 12 - dy
        if 4 <= dy <= 7:
            width = 12
        for dx in range(1, width + 1):
            edge = dx == width or dy in (0, 11)
            if edge:
                col = K
            elif dx <= 3:
                col = fold
            elif dy in (5, 6):
                col = fold
            elif dy < 3:
                col = light
            else:
                col = cloth
            stamp(px, x - dx, y + dy, col)


def decorate(frame, gear, index):
    if not gear or index not in POSES:
        return frame
    out = frame.copy()
    px = out.load()
    grip, tip, pole = POSES[index]
    kind = gear.get("weapon")
    if kind == "lance":
        draw_along(px, grip, tip, lance_pixels(direction(grip, tip)[2], "plain"))
    elif kind == "lance_long":
        # Push the point a little farther than the shared pose.
        ux, uy, _ = direction(grip, tip)
        far = (tip[0] + ux * 4, tip[1] + uy * 4)
        draw_along(px, grip, far, lance_pixels(direction(grip, far)[2], "long"))
    elif kind == "lance_barbed":
        draw_along(px, grip, tip, lance_pixels(direction(grip, tip)[2], "barbed"))
    elif kind == "hammer":
        draw_along(px, grip, tip, hammer_pixels(direction(grip, tip)[2], False))
    elif kind == "hammer_huge":
        ux, uy, _ = direction(grip, tip)
        far = (tip[0] + ux * 2, tip[1] + uy * 2)
        draw_along(px, grip, far, hammer_pixels(direction(grip, far)[2], True))
    if gear.get("banner"):
        draw_banner(px, pole, gear.get("banner_color", RED))
    if gear.get("plume"):
        for i, col in enumerate((K, RED_D, RED, RED)):
            stamp(px, 36 + (i > 1), 16 - i, col)
    return out


STYLES = [
    # Horse I: base cavalry and the lance line.
    dict(id="cavalry", atlas="I", recolor="keep"),
    dict(id="cavalry_crimson", atlas="I", recolor="crimson_rider", gear=dict(plume=True)),
    dict(id="vanguard", atlas="I", recolor="keep", gear=dict(weapon="lance")),
    dict(id="captain", atlas="I", recolor="keep", gear=dict(weapon="lance_long", banner=True, banner_color=RED)),
    dict(id="breakcav", atlas="I", recolor="dark", gear=dict(weapon="lance_barbed")),
    # Horse II: the heavier mount, hammer line.
    dict(id="hammer", atlas="II", recolor="grey", gear=dict(weapon="hammer")),
    dict(id="siege", atlas="II", recolor="dark", gear=dict(weapon="hammer_huge")),
    dict(id="bannercav", atlas="II", recolor="pale", gear=dict(banner=True, banner_color=GOLD)),
]

FILES = {
    "cavalry": "cavalry.png",
    "cavalry_crimson": "cavalry_crimson.png",
    "vanguard": "cls_vanguard.png",
    "captain": "cls_captain.png",
    "breakcav": "cls_breakcav.png",
    "hammer": "cls_hammer.png",
    "siege": "cls_siege.png",
    "bannercav": "cls_bannercav.png",
}


def build(style, atlases):
    atlas = atlases[style["atlas"]]
    sheet = Image.new("RGBA", (CELL * len(ORDER), CELL * 2), (0, 0, 0, 0))
    for i, (row, col) in enumerate(ORDER):
        fr = decorate(recolor(cell(atlas, row, col), style["recolor"]), style.get("gear"), i)
        sheet.paste(fr, (i * CELL, 0))
        sheet.paste(ImageOps.mirror(fr), (i * CELL, CELL))
    return sheet


def main():
    if not PACK.is_dir():
        raise SystemExit(f"horse pack not found: {PACK}")
    atlases = {
        "I": load_atlas("64x64_Atlas_HorseRider_I_Complete.png"),
        "II": load_atlas("64x64_Atlas_HorseRider_II_Complete.png"),
    }
    CHAR.mkdir(parents=True, exist_ok=True)
    for style in STYLES:
        sheet = build(style, atlases)
        dest = CHAR / FILES[style["id"]]
        sheet.save(dest)
        print("wrote", dest.name, sheet.size)


if __name__ == "__main__":
    main()
