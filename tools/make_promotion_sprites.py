#!/usr/bin/env python3
"""In-house Puny-style class and boss sheets for v0.6.0.

Base soldiers, archers, mages, jesters and the cavalry horse stay the CC0
Puny sheets already in assets/characters. This script pastes those frames
onto a larger canvas and draws new weapons, helmets, capes, spikes or
barding so a class reads as a different silhouette, not a recolor.

Bosses are drawn from scratch in the same chunky outlined style.
"""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
CHAR = ROOT / "assets" / "characters"

K = (12, 10, 14, 255)
STEEL = (176, 186, 198, 255)
STEEL_D = (96, 104, 118, 255)
GOLD = (228, 184, 64, 255)
GOLD_D = (150, 100, 28, 255)
NAVY = (36, 52, 110, 255)
RED = (168, 42, 40, 255)
RED_D = (110, 24, 28, 255)
ICE = (150, 220, 240, 255)
ICE_D = (60, 120, 170, 255)
FIRE = (230, 90, 28, 255)
FIRE_D = (140, 30, 16, 255)
PURPLE = (150, 70, 180, 255)
GREEN = (70, 150, 70, 255)
WOOD = (120, 72, 36, 255)
WOOD_D = (70, 40, 18, 255)
HORN = (236, 224, 190, 255)
WHITE = (244, 240, 230, 255)

HUM = dict(fw=56, fh=48, ox=12, oy=12, foot=35, sw=32, sh=32, rows=8, cols=24)
# The mount itself is the smaller horse in cavalry.png. This canvas only
# leaves room for a lance, hammer or banner around that horse.
CAV = dict(fw=80, fh=56, ox=8, oy=16, foot=47, sw=48, sh=32, rows=2, cols=24)


def is_rider_core(p):
    r, g, b, a = p
    if a < 40:
        return False
    if r > 190 and g > 120 and b > 70 and (r - g) < 80:
        return True
    if r > 160 and g > 100 and b < 130 and (r - g) < 100 and (r - b) > 40:
        return True
    if r > 200 and g > 200 and b > 180:
        return True
    if r > 180 and g > 180 and b > 170 and abs(r - g) < 20:
        return True
    if r > 80 and (r - max(g, b)) > 30 and abs(g - b) < 16:
        return True
    if r > 190 and g > 90 and b > 70 and abs(g - b) < 40:
        return True
    return False


def bbox_of(im):
    return im.getbbox()


def facing_sign(row):
    # +1: equipment sticks out to the right (east-ish). -1: to the left.
    if row in (5, 6, 7):
        return -1
    return 1


def draw_crest(dr, bb):
    x0, y0, x1, _y1 = bb
    cx = (x0 + x1) // 2
    dr.polygon([(cx, y0 - 8), (cx + 5, y0), (cx - 5, y0)], fill=GOLD, outline=K)


def draw_horns(dr, bb):
    x0, y0, x1, _y1 = bb
    cx = (x0 + x1) // 2
    for s in (-1, 1):
        base = cx + s * 4
        dr.line([(base, y0 + 1), (base + s * 7, y0 - 8), (base + s * 9, y0 - 4)], fill=K, width=3)
        dr.line([(base, y0 + 1), (base + s * 6, y0 - 7)], fill=HORN, width=1)


def draw_plume(dr, bb):
    x0, y0, x1, _y1 = bb
    cx = (x0 + x1) // 2
    dr.line([(cx, y0), (cx + 2, y0 - 12)], fill=K, width=3)
    dr.line([(cx, y0 - 1), (cx + 2, y0 - 11)], fill=RED, width=1)
    dr.ellipse((cx - 1, y0 - 14, cx + 5, y0 - 10), fill=RED, outline=K)


def draw_wizard(dr, bb, tall=False):
    x0, y0, x1, _y1 = bb
    cx = (x0 + x1) // 2
    h = 16 if tall else 11
    dr.polygon([(cx, y0 - h), (cx + 7, y0 + 1), (cx - 7, y0 + 1)], fill=ICE_D, outline=K)
    dr.point((cx, y0 - h - 1), fill=WHITE)


