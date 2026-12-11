# B80 派工书 · W3 · 日历页美化（Windows 11 新版日历风格）

> 唯一实现契约。本文件优先于计划正文（AGENTS.md §2 R8）。
> 真源规范：`F:\soft\00selfmade\fluxlog\AGENTS.md`。动手前至少读完 §2 铁律 R1–R9、§3 验证装置地图、§5 本机工具坑 164–190、§7.1 设计标准。
> 仓库根：`F:\soft\00selfmade\fluxlog`。一切产出落在该目录内。

## 0. 硬约束（不可协商）

1. **R1 写集纪律**：你只能改 §2 列出的文件。**不得**改 `packages\**`、`docs\**`、`reports\**`、`AGENTS.md`、待办/时间/复盘/同步相关文件（W2 的写集）。
2. **R3 分发禁令**：不得抬版本、出包、站内替换、打 tag、发 GitHub Release、发 APK、`git commit`、`git push`。
3. **R4 不删文件**：永久删除禁止。清理一律 `Rename-Item` 改名归档。
4. **R7 项目边界**：仓库根 = `F:\soft\00selfmade\fluxlog`（`00selfmade` 带 d）。一律绝对路径 + `git -C <repo>`，不要 `Set-Location`。**禁止读取 `maintenance\task-state\LATEST.md`**。
5. **R9**：对外可见文本一律英文（README / commit subject / Release 标题 / 文件名）；本仓库内部 docs 可中文。UI 文案走既有 l10n 体系，**严禁**在 widget 里写死中文字面量。
6. **门禁硬判据**：`apps\desktop` 的 `flutter analyze` 必须**逐字** `No issues found!`；你负责的测试必须全绿。**不得放宽判据**。
7. **本机工具坑**：
   - 跑任何联网 Flutter/Dart 命令前先清 5 个代理环境变量（`ALL_PROXY` / `http_proxy` / `https_proxy` / `HTTP_PROXY` / `HTTPS_PROXY` 指向未运行的 `127.0.0.1:49183` ⇒ errno 1225）；desktop 段加 `--no-pub`。
   - 跑 desktop 全量测试前把 `apps\desktop\build\test_cache\build` 用 **Rename-Item** 改名挪走（`Move-Item` 会被安全策略拦 ⇒ 坑 178）。
   - 不要裸跑 `git status`（0xE9 崩）：`& git --no-pager -C <repo> status --porcelain -uall`。
   - desktop 测试**不预载字体** ⇒ 断言结构与 token 值，不断字形/像素；断**字面量**（如 `'24'`），不要断 `find.text(t.xxx)`。

## 1. 背景与目标

B80 批次用户需求第 5 项：**美化日历页面，参考 Windows 11 新版日历风格，样式更简洁**。

落点（控制器已核实）：
- 页面 `apps\desktop\lib\src\pages\calendar_page.dart`（250 行）。
- **主战场** `apps\desktop\lib\src\widgets\calendar_month_view.dart`（281 行）：`GridView.count` 7 列，`mainAxisExtent: 52`（`:61`）；`_DayCell` `:171-222`；今天 2px 墨边 `:116` / `:208-219`；周末 `sunken` + `meta` `:119` / `:125-151`；`_fill()` 完成度洗底 `:125-140`。
- 网格数据真源 `packages\core_data\lib\src\calendar.dart:40-69` `buildMonthGrid()`（恒 42 格，字段 `inMonth` / `isWeekend` / `isToday`）。
- 每日摘要 `packages\core_data\lib\src\calendar_summary.dart:4-59` `CalendarDaySummary`（计数 + 单字符徽标 `badge` `:44-58`：`▸/○/✓/●`）。
- **无事件条目**：`apps\desktop\lib\src\providers.dart:222-236` `calendarMonthProvider` 已取到 `items` / `checkins` / `logs`，但 `:250-266` 聚合成计数即丢弃 ⇒ 要做事件条目需改 `providers.dart` + `CalendarDaySummary`（**本批不做**，见 §4.4）。
- **第二套网格并存**：`apps\desktop\lib\src\widgets\date_picker_sheet.dart:344-391` 自带 `_DayCell`（周末用 `accentInk` 标红，与月视图灰化不一致）⇒ **本批只改日历月视图，`date_picker_sheet` 不动**（不同组件、不同诉求；一致性差异登记在报告里，不在本批修）。
- 日历页**无「今天」按钮**（只有 `calendar_page.dart:98-110` 的 prev/next `_MonthButton` `:189-250`，字形是文本 `‹`/`›`）；l10n key `calendar-today` 已存在（`date_picker_sheet.dart:219` 在用）⇒ **复用它，不要新增 l10n key，不要改 `l10n\**`**。

## 2. 写集（只有这些）

