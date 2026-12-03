# B46 计划 · 用户六条反馈（2026-12-03）

> 状态：控制器已落盘裁决，待派 2 个 worker 实现（写集不重叠，可并行）。本文件是 B46 唯一实现契约（R8）。
> 上游：B45 已收口并推送（HEAD `71dac92`，AHEAD=0 / BEHIND=0），1.2.10 已装机。
> 门禁基线（R2 表）：desktop **1396** / core_data **340** / core_db **177** / core_domain **94**（2026-12-03 14:13:33 实测）。
> 根因全部由控制器坐实（源码行号 + 只读活库快照双证），见 §1。

## 0. 用户原话（当轮亲列，范围即这六条）

1. 在日志主页面，选中计划、回填、习惯、学习、循环任务等，使用键盘 delete 应该可以删除，当前不行；通过拖动到外部可以成功删除，这个是正确的。
2. 请去除日志页面，填入的习惯条中，习惯名称后面的黑色圆盘，保持简洁。
3. 适当缩窄软件左边栏；
4. 在屏幕分辨率较小的平板、电脑显示器，也要保持右侧边栏在右侧显示，不要排列在下面。左侧边栏可以调整到上部。
5. 在同一个结束时间段，不要出现相同的学习打卡，要进行合并；
6. 习惯打卡当前存在问题，在日志主页面，打卡的习惯结束时间要和点击打卡的时间一致，默认使用15分钟时间长度。当前默认会打卡到9:00。

## 1. 根因（已坐实，证据行号盘上核实）

### 1.1 第1条「Delete 键删除」——键绑在「焦点」上，不在「选中态」上

- Delete/Backspace 处理**已存在**：`day_grid.dart:2123-2154` `_onKey` 的 delete/backspace 分支 → `_confirmDelete(entry)`（`:2134-2137`）。
- 但它挂在**行级 Focus 节点**的 `onKeyEvent`（`day_grid.dart:935-944`，key `plan-row-focus-<id>`），入口有守卫 `if (FocusManager.instance.primaryFocus != node) return ignored`（`:2127-2129`）。
- 用户理解的「选中」是另一个状态变量 `_selectedPlanItemId`（`day_grid.dart:252`），单击写入（`_onTapEntry` `:1395-1401`）；单击**不夺焦**（行内 `InkWell(canRequestFocus: false)`，`:949-952`）⇒ 按键事件根本到不了 `_onKey`。
- 仓库自带测试把该事实钉死：`test\plan_row_shortcuts_test.dart:372-413` **A9「指针点击计划行不会把行级焦点放上去」**（B23 时代旧契约，本批推翻）。
- 拖出删除能用，是因为走 `Draggable.onDragEnd`（`:722-730`）→ `_deleteByDragOut`（`:1452-1473`），与键盘路径完全解耦。
- 五类条目（计划/回填/习惯/学习/循环任务）**都是 plan_item 行** → `slot_state.dart:418-470` `gridEntriesOf` → 同一个 `_segmentTile` → 同一个 `_liveBody` 的 Focus 与同一个 `_onKey` ⇒ 修好接线即五类统一生效，**不需要按 kind/origin 分支**。
- 删除通道统一复用 `PlanItemRepository.softDelete`（`packages\core_data\lib\src\repositories.dart:766-790`，写 `deleted_at` + `rev+1` + oplog `op=delete`，并联动软删 `recurring_occurrence` `:787`），UI 侧统一走 `_write(...)`（`day_grid.dart:1236-1251`）与 `_confirmDelete(entry)`（`:1419-1447`，**二次确认不可省**）。

### 1.2 第2条「习惯条黑色圆盘」= 尾部字形 `●`（U+25CF）

- 不是 ColoredBox/Container/Icon，而是 `RichText` 文本字形：`day_grid.dart:1043-1044`（`tailGlyph = entry.kind == SlotKind.habit ? glyphOfSlotKind(entry.kind) : null`）+ `:1095-1109`（实际绘制，color = `foregroundOfSlotKind` → `tokens.slotHabitInk` → 浅色档 `Color(0xFF322B23)`）。
- 习惯行专属：其余三态（计划/回填/完成）尾部为空；`slot_state.dart:282-293` `glyphOfSlotKind` 四态映射（habit `●` / backfill `▶` / done `✓` / plannedOpen `○`）。
- 拦路虎（必须同步改写的既有断言）：`test\task53_chip_glyph_test.dart:263-267`（`contains('●')`）、`test\timeline_day_grid_test.dart:556-562`（`glyph: '\u25CF'`）、`:696-697`（`expect(habitGlyph, '\u25CF')`）。
- 不得误伤：`loop_progress_ring.dart:88` 的 `●`（右栏循环任务进度环）、`ledger_checkbox.dart` 前置勾选框、`calendar_month_view_test.dart` 的日历徽标。

