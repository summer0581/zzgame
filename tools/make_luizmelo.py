#!/usr/bin/env python3
"""Pack LuizMelo CC0 strips into east/west atlases for 转运试作.

Source zips are not part of the repo. Point LUIZMELO_SRC at the unpacked
official packs (default /tmp/luizmelo/unpacked). This writes only the frames
the game loads, plus src/luizmelo_defs.lua.

Bodies are not redrawn. Promotions that have no second sculpt are a hue
shift of the same strip, with the dark outline left alone.
"""

from __future__ import annotations

import os
import statistics
from collections import OrderedDict

import numpy as np
from PIL import Image, ImageOps

ROOT = os.environ.get("LUIZMELO_SRC", "/tmp/luizmelo/unpacked")
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "characters", "lm")
ARROW_OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "projectiles", "lm_arrow.png")
LUA_OUT = os.path.join(os.path.dirname(__file__), "..", "src", "luizmelo_defs.lua")
PREVIEW = os.environ.get("LUIZMELO_PREVIEW", "/tmp/lm_preview.png")

PAD = 2
TARGET_H = 76.0
# Integer scales first. 1.25 / 1.5 / 1.75 / 0.75 are the fallbacks that
# land closer to 76px when 1x or 2x would miss by a clear margin.
SCALES = (0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5)

# Official frame width. Height is the strip height; width is one cell.
PACKS = OrderedDict([
    ("hk",   ("Hero Knight/Hero Knight/Sprites", 180)),
    ("hk2",  ("Hero Knight 2/Hero Knight 2/Sprites", 140)),
    ("king", ("Medieval King Pack/Medieval King Pack", 155)),
    ("king2", ("Medieval King Pack 2/Medieval King Pack 2/Sprites", 160)),
    ("hunt", ("Huntress/Huntress/Sprites", 150)),
    ("hunt2", ("Huntress 2/Huntress 2/Sprites/Character", 100)),
    ("wiz",  ("Wizard Pack/Wizard Pack", 231)),
    ("ew",   ("Evil Wizard/Evil Wizard/Sprites", 150)),
    ("ew2",  ("EVil Wizard 2/EVil Wizard 2/Sprites", 250)),
    ("ew3",  ("Evil Wizard 3/Evil Wizard 3/Sprites", 140)),
    ("mw",   ("Medieval Warrior Pack/Medieval Warrior Pack", 184)),
    ("mw2",  ("Medieval Warrior Pack 2/Medieval Warrior Pack 2/Sprites", 150)),
    ("mw3",  ("Medieval Warrior Pack 3/Medieval Warrior Pack 3/Sprites", 135)),
    ("fan",  ("Fantasy Warrior/Fantasy Warrior/Sprites", 162)),
    ("mh",   ("Martial Hero/Martial Hero/Sprites", 200)),
    ("mh2",  ("Martial Hero 2/Martial Hero 2/Sprites", 200)),
    ("mh3",  ("Martial Hero 3/Martial Hero 3/Sprite", 126)),
])

# id, pack, attack clip name, recolor key or None
UNITS = [
    ("shield", "hk", "sword", None),
    ("spear", "hunt", "sword", None),
    ("bow", "hunt2", "bow", None),
    ("mage", "wiz", "staff", None),
    ("duelist", "mw", "sword", None),
    # 盾
    ("bastion", "hk2", "sword", None),
    ("thorn", "king", "sword", None),
    ("gate", "king2", "sword", None),
    ("bulwark", "hk", "sword", "gold"),
    ("briar", "king", "sword", "toxic"),
    ("pike", "hk2", "sword", "ice"),
    # 矛 — one sculpt, six obvious dyes
    ("breaker", "hunt", "sword", "crimson"),
    ("lancer", "hunt", "sword", "teal"),
    ("sunpierce", "hunt", "sword", "gold"),
    ("quake", "hunt", "sword", "toxic"),
    ("rush", "hunt", "sword", "ice"),
    ("flurry", "hunt", "sword", "ash"),
    # 弓
    ("volley", "hunt2", "bow", "crimson"),
    ("hawk", "hunt2", "bow", "teal"),
    ("cloud", "hunt2", "bow", "gold"),
    ("squad", "hunt2", "bow", "royal"),
    ("rapid", "hunt2", "bow", "ice"),
    ("burst", "hunt2", "bow", "toxic"),
    # 法师
    ("frost", "ew3", "staff", None),
    ("blaze", "ew", "staff", None),
    ("blizzard", "ew2", "staff", None),
    ("frostgun", "wiz", "staff", "ice"),
    ("core", "ew2", "staff", "magma"),
    ("cinder", "ew3", "staff", "crimson"),
    # 决斗者 — a different sculpt at every job
    ("saint", "mh2", "sword", None),
    ("shade", "mh3", "sword", None),
    ("blood", "mh", "sword", None),
    ("execute", "mw2", "sword", None),
    ("flash", "mw3", "sword", None),
    ("twin", "fan", "sword", None),
]

