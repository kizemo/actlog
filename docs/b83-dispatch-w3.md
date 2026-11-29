# B8-W3 派工书 · 今日页撤掉目标写入入口（右栏只读 + 右键菜单去目标组 + 日格去 goal drop）

> 生成：2026-11-25 · 控制器会话 `mvs_2fe482da85314d7584b1abcdfc0d19d3`
> 棒次：B8 第 3 棒（顺序锁 W1→W2→W3→W4，D-8-h，一棒一 commit，只 commit 不 push）
> 上游裁决：`docs\b8-scope-decision.md` §二·2 + 用户 2026-11-25 逐字「保留只读展示」
> ⇒ **U1 已裁决：今日页右栏「未完成周目标」卡保留，但退化为只读展示，不整卡移除**
> 权威级别：用户当轮决定 > 本派工书 > 计划正文 > handoff（`AGENTS.md` §6）

---

## §0 开工前必读（按顺序，不许跳）

1. `AGENTS.md` 的 §2（铁律 R1–R8）、§3（验证装置地图）、§5（本机工具坑速查）、§6（权威文档导航）、§7（状态快照）。全文 300 KB 以上，**按章节定位读**，不要通读。
2. 本派工书全文（含 §2 的盘上实测事实，**行号是本派工时刻的真值**）。
3. `docs\b8-scope-decision.md`（U1–U7 未决表）。注意：该文件 §五 里写的 R2 基线 `907` 是 **旧值，已废**，本棒基线真值见本派工书 §6（`920`）。
4. `docs\handoff-ledger-b8-w2.md`（上一棒台账，照它的体例写 W3 台账；同时它是 W2 已落地契约的清单）。
5. `docs\plan-goals-ui-batch8.md`（B8 计划正文）。
6. `docs\handoff-b7-live-acceptance.md` §七（被撤通道的原始 SQLite 落库证据）。**本棒不否定 B7 的交付**：B7 按现状收口是当时的事实；B8 是方向性改造，要把今日页的写入入口撤回目标系统自身。

---

## §1 任务目标

### 1.1 本棒做什么（三件事，缺一即不合格）

1. **今日页右栏 `WeekGoalRailPanel` 退化为只读视图**：保留三态（loading / error / empty）与目标列表，删除可点、可拖、可勾选的全部写入通道，以及随之成为死代码的四个符号。
2. **日计划格子右键菜单删除「目标组」**：`🚩 添加到计划` 这一组整体移除（含 `SlotMenuGoals` 类型），菜单其余条目（手填 / 待办 / 习惯 / 取消）**原样保留**。
3. **`day_grid.dart` 删除两处目标消费点**：右键菜单的 `case SlotMenuGoals():` 与拖放分流的 `case 'goal':`。删完后今日页不再有任何「把周目标写进当天计划」的入口。

同时完成：`goalsUpstreamAddMenu` 这一个 l10n 键的删除（净减 1 键，新增 0 键）与四个 `task72_*` 测试文件的改写。

### 1.2 本棒明确**不做**（越界即废，验收直接打回）

- **不动月页 / 周页的「添加到当前周期」链路**（U3 仍未裁决）：`apps\desktop\lib\src\widgets\goal_upstream_panel.dart` 一字不改，`goalDragPayloadFor` / `goalIdFromDragPayload` / `goalDragPayloadPrefix` 全部保留原样。
- **不动 `weekOpenGoalsProvider`**（`providers.dart:885`）：只读列表仍要靠它取数。
- **不动 `goal_store.dart`**：不新增、不修改、不删除任何写方法。
- **不动 `app.dart`**：`WeekGoalRailPanel` 仍挂在今日页右栏（`app.dart:428-431`），不摘卡。
- **不新建任何 l10n 键**（本棒 l10n 只减不增）。只读面板上不再需要「点击或拖拽」提示，也**不新增**「只读」之类的替代文案（最小 churn）。
- **不做 MINOR-2**（窄屏 `KeyBar` 缺 `Ctrl+7` 提示，`key_bar.dart:87`）：不在 B8 范围。
- **不改门禁脚本** `reports\task51-gate.ps1`：控制器已在本棒开工前补好模式（§6.3），worker 只读不写。
- **不删任何文件**（R4）。四个测试文件**改写**，不是删掉重来；不得出现空壳测试文件。
- **不 commit、不 push**：提交由控制器做。