### 1.3 第3条「缩窄左边栏」——宽度是硬编码常量

- 真源：`nav_rail.dart:149` `NavRail.width = 214`（`static const double`），竖排容器生效处 `nav_rail.dart:221`；别名 `ledger_shell.dart:42` `LedgerShell.navWidth`（lib 内无人用，测试引用）。
- 无 theme token、无折叠态机制（`collapsed|railOnly|iconOnly` 在 lib 零命中）；`DensityProfile` 明写「栏宽不动」不可复用。
- 宽度下限推导（源码注释实测值）：中文标签最长 44.25px ⇒ 栏宽 ≥ 114 即够；200% 文字缩放下品牌块「知行日志」需 164px ⇒ 栏宽 ≥ 204 才保持一行（**196 会在 200% 缩放下让品牌块折行，属可接受退化，须回报**）。
- 必改测试：`test\shell_ledger_shell_test.dart:47,51`、`test\shell_nav_rail_test.dart:101`、`test\nav_rail_footnote_test.dart:135`；算式硬编码 `test\b30_week_table_no_word_break_test.dart:419`（`1280-504-…`，504=214+290）与 `:436`（期望 394）。
- ⚠️ 数值巧合雷：栏宽 194 ⇒ `_weekTableWidth(1280)=414`，撞 `b30:459`「场景宽度不得重复」⇒ **避开 194**。
- `design-demos\TOKENS.md:256` 的 `--nav-w` **不改**（AGENTS §4：TOKENS.md 只许改 §8）⇒ 偏差如实登记。

### 1.4 第4条「右栏不落底」——一个断点把「左栏折叠」和「右栏落底」绑死

- 布局宿主 `ledger_shell.dart`。宽屏 `_buildWide`（:165-215）= `Row[Expanded(LedgerPaper), ToolRail(290), (wide) ToolRail2(286)]` ⇒ 右栏本来就在右侧，无断点判断。
- 落底只发生在窄屏分支 `_buildNarrow`（:126-163）：`Column[ NavRail(horizontal:true)(:139), Expanded(LedgerPaper(Column[content(:150), ToolRail(stacked:true)(:151-155)])) ]`。
- 断点 `LedgerShell.narrowBreakpoint = 1280`（`ledger_shell.dart:51`），判定源 `MediaQuery.sizeOf(context).width`（:96-97）。
- 「左侧栏改到上部」**已有现成机制**：`NavRail.horizontal`（`nav_rail.dart:161` + `ledger_shell.dart:139`），<1280 已在用 ⇒ 本条不新造机制。
- 右栏硬底线：`ToolRail.railWidth = 290`（`tool_rail.dart:46`）固定宽、无压缩机制；原生窗口最小 960×640（`desktop_shell.dart:207`）。
- 必改测试：`test\shell_ledger_shell_test.dart:103-126`（1200 宽断言「右轨落到账页下方」）与 `:128`（断点边界断言）、`test\b30_week_table_no_word_break_test.dart:441`（1279 场景期望 917）。

### 1.5 第5条「学习打卡合并」——写库层无任何按时间合并机制

- 写库：`repositories.dart:510-566` `createLearningBackfill`，`origin_ref = 'learning:<materialId>:<sectionId>'`（:535），幂等守卫只查**同一 (date, originRef)**（:536-544，命中即 `return null` 跳过）⇒ 不同分节必然各写一行。
- 渲染层 1 库行 = 1 芯片（`slot_state.dart:418-470`，无时段行丢弃 :426-430，学习行跳过 backfill 判定 :441），**无任何按结束时段分组/去重**；排版层 `slot_layout.dart` 只按时间重叠分车道 ⇒ 重叠的两条学习行显示为同段两条芯片（用户所见）。
- 运行时铁证（活库只读快照 2026-12-03）：`learning:lmat-seed-actlog-guide:lsec-seed-actlog-1` = 784–795（13:04–13:15）、`…lsec-seed-actlog-2` = 791–792（13:11–13:12）⇒ 不同 originRef、**时段重叠**、结束差 3 分钟。
- 既有去重先例全部在**写库层按语义键幂等**（习惯回填 `_hasHabitPlanItem` :1451-1463；循环任务 `recurring_occurrence` UNIQUE(task_id,date)；学习回填 (date, originRef)）⇒ **无一条按结束时刻合并**，本条属新语义，需显式裁决合并键。

