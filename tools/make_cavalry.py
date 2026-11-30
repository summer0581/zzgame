#!/usr/bin/env python3
"""Rebuild cavalry / 开路先锋 sheets.

Keeps the original Puny-style riders (extracted from the previous sheet)
and redraws the mount as a clear side-view horse: neck, head, mane, tail,
rounded body and jointed legs — not a table with stick legs.

Layout is unchanged: 24 columns × 2 rows (E, W), 48×32 frames.
Sources are the backed-up original sheets in /tmp/cavview/orig/ when present,
otherwise the files already in assets/characters/.
"""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
CHAR = ROOT / "assets" / "characters"
ORIG = ROOT / "tools" / "cavalry-source"
FW, FH = 48, 32
COLS, ROWS = 24, 2

# Palette
K  = (0, 0, 0, 255)
O  = (20, 14, 10, 255)
D  = (48, 30, 18, 255)
MD = (72, 42, 22, 255)
M  = (96, 52, 26, 255)
B  = (142, 82, 42, 255)
BL = (162, 98, 50, 255)
L  = (180, 118, 64, 255)
H  = (210, 170, 125, 255)
N  = (54, 36, 16, 255)
N2 = (90, 62, 24, 255)
N3 = (120, 80, 28, 255)
HF = (32, 22, 14, 255)
SK = (86, 50, 26, 255)
SAD = (110, 50, 28, 255)
SAG = (184, 140, 58, 255)
EYW = (240, 232, 210, 255)
NOS = (80, 44, 28, 255)

C = {
    ".": None,
    "K": K, "O": O, "D": D, "d": MD, "M": M,
    "B": B, "b": BL, "L": L, "H": H,
    "N": N, "n": N2, "m": N3,
    "F": HF, "S": SAD, "G": SAG,
    "E": EYW, "P": K, "J": NOS, "s": SK,
}


def is_rider_core(p):
    r, g, b, a = p
    if a < 40:
        return False
    # skin / peach
    if r > 190 and g > 120 and b > 70 and (r - g) < 80:
        return True
    # gold helmet / armor (bright and mid)
    if r > 160 and g > 100 and b < 130 and (r - g) < 100 and (r - b) > 40:
        return True
    # white / silver sword, eye
    if r > 200 and g > 200 and b > 180:
        return True
    if r > 180 and g > 180 and b > 170 and abs(r - g) < 20:
        return True
    # crimson / red armor (g and b stay close; brown horse has g much larger than b)
    if r > 80 and (r - max(g, b)) > 30 and abs(g - b) < 16:
        return True
    # pink skin highlights on the crimson rider
    if r > 190 and g > 90 and b > 70 and abs(g - b) < 40:
        return True
    return False


def connected_components(mask):
    h, w = len(mask), len(mask[0])
    seen = [[False] * w for _ in range(h)]
    comps = []
    for y in range(h):
        for x in range(w):
            if not mask[y][x] or seen[y][x]:
                continue
            stack = [(x, y)]
            seen[y][x] = True
            cells = []
            while stack:
                cx, cy = stack.pop()
                cells.append((cx, cy))
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < w and 0 <= ny < h and mask[ny][nx] and not seen[ny][nx]:
                        seen[ny][nx] = True
                        stack.append((nx, ny))
            comps.append(cells)
    return comps


def extract_rider(frame):
    """Keep the rider (and sword), drop the old table-horse and its saddle."""
    sp = frame.load()
    core = [[False] * FW for _ in range(FH)]
    for y in range(FH):
        for x in range(FW):
            if is_rider_core(sp[x, y]):
                core[y][x] = True
    keep = [[False] * FW for _ in range(FH)]
    for y in range(FH):
        for x in range(FW):
            if not core[y][x]:
                continue
            for dy in range(-2, 3):
                for dx in range(-2, 3):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < FW and 0 <= ny < FH and sp[nx, ny][3] >= 40:
                        keep[ny][nx] = True
    comps = connected_components(keep)
    best, best_score = None, -1
    for cells in comps:
        score = 0
        for x, y in cells:
            if core[y][x]:
                # Prefer the helmet / face / body over the tiny saddle gold dot
                r, g, b, a = sp[x, y]
                if y < 22:
                    score += 3
                if r > 190 and g > 140:
                    score += 2
                score += 1
        if score > best_score:
            best_score = score
            best = cells
    out = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    if not best:
        return out
    dp = out.load()
    for x, y in best:
        dp[x, y] = sp[x, y]
    return out


