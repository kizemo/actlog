# B23 · 项目页排版重构 + 甘特/计划块可拖拽改期（派工书 = 唯一实现契约）

> 本文件是**唯一实现契约**（`AGENTS.md` R8：派工书优先于计划正文）。worker 不得自行扩大范围、
> 不得另做设计决策。凡本文件未裁决的细节，一律沿用既有实现习惯，并在报告里回报。
> 只读参照：`AGENTS.md` §2 铁律 R1–R8、§5 工具坑；`docs\handoff-ledger-b9-w4.md` §11.34（B22 收口）。

## 1. 用户指令原文（2026-11-28，验收反馈轮）

1. 新建项目填写框和按钮，放在页面最底部；不同项目之间，要有区隔；
2. 在项目内的任务列表中，把任务标题和任务起止时间放在同一行，不同任务的起止时间要对齐；
3. 去除项目的「排进今天」按钮。项目中的任务，在未完成前，要自动填入主页面右边栏对应日期的待办列表中；
4. 新添加任务，任务标题和起止日期选择框放在同一行，填写框高度要保持一致，都设置为垂直居中对齐。
   去除添加任务的「添加任务」链接按钮，在标题和起止时间填写好后，自动添加成功；
5. 在项目甘特图中，可以点选选中任务，同时高亮显示下面任务列表中对应的任务，在甘特图中，
   可以通过拖动左右边界，改变任务的起止时间；
6. 在主页面中，鼠标悬停计划中的任务，任务背景高亮，点击选中任务，可以拖动任务左右边界，
   修改任务的起止时间。

### 1.1 本批不碰（明确排除）

- 学习管理页（规格在 `docs\b19-plan.md` §14，**零实现**）：开工需用户单独确认波次与验收口径，本批不碰。
- `docs\schema_v1.sql`（FROZEN）、`AGENTS.md` 的铁律段、任何 git 写操作（add / commit / push / stash）。
- 任何第三方依赖（尤其 `flutter_localizations`）。

## 2. 控制器裁决（不得另做设计决策）

### D1 · 页面骨架与项目区隔（对应指令 1）

- `_NewProjectForm` 从页面骨架**第 8 位移到最底部**：新骨架 = 标题 → 副标题 → 甘特图 → 错误横幅 →
  加载 / 空态 → 项目卡列表 → **新建项目表单（页面最底部）**。
- 项目卡之间**加一条分隔线**（`Divider`，颜色取 `context.tokens.hairSoft`，`height: 1`）。
  当前实现是裸 `for` 循环 + `SizedBox(gapCard)`，**分隔线是新增控件**。
- 新建项目表单仍是**内联 widget**（不是对话框）：一行 = 名称输入框 + 按钮，整体靠左，宽度不超过内容列。
- 「新建项目」是**页面级**动作：表单放在底部意味着「先看项目，再在最下面建新项目」。

### D2 · 任务行：标题与起止时间同行、区间列对齐（对应指令 2）

- `_MilestoneLine` 由「上下两行」改成「一行」：`Row[ 勾选框(可选，见 D4) , Expanded(标题) ,
  区间列(固定宽、右对齐) , 改期按钮 ]`，`crossAxisAlignment: CrossAxisAlignment.center`。
- **区间列固定宽度** = `MediaQuery.textScalerOf(context).scale(168)`（与甘特图标签列同一缩放口径），
  文字 `AppFonts.mono` + `fontFeatures: tabularFigures` + `maxLines: 1` + `overflow: ellipsis`，
  **右对齐** ⇒ 不同任务的起止时间右边界对齐（用户要的就是「对齐」）。
  区间文案沿用既有格式（`YYYY-MM-DD → YYYY-MM-DD`，单日任务只显示一天）。
- 标题过长时省略号截断（`Expanded` 内 `maxLines: 1`），不得撑破区间列。
- 「逾期」标记保留（既有 `milestoneOverdue` 口径），放在标题右侧。

### D3 · 去除「排进今天」+ 项目任务自动进右栏（对应指令 3）

**D3.1 按钮下线（渲染层）**

- 项目卡上的「＋ 排进今天」按钮**下线**（删除该 `_GhostButton` 及其在卡片行的布局占位）。
- **只下线渲染**：`ProjectStore.scheduleToDay`（`project_store.dart:745`）、
  `TimelineStore.createFromProject`（`timeline_store.dart:355`）、l10n 键 `projectsScheduleTodayAction`
  **全部保留**（`AGENTS.md` R4 + 既有测试 `task57_project_schedule_test.dart` A1–A4 依赖它们）。
- 「已排 {date}」那一行（既有「项目已排进计划」的回显）**保留**：历史数据里的 `plan_item` 仍会显示。

**D3.2 项目任务自动进右栏待办列表（关键裁决）**