BASE_IDS = {"shield", "spear", "bow", "mage", "duelist"}

# Absolute hue (0-1), saturation mix, value multiplier.
DYES = {
    "gold":    (0.11, 0.62, 1.06),
    "crimson": (0.00, 0.70, 0.94),
    "teal":    (0.48, 0.52, 1.00),
    "ice":     (0.56, 0.32, 1.14),
    "toxic":   (0.30, 0.68, 0.92),
    "royal":   (0.76, 0.58, 0.90),
    "ash":     (0.60, 0.06, 0.98),
    "magma":   (0.03, 0.78, 1.04),
}


def find_named(folder, names):
    files = {}
    for fn in os.listdir(folder):
        if fn.lower().endswith(".png") and "silhouette" not in fn.lower() and "preview" not in fn.lower():
            files[fn.lower()] = os.path.join(folder, fn)
    for name in names:
        hit = files.get(name.lower())
        if hit:
            return hit
    return None


def attack_candidates(folder):
    found = []
    for fn in sorted(os.listdir(folder)):
        low = fn.lower()
        if not low.endswith(".png"):
            continue
        if "silhouette" in low or "preview" in low:
            continue
        stem = low[:-4]
        if stem.startswith("attack") or stem.startswith("attack_"):
            found.append(os.path.join(folder, fn))
    return found


def load_strip(path, fw):
    im = Image.open(path).convert("RGBA")
    w, h = im.size
    if fw <= 0 or w % fw != 0:
        raise SystemExit(f"{path}: width {w} is not divisible by frame {fw}")
    frames = []
    n = w // fw
    for i in range(n):
        frames.append(im.crop((i * fw, 0, (i + 1) * fw, h)))
    while frames and frames[-1].getbbox() is None:
        frames.pop()
    if not frames:
        raise SystemExit(f"{path}: no frames")
    return frames


def opaque_points(frame, thresh=24):
    arr = np.array(frame.split()[-1])
    ys, xs = np.where(arr > thresh)
    return xs, ys


def pixel_kinds(frame):
    """Return xs, ys, and a body mask. Near-white slash FX is not part of the body."""
    arr = np.array(frame)
    if arr.ndim != 3 or arr.shape[2] < 4:
        return None
    alpha = arr[:, :, 3]
    ys, xs = np.where(alpha > 24)
    if len(xs) == 0:
        return None
    rgb = arr[ys, xs, :3].astype(np.float32)
    mx = rgb.max(axis=1)
    mn = rgb.min(axis=1)
    # LuizMelo hit flashes are near-white. Outlines and steel stay in the body.
    white = (mx > 210) & ((mx - mn) < 28)
    return xs, ys, ~white


def foot_point(frame):
    kind = pixel_kinds(frame)
    if kind is None:
        return None
    xs, ys, body = kind
    use = body if int(body.sum()) >= 6 else np.ones(len(xs), dtype=bool)
    fy = int(ys[use].max())
    # Midpoint between the two feet, not whichever toe the median happens to pick
    # when a weapon also reaches the ground line.
    near = use & (ys >= fy - 3)
    if int(near.sum()) == 0:
        near = use
    fx = int(round(float(np.median(xs[near]))))
    return fx, fy


