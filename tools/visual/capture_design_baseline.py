#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""design-demos 原型截图基线 —— 用 Playwright 把三代方向锁死。

为什么需要它
------------
`design-demos/` 里的 HTML 原型是 actlog 视觉方向的唯一可交互载体
（v1-bigtype / v2-ledger / v3-grid 三代方向 + b11-blueprint 蓝图页三方向）。
方向一旦选定（`design-demos/direction-approved.md` §1.1：B 墨径·账页流），
这些 HTML 就成了**定稿的视觉真值源**：任何对它们的改动都会悄悄改掉定稿外观，
而人眼对着两张 PNG 很难判断「这次改动是不是我以为的那一处」。

本脚本把基线变成可回归的机器判据：
  · capture  —— 重新拍摄每个目标，落到 `design-demos/baseline/`，
                并写 `MANIFEST.json`（sha256 / 字节数 / 视口 / 浏览器通道）。
  · check    —— 重新拍摄并与已存基线**逐像素**比对，输出 MATCH / DIFF，
                有差异时退出码 1（可接门禁）。
  · update   —— 覆盖基线（确认改动是有意的之后才用）。

浏览器通道固定 `msedge`（系统 Edge）——
  · 与 `design-demos/` 里既有的实拍图同源（direction-approved.md §3 记的
    `--channel msedge`），换通道等于换渲染器，基线不可比；
  · 不需要下载 Chromium（用系统已装的 Edge），离线可跑；
  · 本机调试一律用 Edge，不用 Chrome。