- 现状（已实测）：`createMilestone` / `setMilestoneRange` 已经通过 `_syncTodo` 写一条 `todo` 行
  （`status='open'`、`project_id=<项目id>`、`title=<任务标题>`、`due_date=<任务结束日>`）；
  右栏 `TodoRailPanel` 消费 `todoPoolProvider` = `todo.listOpen()`，**不按日期过滤**，
  所以项目任务**本来就出现在右栏**，只是右栏条目**不显示日期**、完成态与项目任务**脱钩**。
- 本批补三件事：
  1. **日期语义**：`due_date` 改为 **任务开始日优先** ⇒ `due_date = start_date ?? target_date`
     （历史无 `start_date` 的行仍取 `target_date`）。理由：项目任务取代的就是「排进今天」，
     它应当在**该开始的那天**落到对应日期，而不是等到结束日才出现。
     **幂等键随之改为**（`project_id` + `title` + 新的 `due_date`），`_syncTodo` / `_findTodo` /
     `_updateTodo` 三处口径必须一致 ⇒ **改期不得产生第二条 todo 行**（既有 `task56_projects_test.dart`
     T3 / T4 与 `task56_todo_pool_refresh_test.dart` R1 / R2 的「不重复插入」判据必须继续成立；
     断言里的 `due_date` 期望值按新语义更新并在报告里逐条列出）。
  2. **日期可见**：右栏待办条目**显示自己的日期**（`due_date` 非空时显示 `YYYY-MM-DD`，
     空则不显示该段），日期用 `AppFonts.mono` + `tabularFigures`，放在标题下方一行或标题右侧末位，
     排版由 worker 取现有 `_bodyStyle` / `_monoStyle` 口径自洽实现；**右栏条目按 `due_date` 升序排序**
     （`due_date` 为空的排在最后，排序稳定）。
  3. **完成联动**：项目任务行**新增完成勾选框**；勾选 ⇒ 写 `project_milestone.achieved_at`
     （Unix 毫秒，可空）⇒ 任务**从右栏消失**（对应 todo 行同步置 `status='done'`）；
     取消勾选 ⇒ `achieved_at` 置空 + 对应 todo 行恢复 `status='open'` ⇒ 重新出现在右栏。
     - `achieved_at` 列**已存在**（`packages\core_db\lib\src\tables.dart`），但**当前没有任何写入路径**
       ⇒ 本批**新增** store 方法，**不改 schema**、**不迁移**（`currentSchemaVersion` 仍是 4）。
     - 新方法建议名：`ProjectStore.setMilestoneAchieved({required String milestoneId, required bool achieved})`。
     - 对应 todo 行的定位沿用既有幂等三元组（`project_id` + `title` + `due_date`）。
       既有 `todo` 表**没有指向 milestone 的外键** ⇒ 定位不到对应 todo 时**只写 `achieved_at`，不报错**，
       也不新建 todo 行（避免"勾完成反而多一条待办"）。
- **右栏不改成按日期过滤**：本批只加「显示日期 + 按日期排序」，**不删任何既有条目**
  （既有 `rail_todo_list_test.dart` 的条目集合判据必须仍然成立）。

### D4 · 添加任务表单：同一行 + 自动提交（对应指令 4）

- `_TaskForm` 由「标题一行 + 日期按钮与提交按钮一行」改成**一行**：
  `Row[ Expanded(标题 TextField) , SizedBox(8) , 起止日期按钮 ]`，`crossAxisAlignment: CrossAxisAlignment.center`。
- **高度一致**：标题框与日期按钮的**外框高度必须逐像素相等**（既有 TextField `contentPadding: h10/v10`、
  日期按钮 `padding: h10/v8` 高度不等 ⇒ 本批统一为同一组 `contentPadding`，
  高度取两者较大值并让两者都等于它）。日期按钮**右对齐**、宽度按内容自适应但**不小于标题框的 1/3**。
- **去除「添加任务」提交按钮**（`_GhostButton(t.projectsAddTaskAction)` 从表单里消失）。
  l10n 键 `projectsAddTaskAction` **保留**（R4；它同时是「＋」入口的 tooltip）。
- **自动提交**：标题非空 **且** 区间已选 ⇒ **自动添加成功**（落库 + 任务立刻出现在任务列表里）。
  - 触发点：区间选定回调 与 标题由空变非空 两处都要能触发（先选日期后写标题也算）。
  - 防重复：表单内一个 `_submitted` 标志，一次自动提交后置位。
  - 提交成功后：**表单收起**（回到「＋」入口态）并清空两个字段。
  - **校验文案保留**：字段不全时按回车（`onSubmitted`）⇒ 仍弹既有两条校验
    （`projectsTaskTitleRequired` / `projectsTaskRangeRequired`）⇒ 既有 `b22_projects_page_test.dart`
    B3 判据必须继续成立（自动提交**不得**在字段不全时触发）。
  - 「＋」入口（`project-add-task-<projectId>`）**保留**（用户只要求去掉表单里的「添加任务」按钮）。

### D5 · 甘特图：点选联动 + 拖动左右边界改期（对应指令 5）