---

## §2 盘上实测事实（可直接采信，行号为本派工时刻真值）

### 2.1 路径订正（推翻 `docs\b8-scope-decision.md` 的转述路径）

| 转述路径 | 盘上实况 | 真实路径 |
|---|---|---|
| `apps\desktop\lib\src\widgets\goals\week_goal_rail_panel.dart` | **MISSING**（`widgets\goals\` 下只有 W2 新建的 `goal_form_dialog.dart`） | `apps\desktop\lib\src\widgets\week_goal_rail_panel.dart` |

`docs\b8-scope-decision.md` §四 U1 / U2 两行引用的 `goals\week_goal_rail_panel.dart:47-83/194-196` 与 `slot_context_menu.dart:119-165` 里的 `slot-menu-goals` 158-164，行号基本准确，**只有目录多了一层 `goals\`**。以后遇到该目录下找不到文件，先按本表纠正。

### 2.2 三文件锚点（实测：行数 / 字节 / CR 全为 0）

| 文件 | 行数 | 字节 | CR | 本棒处置 |
|---|---|---|---|---|
| `apps\desktop\lib\src\widgets\week_goal_rail_panel.dart` | 342 | 12,939 | 0 | 只读化改造 + 删四个死符号 |
| `apps\desktop\lib\src\widgets\timeline\slot_context_menu.dart` | 256 | 7,821 | 0 | 删目标组 + 删 `SlotMenuGoals` |
| `apps\desktop\lib\src\widgets\timeline\day_grid.dart` | 1,605 | 66,194 | 0 | 删两个消费点 + 改注释 |

### 2.3 待撤点逐条（行号为派工时刻真值，改完行号会移位）

**A. `week_goal_rail_panel.dart`**

| 行 | 内容 | 处置 |
|---|---|---|
| 16-22 | `enum WeekGoalAddOutcome { ... }` | 整段删 |
| 26-45 | `addWeekGoalToPlan` 的文档注释 | 整段删 |
| 47-83 | `Future<WeekGoalAddOutcome> addWeekGoalToPlan(...)` | 整段删 |
| 90-104 | `int suggestedGoalStartMinute(List<PlanItemData> dayItems)` | 整段删 |
| 106-120 | `WeekGoalRailPanel` 类文档注释里描述「点击 / 拖拽 / 勾选」三条通道的段落 | **改写**为只读视图说明 |
| 133-137 | `Text(t.goalsUpstreamAddHint, key: ValueKey('week-goal-add-hint'))` + 其后的 `SizedBox(height: 6)` | 整段删（含 key） |
| 143-174 | `asyncGoals.when(loading: 'week-goal-loading' / error: 'week-goal-error' / 空态 'week-goal-empty')` | **原样保留** |
| 175-178 | 非空时逐条 `_tile` | 原样保留 |
| 184-224 | `_tile`：`Draggable<String>`(194-208) + `InkWell(key:'week-goal-${goal.id}', onTap:_addOne)`(209-222) | 去 `Draggable` 外层与 `onTap`，键迁到只读行容器 |
| 227-239 | `void _addOne(GoalRow goal)` | 整段删 |
| 244-276 起 | `WeekGoalPickDialog` + `_WeekGoalPickDialogState` | 整段删到文件末尾 |

**B. `slot_context_menu.dart`**

| 行 | 内容 | 处置 |
|---|---|---|
| 40-48 附近 | `class SlotMenuGoals { const SlotMenuGoals(); }`（含其文档注释 44-46） | 整段删 |
| 152-165 | `_GroupHeader(l10n.goalsUpstreamWeekTitle)` + `ValueKey('slot-menu-goals')` + `label: l10n.goalsUpstreamAddMenu` + `pop(const SlotMenuGoals())` | 整段删（含该组的 `_GroupHeader`） |
| 122 | `slot-menu-manual` 手填 | 保留 |
| 135 | `slot-menu-todo-${id}` 待办 | 保留 |
| 148 | `slot-menu-habit-${id}` 习惯 | 保留 |
| 171 | `slot-menu-cancel` 取消 | 保留 |

删完若 `l10n` 变量在本文件变成未使用，按 analyzer 结果收缩（很可能仍被其它条目文案使用，别想当然）。

**C. `day_grid.dart`**

| 行 | 内容 | 处置 |
|---|---|---|
| 1173-1196 | `case SlotMenuGoals():` 整块（含「勾选式多选」注释、`weekOpenGoalsProvider` 现取、`WeekGoalPickDialog.show`、`for` 循环 `addWeekGoalToPlan`） | 整段删 |
| 1282-1310 | `case 'goal':` 整块（`goalId` 解析、`_askDropRange`、`addWeekGoalToPlan`） | 整段删 |
| 337-346 | `GestureDetector(onSecondaryTapDown)` + `DragTarget<String>` 外壳 | **保留** |
| 341-342 | 注释「`plan:<id>` / `todo:<id>` / `habit:<id>` / `goal://<goalId>`（右栏未完成周目标）」 | **改写**：去掉 `goal://` 一项 |
| 343-344 | `onWillAcceptWithDetails: (d) => d.data.contains(':')` | **不改**（通用判据，其它三个前缀仍走这里） |

