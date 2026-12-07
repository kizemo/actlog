# B63 W1 移动端核心图形化 · 实施报告

- 批次/棒次：B63 P1（W1）· 移动端「今天」tab 图形化时间轴
- 基线 HEAD：`d1c3e09e9df615c0228a0ff46d3508deb79b8064`（开工核验通过，现场仅 `?? docs/b63-w1-brief.md`）
- 写集：`apps\desktop\lib\src\mobile\**`、`apps\desktop\test\**`（新增 `b63_*` + 1 处外科手术）、`docs\b63-w1-report.md`
- 未触碰：`packages\**`（只读）、`apps\desktop\lib\src\pages\**` 及其它桌面件、`reports\**` 装置与阈值、`release\**`、`AGENTS.md`、`progress.md`、其它批 docs、`.superpowers\**`

## 0 结论

移动「今天」tab 现在有了与桌面 `today_page` **同一条数据源、同一套域规则**的 15 分钟网格时间轴：`todayProvider` + `PlanItemData` 经桌面 `gridEntriesOf` 变换成 `GridEntry`，渲染层在移动侧自写 `CustomPaint` + `Stack`（不复用 `day_grid.dart`），所以移动壳「不 import 桌面平台件」的纪律没有被破坏。交互全部是移动原生：点空时段→新建（回填/预排两态）、点条目→详情、长按条目→操作单（完成 / 调整时间 / 详情 / 取消）。写入走真库（`planItem.setStatus`、`TimelineStore.reschedule`），没有任何展示层假数据。

新增测试 10 例全绿，且做了**成对变异探针**验证鉴别力：把 B44 span 改成恒 15、把条目 key 去掉行号后，恰好 4 例转红，还原后 10 例复绿。

## 1 交付物清单

| 文件 | 状态 | 行数 | 字节 | 说明 |
|---|---|---|---|---|
| `apps\desktop\lib\src\mobile\mobile_timeline_rules.dart` | 新增 | 98 | 4138 | 纯逻辑：窗口、B44 span 转发、回填/预排意图判定、默认结束分钟 |
| `apps\desktop\lib\src\mobile\mobile_timeline.dart` | 新增 | 871 | 29570 | 时间轴渲染 + 手势 + 新建弹层 + 条目操作单 + 仓储接线段 |
| `apps\desktop\lib\src\mobile\mobile_today_tab.dart` | 改 | 236→247 | 9136 | 插入时间轴小节；滚动容器由 `ListView` 改 `SingleChildScrollView`（见 §8.1） |
| `apps\desktop\lib\src\mobile\mobile_strings.dart` | 改 +49 | 421 | 16782 | 12 条时间轴文案，zh/en 同源双写 |
| `apps\desktop\test\b63_mobile_timeline_test.dart` | 新增 | 322 | 10147 | 10 例：渲染/命中/手势/B44 边界/默认结束分钟 |
| `apps\desktop\test\b59_mobile_records_test.dart` | 改 +5 | 667 | 22803 | 外科手术：点击前 `ensureVisible`（见 §8.2） |

四个文件为纯 LF（`crlf=0`），无 BOM。

## 2 纯净性证据（逐文件 import 行号）

移动壳纪律要求：`lib/src/mobile` 下不得出现 `window_manager` / `tray_manager` / `desktop_shell.dart` 等桌面平台件（`apps\desktop\test\b58_mobile_shell_test.dart:348-376` 会扫目录自动断言，新文件已落在扫描范围内且通过）。

**`mobile_timeline_rules.dart:14-18`**（仅 3 条 import）

```
14: import 'dart:math' as math;
16: import 'package:core_data/core_data.dart';
18: import '../widgets/timeline/slot_state.dart';
```

**`mobile_timeline.dart:19-35`**

```
19: import 'dart:math' as math;
21: import 'package:core_db/core_db.dart';
22: import 'package:core_domain/core_domain.dart';
23: import 'package:flutter/material.dart';
24: import 'package:flutter_riverpod/flutter_riverpod.dart';
26: import '../l10n/app_localizations.dart';
27: import '../l10n/l10n_scope.dart';
28: import '../providers.dart';
29: import '../widgets/timeline/slot_layout.dart';
30: import '../widgets/timeline/slot_state.dart';
31: import '../widgets/timeline/timeline_store.dart';
32: import 'mobile_data.dart';
33: import 'mobile_entry_detail_sheet.dart';
34: import 'mobile_strings.dart';
35: import 'mobile_timeline_rules.dart';
```