def content_box(frame):
    xs, ys = opaque_points(frame)
    if len(xs) == 0:
        return None
    return int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())


def subsample(frames, limit, force_index=None):
    n = len(frames)
    if n <= limit:
        idxs = list(range(n))
    else:
        idxs = []
        for i in range(limit):
            idxs.append(int(round(i * (n - 1) / float(limit - 1))))
        # unique, stable
        seen = set()
        clean = []
        for i in idxs:
            if i not in seen:
                seen.add(i)
                clean.append(i)
        idxs = clean
    if force_index is not None and force_index not in idxs:
        # Drop the sample nearest the middle and keep the strike.
        mid = idxs[len(idxs) // 2]
        idxs = [i for i in idxs if i != mid] + [force_index]
        idxs = sorted(set(idxs))
    return [frames[i] for i in idxs], idxs


def reach_of(frame, foot):
    box = content_box(frame)
    if not box or not foot:
        return 0
    l, t, r, b = box
    fx, fy = foot
    return max(fx - l, r - fx)


def pick_attack(folder, fw):
    best = None
    best_score = -1
    for path in attack_candidates(folder):
        frames = load_strip(path, fw)
        score = 0
        for fr in frames:
            foot = foot_point(fr)
            score = max(score, reach_of(fr, foot))
        # Prefer a strip that actually swings, not a 1-frame twitch,
        # but a longer reach still wins.
        score += min(len(frames), 8) * 0.15
        if score > best_score:
            best_score = score
            best = frames
    if not best:
        raise SystemExit(f"no attack strip in {folder}")
    return best


def pick_scale(body_h):
    def err(s):
        return abs(body_h * s - TARGET_H)
    ranked = sorted(SCALES, key=lambda s: (err(s), 0 if float(s).is_integer() else 1))
    return ranked[0]


def hsv_of(rgb):
    # rgb is float 0..1, shape (..., 3)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    df = mx - mn
    h = np.zeros_like(mx)
    nz = df > 1e-6
    rc = np.zeros_like(mx)
    gc = np.zeros_like(mx)
    bc = np.zeros_like(mx)
    rc[nz] = (mx[nz] - r[nz]) / df[nz]
    gc[nz] = (mx[nz] - g[nz]) / df[nz]
    bc[nz] = (mx[nz] - b[nz]) / df[nz]
    h = np.where((mx == r) & nz, (bc - gc) % 6.0, h)
    h = np.where((mx == g) & nz, (2.0 + rc - bc), h)
    h = np.where((mx == b) & nz, (4.0 + gc - rc), h)
    h = (h / 6.0) % 1.0
    s = np.zeros_like(mx)
    s[mx > 1e-6] = df[mx > 1e-6] / mx[mx > 1e-6]
    return h, s, mx


def rgb_of(h, s, v):
    h6 = (h % 1.0) * 6.0
    i = np.floor(h6).astype(np.int32)
    f = h6 - i
    p = v * (1.0 - s)
    q = v * (1.0 - f * s)
    t = v * (1.0 - (1.0 - f) * s)
    i = i % 6
    out = np.zeros(h.shape + (3,), dtype=np.float32)
    for idx, (a, b, c) in enumerate((
        (v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q),
    )):
        m = i == idx
        out[m, 0] = a[m]
        out[m, 1] = b[m]
        out[m, 2] = c[m]
    return out


def dye_image(im, key):
    hue, sat, val_mul = DYES[key]
    arr = np.array(im).astype(np.float32)
    rgb = arr[:, :, :3] / 255.0
    h, s, v = hsv_of(rgb)
    outline = (v < 0.20) | ((v < 0.30) & (s < 0.22))
    h2 = np.where(outline, h, hue)
    s2 = np.where(outline, s, np.clip(sat * 0.82 + s * 0.18, 0, 1))
    v2 = np.where(outline, v, np.clip(v * val_mul, 0, 1))
    # Keep near-white sparkles, just kiss them with the new hue.
    spark = (v > 0.90) & (s < 0.16) & ~outline
    s2 = np.where(spark, np.minimum(s2, 0.22), s2)
    out = rgb_of(h2, s2, v2)
    arr[:, :, :3] = np.clip(out * 255.0, 0, 255)
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def measure_frames(frames):
    info = []
    for fr in frames:
        foot = foot_point(fr)
        box = content_box(fr)
        info.append((fr, foot, box))
    return info


def build_pack(pack_key):
    rel, fw = PACKS[pack_key]
    folder = os.path.join(ROOT, rel)
    if not os.path.isdir(folder):
        raise SystemExit(f"missing pack folder: {folder}")
    idle_path = find_named(folder, ["Idle.png"])
    walk_path = find_named(folder, ["Run.png", "Walk.png", "Move.png"])
    hurt_path = find_named(folder, ["Take Hit.png", "Take hit.png", "Get Hit.png", "Get hit.png", "Hit.png"])
    death_path = find_named(folder, ["Death.png"])
    if not all([idle_path, walk_path, hurt_path, death_path]):
        raise SystemExit(f"{pack_key}: missing a required strip in {folder}")
    idle = load_strip(idle_path, fw)
    walk = load_strip(walk_path, fw)
    attack = pick_attack(folder, fw)
    hurt = load_strip(hurt_path, fw)
    death = load_strip(death_path, fw)

    # Strike is the attack frame that reaches farthest from the feet.
    strike_src = 0
    best_reach = -1
    for i, fr in enumerate(attack):
        reach = reach_of(fr, foot_point(fr))
        if reach > best_reach:
            best_reach = reach
            strike_src = i
    attack, attack_idxs = subsample(attack, 8, strike_src)
    strike = attack_idxs.index(strike_src) if strike_src in attack_idxs else len(attack) // 2
    idle, _ = subsample(idle, 8)
    walk, _ = subsample(walk, 8)
    hurt, _ = subsample(hurt, 4)
    death, _ = subsample(death, 8)

    groups = [
        ("idle", idle, 6.0, True, None),
        ("walk", walk, 10.0, True, None),
        ("attack", attack, 12.0, False, strike),
        ("hurt", hurt, 8.0, False, None),
        ("death", death, 7.0, False, None),
    ]
    flat = []
    for name, frames, fps, loop, strike_i in groups:
        flat.extend(frames)

    measured = []
    max_left = 0
    max_right = 0
    max_up = 0
    max_down = 0
    for fr in flat:
        foot = foot_point(fr)
        box = content_box(fr)
        if not foot or not box:
            measured.append(None)
            continue
        l, t, r, b = box
        fx, fy = foot
        max_left = max(max_left, fx - l)
        max_right = max(max_right, r - fx)
        max_up = max(max_up, fy - t)
        max_down = max(max_down, b - fy)
        measured.append((fx, fy, l, t, r, b))

    half = max(max_left, max_right) + PAD
    fw_cell = half * 2 + 1
    origin = half  # foot pixel column
    foot_y = max_up + PAD
    fh = foot_y + max_down + 1 + PAD

    cell_frames = []
    for fr, m in zip(flat, measured):
        cell = Image.new("RGBA", (fw_cell, fh), (0, 0, 0, 0))
        if m:
            fx, fy, l, t, r, b = m
            cell.alpha_composite(fr, (origin - fx, foot_y - fy))
        cell_frames.append(cell)

    # Standing height from the body only. Slash FX must not lift the health bar
    # or shrink the character.
    idle_n = len(idle)
    idle_heights = []
    idle_tops = []
    for cell in cell_frames[:idle_n]:
        kind = pixel_kinds(cell)
        if kind is None:
            continue
        xs, ys, body = kind
        use = body if int(body.sum()) >= 6 else np.ones(len(xs), dtype=bool)
        top = int(ys[use].min())
        idle_tops.append(top)
        idle_heights.append(foot_y - top + 1)
    if not idle_heights:
        raise SystemExit(f"{pack_key}: idle has no pixels")
    # Tallest idle pose is the standing silhouette (a low breath frame is shorter).
    mid_i = max(range(len(idle_heights)), key=lambda i: idle_heights[i])
    body_h = idle_heights[mid_i]
    top_y = min(idle_tops)
    scale = pick_scale(body_h)

    # Click reach: idle + attack, so the weapon is inside the pick box.
    hit_half = 8
    body_half = 8
    attack_n = len(attack)
    walk_n = len(walk)
    # layout: idle | walk | attack | hurt | death
    attack_start = idle_n + walk_n

    def span(cell):
        kind = pixel_kinds(cell)
        if kind is None:
            return None
        xs, ys, body = kind
        use = body if int(body.sum()) >= 6 else np.ones(len(xs), dtype=bool)
        return int(xs[use].min()), int(xs[use].max())

    for cell in cell_frames[:idle_n]:
        got = span(cell)
        if not got:
            continue
        l, r = got
        body_half = max(body_half, origin - l, r - origin)
        hit_half = max(hit_half, origin - l, r - origin)
    for cell in cell_frames[attack_start:attack_start + attack_n]:
        got = span(cell)
        if not got:
            continue
        l, r = got
        hit_half = max(hit_half, origin - l, r - origin)

    # Portrait: head and shoulders of the median idle frame.
    portrait_cell = cell_frames[mid_i]
    pbox = content_box(portrait_cell)
    pl, pt, pr, pb = pbox
    head_bot = pt + max(8, int((foot_y - pt) * 0.46))
    # Horizontal span of the upper body, not the whole weapon.
    arr = np.array(portrait_cell.split()[-1])
    band = arr[pt:head_bot, :]
    cols = np.where(band.max(axis=0) > 24)[0]
    if len(cols) == 0:
        cols = np.array([origin])
    cx0, cx1 = int(cols.min()), int(cols.max())
    # Pad a little, stay inside the frame.
    cx0 = max(0, cx0 - 2)
    cx1 = min(fw_cell - 1, cx1 + 2)
    cy0 = max(0, pt - 1)
    cy1 = min(fh - 1, head_bot + 2)
    pcx = (cx0 + cx1) * 0.5
    pcy = (cy0 + cy1) * 0.5
    pw = max(8, cx1 - cx0 + 1)
    ph = max(8, cy1 - cy0 + 1)

    counts = {
        "idle": (0, idle_n, 6.0, True, None),
        "walk": (idle_n, walk_n, 10.0, True, None),
        "attack": (attack_start, attack_n, 12.0, False, strike),
        "hurt": (attack_start + attack_n, len(hurt), 8.0, False, None),
        "death": (attack_start + attack_n + len(hurt), len(death), 7.0, False, None),
    }
    sheet = Image.new("RGBA", (fw_cell * len(cell_frames), fh * 2), (0, 0, 0, 0))
    for i, cell in enumerate(cell_frames):
        sheet.paste(cell, (i * fw_cell, 0))
        sheet.paste(ImageOps.mirror(cell), (i * fw_cell, fh))

    meta = {
        "fw": fw_cell,
        "fh": fh,
        "footY": foot_y,
        "topY": int(top_y),
        "originX": origin + 0.5,
        "drawScale": scale,
        "hitHalf": int(hit_half),
        "bodyHalf": int(max(6, body_half)),
        "portrait": (round(pcx, 2), round(pcy, 2), int(pw), int(ph)),
        "counts": counts,
        "bodyH": int(body_h),
        "visualH": round(body_h * scale, 1),
        "cols": len(cell_frames),
    }
    return sheet, meta


def lua_num(n):
    if isinstance(n, float):
        if n.is_integer():
            return str(int(n))
        return ("%g" % n)
    return str(n)


def emit_lua(entries):
    lines = [
        "-- Generated by tools/make_luizmelo.py",
        "-- LuizMelo CC0 infantry. Cavalry and the jester are not in this file.",
        "return {",
        "  base = {",
    ]

    def emit_block(indent, spec):
        ind = " " * indent
        lines.append(ind + spec["id"] + " = {")
        body = ind + "  "
        lines.append(body + 'file = "assets/characters/lm/%s.png",' % spec["id"])
        lines.append(body + 'attack = "%s",' % spec["attack"])
        lines.append(body + 'facing = "E",')
        lines.append(body + "layout = \"lm\",")
        for key in ("fw", "fh", "footY", "topY", "originX", "drawScale", "hitHalf", "bodyHalf"):
            lines.append(body + "%s = %s," % (key, lua_num(spec[key])))
        px, py, pw, ph = spec["portrait"]
        lines.append(body + "portrait = {%s, %s, %s, %s}," % (lua_num(px), lua_num(py), pw, ph))
        lines.append(body + "clips = {")
        for name, clip in spec["clips"].items():
            strike = ""
            if clip["strike"] is not None:
                strike = ", strike = %d" % clip["strike"]
            loop = "true" if clip["loop"] else "false"
            lines.append(
                body + '  %s = { start = %d, count = %d, fps = %s, loop = %s%s },'
                % (name, clip["start"], clip["count"], lua_num(clip["fps"]), loop, strike)
            )
        lines.append(body + "},")
        lines.append(ind + "},")

    for spec in entries:
        if spec["id"] in BASE_IDS:
            emit_block(4, spec)
    lines.append("  },")
    lines.append("  classes = {")
    for spec in entries:
        if spec["id"] not in BASE_IDS:
            emit_block(4, spec)
    lines.append("  },")
    lines.append("}")
    lines.append("")
    return "\n".join(lines)


def main():
    os.makedirs(OUT, exist_ok=True)
    built = {}
    entries = []
    print(f"{'id':<12} {'pack':<6} {'cell':<12} {'body':>4} {'x':>4} {'px':>5} {'hit':>4}")
    for uid, pack, attack, dye in UNITS:
        if pack not in built:
            sheet, meta = build_pack(pack)
            built[pack] = (sheet, meta)
            print(f"  built {pack}: {meta['cols']} frames, cell {meta['fw']}x{meta['fh']}, "
                  f"standing {meta['bodyH']}px x{meta['drawScale']} = {meta['visualH']}px")
        sheet, meta = built[pack]
        image = dye_image(sheet, dye) if dye else sheet
        image.save(os.path.join(OUT, uid + ".png"), "PNG", optimize=True)
        clips = {}
        # attack clip is stored under the name the sprite plays
        name_of = {"idle": "idle", "walk": "walk", "attack": attack, "hurt": "hurt", "death": "death"}
        for key, (start, count, fps, loop, strike) in meta["counts"].items():
            clips[name_of[key]] = {
                "start": start, "count": count, "fps": fps, "loop": loop, "strike": strike,
            }
        spec = {
            "id": uid,
            "attack": attack,
            "clips": clips,
        }
        spec.update({k: meta[k] for k in (
            "fw", "fh", "footY", "topY", "originX", "drawScale", "hitHalf", "bodyHalf", "portrait",
        )})
        entries.append(spec)
        print(f"{uid:<12} {pack:<6} {meta['fw']}x{meta['fh']:<7} {meta['bodyH']:>4} {meta['drawScale']:>4} {meta['visualH']:>5} {meta['hitHalf']:>4}")

    text = emit_lua(entries)
    with open(LUA_OUT, "w", encoding="utf-8") as f:
        f.write(text)

    # Arrow used by the existing bow projectile. One static frame, pointing right.
    arrow_path = os.path.join(ROOT, "Huntress 2/Huntress 2/Sprites/Arrow/Static.png")
    if os.path.isfile(arrow_path):
        arrow = Image.open(arrow_path).convert("RGBA")
        box = arrow.getbbox()
        if box:
            arrow = arrow.crop(box)
        arrow.save(ARROW_OUT, "PNG", optimize=True)
        print("arrow", arrow.size)

    # Contact sheet: idle and strike, feet on one line, nearest-neighbor scaled.
    thumbs = []
    for spec in entries:
        if spec["id"] not in BASE_IDS and spec["id"] not in (
            "bastion", "thorn", "gate", "bulwark", "briar", "pike",
            "frost", "blaze", "blizzard", "saint", "shade", "blood", "execute", "flash", "twin",
        ):
            continue
        im = Image.open(os.path.join(OUT, spec["id"] + ".png"))
        scale = spec["drawScale"]
        fw, fh = spec["fw"], spec["fh"]
        # idle frame 0 and the strike frame of the attack clip
        attack_clip = spec["clips"][spec["attack"]]
        strike_col = attack_clip["start"] + (attack_clip["strike"] or 0)
        cells = []
        for col in (0, strike_col):
            cell = im.crop((col * fw, 0, (col + 1) * fw, fh))
            nw = max(1, int(round(fw * scale)))
            nh = max(1, int(round(fh * scale)))
            cells.append(cell.resize((nw, nh), Image.NEAREST))
        thumbs.append((spec["id"], cells, spec["originX"] * scale, spec["footY"] * scale))

    gap = 10
    idle_ground = 20
    for _, cells, _, oy in thumbs:
        idle_ground = max(idle_ground, int(oy) + 8)
    hit_ground = idle_ground + 16
    for _, cells, _, oy in thumbs:
        hit_ground = max(hit_ground, idle_ground + cells[0].size[1] + 24)
        hit_ground = max(hit_ground, int(oy) + cells[0].size[1] + 30)
    # Second ground sits below every idle thumb.
    hit_ground = idle_ground
    for _, cells, _, oy in thumbs:
        hit_ground = max(hit_ground, idle_ground + 8 + max(0, cells[0].size[1] - int(oy)) + int(oy) + 28)
    # Simpler: idle ground, then a gap larger than any idle overflow below the line,
    # then the strike ground.
    below = 8
    for _, cells, _, oy in thumbs:
        below = max(below, cells[0].size[1] - int(oy) + 6)
    hit_ground = idle_ground + below + 100
    canvas_h = hit_ground + 120
    width = gap
    for _, cells, _, _ in thumbs:
        width += max(c.size[0] for c in cells) + gap
    sheet = Image.new("RGBA", (max(width, 64), canvas_h), (32, 34, 40, 255))
    x = gap
    for name, cells, ox, oy in thumbs:
        block_w = max(c.size[0] for c in cells)
        y_idle = int(round(idle_ground - oy))
        y_hit = int(round(hit_ground - oy))
        sheet.alpha_composite(cells[0], (x + (block_w - cells[0].size[0]) // 2, y_idle))
        sheet.alpha_composite(cells[1], (x + (block_w - cells[1].size[0]) // 2, y_hit))
        x += block_w + gap
    px = sheet.load()
    for gx in range(sheet.size[0]):
        for gy in (idle_ground, hit_ground):
            if 0 <= gy < sheet.size[1]:
                px[gx, gy] = (220, 190, 80, 255)
    sheet.save(PREVIEW)
    # A short lineup of the five base sculpts, easier to judge feet and height.
    base = [t for t in thumbs if t[0] in ("shield", "spear", "bow", "mage", "duelist", "bastion", "frost", "saint")]
    bw = gap + sum(max(c.size[0] for c in cells) + gap for _, cells, _, _ in base)
    bh = idle_ground + 90
    line = Image.new("RGBA", (bw, bh), (32, 34, 40, 255))
    x = gap
    for name, cells, ox, oy in base:
        block_w = cells[0].size[0]
        line.alpha_composite(cells[0], (x, int(round(idle_ground - oy))))
        x += block_w + gap
    lpx = line.load()
    for gx in range(line.size[0]):
        if 0 <= idle_ground < line.size[1]:
            lpx[gx, idle_ground] = (220, 190, 80, 255)
    line.save("/tmp/lm_lineup.png")
    print("preview", PREVIEW, sheet.size, "lineup", line.size)


if __name__ == "__main__":
    main()