def blit_map(px, ox, oy, rows, mapping=None):
    mapping = mapping or C
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            col = mapping.get(ch)
            if col:
                xx, yy = ox + x, oy + y
                if 0 <= xx < FW and 0 <= yy < FH:
                    px[xx, yy] = col


def outline(img):
    """1px dark outline around opaque pixels, only written into empty cells."""
    px = img.load()
    cur = [[px[x, y] for x in range(FW)] for y in range(FH)]
    for y in range(FH):
        for x in range(FW):
            if cur[y][x][3] >= 40:
                continue
            hit = False
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < FW and 0 <= ny < FH and cur[ny][nx][3] >= 40:
                    hit = True
                    break
            if hit:
                px[x, y] = O


# Hand-tuned east-facing body / neck / head / tail (no legs).
# The map is 48 wide, starting at y=6 so we have room for ears.
# y=0 of the map corresponds to canvas y=6 when oy=6.

BODY = [
    # 48 cols. y = 6+row. Head sits well to the right of the rider; rump joins the tail.
    #          012345678901234567890123456789012345678901234567
    "...................................nN...........",  # 6  ears
    "..................................nNmN..........",  # 7
    ".................................nNLLn..........",  # 8
    "................................nNLLbLN.........",  # 9  forehead
    "...............................nLLEPLLH.........",  # 10 eye
    ".............................nnLbbbLLHHL........",  # 11 muzzle
    "..........NNn...............nnLbbbbLLHJ.........",  # 12 nostril, tail start
    "........NNnnmn.............nnbbbbbbLJM..........",  # 13
    "......Nnnnmmn.............nbbbbbbbbLd...........",  # 14 neck into withers
    ".....NnmmnNn......LbbbbbbbbbbbbbbbbB............",  # 15 back / rump to withers
    "....Nnmmn........GSSbbbbbbbbbbbbbbbL............",  # 16 saddle
    "...Nnmmn........GSBbbbbbbbbbbbbbbbbBL...........",  # 17
    "...Nmm..........BBbbbbbbbbbbbbbbbbbBBL..........",  # 18 barrel
    "...Nmn..........BbbbbbbbbbbbbbbbbbbbBBL.........",  # 19
    "....Nn..........MBbbbbbbbbbbbbbbbbbbBBM.........",  # 20
    "................MdBbbbbbbbbbbbbbbbbBM...........",  # 21 belly
    ".................MdBBBBBBBBBBBBBBMd.............",  # 22
    "..................DDMMMMMMMMMMMMD...............",  # 23
]


def paint_body(px, ox=0, oy=0):
    blit_map(px, ox, 6 + oy, BODY)


def paint_leg(px, x_hip, y_hip, kind, phase, far=False):
    """kind: 'hind' or 'fore'. phase describes hoof placement.
    phase keys: 'plant', 'back', 'fwd', 'up', 'tuck'
    """
    shade = M if far else B
    light = B if far else L
    dark = D if far else MD
    # geometry in relative coords from hip/shoulder
    # mid joint and hoof offsets
    table = {
        "hind": {
            "plant": (0, 3, -1, 8),
            "back":  (-1, 3, -3, 8),
            "fwd":   (1, 3,  2, 8),
            "up":    (0, 2,  0, 6),
            "tuck":  (1, 2,  2, 5),
            "cock":  (0, 3,  1, 7),
        },
        "fore": {
            "plant": (0, 3,  1, 8),
            "back":  (-1, 3, -2, 8),
            "fwd":   (1, 3,  3, 8),
            "up":    (0, 2,  1, 6),
            "tuck":  (0, 2,  0, 5),
            "cock":  (0, 3,  0, 8),
        },
    }
    dxm, dym, dxh, dyh = table[kind][phase]
    # far legs sit 2px left (behind) of near legs
    if far:
        x_hip -= 2

    def stamp_seg(x0, y0, x1, y1, col, width=2):
        steps = max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in range(steps + 1):
            t = i / steps
            x = int(round(x0 + (x1 - x0) * t))
            y = int(round(y0 + (y1 - y0) * t))
            for w in range(width):
                xx = x + w - (1 if width == 3 else 0)
                if 0 <= xx < FW and 0 <= y < FH:
                    # don't overwrite a hoof later
                    px[xx, y] = col if w == 0 or w == width - 1 else light

    x_mid, y_mid = x_hip + dxm, y_hip + dym
    x_hoof, y_hoof = x_hip + dxh, y_hip + dyh
    # upper (thigh) thicker
    stamp_seg(x_hip, y_hip, x_mid, y_mid, shade, 3 if not far else 2)
    # lower cannon
    stamp_seg(x_mid, y_mid, x_hoof, y_hoof - 1, dark if far else SK, 2)
    # hoof block, slightly forward
    hy = min(FH - 1, y_hoof)
    hx = x_hoof
    for dx in range(-1, 3):
        if 0 <= hx + dx < FW:
            if hy < FH:
                px[hx + dx, hy] = HF
            if hy + 1 < FH and 0 <= hy + 1:
                px[hx + dx, min(FH - 1, hy + 1)] = K
    # hoof outline ends
    if 0 <= hx - 1 < FW and hy < FH:
        px[hx - 1, hy] = K
    if 0 <= hx + 2 < FW and hy < FH:
        px[hx + 2, hy] = K