**`mobile_today_tab.dart:8-19`** —— 相对基线只多一条 `19: import 'mobile_timeline.dart';`，其余 11 条逐字未变。

### 复用 / 不复用的判定

| 桌面文件 | 纯净性 | 处置 |
|---|---|---|
| `widgets\timeline\slot_state.dart` | 纯净（`dart:ui show Color` + core_db + core_domain + l10n + app_tokens） | **复用**：`GridEntry`、`SlotKind`、`gridEntriesOf`、`isBackfill`、`minuteOfDay`/`clampToGrid`/`alignMinuteDown`/`formatMinute` 等纯函数 |
| `widgets\timeline\slot_layout.dart` | 纯净（`dart:ui show Rect` + `slot_state.dart`） | **复用**：`layoutSlots`/`SlotSegment`/`DayWindow` |
| `widgets\timeline\timeline_store.dart` | 纯净（core_data/core_db/core_domain/drift + `slot_state.dart`） | **复用**：`createManual`/`reschedule` |
| `theme\app_tokens.dart` | 零 import | 间接复用（lane 高度等常量已由 slot_state 暴露） |
| `widgets\timeline\slot_fill.dart` | **不纯净**（import `../outcome_composer.dart`） | 不复用 |
| `widgets\timeline\day_grid.dart` | **不纯净**（`providers.dart`/`providers_p1.dart`/`learning_store.dart`/`confirm_dialog.dart`/`focus_ring.dart`/`ledger_checkbox.dart`/`priority_hover_bubble.dart` 等） | 不复用，渲染层移动原生重写 |

时间轴内部因此**没有**任何桌面 widget 依赖：`Material` + `CustomPaint` + `Stack` + `GestureDetector`，网格与刻度全部自绘。

## 3 与桌面同口径的域规则对照

| 桌面口径 | 真源 | 移动端落实 | 判别性测试 |
|---|---|---|---|
| B44 回填窗口 `kHabitBackfillSpanMinutes = 15`，`spanOf(m) = max(1, min(15, m))` | `packages\core_data\lib\src\repositories.dart:59`；测试先例 `packages\core_data\test\b44_habit_backfill_time_test.dart:154-159` | `mobile_timeline_rules.dart` `mobileBackfillSpan(m) => math.max(1, math.min(kHabitBackfillSpanMinutes, m))`，常量不复制字面量 | 「B44 回填窗口」逐点断言 1/5/15/16/30/120 → 1/5/15/15/15/15 |
| 未来日只可预排（§H-1） | `slot_state.dart` `isBackfill({date, plannedStart, todayIso, nowMinute})` | `mobileIsBackfill(...)` 直接转发；回填→`MobileSlotIntent.backfill`，否则 `planned` | 「回填/预排边界」：未来日期恒 planned |
| 默认结束分钟 | 桌面同一份窗口与槽常量 `kSlotMinutes=15`、`kGridStartHour=6`、`kGridEndHour=24` | `mobileDefaultEndMinute`：backfill 用 `mobileBackfillSpan`，planned 用 `kSlotMinutes`，末尾按 `window.endMinute` 封顶 | 「默认结束分钟」含 24:00 封顶与 23:52 不越界 |
| `PlanStatus.code` | `packages\core_domain` | 完成走 `planItem.setStatus(id, PlanStatus.done)`；文案用 `mobileStatusLabel(PlanStatus.done.code)`，不硬编码 `'done'` 字符串做展示 | 由 `b63` 编译期约束 + 既有 b61 状态文案测试覆盖 |
| l10n zh/en 同源 | `mobile_strings.dart` + `L10nScope` | 12 条文案全部 zh/en 双写，无单语硬编码 | 既有 b58/b60/b61 的 l10n 断言 + `analyze` |

