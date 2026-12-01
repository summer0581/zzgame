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


def draw_lance(dr, long=False):
    # Forward of the rider, above the neck, so the official head stays visible.
    x0, y0 = 40, 22
    reach = 16 if long else 12
    x1, y1 = x0 + reach, y0 - 5
    dr.line([(x0, y0), (x1, y1)], fill=K, width=3)
    dr.line([(x0, y0), (x1, y1)], fill=WOOD, width=1)
    dr.polygon([(x1 + 3, y1 - 1), (x1 - 1, y1 - 3), (x1 - 1, y1 + 2)], fill=STEEL, outline=K)


def draw_hammer(dr, huge=False):
    x0, y0 = 38, 24
    reach = 12 if huge else 9
    x1 = x0 + reach
    dr.line([(x0, y0), (x1, y0 - 2)], fill=K, width=3)
    dr.line([(x0, y0), (x1, y0 - 2)], fill=WOOD_D, width=1)
    hw, hh = (11, 9) if huge else (8, 7)
    dr.rectangle((x1, y0 - hh, x1 + hw, y0 - 2 + 2), fill=STEEL_D, outline=K)
    dr.rectangle((x1 + 2, y0 - hh + 2, x1 + hw - 2, y0 - 3), fill=STEEL)


def draw_banner(dr, color=RED):
    x, top = 30, 6
    dr.line([(x, top), (x, top + 18)], fill=K, width=2)
    dr.line([(x, top), (x, top + 18)], fill=WOOD, width=1)
    dr.polygon([(x, top + 1), (x + 10, top + 5), (x, top + 9)], fill=color, outline=K)


def decorate(frame, gear):
    if not gear:
        return frame
    out = frame.copy()
    dr = ImageDraw.Draw(out)
    kind = gear.get("weapon")
    if kind == "lance":
        draw_lance(dr, long=False)
    elif kind == "lance_long":
        draw_lance(dr, long=True)
    elif kind == "hammer":
        draw_hammer(dr, huge=False)
    elif kind == "hammer_huge":
        draw_hammer(dr, huge=True)
    if gear.get("banner"):
        draw_banner(dr, gear.get("banner_color", RED))
    if gear.get("plume"):
        dr.line([(34, 14), (38, 6)], fill=K, width=2)
        dr.line([(34, 14), (38, 6)], fill=RED, width=1)
    return out


STYLES = [
    # Horse I: base cavalry and the lance line.
    dict(id="cavalry", atlas="I", recolor="keep"),
    dict(id="cavalry_crimson", atlas="I", recolor="crimson_rider", gear=dict(plume=True)),
    dict(id="vanguard", atlas="I", recolor="keep", gear=dict(weapon="lance_long")),
    dict(id="captain", atlas="I", recolor="keep", gear=dict(weapon="lance_long", banner=True, banner_color=RED)),
    dict(id="breakcav", atlas="I", recolor="dark", gear=dict(weapon="lance_long")),
    # Horse II: the heavier mount, hammer line.
    dict(id="hammer", atlas="II", recolor="grey", gear=dict(weapon="hammer")),
    dict(id="siege", atlas="II", recolor="dark", gear=dict(weapon="hammer_huge")),
    dict(id="bannercav", atlas="II", recolor="pale", gear=dict(weapon="hammer", banner=True, banner_color=GOLD)),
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
        fr = decorate(recolor(cell(atlas, row, col), style["recolor"]), style.get("gear"))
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