| 文件 | 动作 |
|---|---|
| `apps\desktop\lib\src\widgets\calendar_month_view.dart` | 改（主战场） |
| `apps\desktop\lib\src\pages\calendar_page.dart` | 改（页头/今天按钮/翻页按钮） |
| `apps\desktop\lib\src\theme\app_tokens.dart` | 仅当必须加 token 档位时改（见 §4.3） |
| `apps\desktop\lib\src\theme\density_profile.dart` | 仅当必须加尺寸档位时改（见 §4.3） |
| `apps\desktop\test\calendar_month_view_test.dart` | 改/保留 |
| `apps\desktop\test\calendar_page_test.dart` | 改/保留 |
| `apps\desktop\test\task61_calendar_today_badge_test.dart` | 改（保住 4 档几何意图） |
| `apps\desktop\test\task61_l10n_calendar_test.dart` | 改（仅当 l10n key 归属/引用变化时） |

**不得**改：`packages\**`（尤其 `calendar.dart` / `calendar_summary.dart`）、`providers.dart`、其它 `apps\desktop\test\*.dart`、`l10n\**`、其它 `theme\*.dart`（`app_fonts` / `theme_tokens` / `app_theme` 除非 §4.3 明确许可）。

## 3. 设计硬约束（逐字，控制器已核实，别踩）

- 圆角只准 `AppTokens.radius = 4`（`theme\app_tokens.dart:19`）⇒ **禁胶囊化、禁大圆角卡**。
- 可交互边界必须 `hairStrong`（≥3:1 对比）；`hair` / `hairSoft` 只做装饰线。
- 正文 ≥14px、标签 ≥12px（`design-demos\DESIGN.md:90`）。
- **禁止在 widget 里写死像素**（`theme\density_profile.dart:4`）⇒ 加大日号必须先在 `DensityProfile` / `AppTokens` 加档位（见 §4.3）。
- TextTheme 只准 8 个 role（`design-demos\TOKENS.md` §2.3）。
- 禁 emoji 当功能图标（单色字符状态标记豁免）。
- 禁「圆角卡片 + 左彩色竖条」、禁紫渐变、禁 SVG 人物插画。
- 状态 = **形状 + 文字双通道**（不能只靠颜色）。
- **赭石 `accent` 只承载「缺口 / 警示」语义** ⇒ 「周末 / 节假日标红」**必须另立语义**；本批裁决：周末用中性灰（`meta` / 次级墨色），**不用** `accentInk` 标红，也**不新增**周末色 token。
- 改色必过 G4 对比度门禁 `tools\gates\g4_contrast.ps1`。
- `AGENTS.md:634` 的指针**已失效**：它写的「`TOKENS.md` §8「母题黑名单」L333」不对（§8 实为「迁移到 Flutter」）。四条禁令真身 = `design-demos\TOKENS.md` **§7 L308** + `design-demos\DESIGN.md` **§5 L88-96** ⇒ 按这两处读。
- **农历 / 节假日数据全仓 0 命中** ⇒ 本批**不做**农历/节日行（要做得先引入新数据源，属独立批次）。

## 4. 设计规格（Windows 11 新版日历观感 · 简洁）

### 4.1 整体观感
- **去厚重边框**：网格线尽量弱化（`hairSoft` 或留白分隔），不要每格一圈 1px 深色框；当前 `_DayCell` 若有边框要弱化。
- **留白优先**：日期数字与事件点之间留出呼吸空间；`mainAxisExtent: 52` 可按新排版调整（必须走密度档位，见 §4.3）。
- **无卡片堆叠**：不要把整个月包成一张大圆角卡 + 内部分割线堆叠。

### 4.2 月视图网格（`_DayCell`）
- **今天**：从「2px 墨边」改为更接近 Fluent 的**实心标记**（例如墨色实心小方块/圆角方块 + 反白日号，或墨色圆点 + 加粗日号）。**必须颜色 + 形状双通道**，不能只靠颜色。
- **非本月**：降低对比（次级墨色 / 降透明度），不要用删除线或灰底块。
- **周末**：中性灰处理（与工作日同底，靠日号墨色区分即可），**不标红**（§3）。
- **完成度洗底** `_fill()`（`:125-140`）：弱化为很淡的一层或改为「今日进度小圆点」，不要用大面积色块铺格。
- **每日标记**：现用单字符徽标 `▸/○/✓/●`（`calendar_summary.dart:44-58`）。可改成**小圆点/短横**等更简洁的形状，但**不得**改 `packages\core_data` 的 `badge` 字段值（那是 W1/W2 之外的数据层，且有 `packages\core_data\test\calendar_summary_test.dart` 断言）⇒ 只改**渲染层**。若现有测试断在屏幕上的字面量徽标字形，请改成断「标记存在 + 形状类型」，保住原意图（当天有标记），不要断具体字形。