- `GanttChart` 新增**可选**构造参数（默认行为逐字不变，坑 48）：
  | 参数 | 类型 | 作用 |
  |---|---|---|
  | `selectedMilestoneId` | `String?` | 受控选中态：命中的块用高亮样式 |
  | `onMilestoneTap` | `void Function(String id)?` | 点选任务块 ⇒ 通知页面 |
  | `onMilestoneRangeChanged` | `void Function(String id, String? startDate, String? endDate)?` | 拖拽结束 ⇒ 提交新区间 |
- **点选联动**：页面持有 `selectedMilestoneId` state：
  - 点甘特块 ⇒ 选中该任务 ⇒ **下方任务列表里对应任务行高亮**（标题行加左侧强调竖条 + 浅底色）。
  - 点任务列表行 ⇒ 选中该任务 ⇒ **甘特块高亮**（双向，选中态由页面单一持有）。
- **拖动左右边界改起止时间**：
  - 每个任务块的**左右两端各挂一个拖拽把手**（宽 8px，覆盖在块边缘内），定位 key：
    `gantt-handle-start-<milestoneId>` / `gantt-handle-end-<milestoneId>`（新增静态方法
    `GanttChart.handleStartKey` / `handleEndKey`，与既有 `blockKey` / `barKey` / `unscheduledKey` 同风格）。
  - 拖拽中：块的位置与宽度**实时跟随**（临时值只存在于甘特图内部 state，不写库）。
  - **像素→日期换算**：`deltaDays = round(累计 dx / dayWidth)`，一天 = `dayWidth` 像素。
  - **夹取规则**：左把手不得越过右端（`start ≤ end`）；右把手不得越过左端；
    拖拽结果可以超出当前可视区间 ⇒ **可视区间随临时拖拽动态扩展**（甘特图内部维护临时 range，
    提交后由 store 驱动的 `visibleRange` 接管）。**不得**把日期硬夹在旧区间里。
  - 提交：`onMilestoneRangeChanged(id, newStart, newEnd)` ⇒ 页面调
    `ProjectStore.setMilestoneRange(milestoneId, startDate, targetDate)`（既有 API，`project_store.dart:599`）
    ⇒ 页面重载 ⇒ 甘特图按新日期重画。
  - 单日任务（`startDate == null`）**左把手不可拖**（起点即终点），只允许拖右把手。
  - 未排期任务（`targetDate == null`）**不画块**，没有把手。
- 既有静态成员 `blockKey` / `barKey` / `unscheduledKey` / `visibleRange` / `parseDay` / `formatDay` /
  `dayWidth` / `headerLabel` / `emptyLabel` / `unscheduledLabelBuilder` **全部保留**（既有测试依赖）。

### D6 · 主页面计划块：悬停高亮 + 点选 + 拖边界改起止（对应指令 6）

- **悬停高亮**：计划块（`day_grid.dart` 的 `_segmentTile` / `_chipShell`）加 `MouseRegion`
  （`onEnter` / `onExit`）⇒ 悬停态用**更亮/更深一档的背景色**。
  - `fillOfSlot`（`day_grid.dart:63`）**新增可选命名参数** `hovered`（默认 `false`）与 `selected`
    （默认 `false`）⇒ **默认值下既有配色逐字不变**（坑 48：新增参数不得悄悄改既有行为）。
  - 悬停/选中态对**同一计划行的所有分段**同时生效（续段也要变色，不能只有 head 变色）。
- **点选**：单击计划块 ⇒ **选中**该任务（`DayGrid` 内部 state `_selectedPlanItemId`）。
  - 选中态：块加高亮边框；**上下边界出现拖拽把手**（key：`day-grid-handle-start-<planItemId>` /
    `day-grid-handle-end-<planItemId>`）。
  - **再次单击同一块 = 取消选中**。
  - **详情入口不得消失**：左键「单击开详情」改为**二段式** —— 第一次单击选中，**对已选中的块再次单击
    打开详情**；`Enter` 开详情（既有）、右键菜单（既有）、双击改起止对话框（既有 `_editRange`）全部保留。
    ⇒ 既有 `timeline_plan_detail_test.dart` 里「左键一次开详情」的断言**按本裁决更新**（改成两次单击 /
    或 Enter），并在报告里逐条列出改动。
- **拖边界改起止时间**：
  - **几何裁决**：主页面计划区是**纵轴为时间轴**（`slot_layout.dart` 的 `yOfMinute` / `minuteAt`），
    左右方向是**泳道**（重叠项并排），**左右边界不承载时间** ⇒ 改起止时间必须拖**上下边界**：
    上边界 = 开始时间，下边界 = 结束时间。（指令 6 的「左右边界」按甘特图口径书写，主页面按真实几何落地。）
  - 把手**只在选中态出现**（拖动时才可见，避免平时干扰）。
  - 像素→分钟换算**必须用 `SlotLayout` 的 `yOfMinute` / `minuteAt`**，**不得写死像素常量**。
  - 对齐粒度与既有 `slot_range_dialog.dart` 的步进粒度**一致**（worker 读该文件确认后照抄，不得自造）。
  - 边界夹取：`start < end` 且 `start ≥ 0`、`end ≤ 24*60`；拖拽中实时跟随（只存本地 state）。
  - 提交：调既有 `TimelineStore.reschedule(planItemId, startMinute, endMinute)`
    （`timeline_store.dart:187`）⇒ **id 不变、不新建行**（既有语义）。
  - **续段**：多段布局下，起止边界只挂在**首段（head）**上，续段不挂把手。

