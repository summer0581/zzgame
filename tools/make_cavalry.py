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


def outline_body(img, hip_y):
    """Outline pixels above the legs so the belly stays crisp and the legs do not merge."""
    px = img.load()
    cur = [[px[x, y] for x in range(FW)] for y in range(FH)]
    for y in range(min(FH, hip_y + 1)):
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


# East-facing horse, drawn smaller than the old rectangular mount.
# Head, neck, mane, chest, tucked belly, rump and tail are separate masses.
# Hooves land on HOOF_Y. The rider is scaled down and seated on the back.
# Rows are 44 columns. y=0 of the map is canvas y=BODY_Y.

HOOF_Y = 30
BODY_Y = 6
RIDER_SIZE = (32, 22)
# Seat lands on the horse's back. The head is drawn to the right of this box.
RIDER_ORIGIN = (6, 3)

# 46 columns. Head is to the right of the rider (rider occupies about x=18..31).
# Tail joins the rump. Barrel is only a few pixels deep so it is not a slab.
BODY = [
    #            1         2         3         4
    #  0123456789012345678901234567890123456789012345
    "..................................N.........",  # 6  ear
    ".................................NON........",  # 7
    "................................NOLLON......",  # 8  poll
    "...............................NOLBLN.......",  # 9
    "..............................NOLPELN.......",  # 10 eye
    ".............................NNOLBBLm.......",  # 11 muzzle
    "............................NNNOLBBm........",  # 12
    "...........................NNN..OBBBO.......",  # 13 neck
    "...............N..........NN...OSBBBO......",  # 14 mane, withers
    "..............NTN.............OBBBBBO......",  # 15 tail root, chest
    ".............NTTN...........OBBBBBBBBO.....",  # 16 rump to barrel
    "............NTTT...........OBBBBBBBBBBO....",  # 17
    "............NTT............MBBBBBBBBBMO....",  # 18
    ".............N.............MBBBBBBBBMMO....",  # 19 belly
    "...........................OMMMMMMMMMO.....",  # 20 tuck
]


def paint_body(px, ox=0, oy=0):
    blit_map(px, ox, BODY_Y + oy, BODY)


def paint_leg(px, x_hip, y_hip, kind, phase, far=False):
    """One-pixel leg with a joint and a two-pixel hoof. Far legs are darker
    and sit one pixel behind so four legs stay separate.
    """
    upper = D if far else MD
    lower = O if far else SK
    table = {
        "hind": {
            "plant": (0, 5, 0, 11),
            "back":  (-1, 5, -3, 11),
            "fwd":   (1, 5, 2, 11),
            "up":    (1, 3, 1, 7),
            "tuck":  (1, 3, 2, 7),
            "cock":  (0, 5, 1, 10),
        },
        "fore": {
            "plant": (0, 5, 1, 11),
            "back":  (-1, 5, -1, 11),
            "fwd":   (1, 5, 3, 11),
            "up":    (0, 3, 1, 7),
            "tuck":  (0, 3, 0, 7),
            "cock":  (0, 5, 0, 10),
        },
    }
    dxm, dym, dxh, dyh = table[kind][phase]
    if far:
        x_hip -= 2

    def stamp_seg(x0, y0, x1, y1, col):
        steps = max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in range(steps + 1):
            t = i / steps
            x = int(round(x0 + (x1 - x0) * t))
            y = int(round(y0 + (y1 - y0) * t))
            if 0 <= x < FW and 0 <= y < FH and px[x, y][3] < 40:
                px[x, y] = col

    x_mid, y_mid = x_hip + dxm, y_hip + dym
    x_hoof, y_hoof = x_hip + dxh, min(HOOF_Y, y_hip + dyh)
    stamp_seg(x_hip, y_hip, x_mid, y_mid, upper)
    stamp_seg(x_mid, y_mid, x_hoof, y_hoof - 1, lower)
    # Near legs are a pixel thicker so they read at game scale, still separate from the far leg.
    if not far:
        stamp_seg(x_mid + 1, y_mid, x_hoof + 1, y_hoof - 1, B)
    for dx in (0, 1):
        xx = x_hoof + dx
        if 0 <= xx < FW and 0 <= y_hoof < FH:
            px[xx, y_hoof] = HF
        if 0 <= xx < FW and y_hoof + 1 <= HOOF_Y and y_hoof + 1 < FH:
            px[xx, y_hoof + 1] = O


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

    # Belly line is the last body row. Rump is left, chest is right, clear of the head.
    hip_y = BODY_Y + 13 + bob
    sh_y = hip_y
    hip_x = 18 + ox
    sh_x = 30 + ox

    nh, fh, nf, ff = phases
    paint_leg(px, hip_x, hip_y, "hind", fh, far=True)
    paint_leg(px, sh_x, sh_y, "fore", ff, far=True)
    paint_leg(px, hip_x + 2, hip_y, "hind", nh, far=False)
    paint_leg(px, sh_x + 2, sh_y, "fore", nf, far=False)

    # Outline the body only. Legs already carry their own dark pixels;
    # a full outline would weld the four legs back into two posts.
    outline_body(img, hip_y)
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
    # Buckle, then drop. Still a horse: head, neck, body, folded legs.
    [
        "...........N..............................",
        "..........NOLN........N...................",
        ".........NOLPELJ.....NTN..................",
        "........NNOLBB......NTT..OBBBBBBO.........",
        ".......NNN..........OBBBBBBBBBBBO.........",
        "...................OMBBBBBBBBMMO..........",
        "...................OsFFsFF.sFF............",
        "....................FF..FF..FF............",
    ],
    [
        ".....NOLN.................................",
        "....NOLPELJ......N........................",
        "...NNOLBB.......NTN..OBBBBBBO.............",
        "..NNN...........OBBBBBBBBBBBO.............",
        "...............OMBBBBBBBBMMO..............",
        "...............OsFF.sFF.sFF...............",
        "................FF...FF..FF...............",
    ],
    [
        "..NOLPELJ.................................",
        ".NNOLBB....N..............................",
        "NNN.......NTNOBBBBBBBBO...................",
        "..........OBBBBBBBBBBBO...................",
        ".........OMBBBBBBMMsFF....................",
        ".........OsFF.sFF.FF......................",
    ],
]


def draw_fallen(frame):
    img = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    px = img.load()
    stage = min(max(frame, 0), 2)
    rows = FALLEN[stage]
    oy = HOOF_Y - (len(rows) - 1)
    blit_map(px, 2, oy, rows)
    outline(img)
    return img


def fit_rider(rider, dx=0, dy=0):
    """Nearest-neighbor shrink so the knight sits on the smaller horse."""
    small = rider.resize(RIDER_SIZE, Image.NEAREST)
    canvas = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    ox, oy = RIDER_ORIGIN
    canvas.paste(small, (ox + dx, oy + dy), small)
    return canvas


def composite(horse, rider, dx=0, dy=0):
    out = horse.copy()
    out.alpha_composite(fit_rider(rider, dx, dy))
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