# Walk cycle (near-hind, far-hind, near-fore, far-fore)
WALK = [
    ("back",  "fwd",  "fwd",  "back"),
    ("plant", "plant","plant","plant"),
    ("fwd",   "back", "back", "fwd"),
    ("up",    "plant","up",   "plant"),
]

IDLE = [
    ("plant", "cock", "plant", "plant"),
    ("plant", "plant","plant", "cock"),
]

PLANT = [
    ("back", "back", "fwd", "plant"),
    ("back", "back", "fwd", "fwd"),
    ("plant","back", "fwd", "plant"),
]

HURT = [
    ("back", "back", "back", "plant"),
    ("back", "plant","back", "back"),
]


def draw_horse(pose="idle", frame=0):
    img = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    px = img.load()

    if pose == "death":
        return draw_fallen(frame)

    bob = 0
    ox = 0
    if pose == "idle":
        bob = 0 if frame == 0 else -1
        phases = IDLE[frame % 2]
    elif pose == "walk":
        bob = 0 if (frame % 4) in (0, 2) else -1
        phases = WALK[frame % 4]
    elif pose == "plant":
        bob = 0
        ox = 1
        phases = PLANT[min(frame, 2)]
    elif pose == "hurt":
        bob = -1
        ox = -1
        phases = HURT[min(frame, 1)]
    else:
        phases = IDLE[0]

    paint_body(px, ox=ox, oy=bob)

    # hip / shoulder anchors — these sit on the belly line of the body map
    # body belly is around canvas y=22+bob, rump x~14, chest x~28
    hip_y = 22 + bob
    sh_y = 22 + bob
    hip_x = 14 + ox
    sh_x = 28 + ox

    nh, fh, nf, ff = phases
    # far first, then near
    paint_leg(px, hip_x, hip_y, "hind", fh, far=True)
    paint_leg(px, sh_x, sh_y, "fore", ff, far=True)
    paint_leg(px, hip_x, hip_y, "hind", nh, far=False)
    paint_leg(px, sh_x, sh_y, "fore", nf, far=False)

    outline(img)
    # re-assert eye so outline doesn't swallow it
    # eye is at BODY row 4 (canvas 10+bob), chars around x=32-34
    # BODY[4] = "..........................nnLbEPLbLH............"
    # E at index 30, P at 31  (count dots)
    # Let me just search for the eye we already painted
    for y in range(FH):
        for x in range(FW):
            if px[x, y] == EYW:
                # ensure pupil to the right if present, else place one
                if x + 1 < FW:
                    px[x + 1, y] = K
    return img


FALLEN = [
    # three stages, maps placed at y=18, 20, 22 so they stay on-canvas
    # stage 0 buckling
    [
        "........Nnn...............................",
        "......Nnmmn......GSSS.....nNLLn...........",
        ".....Nmmn.......SBbbbbbbnnLbEPLbL.........",
        "....Nmn.........BbbbbbbbbLbbbLLHHJ........",
        "................MBbbbbbbbbbbbLd...........",
        ".........ss......MdBBBBBBBBMd.............",
        ".........sF......ss.....ss................",
        ".........FF......sF.....FF................",
    ],
    [
        "......Nnn.................................",
        "....Nnmmn............nNLn.................",
        "....Nmn......GSSSbbbnnLLEPLH..............",
        ".............BbbbbbbbbbbLLHJ..............",
        ".............MBbbbbbbbbbBM................",
        "........ss....MdBBBBBMd...ss..............",
        "........sF...............sF...............",
        "........FF...............FF...............",
    ],
    [
        "....Nnnn..................................",
        "...Nnmm.....GSSSbbbbnnNLLn................",
        "....Nn......BbbbbbbbbLbEPLH...............",
        "............MBbbbbbbbbLLHJ................",
        ".......ss....MdMMMMMd...sss...............",
        ".......FF..............FFF................",
    ],
]