### 1.6 第6条「习惯打卡时段」——已有行分支只改状态、绝不改时段

- 活的打卡入口：右轨「习惯速览」`today_page.dart:940-1033`，`:1017` 调 `incrementCheckinAndBackfill`；`Ctrl+D` 同路径（`:1478-1530`）。`habit_checkin_strip.dart` / `habit_section.dart` 在 `apps\desktop\lib` 内**无挂载点**（死代码，`test\ledger_dock_test.dart:133/169/174/190/215/252` 断言 `find.byType(HabitCheckinStrip) → findsNothing`）⇒ **不得复活这两个 widget**。
- B44 规则已落在**共享仓储层**（两页同一路径，无「管理页修了日志页没修」的分支）：`repositories.dart:56` `kHabitBackfillSpanMinutes = 15`；`:58-62` `_minuteOfDayNow`（本地时）；`:2064-2089` `incrementCheckinAndBackfill(..., int? checkinMinute)`，`:2070-2071` `resolvedMinute`；`:1986-1988` 新建行 `backfillEnd = checkinMinute`、`backfillStart = backfillEnd - 15`。
- **根因**：`_backfillHabitPlanItem` 的「当日已有行」分支（`repositories.dart:1991-2013`）只 UPDATE `status` / `result_note` / `done_at`，**完全不碰 `planned_start` / `planned_end`** ⇒ 原时段 09:00–09:30 保持不变。
- 540/570 的两个来源：① `repositories.dart:1291/1294` `autoPlanStartMinute = 540` / `autoPlanEndMinute = 570`（`materializeUpcoming` 默认窗口 → `createHabitRef` :396-438）⇒ **间隔型习惯**（`isIntervalSchedule` :1343-1355，仅「每隔 N 天/周」为真）在当日必有 09:00–09:30 自动行，打卡必命中「已有行」分支；② B43 时代存量脏行（回填就写 540/570）。
- 运行时铁证：活库 2026-12-03 两条 `source_type='habit'` 回填行 = 540–570，`habit_checkin.created_at` = 11:01:23 / 11:01:38（本地，minute 661），与 plan_item `created_at` 毫秒级相同 ⇒ 就是那次打卡回填出来的，即用户所说「打卡到 9:00」。
- 桌面端唯一的 9:00 字面量 `today_page.dart:606`（`initial = _startMinute ?? 9*60`）是「手写一条」面板 `showTimePicker` 的**初值**，产出 `source_type='manual'` 手工行，**不写 habit_checkin** ⇒ 与本条无关，不动。

## 2. 裁决（控制器定，worker 照办；偏离须回报理由）

### D-46-a 左边栏缩窄 214 → 196

- 改 `nav_rail.dart:149` 一个常量；`ledger_shell.dart:42` 别名**自动跟随，不改值**（仅注释可同步）。
- 只改宽度常量，**不动**内边距/图标/间距常量（`nav_rail.dart:14/20/26`）。
- `design-demos\TOKENS.md` **不改**（AGENTS §4 只许改 §8）⇒ 偏差登记进计划与 handoff。
- 配套更新 4 处硬编码 214 + 2 处算式；`b30:459` 唯一性断言必须仍成立。

### D-46-b 右栏恒定在右侧（新增独立断点 960）

- 新增 `LedgerShell.railSideBreakpoint = 960`（= 原生窗口最小宽 `desktop_shell.dart:207` ⇒ 真机上永不错位）。
- 窄屏分支（`ledger_shell.dart:141-159`）改为：**视口 ≥ 960 ⇒ `Row[Expanded(LedgerPaper(content)), ToolRail(width: railWidth)]`，右栏保持右侧**；< 960（仅测试视口可达）维持落底。
- 左栏保持 `horizontal: true`（顶部横排）不变；不动 `ToolRail.railWidth=290`、不动宽屏分支、不动 `goals_week_page.dart:122-134` 的独立堆叠分支（另一处 UI，非本条诉求范围，风险登记）。