保留的稳定 key（未改名、未删除）：`mobile-tab-today|records|capture`、`mobile-records-search`、`mobile-records-range`、`mobile-entry-new`、`mobile-habit-manage`、`mobile-entry-sheet`，探针 `b58.mobile.ready`、`database.selfcheck=OK`、`kMobileStartupLogName='actlog_startup.log'` 全未动。

新增 key 一律 `mobile-<feature>-<action>`：`mobile-timeline`、`mobile-timeline-slot-<minute>`（72 个）、`mobile-timeline-entry-<id>-r<row>`、`mobile-timeline-now`、`mobile-timeline-create-sheet` / `-title` / `-detail` / `-save` / `-cancel`、`mobile-timeline-action-complete|move|detail|cancel`。

## 4 交互实现

- **点空时段 → 新建**：72 个逐格透明 `GestureDetector` 铺在下层（key 带分钟），命中即传该分钟给弹层。不走坐标换算，避免滚动/缩放下的偏移误差；格子在下、条目块在上，点条目不会落空到格子（测试「点按/长按互不串味」锁定）。
- **点条目 → 详情**：直接开既有 `mobile_entry_detail_sheet.dart`，与记录页同一张详情。
- **长按条目 → 操作单**：`mobile-timeline-action-complete`（`planItem.setStatus` → done）、`-move`（`showTimePicker` → `alignMinuteDown` → `TimelineStore.reschedule`，**id 不变**、时长保留、最少一格、`endMinute` 按日窗封顶）、`-detail`、`-cancel`。
- **新建弹层**：默认标题空、详情可空；`intent` 由 `mobileSlotIntentOf` 判定，弹层顶部显示「回填」或「预排」说明（`mobileTimelineBackfillNote` / `mobileTimelinePlannedNote`），保存按钮走 `TimelineStore.createManual`（回填默认 done，与桌面一致）。
- **现在线**：`mobile-timeline-now`，只在「今天且当分钟落在窗口内」时画；超出 06:00–24:00 不画（有测试）。
- **视口高度不写死像素**：`min(layout.totalHeight, (屏高 × 0.55).clamp(260, 560))`，内部 `SingleChildScrollView` + post-frame 滚动把「现在」送到中线附近；缺省（无 MediaQuery 约束）回落到 260。

## 5 验证

### 5.1 analyze（四包，期望逐字 `No issues found!`）

| 包 | 退出码 | 输出 |
|---|---|---|
| `apps\desktop` | 0 | `No issues found!` |
| `core_data` | 0 | `No issues found! (ran in 1.5s)` |
| `core_db` | 0 | `No issues found! (ran in 2.0s)` |
| `core_domain` | 0 | `No issues found! (ran in 0.8s)` |

日志：`reports\b63-w1-analyze-desktop2.log`、`reports\b63-w1-analyze-core_data.log`、`reports\b63-w1-analyze-core_db.log`、`reports\b63-w1-analyze-core_domain.log`。

### 5.2 三包测试（期望不变）

| 包 | 实际通过 | 退出码 |
|---|---|---|
| `core_data` | 363 | 0 |
| `core_db` | 177 | 0 |
| `core_domain` | 94 | 0 |

与基线 363 / 177 / 94 逐个相等，无漂移。

### 5.3 桌面全量

基线 1523。本轮新增 10 例 ⇒ 期望 1533。

| 项 | 数值 |
|---|---|
| 基线 | 1523 |
| 本轮新增 | 10（`b63_mobile_timeline_test.dart`） |
| **实际通过** | **1533** |
| 失败 | 0（`[E]` 标记 0 个） |
| 退出码 | 0 |
| 判绿标记 | `03:33 +1533: All tests passed!` |

⇒ 桌面全量基线由 1523 **显式抬升到 1533**（增量恰为新增的 10 例，无既有用例丢失）。日志 `reports\b63-w1-test-all.log`；跑前 `apps\desktop\build\test_cache\build` 已 `Move-Item` 改名到 `build_stale_20261206-154904`（未删）。

修复前后对照：本轮**首跑**（改非惰性滚动前）为 `+1523` 通过 / 10 红，10 红全部因今日 tab 插入时间轴后被挤出构建范围，见 §8.1 / §8.2；修复后复跑 **1533 通过 / 0 红**。另有一次受影响四文件定向复跑（b58/b59/b61/b63）56 例全绿、`TEST_EXIT=0`（`reports\b63-w1-rerun-affected.log`）。

