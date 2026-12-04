# B52 计划 · D3 浅色 ColorScheme 47 slot 扩全 + 1.2.15 出包装机 + 像素复验

> 计划真源（本文件）。项目根 = `F:\soft\00selfmade\practilog`。
> 上游交接：`docs\handoff-b51-20261204.md`（B51 收口，18 组合像素验收 VERDICT=PASS）、`docs\handoff-b50-20261203.md`。
> 铁律见 `AGENTS.md` §2 R1–R9。严禁把 `E:\Users\Duanyi\.minimax\.minimax\maintenance\task-state\LATEST.md` 当上下文。

## 1. 背景（只认本仓库 docs/）

- B50「GUI 全主题美化」把 `ThemeData` 层补全（16 个亮度敏感字段 + 15 个 TextTheme role），
  但 **`ColorScheme` 层只补了一半**：`design-demos\TOKENS.md` §2 的浅色覆盖表只有 **24 个角色**，
  其余角色仍是 `ColorScheme.fromSeed` 派生值；深色档在 Task 41 已把 **47 个现役角色全部钉死**。
- B50 裁决 D3 = 「浅色 ColorScheme 仍 24 slot + seed，未扩 47（深色档口径），**留独立批次**」
  ⇒ 本批 = B52。
- B51 已闭合 B50 挂账①（18 组合打包态像素证据，VERDICT=PASS），且其像素证据绑定 **1.2.14+11** 这一版构建。
  本批改浅色主题 ⇒ 浅色 9 组合的渲染必然变化 ⇒ **B51 的像素证据对新包失效，须在新包上重跑一次**。

## 2. 目标

1. **D3 主体**：浅色档 `ColorScheme` 覆盖从 24 → **47 个现役角色**（与深色档同口径，不留 seed 派生缺口）。
2. 版本抬升 **1.2.14+11 → 1.2.15+12**（出包需要；安装包版本必须 = 源码内部版本，B45 偏离先例）。
3. 门禁全量复跑 → 构建 → 出包 → 装机客观验收 → 重启单实例。
4. **18 组合打包态像素复验**（复用 B51 装置）⇒ 证明新包 18 组合仍是 VERDICT=PASS。
5. 收口：`docs\handoff-b52-20261204.md` + `AGENTS.md` §3/§7 + README 版本行订正。

## 3. D3 口径（47 slot 全表）

浅色新增 **23** 个角色，取值与深色档**同 token 语义、同公式**（两档只换 token 包，公式一致）：

| 角色 | 取值 | 语义 |
|---|---|---|
| `brightness` | `Brightness.light` | 亮度 |
| `primaryContainer` / `onPrimaryContainer` | `inkWash` / `ink` | 选中底 / 底上字 |
| `primaryFixed` / `primaryFixedDim` / `onPrimaryFixed` / `onPrimaryFixedVariant` | `ink2` / `meta` / `paper` / `ink2` | 固定色阶 |
| `secondaryFixed` / `secondaryFixedDim` / `onSecondaryFixed` / `onSecondaryFixedVariant` | `ink2` / `meta` / `paper` / `ink2` | 固定色阶 |
| `tertiaryContainer` / `onTertiaryContainer` | `inkWash` / `ink` | 徽标底 |
| `tertiaryFixed` / `tertiaryFixedDim` / `onTertiaryFixed` / `onTertiaryFixedVariant` | `ink2` / `meta` / `paper` / `ink2` | 固定色阶 |
| `shadow` / `scrim` | `shadowTint` | 投影 / 遮罩（浅色档原为纯黑 fromSeed 派生） |
| `inverseSurface` / `onInverseSurface` / `inversePrimary` | `ink` / `paper` / `paper` | 反色面（tooltip 等） |
| `surfaceTint` | `ink` | 高度着色（浅色档 `applyElevationOverlayColor` 默认 false，不生效，但不留派生值） |

既有 24 个角色**不动**（含浅色专属差异：`surfaceBright=paper` / `surfaceContainerLowest=paper` /
`surfaceContainerHighest=sunken`，深色档同名字段取值不同，属既有口径）。

**不设** 3 个已废弃角色（`background` / `onBackground` / `surfaceVariant`），与深色档同口径。

## 4. 写集表（R1：控制器不改 `apps\` / `packages\`）