删完后 `_onDrop` 的前缀分流只剩 `plan:` / `todo:` / `habit:` 三支；`switch` 的默认分支与其它 case 不得改动。**`goal://` payload 从此不再被今日页消费**，这是预期行为（生产方 `goalDragPayloadFor` 仍保留给月页/周页用）。

### 2.4 死代码唯一性（已逐符号核实，可放心整段删）

| 符号 | 定义处 | 全部引用点 | 结论 |
|---|---|---|---|
| `addWeekGoalToPlan` | `week_goal_rail_panel.dart:47` | 同文件 `:232`、`day_grid.dart:1188`、`:1301` | 三处同批撤 ⇒ 可删 |
| `WeekGoalAddOutcome` | 同文件 `:16` | 同文件 `:65`、`:82` | 同批撤 ⇒ 可删 |
| `suggestedGoalStartMinute` | 同文件 `:90` | 同文件 `:231` | 同批撤 ⇒ 可删 |
| `WeekGoalPickDialog` / `_WeekGoalPickDialogState` | 同文件 `:248` / `:270` | 同文件 `:262`、`:267`、`day_grid.dart:1178` | 同批撤 ⇒ 可删 |
| `goalDragPayloadFor` | `goal_upstream_panel.dart:27` | `goal_upstream_panel.dart:149`（**月页/周页面板，保留**）、`week_goal_rail_panel.dart:195`（本棒删） | **保留**，不删该文件 |
| `weekOpenGoalsProvider` | `providers.dart:885` | 右栏只读列表、`day_grid.dart:1177/1288`（本棒删） | **保留** |

公开函数 analyzer 不报「未使用」，但留死代码不合规范 ⇒ **必须删干净**，删完在仓库内 grep 这四个名字，命中数必须为 0。

### 2.5 l10n 键处置（盘上逐行核实）

| 键 | 定义 | 现状 | 裁决 |
|---|---|---|---|
| `goalsUpstreamAddHint` | `parts\goals.dart` abstract `:55` / zh `:375`『点击或拖拽添加到当前周期』/ en `:681`『Click or drag to add to this period』 | 仍被 `goals_month_page.dart:242`、`goals_week_page.dart:125` 使用 | **保留键**；但删掉 `week_goal_rail_panel.dart:133-137` 那一个 `Text`（只读面板上这句话是错误信息） |
| `goalsUpstreamAddMenu` | `parts\goals.dart` abstract `:61` / zh `:381`『添加到计划』/ en `:687`『Add to plan』 | 唯一消费者 `slot_context_menu.dart:161` 被删 | **孤儿键 ⇒ 删除** |