### D-46-c Delete 键删除（选中态驱动 + 点击夺焦）

- **主路径（选中态驱动）**：在 DayGrid 内加 `Shortcuts`/`CallbackShortcuts`（Delete + Backspace）→ 删除**当前选中条目**（`_selectedPlanItemId` 对应的 entry；无选中则不响应）。放在 DayGrid 内而非页面级 ⇒ 右栏/输入框不受影响；TextField 更靠近焦点，会先消费 Delete。
- **辅路径（点击夺焦）**：`_onTapEntry` 在写入 `_selectedPlanItemId` 后 `_nodeFor(entry.id).requestFocus()` ⇒ 已有的行级 `_onKey` Delete 分支（`:2134-2137`）也生效，且 Space/Enter 语义与焦点一致。
- **删除通道唯一**：两条路径都调 `_confirmDelete(entry)`（`:1419`）→ 二次确认 → `_write(() => repos.planItem.softDelete(entry.id))` ⇒ 与拖出删除**同一软删语义**；**不得**新建第二条 repository 调用。
- **保留** `_onKey` 的 `primaryFocus != node` 守卫（`:2127-2129`），让复选框优先。
- **推翻旧契约**：`test\plan_row_shortcuts_test.dart:372-413` 的 **A9** 必须按新契约改写（点击 ⇒ 行获得焦点 ⇒ Delete 触发删除），并补新判别性用例。
- 副作用登记：点击后行级焦点环亮起；焦点在行上时 Space 切勾选、Enter 开详情（既有 A3/A4 语义）。

### D-46-d 去除习惯条尾部黑色圆盘

- 在 `day_grid.dart:1043-1044` 让 habit 的 `tailGlyph` 恒为 null（或删 `:1095-1109` 渲染块）⇒ 习惯行不再有尾部 `●`。
- **`slot_state.dart` 的 `glyphOfSlotKind` 不动**（纯函数被 `test\timeline_slot_state_test.dart:257-265` 钉死，且 `stateLabelOfSlotKind` 是另一套文案口径）⇒ 只在渲染层去。
- 同步改写 3 处既有断言：`test\task53_chip_glyph_test.dart:263-267`、`test\timeline_day_grid_test.dart:556-562`、`:696-697`（由「必须保留 ●」翻为「习惯行不得有尾部字形」）。
- 语义登记：习惯行此后**只剩底色**可区分（用户明确要求去掉，保留）。

### D-46-e 学习打卡合并（写库层，重叠即合并）

- 在 `PlanItemRepository.createLearningBackfill`（`repositories.dart:510-566`）内实现合并，**渲染层（`slot_state.dart` / `slot_layout.dart` / `day_grid.dart`）一行不改**。
- 合并键：**(date, materialId) 且既有学习行时段与新时段重叠** ⇒ 视为同一次学习。
  - 「重叠」定义：既有 `[oldStart, oldEnd]` 与新 `[start, end]` 有交集（`oldStart <= end && start <= oldEnd`）。
  - 不含 sectionId：不同分节但时间重叠 ⇒ 同一次学习。
  - 不设任意容差常量（活库样本结束差 3 分钟但区间重叠 ⇒ 重叠判据天然覆盖）。
- 合并动作：**扩窗不缩窗**（`planned_start = min(oldStart, start)`，`planned_end = max(oldEnd, end)`）＋ `status='done'` ＋ `result_note` 追加被并入的 sectionId（保留溯源）＋ 走 oplog（`_oplog.writeWithOplog`，`rev+1`）；**不新建行**，返回被扩的那一行。
- **顺序**：先跑既有幂等守卫（同 `(date, originRef)` ⇒ `return null` 不动既有行，`b44_learning_backfill_test.dart:98` 仍绿）⇒ 再做重叠合并。
- 既有护栏不得破：`b44_learning_backfill_test.dart:131`「换节/换天各算一条」（用 540–570 与 600–630，不重叠 ⇒ 仍两条）、`:161` 零长度顺延、`:179` 参数校验；B45 的 `b45_learning_backfill_minutes_test.dart` 四条下限用例。

### D-46-f 习惯打卡时段（结束 = 打卡时刻，15 分钟）