### 4.3 尺寸与 token（**禁写死像素**）
- 日号放大、格高变化、行高、圆角、间距等**一律走 `AppTokens` / `DensityProfile` 既有档位**；确需新档位 ⇒ 在 `app_tokens.dart` / `density_profile.dart` 里按既有命名风格新增，并保持深浅主题一致。
- 新增 token 后**必须**跑 `tools\gates\g4_contrast.ps1`（G4）确认对比度通过，并在报告里贴结果。

### 4.4 明确不做
- 不做农历 / 节日行（无数据源）。
- 不做事件条目（需改 `providers.dart` + `CalendarDaySummary` + 数据层，超出本批写集）。
- 不改 `date_picker_sheet.dart` 的第二套网格（本批只改日历页）。
- 不新增 l10n key（复用既有 `calendar-today`）。

### 4.5 日历页头（`calendar_page.dart`）
- 加「今天」按钮（复用 l10n `calendar-today`，`date_picker_sheet.dart:219` 已在用同一 key）。
- 翻页按钮从文本 `‹`/`›` 换成图标（`Icons.chevron_left` / `Icons.chevron_right`）⇒ 符合「禁 emoji 当功能图标」且更简洁。
- 页头留白更松、月份标题层级更清楚（用既有 TextTheme role，不新增 role）。

## 5. 测试要求（保住原意图，不要把判据改成空断言）

- `apps\desktop\test\calendar_month_view_test.dart`（282 行，断 `day-<date>` 容器的 border token）⇒ 结构改了就改断言，但**必须仍能判别**「今天的格子与其它格子不同」「本月格与外月格不同」「周末格有区分」。
- `apps\desktop\test\task61_calendar_today_badge_test.dart`（405 行，420 / 600 / 800 / 1680 四档**几何不相交**断言）⇒ 今天标记改成实心块后**几何仍然不能与相邻格相交**。若原断言断的是「2px 墨边」这一实现细节，请改成断「今天标记占据的矩形与邻格矩形不相交」这一**意图**。
- `apps\desktop\test\calendar_page_test.dart`（174 行）、`apps\desktop\test\task61_l10n_calendar_test.dart`（285 行）⇒ 只在必要时最小改动。
- **判据要有鉴别力**：好样本/坏样本各跑一次 —— 例如去掉「今天」标记后相关测试**必须**变红（不然说明断言失效）。
- 断结构与 token 值，不断字形/像素（desktop 测试不预载字体）。

## 6. 验证装置（你必须自己跑，并贴真实输出）

```powershell
$ErrorActionPreference = 'Continue'
$B = 'F:\soft\00selfmade\fluxlog'
$env:http_proxy=$null; $env:https_proxy=$null; $env:ALL_PROXY=$null; $env:HTTP_PROXY=$null; $env:HTTPS_PROXY=$null
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
& 'F:\soft\flutter\flutter\bin\flutter.bat' analyze --no-pub   # 在 apps\desktop 下跑，期望逐字 No issues found!
& 'F:\soft\flutter\flutter\bin\flutter.bat' test --no-pub test\calendar_month_view_test.dart test\calendar_page_test.dart test\task61_calendar_today_badge_test.dart test\task61_l10n_calendar_test.dart
& "$B\tools\gates\g4_contrast.ps1"   # 若动了颜色/token
```
（`flutter` 路径以本机实际为准，报告里写明你用的路径。）
- **不需要**跑 desktop 全量测试（控制器收口时统一跑）；但你负责的测试必须绿。

## 7. 报告格式（贴进最终回答，别写文件）

1. 实际改动的文件清单（相对仓库根）+ 每个文件改了什么（类/方法级）。
2. `flutter analyze` 真实输出摘要（是否逐字 `No issues found!`）+ 你负责的测试文件的**真实结果**（用例数 / 失败数）。
3. 视觉改动的逐条对照（今天标记怎么表达 / 周末怎么处理 / 网格线 / 完成度洗底 / 页头）。
4. 新增 token 档位清单（若加了）+ **G4 对比度门禁的真实输出**。
5. 明确写出**未做 / 未验证**：农历节日行、事件条目、第二套网格（`date_picker_sheet`）、真机观感（**你没有跑起来的界面截图 ⇒ 观感需用户真机确认**）。
6. 自检：是否改过 §2 写集之外的文件？逐条回答（应为"否"；若为"是"必须给出路径和原因）。

## 8. 不要做的事

- 不要动 `packages\**`、`providers.dart`、`l10n\**`、待办/时间/复盘/同步文件。
- 不要新增 l10n key（复用 `calendar-today`）。
- 不要引入农历/节日数据源或新的第三方依赖。
- 不要 commit / push / 出包 / 抬版本。
- 不要读 `maintenance\task-state\LATEST.md`。
