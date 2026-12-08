"""B65 icon source probe v2: analyse the two renamed fLog wordmark sources.

Pure ASCII source (R9). The Chinese narrative lives in the batch report.

Method for "removing the background" (unpremultiply by background distance):
  * background colour = the four corner pixels (they must agree),
  * per-pixel distance = max per-channel absolute difference from the bg,
  * foreground colour = the most common non-background colour,
  * alpha = distance / distance(bg -> fg), clamped to 0..255,
  * the result is then thresholded to get the ink bounding box.

Outputs (all under reports/b65-app/):
  * icon_source_probe.md   -- numbers
  * probe_fLog_light.png   -- 320px preview of the light source
  * probe_fLog_dark.png    -- 320px preview of the dark source
  * probe_alpha_*.png      -- the computed alpha masks (grayscale)

Run:  python -B tools/build/icons/b65_probe_icons.py
"""

from __future__ import annotations

import os
from collections import Counter

from PIL import Image, ImageChops

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
OUT_DIR = os.path.join(REPO, "reports", "b65-app")

SOURCES = ["fLog_light.png", "fLog_dark.png"]


def channel_diff(img: Image.Image, bg: tuple) -> Image.Image:
    """Max per-channel absolute difference from the background colour."""
    bands = img.split()
    diffs = []
    for idx, band in enumerate(bands):
        base = Image.new("L", img.size, bg[idx])
        diffs.append(ImageChops.difference(band, base))
    out = diffs[0]
    for d in diffs[1:]:
        out = ImageChops.lighter(out, d)
    return out


def analyze(path: str) -> dict:
    img = Image.open(path).convert("RGB")
    w, h = img.size
    px = img.load()
    corners = [px[0, 0], px[w - 1, 0], px[0, h - 1], px[w - 1, h - 1]]
    bg = corners[0]
    counts = Counter(img.getdata())
    bg_count = counts[bg]
    non_bg = [(c, n) for c, n in counts.items() if c != bg]
    non_bg.sort(key=lambda kv: -kv[1])
    fg = non_bg[0][0] if non_bg else bg

    dist = channel_diff(img, bg)
    fg_dist = max(abs(fg[i] - bg[i]) for i in range(3))
    if fg_dist <= 0:
        fg_dist = 255
    alpha = dist.point(lambda v: min(255, (v * 255) // fg_dist))
    solid = alpha.point(lambda v: 255 if v > 16 else 0)
    bbox = solid.getbbox()
    return {
        "size": (w, h),
        "corners": corners,
        "bg": bg,
        "bg_ratio": bg_count / float(w * h),
        "fg": fg,
        "fg_ratio": (non_bg[0][1] if non_bg else 0) / float(w * h),
        "unique": len(counts),
        "fg_dist": fg_dist,
        "bbox": bbox,
        "alpha": alpha,
        "img": img,
    }


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    lines = ["# B65 icon source probe (v2)", ""]
    masks = {}
    for name in SOURCES:
        src = os.path.join(REPO, name)
        info = analyze(src)
        masks[name] = info
        bbox = info["bbox"]
        lines.append("## %s" % name)
        lines.append("- size: %dx%d" % info["size"])
        lines.append("- corners: %s" % (info["corners"],))
        lines.append("- bg: %s (%.4f of pixels)" % (info["bg"], info["bg_ratio"]))
        lines.append("- fg: %s (%.4f of pixels)" % (info["fg"], info["fg_ratio"]))
        lines.append("- unique colours: %d" % info["unique"])
        lines.append("- fg/bg max channel distance: %d" % info["fg_dist"])
        if bbox:
            bw = bbox[2] - bbox[0]
            bh = bbox[3] - bbox[1]
            lines.append("- ink bbox: %s  (%dx%d, ratio %.4f)" % (bbox, bw, bh, bw / float(bh)))
        else:
            lines.append("- ink bbox: None")
        lines.append("")
        info["img"].resize((320, 320), Image.LANCZOS).save(
            os.path.join(OUT_DIR, "probe_%s" % name)
        )
        info["alpha"].save(os.path.join(OUT_DIR, "probe_alpha_%s" % name))

    # cross-check: are the two ink masks the same shape?
    a = masks[SOURCES[0]]
    b = masks[SOURCES[1]]
    if a["bbox"] and b["bbox"]:
        ca = a["alpha"].crop(a["bbox"])
        cb = b["alpha"].crop(b["bbox"])
        if ca.size != cb.size:
            cb = cb.resize(ca.size, Image.LANCZOS)
        diff = ImageChops.difference(ca.convert("L"), cb.convert("L"))
        hist = diff.histogram()
        total = float(ca.size[0] * ca.size[1])
        big = sum(hist[32:])
        lines.append("## cross-check: ink mask geometry")
        lines.append("- light ink bbox size: %dx%d" % (a["bbox"][2] - a["bbox"][0], a["bbox"][3] - a["bbox"][1]))
        lines.append("- dark  ink bbox size: %dx%d" % (b["bbox"][2] - b["bbox"][0], b["bbox"][3] - b["bbox"][1]))
        lines.append("- pixels with alpha difference > 32: %.4f of the mask" % (big / total))
        diff.save(os.path.join(OUT_DIR, "probe_mask_diff.png"))

    with open(os.path.join(OUT_DIR, "icon_source_probe.md"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines) + "\n")
    print("\n".join(lines))


if __name__ == "__main__":
    main()