def draw_fallen(frame):
    img = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    px = img.load()
    stage = min(max(frame, 0), 2)
    # pin the last row of the map to y=31
    rows = FALLEN[stage]
    oy = FH - len(rows)
    blit_map(px, 2, oy, rows)
    outline(img)
    return img


def composite(horse, rider, dx=0, dy=0):
    out = horse.copy()
    if dx or dy:
        shifted = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
        shifted.paste(rider, (dx, dy), rider)
        rider = shifted
    out.alpha_composite(rider)
    return out


def flip_frame(im):
    return im.transpose(Image.FLIP_LEFT_RIGHT)


def pose_for_col(c):
    if c <= 1:
        return "idle", c
    if c <= 5:
        return "walk", c - 2
    if c <= 8:
        return "plant", c - 6
    if c <= 12:
        return "plant", (c - 9) % 3
    if c <= 15:
        return "plant", (c - 13) % 3
    if c <= 18:
        return "plant", (c - 16) % 3
    if c <= 20:
        return "hurt", c - 19
    return "death", c - 21


def rider_shift(c):
    pose, f = pose_for_col(c)
    if pose == "idle":
        return 0, (0 if f == 0 else -1)
    if pose == "walk":
        return 0, (0 if f % 2 == 0 else -1)
    if pose == "plant":
        return 1, 0
    if pose == "hurt":
        return -1, -1
    # death rider is already lying in the original frames — don't shove off-canvas
    return 0, 0


def source_path(name):
    bak = ORIG / name
    if bak.is_file():
        return bak
    return CHAR / name


def build_sheet(name):
    src = Image.open(source_path(name)).convert("RGBA")
    assert src.size == (FW * COLS, FH * ROWS), src.size
    # extract east riders only; west is the flip of the composed east frame
    riders = []
    for c in range(COLS):
        fr = src.crop((c * FW, 0, (c + 1) * FW, FH))
        riders.append(extract_rider(fr))

    sheet = Image.new("RGBA", (FW * COLS, FH * ROWS), (0, 0, 0, 0))
    for c in range(COLS):
        pose, f = pose_for_col(c)
        horse = draw_horse(pose, f)
        dx, dy = rider_shift(c)
        east = composite(horse, riders[c], dx, dy)
        sheet.paste(east, (c * FW, 0))
        sheet.paste(flip_frame(east), (c * FW, FH))
    dest = CHAR / name
    sheet.save(dest)
    print("wrote", dest, sheet.size)
    return sheet


def write_previews():
    prev = Image.open(CHAR / "cavalry.png")
    prev.resize((prev.size[0] * 4, prev.size[1] * 4), Image.NEAREST).save("/tmp/cavview/new_cav_x4.png")
    Image.open(CHAR / "cavalry_crimson.png").resize((prev.size[0] * 4, prev.size[1] * 4), Image.NEAREST).save("/tmp/cavview/new_cavc_x4.png")
    def closeup(col, name):
        Image.open(CHAR / "cavalry.png").crop((col * 48, 0, (col + 1) * 48, 32)).resize((48 * 12, 32 * 12), Image.NEAREST).save(f"/tmp/cavview/{name}")
    closeup(0, "new_idle_x12.png")
    closeup(2, "new_walk_x12.png")
    closeup(7, "new_sword_x12.png")
    closeup(23, "new_death_x12.png")
    closeup(19, "new_hurt_x12.png")
    im = Image.open("/tmp/cavview/new_cav_x4.png")
    fw, fh = 48 * 4, 32 * 4
    for r in range(2):
        for chunk in range(3):
            x0 = chunk * 8 * fw
            im.crop((x0, r * fh, x0 + 8 * fw, (r + 1) * fh)).save(f"/tmp/cavview/new_r{r}_c{chunk}.png")
    # also crimson idle
    Image.open(CHAR / "cavalry_crimson.png").crop((0, 0, 48, 32)).resize((48 * 12, 32 * 12), Image.NEAREST).save("/tmp/cavview/new_crimson_idle_x12.png")
    print("previews written")


if __name__ == "__main__":
    ORIG.mkdir(parents=True, exist_ok=True)
    for name in ("cavalry.png", "cavalry_crimson.png"):
        bak = ORIG / name
        if not bak.exists():
            bak.write_bytes((CHAR / name).read_bytes())
    build_sheet("cavalry.png")
    build_sheet("cavalry_crimson.png")
    write_previews()