### D7 · 「未完成」的判定口径

- 项目任务的「完成」= `project_milestone.achieved_at IS NOT NULL`（勾选框勾上时写入）。
- 右栏里该项目任务条目「消失」的判据 = 对应 todo 行 `status != 'open'`（`listOpen` 只返回 open）。
- **不引入第二个完成字段**、不改 `todo` 表结构、不加迁移。

## 3. 写集（互不重叠；W2 ∥ W3 只能在 W1 完成之后）

| 波次 | 写者 | 写集（**只能写这些**） |
|---|---|---|
| **W1** | worker-data | `packages\core_db\lib\src\tables.dart`（**只读不改**，见禁止事项）、`apps\desktop\lib\src\data\project_store.dart`、`apps\desktop\lib\src\providers.dart`、`apps\desktop\lib\src\providers_p1.dart`、`apps\desktop\lib\src\l10n\parts\projects.dart`、`apps\desktop\lib\src\l10n\parts\timeline.dart`、`apps\desktop\lib\src\l10n\l10n_keys.dart`、`apps\desktop\test\l10n_harness.dart`、`apps\desktop\test\l10n_base_test.dart`、`apps\desktop\test\b23_project_store_test.dart`（**新建**） |
| **W2** | worker-projects | `apps\desktop\lib\src\pages\projects_page.dart`、`apps\desktop\lib\src\widgets\gantt_chart.dart`、`apps\desktop\test\b23_projects_page_test.dart`（**新建**）、`apps\desktop\test\b22_projects_page_test.dart`、`apps\desktop\test\task56_gantt_test.dart`、`apps\desktop\test\task56_todo_pool_refresh_test.dart` |
| **W3** | worker-timeline | `apps\desktop\lib\src\widgets\timeline\day_grid.dart`、`apps\desktop\lib\src\widgets\timeline\slot_fill.dart`、`apps\desktop\lib\src\widgets\timeline\todo_rail_panel.dart`、`apps\desktop\test\b23_timeline_test.dart`（**新建**）、`apps\desktop\test\rail_todo_list_test.dart`、`apps\desktop\test\timeline_day_grid_test.dart`、`apps\desktop\test\timeline_plan_detail_test.dart` |
| 门禁 / 出包 / 台账 | **控制器** | `reports\**`、`docs\b23-projects-timeline-plan.md`、`docs\handoff-ledger-b9-w4.md`、`AGENTS.md`（§7 状态快照）、`reports\task51-gate.ps1`（白名单登记） |

- **W1 必须先完成**（W2 依赖新 store API 与新 l10n 键；W3 依赖新的 `due_date` 语义与右栏日期显示）。
- W2 与 W3 写集互不重叠 ⇒ **W1 完成后 W2 ∥ W3 并行**。
- 任何超出上表的改动 = 违规（R1）。**确需改表上之外的文件，先在报告里提出，由控制器在写集表里显式追加一行再改。**
- `packages\core_db\**` **本批零改动**（`achieved_at` 列已存在，不需要迁移）⇒ `currentSchemaVersion` 仍是 **4**。

## 4. 判定标准（硬判据，不接受「大概过」）

1. `apps\desktop` 的 `flutter analyze` **逐字** `No issues found!`；
   `packages\core_db` / `core_data` / `core_domain` 的 `dart analyze` 同。
2. `apps\desktop` 全量 `flutter test --reporter compact --concurrency 4` 全绿，
   **用例数由控制器当场实测并逐字比对**（禁止沿用旧数）。
3. `packages\core_data` / `core_db` / `core_domain` 全量 `dart test` 全绿（计数沿用 204 / 98 / 91，
   本批 `packages\**` 零改动 ⇒ **不得变**；变了就是回归）。
4. `git diff -- docs/schema_v1.sql` **零输出**（FROZEN 未破）。
5. 控制器亲跑 `reports\task51-gate.ps1 -ExpectDesktopTests <当轮实测数>` ⇒
   `GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0`。
6. **判红自证**（每个 worker 至少三条，必须能复现）：
   - D3.2：`due_date` 改回 `target_date` ⇒ 「开始日进右栏」断言必须红；
   - D4：去掉自动提交 ⇒ 「填满即自动添加」断言必须红；
   - D5 / D6：把手回调改成空实现 ⇒ 「拖边界改期」断言必须红。
   worker 在报告里写清**怎么验证过判红、怎么还原、还原后是否复跑全绿**。
7. **零 git 写操作**：三个 worker 都不许 `git add / commit / push / stash / checkout`。

## 5. 禁止事项