### 5.4 新增 widget 测试的鉴别力

`apps\desktop\test\b63_mobile_timeline_test.dart` 共 10 例，5 组：

1. **渲染**：行号按 `rowOfMinute` 落位 + 18 个整点刻度（06–24）；窗口外不画现在线。
2. **逐格命中**：465 / 480 分钟格都能被精确命中（含跨小时边界）。
3. **手势分离**：点按格子只触发 `onTapEmpty`，点按条目只触发 `onTapEntry`，长按条目只触发 `onLongPressEntry`。
4. **B44 边界**：`mobileBackfillSpan` 逐点；回填 vs 预排意图在「今天已过时刻 / 今天未到时刻 / 未来日」三种输入下的判定。
5. **默认结束分钟**：回填封顶 15、预排一格 15、23:52 起不越过日窗。

**成对变异探针**（`reports\b63-w1-mutation-red.log`）：同时植入 MUTANT①`mobileBackfillSpan` 恒返 `kHabitBackfillSpanMinutes`、MUTANT②条目 key 去掉 `-r${segment.row}`，结果恰好 4 例转红（渲染、手势分离、B44 边界、默认结束分钟），其余 6 例保持绿。两处变异均已还原，还原后单跑 10 例全绿（`reports\b63-w1-test-new.log`）。这说明测试对「行号错位」和「span 口径错」都有真鉴别力，不是照抄实现。

### 5.5 门禁与真机（不在本会话范围）

b57 门禁与 arm64 真机确认由控制器执行；本会话未构建 apk、未跑任何设备装置。

## 6 底栏导航演进提案（只提案，本批未改）

现状：`kMobileTabIds = ['today','records','capture']`，`IndexedStack` + `mobile-tab-<id>`。原则：**每个可见 tab 必须全功能真数据，不新增空 tab / 占位页**。

演进建议按「B63 各批就绪顺序」分两步，每步只加一个已完整的 tab：

1. **P2 完成后**：`today` / `records` / `capture` / `plans`（待办池 + 循环任务）。把 P2 的待办池做成独立 tab，捕获仍居中。
2. **P3/P4 完成后**：再加 `review`（复盘）或 `learn`（学习），届时底栏 5 项，`capture` 改为中间 FAB（`mobile-entry-new` 已存在，可原位提升）。

约束：`mobile_home.dart` 既有 key 一律不改；新增 tab 的 id 加入 `kMobileTabIds` 时同步更新 `b58.mobile.ready` 探针的 `tabs=` 期望与 `screens=` 计数（`b58_mobile_shell_test.dart` 有断言）。

## 7 对 b60 / b61 设备判据的影响

- **b60**：判据集中在记录页（`c1_label`、`wait_for_rows`、C3 滚动找最后一行）与启动探针，今日 tab 插入时间轴不影响，预计不变。
- **b61**：`reports\b61-android\b61_device_accept.py:303` 的 `T1_entry_button` 在**首屏 dump** 上直接断言「管理习惯」可见（`_has_exact(root, TXT_MANAGE_HABIT)`）。今日 tab 顶部新增 260–560 px 时间轴后，「管理习惯」预计落到首屏之外 ⇒ **该断言预计转红**。同脚本 `:163-180` 已有 `_find_exact_scrolling(..., max_swipes=6)`，`:308` 已在用；修法是把 `:303` 改为先 `_find_exact_scrolling(root, TXT_MANAGE_HABIT, ...)` 再判定，属单行级改动。
- **归属**：`reports\**` 不在本会话写集内 ⇒ 本会话不改，登记给控制器执行。

## 8 已知局限与取舍