- 在 `_backfillHabitPlanItem` 的**已有行分支**（`repositories.dart:1991-2013`）内，把该行时段**重锚**为 `[resolvedMinute - 15, resolvedMinute]`（与新建行口径完全一致，`resolvedMinute` 已由 `incrementCheckinAndBackfill` 算好，`:2070-2071`）。
- **语义**：用户当轮原话「打卡的习惯结束时间要和点击打卡的时间一致，默认使用15分钟时间长度」= **无条件重锚**；用户排过的时段同样被重锚（这是本条明确要的行为变更）。
- 冲突处理：`test\packages\core_data\test\b44_habit_backfill_time_test.dart:96` 与 `b43_habit_backfill_test.dart:116` 钉的是旧契约「已有行时段不被覆盖」⇒ **按新契约改写这两条用例**（由「保留时段」翻为「重锚到打卡时刻」），并在用例注释里写明契约变更来源（用户 2026-12-03 原话）。
- 撤销（`decrementCheckinAndBackfill` :2097-2103）**不回退时段**（维持现状，登记）。
- 不动：`autoPlanStartMinute/autoPlanEndMinute`（:1291/1294）—— 未来 14 天的自动排期行仍显示 09:00–09:30（那是「计划」，不是「打卡」）；改它会让习惯从网格消失（`slot_state.dart:426-430` 丢弃无时段行）。
- 不动：`today_page.dart:606` 的 9:00（手写计划行初值，与习惯打卡无关）。
- 存量脏行（活库里已存在的 540–570 习惯行）：**本批不做数据订正**（写活库 = 写操作，另行授权）；新代码只保证今后打卡重锚。

### D-46-g 版本对齐（顺带闭合 B44/B45 遗留偏离）

- `apps\desktop\pubspec.yaml` 与 `apps\desktop\lib\src\app_version.dart`（`kAppVersion`）从现值 **1.2.8** 抬到 **1.2.11**，与本轮出包版本一致（B44/B45 出包只传 `make_installer -Version`，源码版本没抬，安装包 1.2.10 vs 内部 1.2.8）。
- 同步 `apps\desktop\test\task46_font_version_test.dart` 里的版本字面量（worker 自行读盘上实际值逐处改，等长替换优先）。

## 3. 写集（2 个 worker，写集不重叠，可并行）

| Worker | 文件 | 改动 |
|---|---|---|
| **W1**（apps/desktop） | `apps\desktop\lib\src\widgets\timeline\day_grid.dart` | D-46-c / D-46-d |
| **W1** | `apps\desktop\lib\src\widgets\shell\nav_rail.dart` | D-46-a |
| **W1** | `apps\desktop\lib\src\widgets\shell\ledger_shell.dart` | D-46-b |
| **W1** | `apps\desktop\pubspec.yaml` + `lib\src\app_version.dart` | D-46-g |
| **W1** | `apps\desktop\test\**`（含改写 `plan_row_shortcuts_test.dart` / `task53_chip_glyph_test.dart` / `timeline_day_grid_test.dart` / `shell_ledger_shell_test.dart` / `shell_nav_rail_test.dart` / `nav_rail_footnote_test.dart` / `b30_week_table_no_word_break_test.dart` / `task46_font_version_test.dart`） | 配套测试与新用例 |
| **W2**（packages/core_data） | `packages\core_data\lib\src\repositories.dart` | D-46-e / D-46-f |
| **W2** | `packages\core_data\test\**`（含改写 `b44_habit_backfill_time_test.dart` / `b43_habit_backfill_test.dart`） | 配套测试与新用例 |

写集外一律不动。`packages\core_data\lib\src\repositories.dart` 由 **W2 独占**（D-46-e 与 D-46-f 同文件）；`apps\desktop\**` 由 **W1 独占**。

## 4. 验收判据（硬数字，R2/R5）