**删 `goalsUpstreamAddMenu` 的连带清单（一处不漏，漏一处门禁就红）**

1. `apps\desktop\lib\src\l10n\parts\goals.dart`：abstract `:61`、zh `:381`、en `:687` 三行。
2. `apps\desktop\lib\src\l10n\l10n_keys.dart`：`:1622`（getter 登记）与 `:2017`（映射）。
3. `apps\desktop\test\l10n_harness.dart`：`:125`。
4. `apps\desktop\test\l10n_base_test.dart`（**硬计数闸门，五处必须同步**）：
   - `:27` 测试名『523 条 getter 全部登记在对照表里』→ 522
   - `:28` `expect(L10nKeys.byGetter.length, 523)` → 522
   - `:29` `expect(l10nAccessors.length, 523)` → 522
   - `:111` 测试名『全部键值不重复（523 + 4 + 53 = 580）』→ 522 + 4 + 53 = 579
   - `:117` `expect(all.length, 580)` → 579
   - **不动**：`:36` `byListGetter.length == 4`、`:45` `byMethod.length == 53`、`:600` `newReaders.length, 47`。
5. `apps\desktop\test\task72_w2_goal_upstream_panel_test.dart`：`:230` 那条 `expect(t.goalsUpstreamAddMenu, isNotEmpty)`（该文件其它 `goalsUpstreamAddHint` 断言全部保留，它测的是**保留**的 `goal_upstream_panel.dart`）。

### 2.6 测试面现状（命中数 / 例数）

| 文件 | 键命中 | `testWidgets` 例数 | 本棒处置 |
|---|---|---|---|
| `test\task72_w2_goal_upstream_panel_test.dart` | 3 | 9（含 5 个 `testWidgets`，测保留组件） | 只删 `:230` 一行断言 |
| `test\task72_w3_day_goal_menu_test.dart` | 8 | 4 | 改写为「移除守卫」 |
| `test\task72_w3_week_goal_rail_panel_test.dart` | 6 | 4 | 改写为「只读守卫」 |
| `test\task72_w4_week_goal_rail_states_test.dart` | 13 | 4 | 三态 3 例保留；`:183` 拖拽 payload 那例改写 |

例数口径以你实测的 `testWidgets` / `test` 计数为准；**如果与本表不符，以盘上为准并在台账里写明差异**。

---

## §3 写集授权（超出即 `OUT_OF_SET`，门禁直接红）

控制器按 R1 授权以下写集。**只许改这些文件，只许新建这些文件。**

### 3.1 允许修改（11 个）

产品（5）：

1. `apps/desktop/lib/src/widgets/week_goal_rail_panel.dart`
2. `apps/desktop/lib/src/widgets/timeline/slot_context_menu.dart`
3. `apps/desktop/lib/src/widgets/timeline/day_grid.dart`
4. `apps/desktop/lib/src/l10n/parts/goals.dart`
5. `apps/desktop/lib/src/l10n/l10n_keys.dart`

测试（6）：

6. `apps/desktop/test/l10n_base_test.dart`
7. `apps/desktop/test/l10n_harness.dart`
8. `apps/desktop/test/task72_w2_goal_upstream_panel_test.dart`
9. `apps/desktop/test/task72_w3_day_goal_menu_test.dart`
10. `apps/desktop/test/task72_w3_week_goal_rail_panel_test.dart`
11. `apps/desktop/test/task72_w4_week_goal_rail_states_test.dart`

### 3.2 允许新建

- `docs/handoff-ledger-b8-w3.md`（本棒台账，纯 LF、`CR=0`）
- `reports/task75-*.txt`（证据）与 `reports/task75-*.ps1`（辅助脚本，**必须纯 ASCII**）
- 若确需为只读守卫新建测试文件，命名必须是 `test/task75_*`，且必须在本台账里登记理由。**首选改写既有四个文件，不新建。**

### 3.3 禁止（越界即废）