- 不删文件、不删 l10n 键（R4）、不动 `docs\schema_v1.sql`、不动 `AGENTS.md`。
- 不新增第三方依赖（尤其 `flutter_localizations`）。
- 不在 UI 里写死中文字符串（新增文案一律走 l10n：抽象 getter + 中文表 + 英文表 + `l10n_keys.dart`
  常量与 `byGetter` 映射 + `test\l10n_harness.dart` 覆盖表，四处同步；`l10n_base_test.dart` 的键数断言同步更新）。
- 不顺手重命名既有 key / 公共 API（`GanttChart.blockKey` 等必须保持可用）。
- 不在 `packages\**` 里做 Flutter 依赖。
- 不动 `achieved_at` 之外的项目表结构；**不做 schema 迁移**。
- 不把「排进今天」的数据通道删掉（只下线按钮）。

## 6. 报告要求（每个 worker 交回）

1. **逐条**对照 §2 的 D1–D7，说明「做到了什么 / 落在哪个文件哪一行」。
2. **判红自证记录**（见 §4.6）：改了什么 → 哪个断言红了（贴断言期望 vs 实际）→ 怎么还原 → 复跑结果。
3. **改动的既有测试**：逐个列出「文件 + 用例名 + 原断言 → 新断言 + 为什么必须改」。
4. **新增/变更的 l10n 键**清单（键名 + 中文 + 英文）。
5. **自己没做完 / 不确定的地方**如实写「未做 + 原因 + 建议」，不得粉饰。
6. **不改 git**：报告里不出现 commit / push 字样。

## 7. 控制器追加记录（2026-11-28，W1 交付后）

> **本节是追加裁决，优先于上文。** 其中 §7.2 **覆盖** §3 里「W1 完成后 W2 ∥ W3 并行」一句。

### 7.1 W1 实际交付的 API 与 l10n 键（W2/W3 直接消费，不得自造同名键）

- `ProjectStore.setMilestoneAchieved({required String milestoneId, required bool achieved})`
  （`apps\desktop\lib\src\data\project_store.dart`）：写 `project_milestone.achieved_at`
  （Unix 毫秒，可空）+ 同步对应 `todo` 行 `status`（`done` / `open`）。
  **定位不到对应 todo 行时只写 `achieved_at`**，不新建行、不抛错。
- 语义键：`due_date = start_date ?? target_date`（任务**开始日**优先）；
  幂等三元组 = `project_id` + `title` + `due_date`（新语义键未命中再回落旧 `target_date` 键）。
- 项目段 l10n 键（zh/en 已写好，直接用）：

  | 键名 | 用途 | 中文 |
  |---|---|---|
  | `projectsTaskDoneAction` | 勾选完成 | 标记完成 |
  | `projectsTaskUndoneAction` | 取消完成 | 取消完成 |
  | `projectsTaskAchievedBadge` | 已完成徽标 | 已完成 |
  | `projectsTaskDoneFailed` | 标记完成失败提示 | 标记完成失败 |
  | `projectsGanttResizeStartHint` | 甘特拖左把手提示 | 拖动左边界调整开始日期 |
  | `projectsGanttResizeEndHint` | 甘特拖右把手提示 | 拖动右边界调整结束日期 |

- 时间轴段 l10n 键（W3 用）：

  | 键名 | 用途 | 中文 |
  |---|---|---|
  | `timelineTodoDueLabel` | 右栏待办日期前缀 | 截止 |
  | `timelineTodoDoneAction` | 右栏标记完成 | 标记完成 |
  | `timelineSlotResizeStartHint` | 计划块拖上把手提示 | 拖动上边界调整开始时间 |
  | `timelineSlotResizeEndHint` | 计划块拖下把手提示 | 拖动下边界调整结束时间 |

- **保留不动**（R4）：`projectsScheduleTodayAction`（按钮下线、键保留）、
  `projectsAddTaskAction`（「＋」入口 tooltip 保留）、
  `projectsTaskTitleRequired` / `projectsTaskRangeRequired`（回车两条校验文案保留）。
- W1 **未**做、留给 W2/W3 的部分：项目任务行完成勾选框（**W2**）、右栏日期显示与按日期排序（**W3**）、
  甘特点选与拖拽改期（**W2**）、计划块悬停/选中/拖边界改期（**W3**）。

### 7.2 执行顺序追加裁决（覆盖 §3 的并行安排）

W2 与 W3 写集互不重叠，但**改为串行执行**：**W2 先交 → 控制器验收 → W3 开工**。
理由：两个 worker 并发跑同一包的 `flutter test` 会争用 `apps\desktop\build\test_cache`，
本项目历史上撞过 OS Error 183 ⇒ 证据不可信。W3 的派工书在 W2 验收后才发出。

## 9. 控制器追加裁决 · W3 写集追加一行 + D6 点选语义澄清（2026-11-28，W2b 交付后）

### 9.1 `projects_page.dart` 的 `_submitted` 复位方向修正（W3 开工第一步做，**唯一**允许的改动）

