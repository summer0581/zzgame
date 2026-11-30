#!/usr/bin/env python3
"""Rebuild PrototypeCJK from Noto Sans CJK SC, keeping every old glyph
and adding any non-ASCII character now used in the game sources.

The family name stays PrototypeCJK (OFL reserved-name rule: this is not
shipped under the name Noto). Advances of characters that were already
in the subset are checked against the previous file.
"""
from pathlib import Path
from fontTools.ttLib import TTFont
from fontTools.subset import Subsetter, Options

ROOT = Path(__file__).resolve().parents[1]
SRC = {
    "Regular": "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
    "Bold": "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc",
}
FACE = 2  # Noto Sans CJK SC
SKIP_DIRS = {"release", "delivery", "web", ".git"}


def collect_text():
    chars = set()
    old = TTFont(str(ROOT / "fonts" / "PrototypeCJK-Regular.ttf"))
    for cp in old.getBestCmap():
        chars.add(chr(cp))
    old.close()
    for path in ROOT.rglob("*"):
        if not path.is_file():
            continue
        if any(part in SKIP_DIRS for part in path.parts):
            continue
        if path.suffix.lower() not in {".lua", ".txt", ".md"}:
            continue
        text = path.read_text(encoding="utf-8", errors="ignore")
        for ch in text:
            if ord(ch) > 127:
                chars.add(ch)
    return "".join(sorted(chars, key=ord))


def rename(font, style):
    family = "PrototypeCJK"
    full = f"PrototypeCJK {style}"
    ps = f"PrototypeCJK-{style}"
    name = font["name"]
    # Windows Unicode BMP and Mac Roman (ASCII names only).
    for nid, value in (
        (1, family),
        (2, style),
        (4, full),
        (6, ps),
        (16, family),
        (17, style),
    ):
        name.setName(value, nid, 3, 1, 0x409)
        try:
            value.encode("ascii")
            name.setName(value, nid, 1, 0, 0)
        except UnicodeEncodeError:
            pass


def advance(font, ch):
    cmap = font.getBestCmap()
    name = cmap.get(ord(ch))
    if not name:
        return None
    return font["hmtx"][name][0]


def rebuild(style, text):
    dest = ROOT / "fonts" / f"PrototypeCJK-{style}.ttf"
    previous = TTFont(str(dest))
    font = TTFont(SRC[style], fontNumber=FACE)
    opt = Options()
    opt.layout_features = ["*"]
    opt.name_IDs = ["*"]
    opt.name_legacy = True
    opt.name_languages = ["*"]
    opt.notdef_outline = True
    opt.recommended_glyphs = True
    opt.glyph_names = True
    sub = Subsetter(options=opt)
    sub.populate(text=text)
    sub.subset(font)
    rename(font, style)
    # Compare advances for characters the old file already had.
    old_cmap = previous.getBestCmap()
    bad = []
    for cp, _g in old_cmap.items():
        ch = chr(cp)
        if ch not in text:
            continue
        a, b = advance(previous, ch), advance(font, ch)
        if a is not None and b is not None and a != b:
            bad.append((ch, a, b))
    if bad[:8]:
        print(style, "advance mismatches", len(bad))
        for row in bad[:8]:
            print(" ", row)
        raise SystemExit(f"{style}: glyph advances drifted")
    missing = [ch for ch in text if advance(font, ch) is None and ord(ch) > 32]
    # Spaces and punctuation above 127 that Noto lacks are reported, not fatal
    # if they were already absent. New game characters must exist.
    really = [ch for ch in missing if ch.strip()]
    if really:
        print(style, "missing", "".join(really[:80]))
        raise SystemExit(f"{style}: source font lacks glyphs")
    font.save(str(dest))
    print(style, "glyphs", len(font.getBestCmap()), "bytes", dest.stat().st_size)


def main():
    text = collect_text()
    print("charset", len(text))
    for style in ("Regular", "Bold"):
        rebuild(style, text)


if __name__ == "__main__":
    main()
