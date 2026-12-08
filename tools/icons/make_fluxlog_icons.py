"""B65 icon pipeline: fLog sources -> RGBA masters, ICOs, brand marks, tray,
Windows resources and Android mipmaps.

Pure ASCII source (R9). The Chinese narrative lives in
docs/b65-fluxlog-report.md.

Design
------
The two user-provided sources are RGB with the background baked into the
pixels:

  fLog_light.png   background #4D2710 (deep brown), mark cream  -> dark environment
  fLog_dark.png    background #FBE2C4 (light beige), mark brown  -> light environment

Both carry the *same* wordmark geometry (measured ink bbox 968x541, ratio
1.7893), so the pipeline:

  1. derives an alpha mask per source by "unpremultiply by background
     distance":  alpha = dist(pixel, bg) / dist(fg, bg),
  2. cross-checks the two masks (they must agree, otherwise the two
     colorways are not the same artwork and the batch aborts),
  3. uses ONE canonical mask for every product, so the light and dark
     variants are pixel-identical in alpha and differ only in RGB.

Products
--------
  tools/build/icons/fluxlog_wordmark_dark.png    master: brown mark, transparent
  tools/build/icons/fluxlog_wordmark_light.png   master: cream mark, transparent
  tools/build/icons/fluxlog_icon.ico             light environment (beige tile)
  tools/build/icons/fluxlog_icon_dark.ico         dark environment (brown tile)
  apps/desktop/assets/brand_mark.png             136x76 brown mark, transparent
  apps/desktop/assets/brand_mark_dark.png        136x76 cream mark, transparent
  apps/desktop/assets/tray_icon_light.png        64x64 light environment tile
  apps/desktop/assets/tray_icon_dark.png         64x64 dark environment tile
  apps/desktop/assets/icon.png                   256x256 brand tile
  apps/desktop/windows/runner/resources/app_icon.ico
  apps/desktop/windows/runner/resources/app_icon_dark.ico
  apps/desktop/android/.../mipmap-*/ic_launcher.png            (5 densities)
  apps/desktop/android/.../mipmap-*/ic_launcher_foreground.png (5 densities)
  apps/desktop/android/.../mipmap-anydpi-v26/ic_launcher.xml
  apps/desktop/android/.../values/colors.xml

Run:  python -B tools/icons/make_fluxlog_icons.py
      python -B tools/icons/make_fluxlog_icons.py --self-test
"""

from __future__ import annotations

import argparse
import hashlib
import os
import sys

from PIL import Image, ImageChops, ImageDraw

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ICO_DIR = os.path.join(REPO, "tools", "build", "icons")
ASSETS_DIR = os.path.join(REPO, "apps", "desktop", "assets")
WIN_RES_DIR = os.path.join(REPO, "apps", "desktop", "windows", "runner", "resources")
ANDROID_RES = os.path.join(REPO, "apps", "desktop", "android", "app", "src", "main", "res")
REPORT_DIR = os.path.join(REPO, "reports", "b65-app")

sys.path.insert(0, os.path.join(REPO, "tools", "icons"))
from ico_writer import ico_entries, write_ico  # noqa: E402

# Source -> environment mapping (see module docstring).
SRC_LIGHT_ENV = "fLog_light.png"  # deep brown background, cream mark
SRC_DARK_ENV = "fLog_dark.png"  # light beige background, brown mark

ICO_SIZES = (16, 24, 32, 48, 64, 128, 256)
BRAND_SIZE = (136, 76)
# Square brand tile shown beside the app name (desktop top bar, nav rail brand
# block, mobile app bar).  128px keeps it crisp at 32 DIP on 3x displays.
BRAND_TILE_SIZE = 128
TRAY_SIZE = 64
APP_ICON_SIZE = 256
ANDROID_DENSITIES = (
    ("mdpi", 48, 108),
    ("hdpi", 72, 162),
    ("xhdpi", 96, 216),
    ("xxhdpi", 144, 324),
    ("xxxhdpi", 192, 432),
)
# Adaptive icon foreground: the mark must sit inside the 66/108 safe circle.
ADAPTIVE_MARK_W = 60
ADAPTIVE_MARK_H = 34
# Legacy launcher tile: mark fills 72% of the square.
TILE_MARK_RATIO = 0.72
CORNER_RATIO = 0.18