- 现状（`projects_page.dart` 约 :1015）：`_submitted = message != null;`
  而紧邻的注释写的是「失败 ⇒ 放开防重，改一下再试；成功 ⇒ 表单马上收起，置回初值」
  ⇒ **代码与注释相反**：提交失败（`message != null`）时把 `_submitted` 置 `true`，
  于是「失败后再改区间 ⇒ 自动提交」这条重试路径被锁死，只剩回车能重试。
- 裁决：复位方向改为 **`_submitted = message == null;`**
  （成功 ⇒ 置位，表单随即收起；失败 ⇒ 归零，放开自动提交重试路径）。
- **不许**顺手改这个文件的其他任何逻辑；不许动 l10n / `packages\**` / schema / 其它波次文件。
- 若 harness 无法注入「提交失败」场景，允许**只改代码 + 报告里说明该失败路径在本 harness 内无法构造测试**，
  但必须给出行为论证（失败 ⇒ `_submitted=false` ⇒ 再选区间可自动提交）。

### 9.2 W3 写集追加一行

- **W3 写集追加** `apps\desktop\lib\src\pages\projects_page.dart`（**仅限** §9.1 那一处修正）。
  理由：省一轮 worker；W3 与 W2b 是同一 worker 先后接力，不产生并发写冲突。
- W3 仍是**唯一**写 `day_grid.dart` / `slot_fill.dart` / `todo_rail_panel.dart` 与三个 timeline 测试文件的波次。

### 9.3 D6 点选语义澄清（覆盖 D6 里「再次单击同一块 = 取消选中」一句）

- **单击计划块 ⇒ 选中**该任务（`DayGrid` 内部 state `_selectedPlanItemId`）。
- **已选中的块再次单击 ⇒ 打开详情**（二段式；详情可达性优先，详见 D6「详情入口不得消失」一段）。
  ⇒ 「再次单击取消选中」**不实现**。
- 取消选中的方式：**点击空白区域**取消，或**点另一个块**改选（改选即换 `_selectedPlanItemId`）。
- 既有交互全部保留：双击改起止对话框（`_editRange`）、`DragTarget` 落点（`_onDrop`）、
  `Space` 切完成、`Enter` 开详情、右键菜单。
- 既有 `timeline_plan_detail_test.dart` 里「左键一次开详情」的断言**按本裁决更新**为两次单击 / 或 `Enter`，
  并在报告里逐条列出改动。

## 8. 控制器追加裁决 · D4 自动提交触发信号修正（2026-11-28，W2 交付后）

### 8.1 缺陷（已实测坐实）

`apps\desktop\lib\src\pages\projects_page.dart:1059` 把 `_maybeAutoSubmit()` 挂在标题 TextField 的
`onChanged` 上，而 `_maybeAutoSubmit`（:957）的判据是「标题非空 **且** 区间已选」⇒
**先选区间、再逐字输入标题时，首个字符就触发提交**；`_submit` 成功后 `widget.onDone()` 收起表单并清空字段
⇒ **用户已输入的其余字符被丢弃**。
该行为与用户指令「在标题和起止时间填写**好**后，自动添加成功」不符（"填写好" ≠ 输入第一个字符）。

### 8.2 裁决（**覆盖** D4 中「触发点：区间选定回调 与 标题由空变非空 两处都要能触发」一句）

- **禁止**在标题逐字输入过程中提交：`_maybeAutoSubmit` **不得**挂在标题 `onChanged` 上。
- 允许的**完成信号**只有两个：
  1. **区间选定回调** 且标题非空 ⇒ 提交（保留「先写标题、后选日期」的常见路径）；
  2. **标题回车**（`onSubmitted`）且区间非空 ⇒ 提交；字段不全时**仍弹既有两条校验**
     （`projectsTaskTitleRequired` / `projectsTaskRangeRequired`），既有 B3 判据继续成立。
- **不做「失焦提交」**：打开日期选择器会先触发失焦；「已有区间时改期」会出现
  先失焦、后选新区间的时序 ⇒ 提前提交会把**旧区间**写进库，丢失用户刚改的日期。
  除非 worker 能给出**确定性**的避让方案（显式 flag + 时序可测），否则一律不实现失焦提交。
- 提交成功后的既有行为不变：表单收起（回到「＋」入口态）并清空两个字段。

### 8.3 判据（测试更新 + 新增判红自证）

- 既有 T5 按新语义**拆成两个场景**：
  - (a) **先输入标题、再选区间** ⇒ 自动提交并收起（保留原路径）；
  - (b) **先选区间、再逐字输入多字符标题** ⇒ 输入过程中**不**提交（表单仍在、任务数 0），
    再**回车** ⇒ 提交并收起，且**任务标题为完整字符串、任务数恰好 1**。
- 新增**判红自证**：把自动提交挂回 `onChanged`（恢复缺陷）⇒ 场景 (b) 必须红
  （期望「任务数 0 / 完整标题」，实际「任务数 1 / 标题被截断」）。