- 上表以外的任何 `apps/**`、`packages/**` 文件（含 `goal_upstream_panel.dart`、`providers.dart`、`app.dart`、`goal_store.dart`、`goal_form_dialog.dart`）。
- 新建或删除任何 `.dart` 文件（测试改写，不删）。
- 改 `reports/task51-gate.ps1`、`AGENTS.md`、`.superpowers/**`、`docs/relay*`。
- `reports/**` 被 `.gitignore:46` 忽略，**任何情况下都不要 `git add reports/`**。

---

## §4 实现要求

### 4.1 右栏只读化（`week_goal_rail_panel.dart`）

1. **文件头注释同步改写**。现有注释还在描述「右栏面板点击 / 从面板拖进日格」这两条通道与幂等判据，删掉代码后这些注释就是错的，必须改成只读视图的说明（一句话讲清：数据来自 `weekOpenGoalsProvider`，本面板不提供任何写入入口）。
2. `build()`：
   - 删 hint `Text` 与其后的 `SizedBox(height: 6)`；
   - `asyncGoals.when(loading / error / data)` 的**三态与全部 ValueKey 原样保留**；
   - 非空时仍是逐条 `_tile`，空态仍是 `week-goal-empty`。
3. `_tile`：
   - 去掉 `Draggable<String>` 外层（含 `dragAnchorStrategy`、`feedback` 整套）；
   - 去掉 `InkWell` 的 `onTap`（`InkWell` 也可以整体换成 `Container`/`Padding`，二选一，以不引入 ripple/焦点副作用为准）；
   - **`ValueKey('week-goal-${goal.id}')` 必须仍然存在**，挂在只读行最外层容器上；
   - 保留 `Text(maxLines: 2, overflow: TextOverflow.ellipsis)` 与 `itemStyle`，视觉上不能变（只是不再可点、不可拖）。
4. 删四个死符号：`WeekGoalAddOutcome`、`addWeekGoalToPlan`、`suggestedGoalStartMinute`、`WeekGoalPickDialog` + `_WeekGoalPickDialogState`（连同其文档注释）。
5. **import 收缩**：`PlanItemData`、`GoalTargetType`、`timeline_store.dart`、`slot_state.dart`（`kGridStartHour` 只被 `suggestedGoalStartMinute` 用）、`goal_upstream_panel.dart`（`goalDragPayloadFor`）预期全部可去；保留 `goal_store.dart`（`GoalRow`）、`app_localizations.dart`、`providers.dart`、`app_tokens.dart`、`shell/key_bar.dart`。**以 `flutter analyze` 结果为准**，不得遗留 `unused_import`。

### 4.2 右键菜单去目标组（`slot_context_menu.dart`）

1. 删 `SlotMenuGoals` 类与其文档注释。
2. 删目标组整块（`_GroupHeader(l10n.goalsUpstreamWeekTitle)` + `ValueKey('slot-menu-goals')` + `label: l10n.goalsUpstreamAddMenu` + `pop(const SlotMenuGoals())`）。若该 `_GroupHeader` 只被这一组用过，它本身也随段删除；若别组在用就保留。
3. **其余条目一字不改**：手填（`slot-menu-manual`）、待办（`slot-menu-todo-${id}`）、习惯（`slot-menu-habit-${id}`）、取消（`slot-menu-cancel`）的文案、顺序、分隔线、ValueKey 全部保持。
4. 文件头/类注释里描述「目标组」的段落同步改写。注释里 `weekOpenGoalsProvider` 的说明若只服务目标组，一并处理。

### 4.3 `day_grid.dart` 去两个消费点

1. 删 `case SlotMenuGoals():` 整块（含其上一行注释）。
2. 删 `case 'goal':` 整块（含 `goalId` 前缀解析、`_askDropRange` 调用、`addWeekGoalToPlan` 调用）。
3. 保留 `onSecondaryTapDown` 与 `DragTarget<String>` 外壳；`onWillAcceptWithDetails` 的通用判据不改。
4. 改写 `:341-342` 的注释（去 `goal://`）。
5. import 收缩：`weekOpenGoalsProvider` / `WeekGoalPickDialog` / `addWeekGoalToPlan` / `GoalRow` 若仅这两处使用，一并删 import（以 analyze 为准）。
6. 删完后 `_onDrop` 的 `switch` 必须仍然合法（无缺失分支、无 unreachable 分支）。