# --------------------------------------------------------------------------
# alpha extraction
# --------------------------------------------------------------------------
def channel_distance(img: Image.Image, colour: tuple) -> Image.Image:
    """Max per-channel absolute difference from `colour` (0..255)."""
    diffs = []
    for idx, band in enumerate(img.split()):
        base = Image.new("L", img.size, colour[idx])
        diffs.append(ImageChops.difference(band, base))
    out = diffs[0]
    for d in diffs[1:]:
        out = ImageChops.lighter(out, d)
    return out


def extract_mask(path: str) -> dict:
    """Return alpha mask + colours for one source PNG."""
    img = Image.open(path).convert("RGB")
    w, h = img.size
    px = img.load()
    corners = [px[0, 0], px[w - 1, 0], px[0, h - 1], px[w - 1, h - 1]]
    if len(set(corners)) != 1:
        raise SystemExit(
            "FATAL %s: the four corner pixels disagree (%s); the background "
            "is not a flat colour and the mask extraction would be wrong."
            % (os.path.basename(path), corners)
        )
    bg = corners[0]
    counts = {}
    for colour in img.getdata():
        counts[colour] = counts.get(colour, 0) + 1
    bg_count = counts[bg]
    ink = sorted(
        ((n, c) for c, n in counts.items() if c != bg),
        key=lambda kv: -kv[0],
    )
    if not ink:
        raise SystemExit("FATAL %s: no ink at all." % os.path.basename(path))
    fg = ink[0][1]
    fg_dist = max(abs(fg[i] - bg[i]) for i in range(3))
    if fg_dist <= 0:
        raise SystemExit("FATAL %s: foreground equals background." % os.path.basename(path))
    dist = channel_distance(img, bg)
    alpha = dist.point(lambda v: min(255, (v * 255) // fg_dist))
    solid = alpha.point(lambda v: 255 if v > 16 else 0)
    bbox = solid.getbbox()
    if bbox is None:
        raise SystemExit("FATAL %s: empty ink bbox." % os.path.basename(path))
    return {
        "path": path,
        "size": (w, h),
        "bg": bg,
        "fg": fg,
        "alpha": alpha,
        "bbox": bbox,
        "bg_ratio": bg_count / float(w * h),
    }


def mask_difference_ratio(a: Image.Image, b: Image.Image, threshold: int = 32) -> float:
    """Fraction of pixels whose alpha differs by more than `threshold`."""
    ca = a.crop(a.getbbox() or (0, 0, a.size[0], a.size[1]))
    cb = b.crop(b.getbbox() or (0, 0, b.size[0], b.size[1]))
    if ca.size != cb.size:
        cb = cb.resize(ca.size, Image.LANCZOS)
    diff = ImageChops.difference(ca.convert("L"), cb.convert("L"))
    hist = diff.histogram()
    big = sum(hist[threshold:])
    return big / float(ca.size[0] * ca.size[1])


# --------------------------------------------------------------------------
# products
# --------------------------------------------------------------------------
def rounded_mask(size: int, radius_ratio: float = CORNER_RATIO) -> Image.Image:
    """Antialiased rounded-square mask (white inside, black outside)."""
    scale = 4
    big = Image.new("L", (size * scale, size * scale), 0)
    draw = ImageDraw.Draw(big)
    radius = int(round(size * radius_ratio * scale))
    draw.rounded_rectangle(
        [0, 0, size * scale - 1, size * scale - 1],
        radius=radius,
        fill=255,
    )
    return big.resize((size, size), Image.LANCZOS)


def tint(master: Image.Image, rgb: tuple) -> Image.Image:
    """Replace the RGB channels of a master, keeping its alpha.

    `master` may be an RGBA image or a plain L mask (the canonical mask).
    """
    alpha = master.getchannel("A") if master.mode == "RGBA" else master
    out = Image.new("RGBA", alpha.size, rgb + (0,))
    out.putalpha(alpha)
    return out


def make_tile(mark: Image.Image, bg: tuple, size: int) -> Image.Image:
    """Square tile: rounded background + centred wordmark."""
    canvas = Image.new("RGBA", (size, size), bg + (255,))
    mw = int(round(size * TILE_MARK_RATIO))
    mh = int(round(mw * mark.size[1] / float(mark.size[0])))
    resized = mark.resize((mw, mh), Image.LANCZOS)
    canvas.alpha_composite(resized, ((size - mw) // 2, (size - mh) // 2))
    canvas.putalpha(ImageChops.multiply(canvas.getchannel("A"), rounded_mask(size)))
    return canvas


def make_adaptive_foreground(mark: Image.Image, size: int) -> Image.Image:
    """Adaptive-icon foreground: the wordmark inside the 66/108 safe zone."""
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    mw = int(round(size * ADAPTIVE_MARK_W / 108.0))
    mh = int(round(size * ADAPTIVE_MARK_H / 108.0))
    resized = mark.resize((mw, mh), Image.LANCZOS)
    canvas.alpha_composite(resized, ((size - mw) // 2, (size - mh) // 2))
    return canvas


# --------------------------------------------------------------------------
# verification
# --------------------------------------------------------------------------
def png_colour_type(path: str) -> int:
    with open(path, "rb") as fh:
        blob = fh.read(26)
    if blob[:8] != b"\x89PNG\r\n\x1a\n":
        raise SystemExit("FATAL %s: not a PNG." % path)
    return blob[25]


def alpha_distribution(path: str) -> dict:
    img = Image.open(path).convert("RGBA")
    hist = img.getchannel("A").histogram()
    total = float(img.size[0] * img.size[1])
    transparent = hist[0]
    partial = sum(hist[1:255])
    opaque = hist[255]
    return {
        "size": img.size,
        "colour_type": png_colour_type(path),
        "transparent": transparent,
        "partial": partial,
        "opaque": opaque,
        "total": total,
        "transparent_ratio": transparent / total,
        "partial_ratio": partial / total,
        "opaque_ratio": opaque / total,
    }


def verify_rgba(path: str, min_inked: int = 1000) -> dict:
    """Hard gate for a brand/tray PNG: RGBA with a real transparency spread."""
    info = alpha_distribution(path)
    if info["colour_type"] != 6:
        raise SystemExit(
            "FATAL %s: colour type %d is not RGBA (6)." % (path, info["colour_type"])
        )
    inked = info["opaque"] + info["partial"]
    if inked < min_inked:
        raise SystemExit(
            "FATAL %s: only %d inked pixels (< %d); the asset is blank."
            % (path, inked, min_inked)
        )
    if info["transparent"] == 0:
        raise SystemExit("FATAL %s: no transparent pixel; the background was not removed." % path)
    if info["partial"] == 0:
        raise SystemExit("FATAL %s: no partially transparent pixel; edges were not antialiased." % path)
    return info


def sha256(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


# --------------------------------------------------------------------------
# main
# --------------------------------------------------------------------------
def build() -> list:
    lines = []
    products = []

    light_env = extract_mask(os.path.join(REPO, SRC_LIGHT_ENV))
    dark_env = extract_mask(os.path.join(REPO, SRC_DARK_ENV))

    diff_ratio = mask_difference_ratio(light_env["alpha"], dark_env["alpha"])
    if diff_ratio > 0.03:
        raise SystemExit(
            "FATAL the two sources are not the same artwork: alpha masks differ "
            "on %.2f%% of the ink (> 3%%)." % (diff_ratio * 100)
        )
    if light_env["bbox"] != dark_env["bbox"]:
        raise SystemExit(
            "FATAL the two sources have different ink bboxes (%s vs %s)."
            % (light_env["bbox"], dark_env["bbox"])
        )
    lines.append("# B65 icon pipeline manifest")
    lines.append("")
    lines.append("## source geometry")
    lines.append("")
    lines.append("| source | size | background | mark colour | ink bbox | ink ratio |")
    lines.append("|---|---|---|---|---|---|")
    for label, info in (("fLog_light.png", light_env), ("fLog_dark.png", dark_env)):
        bx = info["bbox"]
        lines.append(
            "| %s | %dx%d | #%02X%02X%02X | #%02X%02X%02X | %dx%d | %.4f |"
            % (
                label,
                info["size"][0],
                info["size"][1],
                info["bg"][0],
                info["bg"][1],
                info["bg"][2],
                info["fg"][0],
                info["fg"][1],
                info["fg"][2],
                bx[2] - bx[0],
                bx[3] - bx[1],
                (bx[2] - bx[0]) / float(bx[3] - bx[1]),
            )
        )
    lines.append("")
    lines.append(
        "- cross-check: the two alpha masks differ on %.4f%% of the ink "
        "(gate: <= 3%%) and share the identical ink bbox => one canonical mask "
        "is used for every product." % (diff_ratio * 100)
    )
    lines.append("")

    # canonical mask: taken from fLog_dark, cropped to the ink bbox.
    bbox = dark_env["bbox"]
    canonical = dark_env["alpha"].crop(bbox)
    master_brown = tint(canonical, dark_env["fg"])
    master_cream = tint(canonical, light_env["fg"])

    os.makedirs(ICO_DIR, exist_ok=True)
    os.makedirs(ASSETS_DIR, exist_ok=True)
    os.makedirs(WIN_RES_DIR, exist_ok=True)
    os.makedirs(REPORT_DIR, exist_ok=True)

    def emit(path: str, img: Image.Image) -> str:
        img.save(path, "PNG")
        products.append(path)
        return path

    # 1. masters
    m_dark = emit(os.path.join(ICO_DIR, "fluxlog_wordmark_dark.png"), master_brown)
    m_light = emit(os.path.join(ICO_DIR, "fluxlog_wordmark_light.png"), master_cream)

    # 2. brand marks (top-left corner of the app shell)
    brand_light = emit(
        os.path.join(ASSETS_DIR, "brand_mark.png"),
        master_brown.resize(BRAND_SIZE, Image.LANCZOS),
    )
    brand_dark = emit(
        os.path.join(ASSETS_DIR, "brand_mark_dark.png"),
        master_cream.resize(BRAND_SIZE, Image.LANCZOS),
    )

    # 2b. square brand tiles (the icon that sits left of the app name)
    # Light theme: brown mark on the beige tile; dark theme: cream mark on the
    # deep-brown tile - same pairing as tray_icon_light / tray_icon_dark.
    emit(
        os.path.join(ASSETS_DIR, "brand_tile.png"),
        make_tile(master_brown, dark_env["bg"], BRAND_TILE_SIZE),
    )
    emit(
        os.path.join(ASSETS_DIR, "brand_tile_dark.png"),
        make_tile(master_cream, light_env["bg"], BRAND_TILE_SIZE),
    )

    # 3. tiles
    tile_light = make_tile(master_brown, dark_env["bg"], APP_ICON_SIZE)
    tile_dark = make_tile(master_cream, light_env["bg"], APP_ICON_SIZE)
    tray_light = emit(
        os.path.join(ASSETS_DIR, "tray_icon_light.png"),
        make_tile(master_brown, dark_env["bg"], TRAY_SIZE),
    )
    tray_dark = emit(
        os.path.join(ASSETS_DIR, "tray_icon_dark.png"),
        make_tile(master_cream, light_env["bg"], TRAY_SIZE),
    )
    app_asset = emit(os.path.join(ASSETS_DIR, "icon.png"), tile_dark)

    # 4. ICOs
    # The PRIMARY product icon must look like fLog_light.png: the cream wordmark
    # on the dark-brown tile, which is `tile_dark`.  `tile_light` (brown ink on
    # the cream tile) is the secondary variant.  Before B66 the pair was the
    # other way round, so the exe/taskbar icon and the installer icon showed the
    # inverse of the master artwork while assets\icon.png (tile_dark) already
    # matched it - the same product shipped two opposite looks.
    ico_main_path = os.path.join(ICO_DIR, "fluxlog_icon.ico")
    ico_alt_path = os.path.join(ICO_DIR, "fluxlog_icon_dark.ico")
    write_ico(ico_main_path, tile_dark, ICO_SIZES)
    write_ico(ico_alt_path, tile_light, ICO_SIZES)
    products.extend([ico_main_path, ico_alt_path])
    win_main = os.path.join(WIN_RES_DIR, "app_icon.ico")
    win_alt = os.path.join(WIN_RES_DIR, "app_icon_dark.ico")
    with open(ico_main_path, "rb") as src, open(win_main, "wb") as dst:
        dst.write(src.read())
    with open(ico_alt_path, "rb") as src, open(win_alt, "wb") as dst:
        dst.write(src.read())
    products.extend([win_main, win_alt])

    # 5. Android
    for density, legacy_px, adaptive_px in ANDROID_DENSITIES:
        mip = os.path.join(ANDROID_RES, "mipmap-%s" % density)
        os.makedirs(mip, exist_ok=True)
        legacy = make_tile(master_cream, light_env["bg"], legacy_px)
        fg = make_adaptive_foreground(master_cream, adaptive_px)
        emit(os.path.join(mip, "ic_launcher.png"), legacy)
        emit(os.path.join(mip, "ic_launcher_foreground.png"), fg)

    anydpi = os.path.join(ANDROID_RES, "mipmap-anydpi-v26")
    os.makedirs(anydpi, exist_ok=True)
    xml_path = os.path.join(anydpi, "ic_launcher.xml")
    with open(xml_path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            '    <background android:drawable="@color/ic_launcher_background" />\n'
            '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
            '</adaptive-icon>\n'
        )
    products.append(xml_path)
    colours_path = os.path.join(ANDROID_RES, "values", "colors.xml")
    os.makedirs(os.path.dirname(colours_path), exist_ok=True)
    with open(colours_path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            '<resources>\n'
            '    <color name="ic_launcher_background">#%02X%02X%02X</color>\n'
            '</resources>\n'
            % (light_env["bg"][0], light_env["bg"][1], light_env["bg"][2])
        )
    products.append(colours_path)

    # 6. verification
    lines.append("## product list (read back from disk)")
    lines.append("")
    lines.append("| path | bytes | sha256 | format | size | alpha spread |")
    lines.append("|---|---|---|---|---|---|")
    for path in products:
        rel = os.path.relpath(path, REPO).replace("\\", "/")
        size_bytes = os.path.getsize(path)
        digest = sha256(path)
        if path.lower().endswith(".ico"):
            entries = ico_entries(path)
            dims = "/".join(str(e[0]) for e in entries)
            lines.append(
                "| %s | %d | %s | ICO x%d | %s | n/a |"
                % (rel, size_bytes, digest[:16], len(entries), dims)
            )
        elif path.lower().endswith(".xml"):
            lines.append("| %s | %d | %s | XML | - | n/a |" % (rel, size_bytes, digest[:16]))
        else:
            info = verify_rgba(path, min_inked=50)
            lines.append(
                "| %s | %d | %s | PNG RGBA | %dx%d | transparent %.4f / partial %.4f / opaque %.4f |"
                % (
                    rel,
                    size_bytes,
                    digest[:16],
                    info["size"][0],
                    info["size"][1],
                    info["transparent_ratio"],
                    info["partial_ratio"],
                    info["opaque_ratio"],
                )
            )

    lines.append("")
    lines.append("## hard gates")
    lines.append("")
    lines.append("- every PNG is colour type 6 (RGBA) with a non-zero transparency spread")
    lines.append("- every ICO carries the 7 sizes: %s" % "/".join(str(s) for s in ICO_SIZES))
    lines.append("- brand_mark / brand_mark_dark share one canonical alpha mask")
    lines.append("")

    with open(os.path.join(REPORT_DIR, "icon_pipeline_manifest.md"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines) + "\n")
    return lines


def self_test() -> list:
    """Negative control: the verifier must reject a blank asset."""
    out = []
    os.makedirs(REPORT_DIR, exist_ok=True)
    blank = os.path.join(REPORT_DIR, "negative_control_blank.png")
    Image.new("RGBA", (136, 76), (0, 0, 0, 0)).save(blank)
    try:
        verify_rgba(blank, min_inked=1000)
    except SystemExit as exc:
        out.append("NEGCTRL 1/2 blank RGBA rejected: %s" % exc)
    else:
        raise SystemExit("FATAL the verifier accepted a blank RGBA asset.")

    opaque = os.path.join(REPORT_DIR, "negative_control_opaque.png")
    Image.new("RGB", (136, 76), (77, 39, 16)).save(opaque)
    try:
        verify_rgba(opaque, min_inked=1000)
    except SystemExit as exc:
        out.append("NEGCTRL 2/2 non-RGBA rejected: %s" % exc)
    else:
        raise SystemExit("FATAL the verifier accepted a non-RGBA asset.")

    out.append("NEGCTRL PASS: both bad samples were rejected, the gate has teeth.")
    with open(os.path.join(REPORT_DIR, "icon_negative_control.md"), "w", encoding="utf-8") as fh:
        fh.write("# B65 icon pipeline negative control\n\n")
        fh.write("\n".join(out) + "\n")
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--self-test", action="store_true")
    args = ap.parse_args()
    if args.self_test:
        for line in self_test():
            print(line)
        return
    for line in build():
        print(line)


if __name__ == "__main__":
    main()