1. `flutter analyze`（apps\desktop）逐字 `No issues found!`；packages 按 AGENTS §3 装置跑。
2. 四套测试全绿，**精确等值**：基线 desktop **1396** / core_data **340** / core_db **177** / core_domain **94** + 本轮增量；worker 回报每套实测末尾 `+(\d+)` 数。
3. 新增判别性测试（好/坏样本各一；**先写测试跑红再实现跑绿**，证明判据有牙）：
   - W1：① 单击行（**不手工夺焦**）→ 按 Delete ⇒ 弹二次确认 ⇒ 确认 ⇒ 软删（行消失 + `deleted_at` 非空）；② 取消 ⇒ 不写库；③ 点网格空白清选中 ⇒ 按 Delete ⇒ 无弹窗无写入（负控）；④ 五类中至少「习惯行」「学习行」各一条证明统一生效；⑤ 习惯行无尾部字形（负控：回填/计划/完成行字形保持原样）；⑥ 窄屏（视口 ≥ 960）右栏 `ToolRail` 在账页**右侧**、左侧导航在**顶部**；⑦ 视口 < 960 时维持落底（负控）；⑧ `NavRail.width == 196` 且 `b30` 宽度链期望值已同步、唯一性断言仍成立。
   - W2：① 同一材料同日、时段重叠 ⇒ 只 1 行且时段为并集、`result_note` 含两节 sectionId、oplog 有更新；② 时段不重叠 ⇒ 仍是 2 行；③ 同 (date, originRef) 重复 ⇒ 不写第二条也不改既有行；④ 习惯打卡命中已有行 ⇒ 该行 `planned_end` == 打卡分钟、`planned_start` == 结束 − 15；⑤ 新建行口径不变；⑥ 撤销打卡不回退时段。
4. 跑 desktop 全量测试前先挪 `apps\desktop\build\test_cache\build`（Move-Item 改名，不删，否则 OS Error 183）。
5. 镜像进程内设置：`$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'`。

## 5. worker 禁令（两个 worker 通用）

- 禁一切 git 写操作（add/commit/push/tag/checkout/rm）；只读 git 允许。
- 不碰 `release\`、不出包、不装机、不抓屏（控制器后续阶段做）。
- 不删文件（R4，改名归档）；不写项目目录外（R7）；不读跨项目交接卡 `E:/Users/Duanyi/.minimax/.minimax/maintenance/task-state/LATEST.md`。
- 不改 `docs\**`（计划/台账/handoff 属控制器写集）；不改 `design-demos\TOKENS.md`。
- 新建 `.ps1` 纯 ASCII/CRLF/无 BOM；优先复用既有装置。
- 复选框只控制器打（R6）；worker 不改本计划的勾选状态。
- 不得**复活** `habit_checkin_strip.dart` / `habit_section.dart`（未挂载死代码，`ledger_dock_test.dart` 断言其零挂载）。
- 不得改 `packages\core_db` / `packages\core_domain`（schema FROZEN，本批不需要）。

## 6. 控制器后续（非 worker 职责，按序）

1. 复核两个 worker 回报 → 跑门禁 `reports\task51-gate.ps1 -ExpectDesktopTests <当轮数>`（真值 `reports\task51-gate\summary.txt`；新测试文件按需 `reports\b44-register-gate-patterns.ps1` 登记）。
2. 出包 `reports\b44-build.ps1 -Version 1.2.11`（出包后先把 `release\` 顶层旧 exe **改名**归档到 `reports\_release_archive_b46\`，保证 `release\` 顶层 exe 恒 1）→ 装机 `reports\b43-closeout\b43-install.ps1`（先哈希 userdata 再杀进程；装机前重哈希活库）。
3. 打包态取证（`reports\b43-closeout\b43-capture4.ps1 -Mode steps`，先过 `reports\task29-desktop-check.ps1` 确认 Default 桌面）：① Delete 键删除生效 ② 习惯行无黑圆 ③ 右栏在右侧 ④ 习惯打卡时段 = 打卡时刻。取不到如实登记未做。
4. 台账 `docs\relay\relay-ledger.ps1` notes_append（DryRun→CAS commit）→ AGENTS §7 回填 → `docs\handoff-b46-*.md` 落盘（自带完整全文）→ 回答正文给一句话接力 prompt → commit+push（英文 subject，R9；严禁 `git add -A`，未跟踪中文参考文档保持未跟踪）。
5. 发布类动作（git tag / 站内替换 / GitHub Release）须用户当轮明确授权，不自动做。

## 7. 执行记录（控制器回填）

- [x] 根因全部坐实（6 条）
- [x] W1 回报收讫（apps/desktop 用例数 / analyze）
- [x] W2 回报收讫（core_data 用例数 / analyze）
- [x] 门禁 PASS（精确等值）
- [x] 1.2.11 出包 + 装机 PASS（release\ 顶层 exe 恒 1）
- [x] 打包态取证（或如实登记未做）
- [ ] 台账 + AGENTS §7 + handoff-b46 + commit+push