### 4.4 l10n 删键

严格按 §2.5 的连带清单执行，**共 3 + 2 + 1 + 5 + 1 = 12 处改动**（`parts/goals.dart` 3、`l10n_keys.dart` 2、`l10n_harness.dart` 1、`l10n_base_test.dart` 5、`task72_w2_goal_upstream_panel_test.dart` 1）。改完仓库内 `goalsUpstreamAddMenu` 命中数必须为 **0**，`goalsUpstreamAddHint` 命中数必须仍 ≥ 4（定义 3 处 + 月页/周页各 1 + 测试若干）。

### 4.5 ValueKey / 符号契约（本棒结束后的验收口径）

**必须仍然存在**（今日页可用的证据）：

- `week-goal-loading`、`week-goal-error`、`week-goal-empty`、`week-goal-${goal.id}`
- `slot-menu-manual`、`slot-menu-todo-${id}`、`slot-menu-habit-${id}`、`slot-menu-cancel`
- `day-grid`、`DragTarget<String>` 外壳、`onSecondaryTapDown`

**必须消失**（0 命中，`lib` 与 `test` 都要查）：

- Key：`week-goal-add-hint`、`slot-menu-goals`
- 类型/函数：`SlotMenuGoals`、`addWeekGoalToPlan`、`WeekGoalAddOutcome`、`suggestedGoalStartMinute`、`WeekGoalPickDialog`
- l10n：`goalsUpstreamAddMenu`

---

## §5 TDD 协议（硬性，与 W1/W2 同标准）

1. **先测试后产品**：先把四个测试文件改成本棒期望的行为（红），再改产品代码（绿）。红灯原文落 `reports/task75-red.txt`，绿灯原文落 `reports/task75-green.txt`。
2. **红灯必须是判别性的**：每个红灯要能指出「哪条产品行为缺失/多余」。**不许靠删断言制造绿**——四文件改写后每个文件仍须有 ≥ 3 个 `testWidgets`（或等价 `test`），断言内容必须比原来更具体（例如「`Draggable` findsNothing」比「没有 `Draggable` 的 key」更强）。
3. 逐文件处置口径：
   - `task72_w2_goal_upstream_panel_test.dart`：**只删 `:230` 一行**。9 例保持，其余断言不动（该文件测的是保留组件）。
   - `task72_w3_day_goal_menu_test.dart`：4 例改写为**移除守卫**——右键菜单里 `slot-menu-goals` `findsNothing`、目标组标题 `goalsUpstreamWeekTitle` 不再作为菜单项出现、其余四项仍在且可点、`SlotMenuGoals` 已无法构造（该类型不存在 ⇒ 编译期即守卫，用注释写明）。
   - `task72_w3_week_goal_rail_panel_test.dart`：4 例改写为**只读守卫**——列表仍逐条渲染 `week-goal-${id}`、面板内 `Draggable` `findsNothing`、点击行**不弹对话框且不写库**（用 fake store/假 provider 断言调用数 0）、`week-goal-add-hint` `findsNothing`。
   - `task72_w4_week_goal_rail_states_test.dart`：三态 3 例**原样保留**（loading / error / empty 的键位与文案都不变）；`:183` 那例「拖拽 payload 与 `goalDragPayloadFor` 同源」改写为「面板内无 `Draggable`，`goalDragPayloadFor` 仍由 `goal_upstream_panel.dart` 提供」——即把断言对象从右栏面板换成保留的组件，或直接断言面板内无 `Draggable`。**该文件注释 `:11` 里描述第 4 条协议的文字同步改。**
4. **测试总数不得低于 920**（W2 后基线）。如果某个文件实在无法保住原例数，必须在台账里逐例说明「为什么这一例随功能一起消失」，并从其它文件补 **等量**的新守卫例。
5. `flutter test` 一律带 `--reporter compact`，末行 `+N` 就是本棒真值。

---

## §6 门禁与验收判据（R2，逐字判）

