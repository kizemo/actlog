# actlog · GUI 设计优化方案（2026-12-03）

> 本文件是**方案**（指令 2 的交付物）。所有现状数字与事实均来自 2026-12-03 当天对
> 本仓库与本机的实测，不是转述。
> 配套批次计划（写集表 / 门禁判据）：`docs\b48-plan.md`。
> 上游调研（选型依据）：`docs\gui-design-skills-comparison-20261203.md`、`docs\ui-research-github-20261203.md`。

---

## 0. 一页结论

**要做成什么样**：把 actlog 的「视觉风格」从**散落的 token + 散落的原型**收敛成
**一份可再生成的 token 真值源 + 两层可回归的视觉判据**，并且**不推翻已定稿的方向**。

**四件事各管一段，别混用**：

| 机制 | 它是什么 | 在本项目里管哪一层 | 本批状态 |
|---|---|---|---|
| ① `uipro` + DTCG token + `ThemeExtension` | **生成器** | 产 token ⇒ 落 `ThemeExtension` ⇒ 全局生效 | **只出方案**，未执行（CLI 未装，见 §1.5） |
| ② `impeccable`（4 个子命令） | **上下文 + 审计层** | `PRODUCT.md` / `DESIGN.md` / `critique` / native audit | **只出方案** |
| ③ Playwright 截图基线 | **判据层（HTML 原型）** | 把 `design-demos/` 的定稿方向锁死 | ✅ **本批已落地** |
| ④ Flutter golden 测试 | **判据层（Flutter 真界面）** | 锁住落地后的真界面 | **只出方案**（属 `apps\desktop` 写集 ⇒ 须 worker） |

**一条纪律**：①是「生成」，③④是「回归」。**先有基线再改 token** —— 否则 token 一改，
你分不清「改好了」还是「改花了」。

---

## 1. 现状盘点（2026-12-03 实测）

### 1.1 设计资产（`design-demos/`）

| 文件 | 字节 | 状态 |
|---|---|---|
| `v1-bigtype.html` | 81,881 | A 朱墨·大字报，**未选**，保留作对比基准 |
| `v2-ledger.html` | 89,281 | **B 墨径·账页流 = 现行定稿方向** |
| `v3-grid.html` | 102,771 | C 瑞士栅格·罗盘，2026-11-07 19:56 被改选替代，保留作对比基准 |
| `b11-blueprint-{benchmark,roulette,studio}.html` | 32,741 / 37,841 / 27,103 | B11 批次「07 蓝图」页三方向 |
| `COMPARE.md` | 2,027 | 三方向对比与选定标尺 |
| `direction-approved.md` | 16,921 | **方向定稿凭据**（用户原话逐字记录） |
| `TOKENS.md` | 44,884 | B 版现行有效 token 口径（§1–§7 冻结，**只许改 §8**） |
| `DESIGN.md` / `brand-spec.md` / `CONTENT.md` | 7,794 / 4,493 / 10,066 | 视觉语言 / 品牌母题 / 真实文案 |
| `FIXES*.md` ×4 | 4,153 / 6,340 / 14,344 / 6,340 | 历轮缺陷与判据 |

既有实拍图已同源：`v2-ledger-1440.png` 162,037 B、`v2-ledger-1920.png` 185,014 B、
`v3-grid-1440.png` 301,256 B、`b11-blueprint-*.png` ×3 —— 拍摄通道均为
`--channel msedge`（见 `direction-approved.md` §3）。

### 1.2 现行方向口径（**不可改**）

`design-demos\direction-approved.md` §1.1 逐字记用户 2026-11-07 19:56 原话：

> **修改样式选择为 B 墨径账页流**

- **现行方向 = B `v2-ledger.html`**（账页式纵向单栏 + 右侧信息轨 + 页流内纵向时间轴）。
- §5 另有增量：Task 36（2026-11-12）选定 **A 悬浮气泡** 作为优先级浮层骨架
  （`task36-a-roulette.html` 62,417 B）。
- C 版已被替代 ⇒ **基线要锁，但不是目标**；A 版从未入选 ⇒ 同上。
- `TOKENS.md` 只许改 §8（§1–§7 冻结）。

### 1.3 代码侧主题现状