逐像素比对不依赖 Pillow：把新截图与基线图都灌进同一个页面的 <canvas>，
用 getImageData 逐点比较，输出差异像素数与最大通道差。
"""

from __future__ import annotations

import argparse
import base64
import hashlib
import json
import pathlib
import sys
import time

try:
    from playwright.sync_api import sync_playwright
except ImportError:  # pragma: no cover
    sys.stderr.write(
        "PLAYWRIGHT_MISSING: python -m pip install playwright\n"
        "（本脚本用系统已装的 Edge 通道 msedge，不需要下载浏览器）\n"
    )
    raise SystemExit(2)

REPO_ROOT = pathlib.Path(__file__).resolve().parents[2]
DEMOS_DIR = REPO_ROOT / "design-demos"
BASELINE_DIR = DEMOS_DIR / "baseline"
MANIFEST_PATH = BASELINE_DIR / "MANIFEST.json"

CHANNEL = "msedge"
VIEWPORT = {"width": 1440, "height": 900}
SETTLE_MS = 1200

# name -> (相对 design-demos/ 的 html 文件, 说明)
TARGETS: "dict[str, tuple[str, str]]" = {
    "v1-bigtype-1440": (
        "v1-bigtype.html",
        "A 朱墨批注·巨型字大字报 —— 未选，保留作对比基准",
    ),
    "v2-ledger-1440": (
        "v2-ledger.html",
        "B 墨径·账页流 —— 现行定稿方向（direction-approved.md §1.1）",
    ),
    "v3-grid-1440": (
        "v3-grid.html",
        "C 瑞士栅格·罗盘 —— 2026-11-07 19:56 被改选替代，保留作对比基准",
    ),
    "b11-blueprint-roulette-1440": (
        "b11-blueprint-roulette.html",
        "B11 蓝图页 · 罗盘方向",
    ),
    "b11-blueprint-benchmark-1440": (
        "b11-blueprint-benchmark.html",
        "B11 蓝图页 · 基准方向",
    ),
    "b11-blueprint-studio-1440": (
        "b11-blueprint-studio.html",
        "B11 蓝图页 · 工坊方向",
    ),
}


def _sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def _shot(page, html_path: pathlib.Path) -> bytes:
    page.goto(html_path.resolve().as_uri(), wait_until="load")
    page.wait_for_timeout(SETTLE_MS)
    return page.screenshot(type="png", animations="disabled")


def _compare_pixels(page, fresh_png: bytes, baseline_png: bytes) -> "tuple[int, int]":
    """返回 (差异像素数, 最大单通道差值)。全部相等则 (0, 0)。"""
    fresh_b64 = base64.b64encode(fresh_png).decode("ascii")
    base_b64 = base64.b64encode(baseline_png).decode("ascii")
    result = page.evaluate(
        """
        async ([freshB64, baseB64]) => {
          const load = (b64) => new Promise((resolve, reject) => {
            const img = new Image();
            img.onload = () => resolve(img);
            img.onerror = reject;
            img.src = 'data:image/png;base64,' + b64;
          });
          const [a, b] = await Promise.all([load(freshB64), load(baseB64)]);
          if (a.width !== b.width || a.height !== b.height) {
            return { sizeMismatch: true, diff: -1, maxDelta: 255,
                     aw: a.width, ah: a.height, bw: b.width, bh: b.height };
          }
          const cvA = document.createElement('canvas');
          cvA.width = a.width; cvA.height = a.height;
          const ctxA = cvA.getContext('2d', { willReadFrequently: true });
          ctxA.drawImage(a, 0, 0);
          const da = ctxA.getImageData(0, 0, a.width, a.height).data;
          const cvB = document.createElement('canvas');
          cvB.width = b.width; cvB.height = b.height;
          const ctxB = cvB.getContext('2d', { willReadFrequently: true });
          ctxB.drawImage(b, 0, 0);
          const db = ctxB.getImageData(0, 0, b.width, b.height).data;
          let diff = 0, maxDelta = 0;
          for (let i = 0; i < da.length; i += 4) {
            let d = 0;
            for (let k = 0; k < 3; k += 1) {
              const v = Math.abs(da[i + k] - db[i + k]);
              if (v > d) d = v;
            }
            if (d > 0) {
              diff += 1;
              if (d > maxDelta) maxDelta = d;
            }
          }
          return { sizeMismatch: false, diff, maxDelta,
                   aw: a.width, ah: a.height, bw: b.width, bh: b.height };
        }
        """,
        [fresh_b64, base_b64],
    )
    if result.get("sizeMismatch"):
        return -1, 255
    return int(result["diff"]), int(result["maxDelta"])


def main() -> int:
    parser = argparse.ArgumentParser(description="design-demos 截图基线")
    parser.add_argument(
        "mode",
        choices=["capture", "check", "update"],
        help="capture=重拍并写基线; check=与基线逐像素比对; update=覆盖基线",
    )
    parser.add_argument("--only", default="", help="只处理某个基线名（逗号分隔）")
    args = parser.parse_args()

    if not DEMOS_DIR.is_dir():
        sys.stderr.write("DEMOS_DIR_MISSING: %s\n" % DEMOS_DIR)
        return 2

    wanted = [t for t in TARGETS if not args.only or t in args.only.split(",")]
    if not wanted:
        sys.stderr.write("NO_TARGET_MATCHED: %s\n" % args.only)
        return 2

    BASELINE_DIR.mkdir(parents=True, exist_ok=True)

    manifest: "dict[str, dict]" = {}
    if MANIFEST_PATH.is_file():
        try:
            manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8")).get("shots", {})
        except (OSError, ValueError):
            manifest = {}

    failures: "list[str]" = []
    # capture / update = 重写全量清单；check = 与已有清单**合并**，
    # 只更新本次跑到的目标（否则 `--only` 跑一次就会把其它目标的记录抹掉）。
    records: "dict[str, dict]" = dict(manifest) if args.mode == "check" else {}

    with sync_playwright() as pw:
        browser = pw.chromium.launch(channel=CHANNEL)
        context = browser.new_context(
            viewport=VIEWPORT,
            device_scale_factor=1,
            locale="zh-CN",
        )
        page = context.new_page()
        # 像素比对要开一张空白页灌 canvas
        cmp_page = context.new_page()
        cmp_page.goto("about:blank")

        for name in wanted:
            rel_html, note = TARGETS[name]
            html_path = DEMOS_DIR / rel_html
            if not html_path.is_file():
                msg = "HTML_MISSING: %s" % html_path
                failures.append(msg)
                print(msg)
                continue

            png = _shot(page, html_path)
            out_png = BASELINE_DIR / ("%s.png" % name)

            if args.mode in ("capture", "update"):
                out_png.write_bytes(png)
                records[name] = {
                    "html": "design-demos/%s" % rel_html,
                    "png": "design-demos/baseline/%s.png" % name,
                    "bytes": len(png),
                    "sha256": _sha256(png),
                    "viewport": "%dx%d" % (VIEWPORT["width"], VIEWPORT["height"]),
                    "channel": CHANNEL,
                    "note": note,
                }
                print("CAPTURED  %-34s %8d B  sha16=%s" % (name, len(png), _sha256(png)[:16]))
                continue

            # check
            if not out_png.is_file():
                msg = "BASELINE_MISSING: %s" % out_png
                failures.append(msg)
                print(msg)
                continue
            base_png = out_png.read_bytes()
            diff, max_delta = _compare_pixels(cmp_page, png, base_png)
            if diff == 0:
                print("MATCH     %-34s 与基线逐像素相同" % name)
            elif diff < 0:
                msg = "SIZE_MISMATCH  %s（视口/尺寸与基线不同）" % name
                failures.append(msg)
                print(msg)
            else:
                msg = "DIFF      %-34s 差异像素=%d 最大通道差=%d" % (name, diff, max_delta)
                failures.append(msg)
                print(msg)
            records[name] = {
                "html": "design-demos/%s" % rel_html,
                "png": "design-demos/baseline/%s.png" % name,
                "bytes": len(base_png),
                "sha256": _sha256(base_png),
                "viewport": "%dx%d" % (VIEWPORT["width"], VIEWPORT["height"]),
                "channel": CHANNEL,
                "note": note,
                "check_diff_pixels": diff,
                "check_max_channel_delta": max_delta,
            }

        browser.close()

    payload = {
        "generator": "tools/visual/capture_design_baseline.py",
        "channel": CHANNEL,
        "viewport": "%dx%d" % (VIEWPORT["width"], VIEWPORT["height"]),
        "settle_ms": SETTLE_MS,
        "captured_at": time.strftime("%Y-%m-%dT%H:%M:%S"),
        "mode": args.mode,
        "shots": records,
    }
    if args.mode == "check":
        # check 不改基线图，也不改基线图的 sha256/字节数 —— 只追加比对结论。
        payload["captured_at"] = manifest.get("captured_at", payload["captured_at"])
        payload["checked_at"] = time.strftime("%Y-%m-%dT%H:%M:%S")
        payload["mode"] = "check"
    MANIFEST_PATH.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print("MANIFEST   %s" % MANIFEST_PATH.relative_to(REPO_ROOT))

    if failures:
        print("BASELINE_VERDICT=FAIL  failures=%d" % len(failures))
        for f in failures:
            print("  - %s" % f)
        return 1
    print("BASELINE_VERDICT=PASS  targets=%d" % len(wanted))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