### 6.1 worker 必须跑到的三项

```powershell
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
$R = 'F:\soft\00selfmade\practilog'
$F = 'F:\soft\flutter\flutter\bin\flutter.bat'

# 1) desktop 逐字 analyze
& $F analyze

# 2) desktop 全量测试（记录末行 +N）
& $F test --reporter compact

# 3) core 三包测试数不得变（204 / 96 / 91）
& $F test --reporter compact   # 在各包目录下跑
```

1. `flutter analyze` 输出必须**逐字** `No issues found!`。
2. 全量测试落 `reports/task75-full.txt`，末行形如 `01:23 +920: All tests passed!`，把 `N` 抄进台账。
3. 三个 core 包测试数必须仍是 **204 / 96 / 91**（本棒不该碰它们，数变了就是越界）。

### 6.2 门禁由控制器复跑

`reports\task51-gate.ps1 -ExpectDesktopTests <你实测的 N>`（`AGENTS.md` §5 坑 86：必须显式给期望数）。你可以在自己本地先跑一遍确认 `OUT_OF_SET=0`，但**最终门禁数字以控制器复跑为准**，台账里两边的数字都要写清（哪个是你跑的、哪个是控制器跑的）。

### 6.3 门禁白名单已核实（worker 只需确认 `OUT_OF_SET=0`，不要自己改脚本）

| 路径 | 覆盖情况 |
|---|---|
| `apps/desktop/lib/src/widgets/timeline/day_grid.dart` | ✓ 显式在册（`$patterns` `:142`） |
| `apps/desktop/lib/src/widgets/timeline/*` | ✓ 通配（`:257`），`slot_context_menu.dart` 由此覆盖（PowerShell `-like` 下 `*` 可跨 `/`） |
| `apps/desktop/lib/src/widgets/week_goal_rail_panel.dart` | ✓ 显式在册（`:333`） |
| `apps/desktop/lib/src/l10n/l10n_keys.dart` | ✓ 两段都在册（`:199`、`:252`） |
| `apps/desktop/lib/src/l10n/parts/goal*` | ✓ 通配（`:320`） |
| `apps/desktop/test/l10n_base_test.dart` | ✓（`:211`、`:276`） |
| `apps/desktop/test/l10n_harness.dart` | ✓（`:212`、`:277`） |
| `apps/desktop/test/task72_*` | ✓ 通配（`:334`），四个测试文件都覆盖 |
| `docs/handoff-ledger-b8*` | ✓（`:344`） |
| `docs/b83-dispatch-*` | ✓ 控制器本棒开工前已补 |
| `docs/b8-scope-decision.md` | ✓ 控制器本棒开工前已补（如需订正 907→920 直接改，不必再问） |
| `reports/task75-*` | ✓ 控制器本棒开工前已补 |

### 6.4 收工自检清单（逐条打勾写进台账）

- [ ] `flutter analyze` 逐字 `No issues found!`
- [ ] 全量测试末行 `+N`，`N ≥ 920`，并且 `All tests passed!`
- [ ] core 三包 204 / 96 / 91 未变
- [ ] §4.5 的「必须消失」7 项在 `apps/desktop` 内 grep 命中 0
- [ ] §4.5 的「必须存在」键位在测试里逐个断言过
- [ ] 四个测试文件每个 ≥ 3 例，无空壳
- [ ] `goalsUpstreamAddMenu` 全仓 0 命中；`l10n_base_test.dart` 五处计数已改（522 / 522 / 522 / 579 / 579）
- [ ] `goal_upstream_panel.dart`、`providers.dart`、`app.dart`、`goal_store.dart` 一字未改（用 `git diff --stat` 自证）
- [ ] `docs/handoff-ledger-b8-w3.md` 已落盘，`CR=0`
- [ ] 没有 `git add` / `git commit` / `git push`

---

## §7 台账要求（`docs/handoff-ledger-b8-w3.md`）

照 `docs/handoff-ledger-b8-w2.md` 的体例，**纯 LF、`CR=0`**。必须自带完整全文（下一棒不用回翻本派工书），至少包含：