| 行 | 负责人 | 独占路径 |
|---|---|---|
| W-52-1 | worker | `apps\desktop\lib\src\theme\app_theme.dart`（只改 `_buildLight`）<br>`apps\desktop\test\b52_light_scheme_completeness_test.dart`（新增）<br>`design-demos\TOKENS.md`（**只追加 §8.7**）<br>`reports\b52-w1-analyze.txt` / `reports\b52-w1-tests.txt` |
| W-52-2 | worker | 6 个版本文件：`apps\desktop\pubspec.yaml`、`apps\desktop\lib\src\app_version.dart`、<br>`apps\desktop\test\b37_learning_display_test.dart`、`b38_learning_alignment_test.dart`、`b43_learning_seed_test.dart`、`task46_font_version_test.dart` |
| C-52 | 控制器 | `docs\b52-plan.md` / `docs\handoff-b52-20261204.md` / `AGENTS.md` / `README.md` / `reports\b52-accept\**` / `reports\task51-gate.ps1`（白名单登记）/ `release\` 归档与出包 |

两 worker **串行**（W-52-2 依赖 W-52-1 完成后门禁基线确定）；写集互不重叠。

## 5. 判据

### 5.1 逻辑层（W-52-1 自证，判别力必须够）

1. **全表断言**：18 组合（2 亮度 × 3 accent × 3 密度）逐个断言 **47 个角色**的取值 = 期望 token。
2. **判别力断言（关键）**：测试内构造「旧浅色方案」（`fromSeed` + 既有 24 角色 `copyWith`），
   对 23 个新角色逐个断言 `新 != 旧`；**允许相等仅限 `brightness` 与 `surfaceTint`**
   （前者 fromSeed 已给 light；后者 fromSeed 已给 seedColor = ink）⇒ 倒回旧实现必判红。
3. **accent 仍可区分**：浅色 3 档 accent 在 47 角色签名上必须产生 3 个不同签名（否则 18 组合退化为 12）。
4. `flutter analyze` **逐字** `No issues found!`；全量 `flutter test` 绿并报出**用例总数**（供门禁 `-ExpectDesktopTests`）。

### 5.2 门禁层（R2 硬数字）

`reports\task51-gate.ps1 -ExpectDesktopTests <W-52-1 实测总数>`，期望：
`GATE_VERDICT=PASS` / `GATE_FAILURES=0` / desktop 用例数 == EXPECTED /
core_data **363** / core_db **177** / core_domain **94** /
四包 analyze **VERBATIM** / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0`。

> 跑全量前必须先 `Move-Item` 字面全路径挪走 `apps\desktop\build\test_cache\build`（改名，不删，R4）。

### 5.3 打包态层

- 出包：`tools\build\make_installer.ps1 -Version 1.2.15` ⇒ `MAKENSIS_EXIT=0`；
  旧包 1.2.14 改名归档 `reports\_release_archive_b52\`（不删）；`release\` 顶层 exe = **1**。
- 装机：**先手动 Stop-Process actlog** ⇒ `INSTALLER_EXIT=0` / `PAYLOAD_MATCH=1` / `USERDATA_HASH_SAME=1`；
  装机 `VersionInfo.ProductVersion` = **1.2.15+12**；收尾重启单实例。
- **像素复验**：复用 B51 装置（`reports\b51-accept\b51-capture.ps1` + `b51-full-steps.json` + `b51-full1-check.py`），
  在**新包**上重跑 18 组合 ⇒ `VERDICT=PASS`（DB 真值 / SHA 鉴别力 / 像素差分量三通道）。
  装置副本放 `reports\b52-accept\`，**不改 B51 原始证据**。

## 6. 不做（明确边界）

- **git tag / GitHub Release / 站内 aiec.fun 替换**：本批**未获授权**，一律不做（R3）。
- 不动深色档 47 角色取值；不动 `theme_tokens.dart` / `app_tokens.dart`（不新增 token）。
- 不改任何 widget 文件、字号 / 行高 / 字重 / 字距、密度行为。
- 不碰 `packages\**`。
- 不删任何文件（R4）。

## 7. 风险与诚实边界

- 浅色 `scrim` / `shadow` 由纯黑改为 `shadowTint`（暖近黑）⇒ **弹层遮罩像素会变**（B51 证据绑定 1.2.14，本批重跑即可）。
- 浅色 `inverseSurface` 改为 `ink` ⇒ tooltip 底色由 seed 派生改为暖墨（可见但符合口径）。
- 像素验收只能给**客观三通道证据**，本轮**无视觉通道**（`describe_images` 402 余额耗尽 + 本模型无图像输入）
  ⇒ **不给「好看 / 美观」类主观结论**。
- 若工作台锁屏导致取帧阻塞 ⇒ **如实登记为未做 + 遗留**，不虚报（先例 B43）。

## 8. 收口产物

- `docs\handoff-b52-20261204.md`（自含全部事实与数字）
- `AGENTS.md` §3（desktop 基线阶梯）/ §7（状态快照）/ §2 R3（分发真源行）
- `README.md` 版本行订正（现仍写 1.2.12 build 9，B47 遗留）
- 一句话接力 prompt 写在回答正文