`apps\desktop\lib\src\theme\`：

| 文件 | 字节 | 作用 |
|---|---|---|
| `theme_tokens.dart` | 27,730 | **色值真源**：`slotHabitInk` / `slotBackfillInk` / `slotDoneInk` / `slotPlanInk` / `slotLearning` / `slotRecurring` 等 |
| `app_theme.dart` | 9,390 | `ThemeData` 组装 |
| `app_tokens.dart` | 1,965 | 语义 token |
| `app_fonts.dart` | 3,057 | Fraunces / Inter / JetBrains Mono / Noto Sans SC |
| `density_profile.dart` | 1,344 | 密度档 |
| `contrast.dart` | 778 | 对比度校验 |

⚠️ **两套 token 并存**：`design-demos\TOKENS.md`（设计侧口径）与
`theme_tokens.dart`（代码侧真值）。B11 spec §1 已写明「色值一律取自源码 token，
不许另发明颜色」⇒ **代码侧是当前真值源**，设计文档侧是历史口径。

### 1.4 视觉回归现状：**零**

- `apps\desktop\test\**` 里 `matchesGoldenFile` **0 命中** ⇒ 没有一个 golden 用例。
- 没有针对 `design-demos/` 的任何截图基线脚本 ⇒ HTML 原型改了没人拦。

### 1.5 工具可用性（2026-12-03 实测）

| 工具 | 状态 | 证据 |
|---|---|---|
| `uipro` / `ui-ux-pro-max-cli` | **未安装** | `Get-Command uipro` 无命中；`npm ls -g` 无该项 |
| npm registry 上的 `ui-ux-pro-max-cli` | 存在，**最新版 2.15.0** | `npm view ui-ux-pro-max-cli version`（只读查询，未安装） |
| Playwright（Python） | **已装** | `C:\Python314\Scripts\playwright.exe`；`import playwright` 成功 |
| Edge | 系统已装，用 `channel="msedge"` ⇒ **无需下载浏览器** | 既有实拍图同通道 |
| Node | v26.13.0 | `node --version` |
| `impeccable` skill | MCode 环境**可用** | `available_skills` 列表在册 |

### 1.6 本项目特有的硬约束

1. **actlog 是 Flutter 桌面应用，不是 WebView**（AFM 才是 WebView2）。
   ⇒ 凡是作用面落在「浏览器像素 / dev server」的工具，对 actlog 真界面**一律不适用**。
   ⇒ 「0 命中 = 生效」的假绿必须被当成事故对待（§4.2）。
2. **Android 端（P6）共用领域模型与数据库契约** ⇒ token 变更要过 `core_domain` / `core_db` 的门禁。
3. **真机取帧受桌面状态支配**：锁屏 / 影刀虚拟桌面 ⇒ 取不到帧（`reports\task29-desktop-check.ps1`）。
   ⇒ Flutter 侧视觉回归**不走真机取帧**，走 golden。
4. **字体必须真用随包字体**（Fraunces / Inter / JetBrains Mono / Noto Sans SC）⇒ golden 必须显式装载。

---

## 2. 目标架构：一份真值源 + 两层判据

```
                    ┌──────────────────────────────────────────┐
                    │  真值源层                                │
                    │  design-demos/TOKENS.md（B 版口径，冻结） │
                    │  + apps/desktop/lib/src/theme/theme_tokens.dart（代码侧色值）
                    └───────────────┬──────────────────────────┘
                                    │ ① uipro 生成 DTCG（补全间距/字号/圆角/语义命名）
                                    ▼
                    ┌──────────────────────────────────────────┐
                    │  design-system/actlog/                   │
                    │  MASTER.md + tokens.json(DTCG) + preview  │
                    └───────────────┬──────────────────────────┘
                                    │ 生成脚本（幂等，可重跑）
                                    ▼
                    ┌──────────────────────────────────────────┐
                    │  apps/desktop/lib/src/theme/app_theme_extension.dart
                    │  ThemeExtension: ColorScheme + TextTheme  │
                    │                + spacing + radius        │
                    │  ⇒ 一次生成，全局生效                     │
                    └───────────────┬──────────────────────────┘
                                    │
              ┌─────────────────────┴─────────────────────┐
              ▼                                           ▼
   ┌────────────────────┐                    ┌──────────────────────┐
   │ ③ HTML 层判据      │                    │ ④ Flutter 层判据     │
   │ Playwright 截图基线 │                    │ flutter_test golden  │
   │ design-demos/baseline│                   │ apps/desktop/test/golden
   │ （锁原型定稿方向）  │                    │ （锁落地后的真界面）  │
   └────────────────────┘                    └──────────────────────┘
              │                                           │
              └──────── ② impeccable ────────────────────┘
                   init / document / critique / native audit