- 证据落 `reports\b23-w2b-*.txt`；复跑 `analyze` + 四个指定测试文件全绿。

## 7.3 worker 证据文件例外

worker 可写自己的证据文件（W2：`reports\b23-w2-*.txt`；W3：`reports\b23-w3-*.txt`），前缀互不重叠；
除此之外 `reports\**` 仍属控制器写集。

## 10. W4 派工书（控制器追加 · 2026-11-28）

### 10.1 背景与唯一目标

W3 已交付主页面计划块 + 右栏改造，并按 §9.3 把「单击」语义改成二段式：
**单击 = 选中；已选中再单击 = 开详情**。该语义让三个**早于 B23** 的既有测试文件的
「单击一次即开详情」断言失效（它们在 W3 写集外，W3 只能上报不能改）：

| 文件 | 位置 | 现状断言 |
|---|---|---|
| `apps/desktop/test/p1_e2e_test.dart` | :161、:263 | `tap(_inPlanBlock(...))` ⇒ 期望 `plan-detail-title` 存在 |
| `apps/desktop/test/task46_future_edit_guard_test.dart` | :161–169（`_openDetail` helper；调用点 :185/:211/:232/:292/:320） | `tap(_entryOf(id))` ⇒ 期望「任务详情」存在 |
| `apps/desktop/test/task53_continuation_hit_test.dart` | :232 | `tap(_continuationKey(tail))` ⇒ 期望 `_kDetailTitle` 存在 |

B23 的 desktop 全量因此**必然不全绿**。W4 的唯一目标：把这三个文件对齐到 §9.3 语义，
**只改交互驱动方式**，不改断言强度，不改生产代码。

### 10.2 写集（严格白名单）

允许修改，且仅允许修改这三个文件：

- `apps/desktop/test/p1_e2e_test.dart`
- `apps/desktop/test/task46_future_edit_guard_test.dart`
- `apps/desktop/test/task53_continuation_hit_test.dart`

允许写自己的证据文件：`reports/b23-w4-*.txt`。

**禁止**：改 `apps/desktop/lib/**`、改其它任何测试文件、改 `packages/**`、改 `docs/**`、
改 `reports/**` 里非本轮前缀的文件、任何 git 写操作（不 commit / 不 stash / 不 checkout 丢弃改动）。

若排查中发现**生产代码**确有缺陷（而不只是测试与新语义不匹配）：**不要自己改**，
在最终报告里写明「文件 + 行号 + 现象 + 建议修法」，交控制器裁决。

### 10.3 修改口径（按优先级从上到下）

1. **补第二次点击**：在原 tap 之后、`_settle` 之前，对**同一目标**再点一次
   （第一次选中、第二次开详情）。原有断言与 `reason` 文本逐字保留。
2. **选中后按 Enter**：`Enter` 在选中态打开详情（`day_grid.dart` 既有键盘路径保留），
   用于目标点两次不稳定的场景（例如续段被把手遮挡）。
3. **helper 幂等化**（仅 `task46`）：把 `_openDetail` 改成「先确保选中、再开详情」的幂等 helper，
   5 个调用点一律不动。

`task53` 的续段必须点**同一个续段 key** 两次：若选中后该 key 不再存在
（实现把选中态渲染成环或把手而换掉了 key），改用口径 2，**不得**改断言目标文本。

### 10.4 验收判据

- `flutter analyze`（在 `apps/desktop` 内）逐字 `No issues found!`；
- 三个文件全绿：
  `flutter test test/p1_e2e_test.dart test/task46_future_edit_guard_test.dart test/task53_continuation_hit_test.dart --reporter compact --concurrency 4`；
- **断言强度不得下降**：改前记录每个用例的断言条数与关键 `reason` 文本，改后逐条比对，
  在证据文件里贴出「改前 / 改后断言条数一致」的比对表；
- **判红自证**：临时把 `day_grid.dart` 的二段式判定改回「单击即开详情」
  （即 `_onTapEntry` 去掉「已选中再单击开详情」分支）⇒ 三个文件必须红，贴出失败用例名；
  随后**还原**并复跑全绿。交付时生产代码必须已还原（`git diff -- apps/desktop/lib` 为空）。
- Dart 源保持 LF、无 BOM、无 `print(`；
- 证据落 `reports/b23-w4-*.txt`：analyze 输出、三个文件的测试输出、判红输出、
  还原后复跑输出、断言条数比对表、还原确认。

### 10.5 与全量门禁的关系

W4 完成后由控制器跑全量：desktop 全量（并发 4）+ 三包 `dart test` +
`reports/task51-gate.ps1 -ExpectDesktopTests <当轮实测数>`。
W4 **不要**自行跑全量（会与控制器争用 `apps/desktop/build/test_cache`）。

## 11. W5 派工书（控制器追加 · 2026-11-28）

### 11.1 背景与唯一目标

W4 把三个「单击即开详情」文件对齐后，控制器跑了 desktop 全量：**`+1160 -3`**
（证据 `reports\b23-full-desktop.txt`）。剩下 3 处失败落在**两个 W4 写集外**的既有文件，
根因与 §9.3 的二段式点选直接冲突：