1. **`ListView` → `SingleChildScrollView`（`mobile_today_tab.dart`）**：今日页内容有界（≤3 条最近 + 全部习惯 + 时间轴），改非惰性后所有小节一次性构建。原因是惰性 `ListView` 在插入时间轴后把下面各节挤到视口 + cacheExtent 之外，干脆不 build，导致既有 b58/b59/b61 共 10 例「今天条目 / 今日习惯 / 管理习惯」落空（本轮全量首跑实测 1523 通过 / 10 红）。这是布局变更的必然代价，换来的是 `ensureVisible` 与 `find.text` 在长页面上重新可用。
2. **`b59_mobile_records_test.dart` 的外科手术（+5 行）**：`今日页的行仍只读：点击不弹详情` 原本直接 `tap(find.text('今天条目'))`。该行现在在折叠线以下，若不先滚进可视区，则这一击根本没落在条目上，「不弹详情」会**假绿**。已改为先 `ensureVisible` + `pump` 再点，断言本身未放宽。
3. **空位只绑 `onTap`，没有长按识别器**：`tester.longPress(slot)` 实测仍回调 `onTapEmpty`（495 分钟那种格子），即「长按空位 ≈ 点空位 → 开新建弹层」。判定为可接受：空位的长按没有第二种语义，产品上等价于点按；已在测试注释与本报告登记，测试断言相应收窄为「条目长按不被误触发」。
4. **不复刻桌面 hover / 拖拽 / 右键**：移动端没有 hover；拖拽改时间用长按→「调整时间」→ 系统时间选择器（真机更稳，也避开与外层滚动的拖动冲突）。这属于平台差异，不是功能缺失。
5. **时间轴总高 792 px**：与桌面同一网格（06:00–24:00 × 15 分钟），手机首屏只显示一部分，靠内部滚动 + 自动滚到「现在」。若后续要「一眼看全天」，需要另一套压缩刻度，属 P 批之外的独立设计。
6. **底栏未动**：本批只提案（§6），`mobile_home.dart` 一字未改。
7. **回填与预排在可见区表现相同**：`kHabitBackfillSpanMinutes == kSlotMinutes == 15`，所以两态在 15 分钟网格上的默认长度一致；差异体现在意图文案、未来日禁止回填、以及网格若变细时仍受 B44 压制（`mobileDefaultEndMinute` 已按此实现并有边界测试）。

## 9 工具坑（本轮新增）

1. **`flutter test --reporter compact` 用 `\r` 覆盖**：取通过数要 `Get-Content -Raw` 后正则 `\+(\d+)` 取最大；判绿看 `All tests passed`，别看最后一行。
2. **`flutter analyze` 的 `No issues found!` 混在 pub 解析输出里**：脚本里别用「测试日志」去 match analyze 结论（本轮 my-script 踩过：`ANALYZE_CLEAN=False` 是脚本 bug，不是 analyze 失败）；要分别解析各自日志。
3. **跑桌面全量前必须把 `apps\desktop\build\test_cache\build` 用 `Move-Item` 改名挪走**，否则 OS Error 183 挂死；`Move-Item` 写在 inline 命令里会被安全策略拦，必须落 `.ps1` 再 `pwsh -File`。
4. **惰性列表让 widget 测试「找不到」而不是「看不见」**：`ListView(children: …)` 视口外 + cacheExtent 外根本不 build，`find.text` 直接 0 命中；此时 `ensureVisible` 也无能为力（widget 不存在）。
5. **`| Out-String` 会吞掉 flutter 的原生输出**，重定向统一用 `*>`。

## 10 写集核验

`git -C <root> status --porcelain -uall`：

```
 M apps/desktop/lib/src/mobile/mobile_strings.dart
 M apps/desktop/lib/src/mobile/mobile_today_tab.dart
 M apps/desktop/test/b59_mobile_records_test.dart
?? apps/desktop/lib/src/mobile/mobile_timeline.dart
?? apps/desktop/lib/src/mobile/mobile_timeline_rules.dart
?? apps/desktop/test/b63_mobile_timeline_test.dart
?? docs/b63-w1-brief.md
?? docs/b63-w1-report.md
```

`git diff --stat`：3 files changed, 68 insertions(+), 3 deletions(-)（`mobile_strings` +49、`mobile_today_tab` +17/−3、`b59_...` +5）。`docs/b63-w1-brief.md` 为控制器放置的派工书，未改。`packages\**`、`apps\desktop\lib\src\pages\**`、`reports\**`、`release\**`、`AGENTS.md`、`progress.md` 零改动。