1. 背景与目标（一句话 + 用户裁决逐字「保留只读展示」+ 上游文档全路径）
2. 逐文件改动表（文件 / 行数变化 / 字节 / 关键 diff 说明）
3. 删除清单（类型、函数、l10n 键、ValueKey，逐项）
4. 测试处置逐文件说明（原例数 / 现例数 / 每例测什么）
5. 门禁与测试数字（worker 实测 N + 控制器复跑的门禁全字段）
6. 未决与风险（U3 未裁、`goalDragPayloadFor` 仍是生产方但今日页已不消费、月页/周页链路未动）
7. 回滚点（本棒 commit 之前的 HEAD）

---

## §8 禁区速查

1. **不要改**：`goal_upstream_panel.dart`、`providers.dart`、`app.dart`、`goal_store.dart`、`goal_form_dialog.dart`、`reports/task51-gate.ps1`、`AGENTS.md`。
2. **不要删文件**；不要 `git` 写操作（`add` / `commit` / `push` / `stash` / `restore` 全部禁止，只有只读 git 命令可用）。
3. **不要碰活库**：需要跑真库测试时，`$env:ACTLOG_DATA_DIR` 只能指向 `reports\task72-seeddb`（快照副本）。活库零写入。
4. **不要新建 l10n 键**，不要在只读面板上补「只读」文案。
5. **不要 `git add reports/`**（`.gitignore:46`）。
6. 新建的 `.ps1` **必须纯 ASCII**（门禁会扫 `reports/*.ps1`，非 ASCII 直接红）。
7. **单轮工具调用 ≤ 10 次**：中间产物写文件，对话里只留指针 + 结论。

---

## §9 本机坑（Windows / pwsh，项目里已踩过）

1. **坑 82**：新建文件必须 `git add`（但本棒你不做 git 写操作，忽略；仅提醒别指望自动暂存）。
2. **坑 106**：PowerShell 变量名**大小写不敏感**，`$N` 与 `$n` 是同一个；台账里写数字时别靠大小写区分。
3. **坑 107**：台账里的具体数字必须当场从盘上回读，不许从摘要或注释里抄。
4. `Set-Location` **不改 .NET 进程 CWD** ⇒ `[IO.File]::ReadAllText('相对路径')` 找不到文件，一律绝对路径。
5. `Select-String -Path '<dir>\**\*.dart'` **不递归**，用 `grep` 工具或 `Get-ChildItem -Recurse`。
6. 等待被重定向写入的日志：必须 `[IO.File]::Open($p,'Open','Read','ReadWrite')` 共享读；`Get-Item .Length` 会回报非单调值。
7. 命令正文里**不要出现删除类命令字面量**（本地安全网关按内容匹配整次拦截），描述动作用中文。
8. `git commit -F -` 不吃 stdin（坑 6）——本棒你不 commit，仅供参考。
9. 长文档落盘用写文件工具，不要用 shell 内联 here-string 拼中文（会被网关误判 + 编码坑）。
10. 读大文件按 `offset/limit` 分段，`AGENTS.md` 300 KB 不要一口读。

---

## §10 交付回报格式（回给控制器）

按下面顺序回报，**结论在前、证据在后**：

1. **一句话结论**：今日页三条写入通道是否已彻底撤除，测试总数 N。
2. **逐文件表**：文件 / 改动前字节 / 改动后字节 / 行数 / `CR`（新建文件也要）。
3. **删除清单自证**：§4.5「必须消失」7 项各自的 grep 输出行（贴 `命中=0` 的实际命令与结果）。
4. **测试证据**：`reports/task75-red.txt` 首行 `+a -b` 数目、`reports/task75-green.txt` 末行、`reports/task75-full.txt` 末行 `+N`。
5. **analyze 逐字输出**：`No issues found!`。
6. **未做 / 风险 / 需要控制器裁决的三条以内**。
7. **台账路径** + 行数 + 字节 + `CR`。

**不合格的回报**：只给「已完成」不给数字；数字与盘上不符；把门禁说成「应该能过」而不是实测；把 `reports/**` 写进 git。