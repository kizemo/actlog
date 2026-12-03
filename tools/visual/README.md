# tools/visual · 视觉判据工具

本目录放**只读判据**（不改产品代码、不改原型），供「视觉改动有没有走样」用。

## 目录

| 文件 | 作用 |
|---|---|
| `capture_design_baseline.py` | 用 Playwright（系统 Edge，通道 `msedge`）给 `design-demos/` 的 HTML 原型建**截图基线**，并逐像素比对 |

## 为什么需要

`design-demos/` 里的 HTML 是 actlog **已定稿视觉方向**的可交互载体（现行方向 = B 墨径·账页流，
见 `design-demos\direction-approved.md` §1.1）。改了它们 = 改了定稿外观，而人眼对着两张 PNG
很难判断「这次改动是不是我以为的那一处」。

基线图进了 git，就等于**定稿外观的契约**：谁改了、sha256 变没变，都在 commit 里。

## 用法

```powershell
# 首次：重拍并写基线（落到 design-demos\baseline\*.png + MANIFEST.json）
python tools\visual\capture_design_baseline.py capture

# 校验：重拍并与基线逐像素比对；有任何差异 ⇒ 退出码 1
python tools\visual\capture_design_baseline.py check

# 覆盖基线：**确认改动确属有意之后**才用
python tools\visual\capture_design_baseline.py update

# 只跑其中一个目标（逗号分隔）
python tools\visual\capture_design_baseline.py check --only v2-ledger-1440,v3-grid-1440
```

## 口径

- 视口固定 **1440×900**、`device_scale_factor=1`、通道固定 **`msedge`**、加载后静置 1200 ms。
- 通道必须固定：换渲染器 = 基线不可比。既有实拍图（`v2-ledger-1440.png` 等）也是 `msedge` 拍的。
- 浏览器用**系统已装的 Edge**（`channel="msedge"`）⇒ **不需要下载 Chromium**，离线可跑。
- 逐像素比对**不依赖 Pillow**：两张图灌进同一页面的 `<canvas>`，`getImageData` 逐点比较，
  输出「差异像素数 + 最大单通道差」；尺寸不同单独报 `SIZE_MISMATCH`。

## 变更流程（必须按这个顺序）

1. 改 `design-demos\*.html`；
2. 跑 `check` ⇒ 看到 `DIFF`，确认差异**就是**你要改的那一处（不是渲染抖动）；
3. 肉眼过一遍新图；
4. 跑 `update` 覆盖基线 ⇒ `MANIFEST.json` 里 sha256 的变化留在仓库里，谁改的一目了然。

## 已知边界

- 只覆盖 `design-demos/` 的 HTML 原型；**Flutter 真界面**的视觉回归走 `flutter_test` 的
  golden 测试（方案见 `docs\gui-design-optimization-plan-20261203.md` §6），**不要**用浏览器测它。
- 基线是**同机**基线：换机器 / 换 Edge 版本后像素会变，此时应重新 `capture` 并在 commit 里说明。