| 文件 | 用例 | 位置 | 失败现象 |
|---|---|---|---|
| `apps/desktop/test/plan_row_focus_ring_test.dart` | T5「插环不吃点击 —— 点行标题仍打开任务详情窗」 | :302–324 | `tap(rowTitle.first)` 一次后 `plan-detail-title` 找到 0 个 |
| `apps/desktop/test/plan_row_focus_ring_test.dart` | T6「键位语义零回退（行 Space / 行 Enter / 勾选框 Space）」 | :326 起 | `Bad state: Can't re-open a database after closing it` |
| `apps/desktop/test/plan_row_shortcuts_test.dart` | A9「指针点击计划行不会把行级焦点放上去」 | :372–406 | `tap(rowTitle.first)` 一次后 `plan-detail-title` 找到 0 个 |

**T6 是 T5 的连带失败**，不是独立缺陷：T5 断言提前抛出 ⇒ 用例体没跑到收尾的 `_flushTimers`，
上一用例挂载的 widget 仍有异步写入在飞，落在已关闭的 DB 上（栈：`OplogWriter.writeWithOplog`
← `DayLogRepository.saveReview`）。修好 T5 后 T6 应自动恢复绿。

W5 的唯一目标：把 T5 与 A9 对齐到 §9.3 语义；**只改交互驱动方式**，不改断言强度，不改生产代码。

### 11.2 写集（严格白名单）

- `apps/desktop/test/plan_row_focus_ring_test.dart`
- `apps/desktop/test/plan_row_shortcuts_test.dart`

证据文件：`reports/b23-w5-*.txt`。

禁止：改 `apps/desktop/lib/**`、其它任何测试文件、`packages/**`、`docs/**`、`reports/**` 里非
`b23-w5-` 前缀的文件、任何 git 写操作。

**T6 原则上不用改**：先只改 T5，然后跑本文件；若 T6 仍红，说明存在独立缺陷 ⇒ 不要自己改生产代码，
写进报告交控制器裁决。

### 11.3 修改口径

1. **补第二次点击**（首选）：在原 `tap` 之后、`pump(300ms)` 之前，对**同一目标**再点一次
   （第一次选中、第二次开详情），中间照旧 `pump()` + `pump(300ms)`；
2. **选中后按 Enter**（备选）：若第二次点击目标不稳（被把手或选中环遮挡），改用 `Enter` 打开详情；
3. **禁止**改动断言：T5 的 `expect(find.byType(OutcomeComposer), findsNothing)`、
   A9 的 `expect(FocusManager.instance.primaryFocus, isNot(row), reason: ...)` 及其 `reason` 文案、
   以及两处 `plan-detail-title` 断言本身，全部逐字保留。

T5 的用例意图（插环不吃点击）与 A9 的用例意图（点击不建立行级焦点）**不得**因改法而失效：
若改完发现这两条意图不再被覆盖，等于削弱断言 —— 要么换一种仍然覆盖意图的驱动方式，要么报告给控制器。

### 11.4 验收判据

- `flutter analyze`（在 `apps/desktop` 内）逐字 `No issues found!`；
- 两个文件全绿：
  `flutter test test/plan_row_focus_ring_test.dart test/plan_row_shortcuts_test.dart --reporter compact --concurrency 4`；
- **断言强度不得下降**：改前 / 改后逐文件比对 `expect` 条数与 `reason` 文本集合，在证据里贴比对表；
- **判红自证**：临时把 `day_grid.dart` 的 `_onTapEntry` 改回「单击即开详情」⇒ 两个文件必须红
  （T5 / A9 变红，T6 连带红），贴出失败用例名；随后**还原**，并用 sha256 确认
  `apps/desktop/lib/src/widgets/timeline/day_grid.dart` =
  `2F46092707A049015AEB5070C39C3E4666CD57A5A4E3710F2D77CC2436820093`（W4 交付时的基线），
  再复跑两文件全绿；
- **不要自行跑 desktop 全量**（会与控制器争用 `apps/desktop/build/test_cache`）；
- 若增删了用例（不建议），必须报出条数增减，控制器要据此改门禁期望值；
- Dart 源保持 LF、无 BOM、无 `print(`；
- 证据落 `reports/b23-w5-*.txt`：analyze 输出、两文件测试输出、判红输出、还原后复跑输出、
  断言比对表、sha256 还原确认。

### 11.5 与全量门禁的关系

W5 完成后控制器重跑 desktop 全量（当前实测 1160 条、3 失败 ⇒ 预期修完为 `+1160: All tests passed!`），
再跑 `reports/task51-gate.ps1 -ExpectDesktopTests 1160`。门禁里 `core_db` 的期望已由控制器从 96
同步到 98，依据是 `reports\b23-pkg-core_db.txt` 的实测 98（多出的两条来自前批次的
`migration_test.dart` / `schema_consistency_test.dart`，两者早已在 `$pkgAllowed` 内）。