```

**关键分工**：`TOKENS.md` 定「长什么样」，`theme_tokens.dart` 定「现在长什么样」，
`design-system/actlog/` 定「以后按什么生成」，③④ 定「改完有没有走样」。

---

## 3. 机制① · uipro 生成 DTCG ⇒ `ThemeExtension` 全局生效

### 3.1 命令（原样照抄用户给定方案，路径按本仓实际调整）

```powershell
# ① 安装 CLI（全局 npm 装环境 —— 须用户当轮授权后再执行）
npm i -g ui-ux-pro-max-cli
# ② 把 skill 装到项目内（R7：产出必须落在本仓，不许写用户目录）
uipro init --ai minimax
# ③ 生成设计系统（DTCG token + 规范文档）
python .minimax\skills\ui-ux-pro-max\scripts\search.py "desktop habit tracker productivity" `
  --design-system --stack flutter --tokens dtcg --persist -p "ActLog"
```

产物落 `design-system\actlog\`：`MASTER.md`（全局规范）+ `tokens.json`（DTCG）+ `preview.html`。

> ⚠️ **落点校准**：文档里的样例路径是 `design-system/actlog/`（**小写** slug）。
> R9 要求仓库内文件名/目录名不带中文，且**对外可见**；本仓其余目录一律小写连字符
> （`design-demos` / `app_theme`），故统一落 `design-system\actlog\`。

### 3.2 token 落 `ThemeExtension`（一次生成，全局生效）

DTCG `tokens.json` ⇒ 一份 Dart `ThemeExtension`：

```dart
@immutable
class ActLogThemeExtension extends ThemeExtension<ActLogThemeExtension> {
  const ActLogThemeExtension({
    required this.spacing,   // spacing.xs/sm/md/lg/xl  ← DTCG dimension
    required this.radius,    // radius.sm/md/lg/pill     ← DTCG borderRadius
    required this.semantics, // 语义色（从 theme_tokens.dart 搬）
  });
  // copyWith / lerp 双实现，lerp 用 Color.lerp / double lerp
}
```

挂载点：`app_theme.dart` 里 `ThemeData.extensions: [ActLogThemeExtension(...)]`，
全仓任何 widget 走 `Theme.of(context).extension<ActLogThemeExtension>()!` 取值。

**映射表（DTCG → Flutter）**：

| DTCG 分组 | 落点 | 备注 |
|---|---|---|
| `color.*` | `ColorScheme`（primary/secondary/surface/…）+ `extension.semantics` | **必须与 `theme_tokens.dart` 对齐**，不覆盖既有色值 |
| `dimension.spacing.*` | `extension.spacing` | 取代散落的魔法数字 |
| `dimension.radius.*` | `extension.radius` | |
| `typography.*` | `TextTheme` | 与 `app_fonts.dart` 的四族字体对齐 |
| `shadow.*` / `border.*` | `extension` 或直接进 `ThemeData` | |

**生成脚本**（计划新建，`tools\visual\gen_theme_extension.py`）：
读 `design-system\actlog\tokens.json` ⇒ 吐 `apps\desktop\lib\src\theme\app_theme_extension.dart`。
**幂等**：同样输入必得同样输出；手改生成文件会在下次生成时被覆盖 ⇒ 生成文件顶部必须写
「本文件由脚本生成，改动会被覆盖」。

### 3.3 ⚠️ 最大的风险：生成器会冲掉「墨径」语言

`uipro` 产的是**通用** habit-tracker 设计系统；本项目的视觉语言是**已定的**墨径账页流
（纸感底 / 铁胆蓝黑 / 赭石强调 / 不用钴蓝、不用渐变、不用圆角卡片 + 彩色边框）。
`design-demos\DESIGN.md` §3-B 与 `TOKENS.md` 已经把「60 米纸 / 30 铁胆蓝黑 / 10 赭石」
的比例钉死。

⇒ **uipro 的产物是「补全器」，不是「替换器」**：
- **收**：间距 / 字号阶梯 / 圆角 / 命名规范 / 语义层级（这些本项目目前散在代码里）；
- **不收**：色相与母题（保持 `theme_tokens.dart` 与 `TOKENS.md` 为准）；
- 合并动作必须**留痕**：产出一份 `design-system/actlog/MERGE-NOTES.md`，逐条写
  「uipro 值 → 本仓值 → 采纳/驳回 + 理由」。不写 MERGE-NOTES ⇒ 视为未落地。

---

## 4. 机制② · impeccable 只用 4 个子命令

### 4.1 可用矩阵

| 子命令 | 在本项目怎么用 | 产物落点 |
|---|---|---|
| `/impeccable init` | 写产品定位与约束：本地 SQLite 唯一真相源 / 断网可用 / 不做账号 / 五项管理 IA | 仓库根 `PRODUCT.md` |
| `/impeccable document` | 把 `design-demos\` 已定稿的 v2-ledger + b11 + Task 36 浮层 + `TOKENS.md` 抽成规范 | 仓库根 `DESIGN.md`（**新建**，不要覆盖 `design-demos\DESIGN.md`） |
| `/impeccable critique` | 对**截图**提意见（设计走查），输入喂 `design-demos\baseline\*.png` 与 Flutter 真机帧 | 评审记录，不改代码 |
| `/impeccable native audit` | **直接读 Flutter 源码**做静态审计（AI 味规则、对比度、字号下限） | 审计报告 + 落到 Dart 检查脚本 |

### 4.2 禁用清单（上游明写 web-only）

| 禁用 | 原因 | 在本项目若硬用的后果 |
|---|---|---|
| `detector`（像素级规则） | 跑在浏览器 DOM/CSS 上 | 扫不到 Flutter ⇒ 报「0 命中」= **假绿**（R5 明确禁止拿 0 命中当消失的证明） |
| `live mode` | 需要 dev server + 浏览器 | actlog 没有 dev server；Flutter 界面在 WebView2 之外 |
| `edit hook` | 挂到 web 编辑器 | 对 `.dart` 无效；若装了带 hook 的方式，须确认它不扫 `.dart` |

> **判据必须先校准**：`native audit` 上线前，先拿**一组好样本 + 一组坏样本**各跑一次，
> 证明它**能看见坏样本**。0 命中不等于生效（R5 + 历史教训）。

### 4.3 顺序

`init` → `document` → （③ 基线就位后）`critique` → `native audit` 落成检查脚本。
**不得**在基线就位前 critique：没有基线就没有「改前/改后」的对照。

---

## 5. 机制③ · Playwright 截图基线（锁死定稿方向）—— **本批已落地**

### 5.1 落地物

| 项 | 路径 |
|---|---|
| 采集脚本 | `tools\visual\capture_design_baseline.py` |
| 基线图 | `design-demos\baseline\*.png`（6 张） |
| 清单 | `design-demos\baseline\MANIFEST.json`（sha256 / 字节数 / 视口 / 通道 / 说明） |

### 5.2 锁定的 6 个目标

| 基线名 | 对应 HTML | 角色 |
|---|---|---|
| `v1-bigtype-1440` | `v1-bigtype.html` | 对比基准（未选） |
| `v2-ledger-1440` | `v2-ledger.html` | ✅ **定稿方向** |
| `v3-grid-1440` | `v3-grid.html` | 对比基准（已被替代） |
| `b11-blueprint-roulette-1440` | `b11-blueprint-roulette.html` | 蓝图页三方向 |
| `b11-blueprint-benchmark-1440` | `b11-blueprint-benchmark.html` | 蓝图页三方向 |
| `b11-blueprint-studio-1440` | `b11-blueprint-studio.html` | 蓝图页三方向 |

视口固定 **1440×900**、`device_scale_factor=1`、通道固定 **`msedge`**、加载后静置 1200 ms
—— 与 `direction-approved.md` §3 记的既有实拍同口径。

### 5.3 三种模式

```powershell
python tools\visual\capture_design_baseline.py capture   # 重拍并写基线（首次）
python tools\visual\capture_design_baseline.py check     # 逐像素比对，有差异退出码 1
python tools\visual\capture_design_baseline.py update    # 覆盖基线（改动确属有意后才用）
```

`check` 的比对**不依赖 Pillow**：把新截图与基线图都灌进同一页面的 `<canvas>`，
`getImageData` 逐点比较 ⇒ 输出「差异像素数 + 最大单通道差」。
`sizeMismatch` 单独报（视口变了）。

### 5.4 变更流程（**必须按这个顺序**）

1. 改 `design-demos\*.html`；
2. `check` ⇒ 看到 DIFF，确认差异**就是**你要改的那一处（不是渲染抖动）；
3. 肉眼过一遍新图；
4. `update` 覆盖基线 ⇒ `MANIFEST.json` 里 sha256 变化**留在仓库里**，谁改的一目了然。

⇒ **基线图进了 git 就等于「定稿外观的契约」**。改它需要 commit 说明。

---

## 6. 机制④ · Flutter golden 测试（真界面，不上浏览器工具）

### 6.1 为什么不用浏览器

actlog 是 Flutter 桌面应用 ⇒ 浏览器渲染的是 `design-demos` 的 **HTML 原型**，
不是应用真界面。app 本身跑在 Windows 宿主上（WebView2 属 AFM，不是本项目）。
用浏览器测 app 界面 = **测了个别的东西**（假绿）。

### 6.2 前置

1. **字体装载**：golden 必须显式加载随包字体，否则渲染会回退系统字体、基线不可信。
   做法：`apps\desktop\test\flutter_test_config.dart` 里用 `FontLoader` 载入
   `assets/fonts/*.ttf`（4 族：Fraunces / Inter / JetBrains Mono / Noto Sans SC）。
2. **确定性**：`await tester.pumpAndSettle()` + 关闭动画/时钟依赖；
   涉及「今天」的 widget 必须**注入固定日期**（本仓已有 `todayProvider` 注入范式，参照既有测试）。
3. **像素容差**：Windows 上字体抗锯齿存在亚像素差异 ⇒ 用
   `matchesGoldenFile('goldens/x.png')` + `goldenFileComparator` 的容差，
   **建议阈值 0.5%–1%**，不要追求 0 差异。

### 6.3 首批目标（按价值排序）

| 序 | 目标 | 为什么 |
|---|---|---|
| 1 | `DayGrid`（日志主页面日网格） | 四态色（habit/backfill/done/plan）、来源底色（learning/recurring）都在这儿，一改就满屏变 |
| 2 | 习惯打卡条 `habit_checkin_strip` | 回填时段（15 分钟窗口）一眼可辨 |
| 3 | 右栏 `rail`（闭环环 / 八维 / 学习计划列表） | 密度与对齐易漂 |
| 4 | 学习页分节卡片 | 已学/未学两态 |

### 6.4 判据与门禁

- 基线目录：`apps\desktop\test\golden\**`（PNG 进 git）。
- 跑法：`flutter test --update-goldens`（更新）/ `flutter test`（校验）。
- 门禁接法：在 `reports\task51-gate.ps1` 的 desktop 阶段之后加一步「golden 比对」，
  **失败即门禁红**。注意门禁用例数是精确等值 ⇒ golden 用例计入 desktop 总数。
- ⚠️ **CI 机器与本机字体/渲染不同 ⇒ golden 只在同机比对**；跨机要么固定渲染环境，要么
  只跑逻辑断言。**不得**把「本机 golden 全绿」说成「所有机器全绿」。

---

## 7. 分阶段路线

| 阶段 | 内容 | 写集 | 门禁 / 验收 |
|---|---|---|---|
| **P0（本批）** | ③ Playwright 截图基线 + 本方案文档 | `tools\visual\**`、`design-demos\baseline\**`、`docs\**` | `check` 模式全 MATCH；基线图进 git |
| **P1** | ① 装 `uipro`（**须用户当轮授权**）→ 生成 `design-system\actlog\` → 人工合并出 `MERGE-NOTES.md` | `design-system\**`（worker） | 产物齐全 + 每条 token 有「采纳/驳回」记录 |
| **P2** | ① 的落地：生成脚本 `tools\visual\gen_theme_extension.py` ⇒ `app_theme_extension.dart` ⇒ 挂 `ThemeData.extensions` | `apps\desktop\lib\src\theme\**`（worker） | `flutter analyze` 逐字 `No issues found!`；desktop 全量零回退；G4 对比度门禁仍绿 |
| **P3** | ④ golden 基线（先 `flutter_test_config.dart` 装字体，再按 §6.3 顺序补 4 组） | `apps\desktop\test\golden\**`、`apps\desktop\test\flutter_test_config.dart`（worker） | `flutter test` 全绿且含 golden 校验 |
| **P4** | ② `impeccable init` → `PRODUCT.md`；`document` → `DESIGN.md`；`native audit` 规则落成 Dart 检查脚本 | 仓库根 `PRODUCT.md` / `DESIGN.md`、`tools\checks\**`（worker） | 审计脚本先过好/坏样本校准（能看见坏样本）才接门禁 |

**顺序纪律**：P2 必须晚于 P1（token 没定就落 ThemeExtension = 把通用值写进产品）。
P4 的 audit 门禁必须晚于 P0（没有基线就没有对照）。

---

## 8. 风险与禁止事项

| 风险 | 后果 | 禁止动作 |
|---|---|---|
| uipro 生成值覆盖墨径口径 | 产品视觉被通用模板冲掉 | **禁止**直接用生成 token 覆盖 `theme_tokens.dart`；必须走 MERGE-NOTES 逐条裁决 |
| 用 impeccable `detector` 判 Flutter | 「0 命中」假绿 | **禁止**在 actlog 上用 detector/live/hook（§4.2） |
| 用浏览器工具验 Flutter 界面 | 测的不是同一个东西 | **禁止**（§6.1） |
| golden 跨机比对 | 字体渲染差异 ⇒ 随机红 | 只在同机比对；跨机只跑逻辑断言 |
| 基线图被随手 `update` 覆盖 | 定稿外观被悄悄改掉 | `update` 必须在 commit 说明里交代；基线图进 git |
| 产出写到项目外 | 违反 R7 | `uipro init` 用**项目级**安装（落在仓内 `.minimax\skills\`），不用 `--global` |
| 改 `design-demos\TOKENS.md` §1–§7 | 冻结口径被破 | 只许改 §8 |

---

## 9. 附录

### 9.1 命令清单

```powershell
# ③ 基线（本批已落地）
python tools\visual\capture_design_baseline.py capture
python tools\visual\capture_design_baseline.py check

# ① 生成设计系统（P1，须用户当轮授权装 CLI）
npm i -g ui-ux-pro-max-cli
uipro init --ai minimax
python .minimax\skills\ui-ux-pro-max\scripts\search.py "desktop habit tracker productivity" --design-system --stack flutter --tokens dtcg --persist -p "ActLog"

# ④ golden（P3）
# 在 apps\desktop 下： flutter test --update-goldens  （更新基线）
#                    flutter test                   （校验基线）
```

### 9.2 产物清单

| 阶段 | 产物 |
|---|---|
| P0 | `tools\visual\capture_design_baseline.py`、`design-demos\baseline\*.png`、`design-demos\baseline\MANIFEST.json`、`docs\gui-design-optimization-plan-20261203.md` |
| P1 | `design-system\actlog\MASTER.md`、`tokens.json`、`preview.html`、`MERGE-NOTES.md` |
| P2 | `tools\visual\gen_theme_extension.py`、`apps\desktop\lib\src\theme\app_theme_extension.dart` |
| P3 | `apps\desktop\test\flutter_test_config.dart`、`apps\desktop\test\golden\**` |
| P4 | `PRODUCT.md`、`DESIGN.md`、`tools\checks\**` |

### 9.3 判据阈值

| 判据 | 期望 |
|---|---|
| `capture_design_baseline.py check` | 全部 `MATCH`，退出码 0；`DIFF` ⇒ 退出码 1 |
| golden 像素容差 | 建议 0.5%–1%（同机） |
| `flutter analyze`（P2 后） | 逐字 `No issues found!` |
| `impeccable native audit`（P4 后） | 先跑好/坏样本校准：坏样本**必须**被报出，方可接门禁 |

---

## 10. 诚实边界

- 本批**只落地了 P0**（Playwright 基线 + 本方案）。P1–P4 **未执行**。
- `uipro` **未在本机实测过**（CLI 未装；npm registry 上最新版 2.15.0 为只读查询所得）。
  它生成的 token 质量与 `--stack flutter` 的实际形态**属推断**，未验证。
- `impeccable` 的 `init/document/critique/native audit` 在本仓**未实跑**，能力边界来自
  上游 README 声明（见 `docs\gui-design-skills-comparison-20261203.md` §7 的同款免责声明）。
- golden 方案**未落地**：无一个 golden 用例，`flutter_test_config.dart` 字体装载写法未验证。
- 本方案**未改动任何产品代码**，`apps\` / `packages\` 零改动。
