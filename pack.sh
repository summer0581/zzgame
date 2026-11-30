#!/usr/bin/env bash
# Rebuild slot.love, the unfused Windows package (stable Slot.exe launcher +
# replaceable slot.love), the source zip, delivery copies, and the in-place
# update drop.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
WIN_SRC="${WIN_SRC:-/tmp/love-dl/love-11.5-win64}"
python3 - "$ROOT" "$WIN_SRC" << 'PY'
import sys, zipfile, shutil, tempfile, os, re
from pathlib import Path
ROOT = Path(sys.argv[1])
WIN_SRC = Path(sys.argv[2])
REL = ROOT / "release"
REL.mkdir(exist_ok=True)
DELIV = ROOT / "delivery"
DELIV.mkdir(exist_ok=True)
DROP = DELIV / "update-drop"
if DROP.exists():
    shutil.rmtree(DROP)
DROP.mkdir(parents=True)

def add_dir(z, base, rel):
    for p in sorted((base / rel).rglob("*")):
        if p.is_file() and p.name != ".DS_Store":
            z.write(p, str(p.relative_to(base)).replace("\\", "/"))

# Keep version.txt in sync with src/version.lua
ver_src = (ROOT / "src" / "version.lua").read_text(encoding="utf-8")
m = re.search(r'Version\.string\s*=\s*"([^"]+)"', ver_src)
if not m:
    sys.exit("could not read Version.string from src/version.lua")
version = m.group(1)
(ROOT / "version.txt").write_text(version + "\n", encoding="utf-8")
print("version", version)

love_path = REL / "slot.love"
if love_path.exists():
    love_path.unlink()
with zipfile.ZipFile(love_path, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for name in ("main.lua", "conf.lua", "README.md", "version.txt"):
        z.write(ROOT / name, name)
    add_dir(z, ROOT, "src")
    add_dir(z, ROOT, "fonts")
    add_dir(z, ROOT, "assets")
print("wrote", love_path, love_path.stat().st_size)

# Tiny fused launcher (stable runtime). Game updates replace slot.love only.
launcher_path = REL / "launcher.love"
if launcher_path.exists():
    launcher_path.unlink()
with zipfile.ZipFile(launcher_path, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    z.write(ROOT / "conf.lua", "conf.lua")
    z.write(ROOT / "launcher" / "main.lua", "main.lua")
    # Same module as the game, packed under a different name so it cannot
    # shadow files inside slot.love once the game is mounted.
    z.write(ROOT / "src" / "updater.lua", "bootutil.lua")
    z.write(ROOT / "fonts" / "PrototypeCJK-Regular.ttf", "fonts/PrototypeCJK-Regular.ttf")
print("wrote", launcher_path, launcher_path.stat().st_size)

src_path = REL / "slot-prototype-src.zip"
if src_path.exists():
    src_path.unlink()
with zipfile.ZipFile(src_path, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for p in sorted(ROOT.rglob("*")):
        if not p.is_file():
            continue
        parts = p.relative_to(ROOT).parts
        if parts[0] in {"release", "web", "delivery"}:
            continue
        if p.name in {".DS_Store", "error.log", "demo-manifest.txt", "selftest.txt"}:
            continue
        z.write(p, str(Path("slot-prototype") / p.relative_to(ROOT)).replace("\\", "/"))
print("wrote", src_path, src_path.stat().st_size)

if not (WIN_SRC / "love.exe").is_file():
    print("skip Windows zip: love.exe not found at", WIN_SRC)
else:
    win_zip = REL / "Slot-win64.zip"
    if win_zip.exists():
        win_zip.unlink()
    with tempfile.TemporaryDirectory() as td:
        td = Path(td)
        keep = [
            "OpenAL32.dll", "SDL2.dll", "love.dll", "lua51.dll",
            "mpg123.dll", "msvcp120.dll", "msvcr120.dll",
            "license.txt", "readme.txt", "game.ico",
        ]
        for name in keep:
            src = WIN_SRC / name
            if src.is_file():
                shutil.copy2(src, td / name)
        love_exe = (WIN_SRC / "love.exe").read_bytes()
        payload = launcher_path.read_bytes()
        (td / "Slot.exe").write_bytes(love_exe + payload)
        shutil.copy2(love_path, td / "slot.love")
        shutil.copy2(ROOT / "version.txt", td / "version.txt")
        shutil.copy2(ROOT / "restart-helper.vbs", td / "restart-helper.vbs")
        readme_cn = ROOT / "使用说明.txt"
        if readme_cn.is_file():
            shutil.copy2(readme_cn, td / "使用说明.txt")
        with zipfile.ZipFile(win_zip, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as z:
            for p in sorted(td.iterdir()):
                z.write(p, p.name)
        print("wrote", win_zip, win_zip.stat().st_size)

        # First-install / in-place migration drop (individual files, no zip).
        for name in (
            "Slot.exe", "slot.love", "version.txt", "restart-helper.vbs", "使用说明.txt",
        ):
            src = td / name
            if src.is_file():
                shutil.copy2(src, DROP / name)
        notes = ROOT / "复制说明.txt"
        if notes.is_file():
            shutil.copy2(notes, DROP / "复制说明.txt")
        # Same payload under the later-update filenames, for subsequent drops.
        later = DROP / "later-update"
        later.mkdir()
        shutil.copy2(td / "slot.love", later / "slot.love.pending")
        shutil.copy2(td / "version.txt", later / "version.pending.txt")

    # Delivery copies with Chinese filenames
    d_win = DELIV / "转运试作-windows.zip"
    d_src = DELIV / "转运试作-源码.zip"
    shutil.copy2(win_zip, d_win)
    shutil.copy2(src_path, d_src)
    print("wrote", d_win, d_win.stat().st_size)
    print("wrote", d_src, d_src.stat().st_size)

    # File list with sizes for the parent / in-place copy.
    lines = [
        f"版本 {version}",
        "",
        "第一次切换到游戏内更新（覆盖到安装目录，必须先关闭游戏）：",
        str(DROP.resolve()),
        "",
    ]
    for p in sorted(DROP.iterdir()):
        if p.is_file():
            lines.append(f"  {p.name}    {p.stat().st_size} 字节")
    lines += [
        "",
        "之后只需放入 later-update/ 里的两个文件：",
    ]
    for p in sorted((DROP / "later-update").iterdir()):
        lines.append(f"  later-update/{p.name}    {p.stat().st_size} 字节")
    lines.append("")
    (DROP / "FILELIST.txt").write_text("\n".join(lines), encoding="utf-8")
    print("wrote", DROP / "FILELIST.txt")
PY