def draw_hood(dr, bb):
    x0, y0, x1, _y1 = bb
    dr.polygon([(x0 + 1, y0 + 2), ((x0 + x1) // 2, y0 - 7), (x1 - 1, y0 + 2)], fill=(40, 36, 48, 255), outline=K)


def draw_crown(dr, bb):
    x0, y0, x1, _y1 = bb
    y = y0 - 1
    dr.rectangle((x0 + 1, y - 3, x1 - 1, y + 1), fill=GOLD, outline=K)
    for x in (x0 + 2, (x0 + x1) // 2, x1 - 3):
        dr.polygon([(x, y - 7), (x + 2, y - 2), (x - 2, y - 2)], fill=GOLD, outline=K)


def draw_jester(dr, bb, tall=False):
    x0, y0, x1, _y1 = bb
    cx = (x0 + x1) // 2
    h = 12 if tall else 8
    for s, col in ((-1, RED), (1, ICE_D)):
        dr.polygon([(cx, y0 - 1), (cx + s * 8, y0 - h), (cx + s * 3, y0 - 1)], fill=col, outline=K)
        dr.ellipse((cx + s * 8 - 2, y0 - h - 3, cx + s * 8 + 2, y0 - h + 1), fill=GOLD, outline=K)
    if tall:
        dr.polygon([(cx, y0 - 2), (cx + 3, y0 - h - 4), (cx - 3, y0 - 2)], fill=PURPLE, outline=K)
        dr.ellipse((cx - 2, y0 - h - 7, cx + 2, y0 - h - 3), fill=GOLD, outline=K)


def draw_feather(dr, bb):
    x0, y0, x1, _y1 = bb
    cx = (x0 + x1) // 2 + 2
    dr.line([(cx, y0 + 1), (cx + 6, y0 - 10)], fill=K, width=3)
    dr.line([(cx, y0), (cx + 5, y0 - 9)], fill=GREEN, width=1)


HELMS = {
    "crest": draw_crest,
    "horns": draw_horns,
    "plume": draw_plume,
    "wizard": lambda dr, bb: draw_wizard(dr, bb, False),
    "wizard_tall": lambda dr, bb: draw_wizard(dr, bb, True),
    "hood": draw_hood,
    "crown": draw_crown,
    "jester": lambda dr, bb: draw_jester(dr, bb, False),
    "jester_tall": lambda dr, bb: draw_jester(dr, bb, True),
    "feather": draw_feather,
}


def draw_spear(dr, bb, sign, length, color=STEEL):
    x0, y0, x1, y1 = bb
    cy = (y0 + y1) // 2 - 2
    x = x1 - 1 if sign > 0 else x0 + 1
    x2 = x + sign * length
    dr.line([(x, cy), (x2, cy - 1)], fill=WOOD_D, width=3)
    dr.line([(x, cy), (x2, cy - 1)], fill=WOOD, width=1)
    tip = x2 + sign * 5
    dr.polygon([(tip, cy - 1), (x2 - sign * 1, cy - 4), (x2 - sign * 1, cy + 2)], fill=color, outline=K)


def draw_lance(dr, bb, sign, length):
    draw_spear(dr, bb, sign, length, GOLD)


def draw_greatsword(dr, bb, sign, length, wide=False):
    x0, y0, x1, y1 = bb
    cy = (y0 + y1) // 2
    x = (x1 - 2) if sign > 0 else (x0 + 2)
    x2 = x + sign * length
    w = 4 if wide else 3
    dr.line([(x, cy), (x2, cy - 2)], fill=K, width=w + 2)
    dr.line([(x, cy), (x2, cy - 2)], fill=STEEL, width=w)
    dr.line([(x + sign * 2, cy - 3), (x + sign * 2, cy + 3)], fill=GOLD, width=2)


def draw_daggers(dr, bb, sign):
    x0, y0, x1, y1 = bb
    cy = (y0 + y1) // 2
    for dy, length in ((-4, 9), (3, 8)):
        x = (x1 - 1) if sign > 0 else (x0 + 1)
        x2 = x + sign * length
        dr.line([(x, cy + dy), (x2, cy + dy - 2)], fill=K, width=3)
        dr.line([(x, cy + dy), (x2, cy + dy - 2)], fill=STEEL, width=1)


def draw_bow(dr, bb, sign, reach):
    x0, y0, x1, y1 = bb
    cy = (y0 + y1) // 2
    x = (x1 + 1) if sign > 0 else (x0 - 1)
    # A tall arc in front of the body.
    box = [x - 2, cy - reach, x + 8, cy + reach] if sign > 0 else [x - 8, cy - reach, x + 2, cy + reach]
    dr.arc(box, 290 if sign > 0 else 70, 70 if sign > 0 else 250, fill=K, width=3)
    dr.arc(box, 290 if sign > 0 else 70, 70 if sign > 0 else 250, fill=WOOD, width=1)
    y0a, y1a = cy - reach + 2, cy + reach - 2
    dr.line([(x + (2 if sign > 0 else -2), y0a), (x + (2 if sign > 0 else -2), y1a)], fill=WHITE, width=1)


def draw_staff(dr, bb, sign, gem):
    x0, y0, x1, y1 = bb
    cx = (x0 + x1) // 2 + sign * 6
    top = y0 - 12
    bot = y1 - 2
    dr.line([(cx, top), (cx, bot)], fill=K, width=3)
    dr.line([(cx, top + 1), (cx, bot)], fill=WOOD, width=1)
    r = 4
    dr.ellipse((cx - r, top - r, cx + r, top + r), fill=gem, outline=K)


def draw_orb(dr, bb, sign, big=False):
    x0, y0, x1, y1 = bb
    cx = ((x1 + 6) if sign > 0 else (x0 - 6))
    cy = (y0 + y1) // 2 - 4
    r = 7 if big else 5
    dr.ellipse((cx - r - 1, cy - r - 1, cx + r + 1, cy + r + 1), fill=K)
    dr.ellipse((cx - r, cy - r, cx + r, cy + r), fill=FIRE)
    dr.point((cx - 2, cy - 2), fill=WHITE)


def draw_hammer(dr, bb, sign, huge=False):
    x0, y0, x1, y1 = bb
    cy = (y0 + y1) // 2
    x = (x1 - 1) if sign > 0 else (x0 + 1)
    length = 16 if huge else 12
    x2 = x + sign * length
    dr.line([(x, cy), (x2, cy)], fill=K, width=4)
    dr.line([(x, cy), (x2, cy)], fill=WOOD, width=2)
    hw, hh = (12, 10) if huge else (9, 8)
    hx = x2 if sign > 0 else x2 - hw
    dr.rectangle((hx, cy - hh // 2, hx + hw, cy + hh // 2), fill=STEEL_D, outline=K)
    dr.rectangle((hx + 2, cy - hh // 2 + 2, hx + hw - 2, cy - 1), fill=STEEL)


def draw_tower(dr, bb, sign, big=False):
    x0, y0, x1, y1 = bb
    cy = (y0 + y1) // 2 + 1
    w, h = (14, 20) if big else (11, 16)
    # Off-hand: opposite the facing, so the shield sticks out the other side.
    if sign > 0:
        x = x0 - w + 2
    else:
        x = x1 - 2
    y = cy - h // 2
    dr.polygon(
        [(x, y + 2), (x + w, y + 2), (x + w, y + h - 5), (x + w // 2, y + h), (x, y + h - 5)],
        fill=NAVY,
        outline=K,
    )
    dr.line([(x + 2, cy), (x + w - 2, cy)], fill=GOLD, width=1)
    dr.line([(x + w // 2, y + 4), (x + w // 2, y + h - 6)], fill=GOLD, width=1)
    # Rim so it reads even over the body.
    dr.rectangle((x + 1, y + 3, x + w - 1, y + 6), fill=STEEL)


def draw_spikes(dr, bb, length):
    x0, y0, x1, y1 = bb
    cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
    dirs = [(1, 0), (-1, 0), (0, -1), (0, 1), (1, -1), (-1, -1), (1, 1), (-1, 1),
            (2, -1), (-2, -1), (2, 1), (-2, 1)]
    for dx, dy in dirs:
        mag = max(abs(dx), abs(dy))
        ux, uy = dx / mag, dy / mag
        # Start on the bbox edge along this direction.
        if abs(ux) > abs(uy):
            sx = x1 if ux > 0 else x0
            sy = int(cy + uy * (y1 - y0) * 0.35)
        else:
            sy = y1 if uy > 0 else y0
            sx = int(cx + ux * (x1 - x0) * 0.35)
        ex = int(sx + ux * length)
        ey = int(sy + uy * length)
        dr.line([(sx, sy), (ex, ey)], fill=K, width=3)
        dr.line([(sx, sy), (ex, ey)], fill=STEEL, width=1)


def draw_pads(dr, bb, wide=False):
    x0, y0, x1, y1 = bb
    extra = 7 if wide else 4
    y = y0 + 3
    h = 6 if not wide else 8
    dr.rectangle((x0 - extra, y, x0 + 1, y + h), fill=STEEL_D, outline=K)
    dr.rectangle((x1 - 1, y, x1 + extra, y + h), fill=STEEL_D, outline=K)
    if wide:
        dr.rectangle((x0 - extra - 2, y + 1, x0 - extra + 2, y + h + 3), fill=GOLD_D, outline=K)
        dr.rectangle((x1 + extra - 2, y + 1, x1 + extra + 2, y + h + 3), fill=GOLD_D, outline=K)


def draw_cape(dr, bb, color, sign):
    x0, y0, x1, y1 = bb
    # Keep the cape on the body. A long weapon must not drag it off to one side,
    # so hang it from the upper third of the box instead of the full bounds.
    cy0 = y0 + max(2, (y1 - y0) // 5)
    cy1 = y0 + max(8, (y1 - y0) // 2)
    reach = 8
    if sign > 0:
        pts = [(x0 + 4, cy0), (x0 - reach, cy0 + 2), (x0 - reach + 1, cy1), (x0 + 3, cy1)]
    else:
        pts = [(x1 - 4, cy0), (x1 + reach, cy0 + 2), (x1 + reach - 1, cy1), (x1 - 3, cy1)]
    dr.polygon(pts, fill=color, outline=K)


def draw_banner(dr, bb, sign, color=RED):
    x0, y0, x1, _y1 = bb
    cx = (x0 + x1) // 2
    # A tall flag above the body, not a hairline at the bounding-box edge.
    x = cx - sign * 4
    top = y0 - 18
    dr.line([(x, top), (x, y0 + 8)], fill=K, width=3)
    dr.line([(x, top), (x, y0 + 8)], fill=WOOD, width=1)
    flag = [(x, top + 1), (x + sign * 14, top + 6), (x, top + 12)]
    dr.polygon(flag, fill=color, outline=K)


def apply_gear(canvas, style, row, col):
    if col >= 21:
        return canvas
    bb = bbox_of(canvas)
    if not bb:
        return canvas
    # Ignore a bbox that is only a few specks.
    if bb[2] - bb[0] < 4 or bb[3] - bb[1] < 4:
        return canvas
    dr = ImageDraw.Draw(canvas)
    sign = facing_sign(row)
    # North-facing: keep the read, but shorten forward weapons so the back of the head stays visible.
    short = 0.65 if row == 4 else 1
    if style.get("cape") and col < 19:
        draw_cape(dr, bb, style["cape"], sign)
    kind = style.get("weapon")
    if kind == "spear":
        draw_spear(dr, bb, sign, int(14 * short))
    elif kind == "spear_long":
        draw_spear(dr, bb, sign, int(20 * short), GOLD)
    elif kind == "lance":
        draw_lance(dr, bb, sign, int(16 * short))
    elif kind == "lance_long":
        draw_lance(dr, bb, sign, int(24 * short))
    elif kind == "greatsword":
        draw_greatsword(dr, bb, sign, int(14 * short))
    elif kind == "greatsword_huge":
        draw_greatsword(dr, bb, sign, int(20 * short), wide=True)
    elif kind == "daggers":
        draw_daggers(dr, bb, sign)
    elif kind == "bow":
        draw_bow(dr, bb, sign, 8)
    elif kind == "bow_long":
        draw_bow(dr, bb, sign, 12)
    elif kind == "staff_ice":
        draw_staff(dr, bb, sign, ICE)
    elif kind == "staff_fire":
        draw_staff(dr, bb, sign, FIRE)
    elif kind == "orb":
        draw_orb(dr, bb, sign, False)
    elif kind == "orb_big":
        draw_orb(dr, bb, sign, True)
    elif kind == "hammer":
        draw_hammer(dr, bb, sign, False)
    elif kind == "hammer_huge":
        draw_hammer(dr, bb, sign, True)
    if style.get("shield"):
        draw_tower(dr, bb, sign, style.get("shield") == "big")
    if style.get("spikes"):
        draw_spikes(dr, bb, 7 if style["spikes"] == "long" else 5)
    if style.get("pads"):
        draw_pads(dr, bb, style.get("pads") == "wide")
    helm = style.get("helm")
    if helm and helm in HELMS and col < 19:
        HELMS[helm](dr, bb)
    if style.get("banner") and col < 19:
        draw_banner(dr, bb, sign, style.get("banner_color", RED))
    return canvas


def steelize(p):
    r, g, b, a = p
    if a < 40:
        return p
    lum = (r * 0.3 + g * 0.5 + b * 0.2)
    return (int(lum * 0.72), int(lum * 0.78), int(min(255, lum * 0.92)), a)


def recolor_mount(frame, widen=False):
    px = frame.load()
    w, h = frame.size
    mount = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            p = px[x, y]
            if p[3] >= 40 and not is_rider_core(p):
                mount[y][x] = True
                px[x, y] = steelize(p)
    if not widen:
        return frame
    extra = []
    for y in range(h):
        for x in range(w):
            if not mount[y][x]:
                continue
            for dy in (1, 2):
                yy = y + dy
                if yy < h and px[x, yy][3] < 40:
                    extra.append((x, yy))
            if x + 1 < w and px[x + 1, y][3] < 40:
                extra.append((x + 1, y))
    for x, y in extra:
        px[x, y] = (70, 78, 90, 255)
    return frame


def build_human(style):
    spec = HUM
    src = Image.open(CHAR / style["file"]).convert("RGBA")
    sheet = Image.new("RGBA", (spec["fw"] * spec["cols"], spec["fh"] * spec["rows"]), (0, 0, 0, 0))
    for row in range(spec["rows"]):
        for col in range(spec["cols"]):
            frame = src.crop((col * spec["sw"], row * spec["sh"], (col + 1) * spec["sw"], (row + 1) * spec["sh"]))
            canvas = Image.new("RGBA", (spec["fw"], spec["fh"]), (0, 0, 0, 0))
            canvas.paste(frame, (spec["ox"], spec["oy"]), frame)
            apply_gear(canvas, style, row, col)
            sheet.paste(canvas, (col * spec["fw"], row * spec["fh"]))
    return sheet


def build_cavalry(style):
    spec = CAV
    src = Image.open(CHAR / style["file"]).convert("RGBA")
    sheet = Image.new("RGBA", (spec["fw"] * spec["cols"], spec["fh"] * spec["rows"]), (0, 0, 0, 0))
    for row in range(spec["rows"]):
        for col in range(spec["cols"]):
            frame = src.crop((col * spec["sw"], row * spec["sh"], (col + 1) * spec["sw"], (row + 1) * spec["sh"]))
            if style.get("mount") == "steel":
                frame = recolor_mount(frame, widen=False)
            elif style.get("mount") == "steel_wide":
                frame = recolor_mount(frame, widen=True)
            canvas = Image.new("RGBA", (spec["fw"], spec["fh"]), (0, 0, 0, 0))
            canvas.paste(frame, (spec["ox"], spec["oy"]), frame)
            # Cavalry sheets only have east (row 0) and west (row 1).
            apply_gear(canvas, style, 2 if row == 0 else 6, col)
            sheet.paste(canvas, (col * spec["fw"], row * spec["fh"]))
    return sheet


def X(x, w, facing):
    return x if facing == "W" else (w - 1 - x)


def poly(dr, pts, facing, w, fill, outline=K):
    dr.polygon([(X(x, w, facing), y) for x, y in pts], fill=fill, outline=outline)


def line(dr, a, b, facing, w, fill, width=1):
    dr.line([(X(a[0], w, facing), a[1]), (X(b[0], w, facing), b[1])], fill=fill, width=width)


def rect(dr, box, facing, w, fill, outline=None):
    x0, y0, x1, y1 = box
    poly(dr, [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], facing, w, fill, outline)


def draw_miniboss(facing, pose):
    w, h = 56, 48
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dr = ImageDraw.Draw(im)
    bob = -1 if pose in ("idle1", "walk1", "walk3") else 0
    leg = {"walk0": -2, "walk1": 1, "walk2": 2, "walk3": -1}.get(pose, 0)
    axe = {"atk0": -6, "atk1": -10, "atk2": 3}.get(pose, 0)
    if pose == "hurt":
        bob = 2
    if pose == "dead":
        # A fallen cape and helm, clearly down.
        poly(dr, [(8, 36), (48, 34), (50, 44), (6, 46)], facing, w, RED_D, K)
        poly(dr, [(18, 30), (40, 30), (38, 42), (16, 42)], facing, w, (120, 128, 110, 255), K)
        return im
    # Cape, wider than the body.
    poly(dr, [(24, 14 + bob), (50, 12 + bob), (52, 40 + bob), (22, 38 + bob)], facing, w, RED, K)
    # Legs
    rect(dr, (26, 32 + bob, 33, 44 + leg), facing, w, (70, 72, 78, 255), K)
    rect(dr, (34, 32 + bob, 41, 44 - leg), facing, w, (70, 72, 78, 255), K)
    rect(dr, (25, 42 + leg, 34, 46 + leg), facing, w, (40, 40, 46, 255), K)
    rect(dr, (33, 42 - leg, 42, 46 - leg), facing, w, (40, 40, 46, 255), K)
    # Torso, broad
    poly(dr, [(22, 16 + bob), (44, 16 + bob), (46, 34 + bob), (20, 34 + bob)], facing, w, (150, 154, 162, 255), K)
    rect(dr, (24, 18 + bob, 42, 24 + bob), facing, w, GOLD_D, None)
    # Head
    rect(dr, (27, 8 + bob, 41, 18 + bob), facing, w, (96, 140, 72, 255), K)
    # Horns — the top silhouette.
    line(dr, (30, 10 + bob), (20, 1 + bob), facing, w, K, 3)
    line(dr, (30, 10 + bob), (21, 2 + bob), facing, w, HORN, 1)
    line(dr, (38, 10 + bob), (48, 1 + bob), facing, w, K, 3)
    line(dr, (38, 10 + bob), (47, 2 + bob), facing, w, HORN, 1)
    # Eye toward the facing.
    eye_x = 30
    rect(dr, (eye_x, 12 + bob, eye_x + 3, 14 + bob), facing, w, (240, 220, 60, 255), K)
    # Huge axe in front. Blade extends well past the body.
    hx, hy = 18, 24 + bob + axe
    line(dr, (30, 22 + bob), (hx, hy), facing, w, WOOD_D, 3)
    line(dr, (30, 22 + bob), (hx, hy), facing, w, WOOD, 1)
    poly(
        dr,
        [(hx + 2, hy - 12), (hx - 10, hy - 2), (hx - 8, hy + 8), (hx + 4, hy + 2)],
        facing, w, STEEL, K,
    )
    poly(dr, [(hx, hy - 8), (hx - 6, hy), (hx - 2, hy + 2)], facing, w, (210, 216, 224, 255), None)
    return im


def draw_bigboss(facing, pose):
    w, h = 72, 56
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dr = ImageDraw.Draw(im)
    bob = -1 if pose in ("idle1", "walk1", "walk3") else 0
    leg = {"walk0": -2, "walk1": 2, "walk2": 2, "walk3": -2}.get(pose, 0)
    if pose == "hurt":
        bob = 1
    if pose == "dead":
        poly(dr, [(6, 40), (66, 38), (68, 52), (4, 52)], facing, w, (48, 36, 28, 255), K)
        return im
    body = (92, 64, 42, 255)
    belly = (140, 100, 64, 255)
    # Tail
    line(dr, (62, 30 + bob), (70, 22 + bob), facing, w, K, 4)
    line(dr, (62, 30 + bob), (70, 22 + bob), facing, w, body, 2)
    # Body mass — long and low, wider than any horse.
    poly(dr, [(18, 22 + bob), (62, 20 + bob), (66, 42 + bob), (16, 44 + bob)], facing, w, body, K)
    poly(dr, [(24, 32 + bob), (58, 32 + bob), (60, 42 + bob), (22, 43 + bob)], facing, w, belly, None)
    # Armor plates along the back, with three spikes.
    rect(dr, (26, 16 + bob, 58, 24 + bob), facing, w, (120, 128, 140, 255), K)
    for sx in (30, 40, 50):
        poly(dr, [(sx, 16 + bob), (sx + 3, 8 + bob), (sx + 6, 16 + bob)], facing, w, STEEL, K)
    # Head and snout, stuck out in front.
    poly(dr, [(8, 24 + bob), (24, 20 + bob), (26, 40 + bob), (6, 42 + bob)], facing, w, body, K)
    poly(dr, [(2, 30 + bob), (14, 28 + bob), (14, 36 + bob), (2, 38 + bob)], facing, w, belly, K)
    # Tusks
    line(dr, (10, 34 + bob), (2, 42 + bob), facing, w, K, 3)
    line(dr, (10, 34 + bob), (3, 41 + bob), facing, w, HORN, 1)
    line(dr, (14, 34 + bob), (8, 44 + bob), facing, w, K, 3)
    line(dr, (14, 34 + bob), (9, 43 + bob), facing, w, HORN, 1)
    # Horn on the brow
    line(dr, (16, 22 + bob), (8, 8 + bob), facing, w, K, 3)
    line(dr, (16, 22 + bob), (9, 9 + bob), facing, w, (70, 70, 78, 255), 1)
    # Eye
    rect(dr, (12, 26 + bob, 16, 29 + bob), facing, w, (180, 30, 28, 255), K)
    # Four legs
    pairs = ((20, leg), (32, -leg), (46, leg), (56, -leg))
    for lx, off in pairs:
        rect(dr, (lx, 40 + bob, lx + 6, 52 + off), facing, w, (60, 42, 30, 255), K)
        rect(dr, (lx - 1, 50 + off, lx + 8, 54 + off), facing, w, (30, 24, 20, 255), K)
    # Siege club carried at the shoulder, so the top silhouette is not just a beast.
    line(dr, (36, 18 + bob), (22, 6 + bob), facing, w, WOOD_D, 3)
    rect(dr, (14, 2 + bob, 26, 12 + bob), facing, w, STEEL_D, K)
    return im


POSES = {
    0: "idle0", 1: "idle1",
    2: "walk0", 3: "walk1", 4: "walk2", 5: "walk3",
    6: "atk0", 7: "atk1", 8: "atk2",
    9: "atk0", 10: "atk1", 11: "atk2", 12: "atk1",
    13: "atk0", 14: "atk1", 15: "atk2",
    16: "atk0", 17: "atk1", 18: "atk2",
    19: "hurt", 20: "hurt",
    21: "dead", 22: "dead", 23: "dead",
}


def build_boss(draw_fn, fw, fh):
    sheet = Image.new("RGBA", (fw * 24, fh * 2), (0, 0, 0, 0))
    for row, facing in ((0, "E"), (1, "W")):
        for col in range(24):
            frame = draw_fn(facing, POSES[col])
            sheet.paste(frame, (col * fw, row * fh))
    return sheet


STYLES = [
    # shield
    dict(id="bastion", file="soldier_blue.png", kind="human", helm="crest", shield="tower", cape=NAVY),
    dict(id="thorn", file="soldier_blue.png", kind="human", helm="horns", spikes="short"),
    dict(id="gate", file="soldier_blue.png", kind="human", helm="crest", shield="big", cape=NAVY, banner=True, pads=True),
    dict(id="bulwark", file="soldier_blue.png", kind="human", helm="crown", pads="wide", cape=STEEL_D),
    dict(id="briar", file="soldier_blue.png", kind="human", helm="horns", spikes="long", pads=True),
    dict(id="pike", file="soldier_blue.png", kind="human", helm="horns", spikes="short", weapon="spear_long"),
    # spear
    dict(id="breaker", file="warrior_red.png", kind="human", helm="crest", weapon="spear_long"),
    dict(id="lancer", file="warrior_red.png", kind="human", helm="plume", weapon="lance"),
    dict(id="sunpierce", file="warrior_red.png", kind="human", helm="crown", weapon="spear_long", cape=RED),
    dict(id="quake", file="warrior_red.png", kind="human", helm="horns", weapon="spear", pads="wide"),
    dict(id="rush", file="warrior_red.png", kind="human", helm="plume", weapon="lance_long", cape=RED),
    dict(id="flurry", file="warrior_red.png", kind="human", helm="hood", weapon="daggers"),
    # bow
    dict(id="volley", file="archer_green.png", kind="human", helm="feather", weapon="bow_long"),
    dict(id="hawk", file="archer_green.png", kind="human", helm="hood", weapon="bow"),
    dict(id="cloud", file="archer_green.png", kind="human", helm="feather", weapon="bow_long", cape=GREEN),
    dict(id="squad", file="archer_green.png", kind="human", helm="crest", weapon="bow", banner=True, banner_color=GREEN),
    dict(id="rapid", file="archer_green.png", kind="human", helm="plume", weapon="bow_long", cape=GREEN),
    dict(id="burst", file="archer_green.png", kind="human", helm="horns", weapon="orb"),
    # mage
    dict(id="frost", file="mage_red.png", kind="human", helm="wizard", weapon="staff_ice"),
    dict(id="blaze", file="mage_red.png", kind="human", helm="horns", weapon="staff_fire"),
    dict(id="blizzard", file="mage_red.png", kind="human", helm="wizard_tall", weapon="staff_ice", cape=ICE_D),
    dict(id="frostgun", file="mage_red.png", kind="human", helm="wizard", weapon="spear_long"),
    dict(id="core", file="mage_red.png", kind="human", helm="horns", weapon="orb_big", cape=FIRE_D),
    dict(id="cinder", file="mage_red.png", kind="human", helm="hood", weapon="staff_fire"),
    # cavalry
    dict(id="vanguard", file="cavalry.png", kind="cav", weapon="lance_long", mount="horse"),
    dict(id="hammer", file="cavalry.png", kind="cav", weapon="hammer", mount="steel"),
    dict(id="captain", file="cavalry.png", kind="cav", weapon="lance_long", banner=True, mount="horse"),
    dict(id="breakcav", file="cavalry.png", kind="cav", weapon="spear_long", mount="steel", helm="plume"),
    dict(id="siege", file="cavalry.png", kind="cav", weapon="hammer_huge", mount="steel_wide"),
    dict(id="bannercav", file="cavalry.png", kind="cav", weapon="hammer", banner=True, banner_color=GOLD, mount="steel"),
    # duelist
    dict(id="saint", file="warrior_blue.png", kind="human", helm="crown", weapon="greatsword", cape=NAVY),
    dict(id="shade", file="warrior_blue.png", kind="human", helm="hood", weapon="daggers"),
    dict(id="blood", file="warrior_blue.png", kind="human", helm="crown", weapon="greatsword_huge", cape=RED),
    dict(id="execute", file="warrior_blue.png", kind="human", helm="hood", weapon="greatsword_huge"),
    dict(id="flash", file="warrior_blue.png", kind="human", helm="hood", weapon="spear"),
    dict(id="twin", file="warrior_blue.png", kind="human", helm="horns", weapon="daggers", cape=PURPLE),
    # joker
    dict(id="fate", file="jester.png", kind="human", helm="jester_tall", cape=PURPLE),
    dict(id="trick", file="jester.png", kind="human", helm="jester", weapon="staff_ice"),
    dict(id="weaver", file="jester.png", kind="human", helm="jester_tall", cape=PURPLE, banner=True, banner_color=PURPLE),
    dict(id="aid", file="jester.png", kind="human", helm="jester", banner=True, banner_color=GOLD),
    dict(id="boom", file="jester.png", kind="human", helm="jester", weapon="orb_big"),
    dict(id="hex", file="jester.png", kind="human", helm="jester_tall", weapon="staff_fire", cape=PURPLE),
]


def main():
    CHAR.mkdir(parents=True, exist_ok=True)
    for style in STYLES:
        if style["kind"] == "cav":
            sheet = build_cavalry(style)
        else:
            sheet = build_human(style)
        path = CHAR / f"cls_{style['id']}.png"
        sheet.save(path)
        print("wrote", path.name, sheet.size)
    mini = build_boss(draw_miniboss, 56, 48)
    big = build_boss(draw_bigboss, 72, 56)
    mini.save(CHAR / "boss_mini.png")
    big.save(CHAR / "boss_big.png")
    print("wrote boss_mini.png", mini.size)
    print("wrote boss_big.png", big.size)
    write_preview()


def paste_zoom(dst, im, xy, scale, src_box):
    frame = im.crop(src_box)
    frame = frame.resize((frame.width * scale, frame.height * scale), Image.NEAREST)
    dst.paste(frame, xy, frame)


def write_preview():
    scale = 3
    # East idle of base + two tier-1 classes for cavalry, shield, and bosses.
    samples = [
        ("soldier_blue.png", 32, 32, 0, 2),
        ("cls_bastion.png", 56, 48, 0, 2),
        ("cls_thorn.png", 56, 48, 0, 2),
        ("cls_gate.png", 56, 48, 0, 2),
        ("cls_bulwark.png", 56, 48, 0, 2),
        ("cavalry.png", 48, 32, 0, 0),
        ("cls_vanguard.png", 80, 48, 0, 0),
        ("cls_hammer.png", 80, 48, 0, 0),
        ("cls_captain.png", 80, 48, 0, 0),
        ("cls_siege.png", 80, 48, 0, 0),
        ("boss_mini.png", 56, 48, 0, 1),
        ("boss_big.png", 72, 56, 0, 1),
    ]
    pad = 8
    frames = []
    for name, fw, fh, col, row in samples:
        im = Image.open(CHAR / name).convert("RGBA")
        frames.append((im, (col * fw, row * fh, (col + 1) * fw, (row + 1) * fh), fw * scale, fh * scale))
    width = sum(f[2] for f in frames) + pad * (len(frames) + 1)
    height = max(f[3] for f in frames) + pad * 2
    dst = Image.new("RGBA", (width, height), (24, 28, 36, 255))
    x = pad
    for im, box, fw, fh in frames:
        paste_zoom(dst, im, (x, height - fh - pad), scale, box)
        x += fw + pad
    out = ROOT / "screenshots" / "_preview_classes.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    dst.save(out)
    print("preview", out, dst.size)


if __name__ == "__main__":
    main()
