# B44 批次契约（用户 5 条修改意见）

- 批次编号：B44（B43 已全闭合，commit `6d0d484` / `aa4d823`）
- 立项日期：2026-12-03
- 触发来源：用户 2026-12-03 当轮亲列 5 条修改意见（原文见 §1）
- 控制器：本会话（root）。实现一律经 worker 子会话完成（R1）。
- 子会话模型（硬要求，R8）：`custom_provider:provider-aa5659/deepseek-v4.1-flash-1017` + `effort: high`
- 安装包版本号：**1.2.9**（B43 为 1.2.8）

---

## §1 用户意见原文（5 条，逐条落 Task）

1. 心态页面分两组展示折线图：一组是每日的三条心态评分（履约负责、高效高质、积极思维），一组是每周的两条心态评分（自我效能、利他贡献）；去除页面底部的「备注」与「近 30 天」两个模块。
2. 打卡习惯回填到日志页面的时间，以当前打卡时间为**结束时间**，默认 **15 分钟**时间段（打卡后时间点与长度可再编辑）；打卡后**不显示「习惯回填」**；修改打卡部分的背景色，与计划中其他部分区分（颜色须与主题协调）；循环任务的背景色也改，与普通计划、回填区分。
3. 日志页面中计划、习惯在未勾选完成前显示「方框 + 内部圆圈」，改为**一个单独的圆圈**（类似单选框），更简洁。
4. 日志主页面右导航新增「学习计划」列表：显示已添加到学习计划中的学习内容，列显示「学习内容标题」+「学习」按钮，点击跳转该学习内容页面。无论从日志页「学习」按钮跳转还是在学习管理页直接跳转，跳转后页面保持超过 1 分钟、或点击「标记本节已学完」，就自动在日志主页面回填学习（背景色单独设置），回填内容**仅显示学习标题**，不加「回填」等多余文字。
5. 深入优化《用日志帮助精进》：现文强调心态/目标/时间/学习/行动，令人以为本软件只是《五项管理——行动日志》的电子版；实际 APP 还结合了**个人蓝图规划、习惯管理、待办事项管理、复盘**，并通过软件页面模块优化实现不同模块的联动，让填写、记录、复盘更便捷。

---

## §2 实测事实基线（2026-12-03 实读，非记忆）

| 事实 | 位置 | 影响 |
|---|---|---|
| `plan_item` 列：`planned_start/planned_end/status/done_at/result_note/is_habit_ref/created_at/updated_at/deleted_at/origin_device_id/rev` | `packages\core_db\lib\src\tables.dart:300-345` | 回填时段落在 planned_start/planned_end |
| `plan_item.source_type` CHECK 冻结五值 `manual/todo/habit/project/increment` | `tables.dart:336-337` | **禁止加第六值**（需重建整表 + 改枚举 + 改 parity 测试）⇒ 学习回填复用现有值 + 新增可空列承载来源 |
| schema 版本 `currentSchemaVersion = 8` | `packages\core_db\lib\src\migrations.dart:52` | 本批加列 ⇒ 8 → 9，`Migrator.addColumn`（参照 v3→v4 加 `project_milestone.start_date` 的既有做法） |
| 迁移文件只有 `migrations.dart` | `packages\core_db\lib\src\` | 迁移改动集中在该文件 |
| `SlotKind` 枚举 @136；`slotKindOf` @256；`GridEntry` @341；`gridEntriesOf` @390 | `apps\desktop\lib\src\widgets\timeline\slot_state.dart` | 底色分类入口 |
| `GridEntry` 字段仅 id/title/startMinute/endMinute/kind/isDone（**无来源信号**） | 同上 | 循环任务行当前**无法**与普通计划区分 |
| 循环任务物化链 `materializeDate`→`_materializeOne`→`createScheduled` | `packages\core_data\lib\src\recurring.dart:218-247/254-318` | 标记写入点在此 |
| `source_type` 恒 `'manual'`，权威关系只在 `recurring_occurrence.plan_item_id` | `packages\core_data\lib\src\repositories.dart:441-475` | 需要一个可持久化的来源标记列 |
| 打卡回填 `_backfillHabitPlanItem`：今日已有该习惯行 ⇒ **只更新**（done + result_note「习惯打卡：<名>」+ done_at，不新建、不动时段）；无则新建 `source_type='habit'`/`is_habit_ref=1`，固定 540–570 | `packages\core_data\lib\src\repositories.dart:1877-1952`；常量 `:1198/1201` | 意见 2 的改写点 |
| 「习惯回填」徽标唯一渲染点 | `apps\desktop\lib\src\widgets\timeline\day_grid.dart:1097-1111`（无 widget key，只能 `find.text('习惯回填')`） | 删除该段即意见 2 的「不显示」 |
| `LedgerCheckbox` 视觉本体 22×22 方框（borderRadius 3，paper 底 + hairStrong 1.5px 边），内含 `Text(checked?'✓':'○')`；共享控件，服务 6 处调用点 | `apps\desktop\lib\src\widgets\ledger_checkbox.dart:17/72-127` | 意见 3 改网格调用点，**不动共享默认外观** |
| 现有底色 token：`slotPlan #F2EEE6` / `slotDone #EBEBE5` / `slotBackfill #F3EEE4` / `slotHabit #EDE8DE`，含深色档 | `apps\desktop\lib\src\theme\theme_tokens.dart` | 需新增独立 token |
| `slotHabit` 被 `mood_page.dart:361`、`habit_manager_page.dart:359` 复用 | 同上 | **禁止改 `slotHabit` 语义**，新配色走新 token |
| 现有槽位底色断言（改色必改） | `b23_timeline_test.dart:186-234`、`b24_day_grid_hover_highlight_test.dart:201-234`、`task54_done_desaturate_test.dart:253-305`、`task51_blank_cell_test.dart:160-163/267` | A1 写集 |
| 网格勾选框断言（改控件必改） | `ledger_checkbox_test.dart:9-11/32-44`、`b24_day_grid_label_center_test.dart:97-108`、`b25_day_grid_label_optical_test.dart:65`、`dark_theme_widget_test.dart:238/252`、`plan_row_focus_ring_test.dart`、`b43_plan_delete_and_todo_sync_test.dart:265-300` | A1 写集 |
| 右栏装配在 `apps\desktop\lib\src\app.dart:433-469`（`todayRailPanels`），现有 5 个面板 | `app.dart` | A2 加第 6 个 |
| 已有 `apps\desktop\lib\src\widgets\learning\learning_rail_panels.dart`（app.dart:28 已 import） | 同上 | A2 优先扩展该文件 |
| 导航不是路由：`ShellHost` 内 `_nav` 状态 + `_go(navId)`（nav id：`today/inbox/calendar/goals/blueprint/settings` 等） | `app.dart:209-290` | A2 的「学习」按钮需触发 nav 切换 |
| 学习模块导航 = Riverpod 意图：`LearningPageController.studyNow({planId,materialId})` | `apps\desktop\lib\src\data\learning_store.dart:148` | A2 复用 |
| 「标记本节已学完」→ `repo.markSectionDone(planId, sectionId, day)`，key `learning-study-mark-done` | `learning_study_view.dart:515-551`、`packages\core_data\lib\src\learning.dart:994` | A2 触发点之一 |
| 全库**无任何学习耗时字段/计时器** | 全库 | 「保持 > 1 分钟」需新增计时能力 |
| `LearningRepository.watchActivePlans()` 硬过滤 `status='active'`，**无列举全部计划的方法** | `packages\core_data\lib\src\learning.dart:614` | 右栏列表数据源 |
| `mood_page.dart` **当前 0 处 l10n 使用**（全中文硬编码） | `apps\desktop\lib\src\pages\mood_page.dart` | B 无需新增 l10n ⇒ 与 A2 的 l10n 写集不冲突 |
| 现有心情曲线数据源只有**每日均分**一条线 | `apps\desktop\lib\src\providers_p1.dart:124/152/176` | 意见 1 需新增按维度取历史分数的数据结构 |
| 维度定义 3 日 + 2 周 | `packages\core_data\lib\src\mood_dimensions.dart`（`moodDimensionDefs` 5 条） | B 的分组依据 |
| 文章双份 + 种子常量（sha256/bytes/5 条分节标题） | `docs\learning\actlog_guide.md` ↔ `apps\desktop\assets\learning\actlog_guide.md`；`packages\core_db\lib\src\learning_seed.dart` | C 的写集；两文件须逐字节一致 |
| 种子为 `INSERT OR IGNORE` + 固定 id + 固定时间戳 | `learning_seed.dart:324-388` | 存量库不会被 seed 覆盖（已知边界，登记） |
| `l10n` 新增 getter 须同改 4 文件：`l10n_keys.dart`（常量 + `byGetter`）、`l10n/parts/<topic>.dart`（声明 + zh + en）、`test\l10n_harness.dart`（`l10nAccessors`）；另需改 `test\l10n_base_test.dart:28/29/132`（751/824）与插值 getter 的 `:45`（67） | 同上 | A2 独占 l10n 写集 |

---

## §3 本批设计裁决（控制器已决，不再上问）

> 依据用户偏好「明显的 bug 直接按推荐方案修，不要发问卷让用户选」；以下裁决均**可逆**且有判别性测试兜底。

- **C1 学习回填落库方式**：**不加 `source_type` 第六值**（代价大且要重建整表）。改为在 `plan_item` 上新增**可空列 `origin_ref TEXT`**，承载来源标记：
  - 循环任务物化行：`origin_ref = 'recurring:<recurringId>'`
  - 学习回填行：`origin_ref = 'learning:<materialId>:<sectionId>'`
  - `source_type` 学习回填用现有合法值 `'manual'`（不新增枚举 ⇒ 不动 `PlanSourceType` / `enum_constraint_parity_test.dart`）。
  - 迁移：schema 8 → 9，`Migrator.addColumn`（可空、无 CHECK 冲突）。
- **C2 GridEntry 来源信号**：`GridEntry` 增加可空来源字段（由 `origin_ref` 前缀解析：`recurring:` / `learning:` / 空），`slotKindOf` 优先级保持 `habit > backfill > done > plannedOpen` 不变，来源信号只影响**底色**，不影响 `kind` 判定。存量已物化循环行无 `origin_ref` ⇒ 保持旧色（已知边界，C7）。
- **C3 打卡回填时段**：新建行时 `planned_end = 打卡时刻（当日分钟数）`、`planned_start = max(0, planned_end - 15)`；**当日已有回填行时只更新状态/备注/done_at，绝不覆盖用户已编辑的时段**。打卡时刻由调用方**显式传入**（可测、不依赖系统时钟）。
- **C4 「习惯回填」徽标**：删除 `day_grid.dart:1097-1111` 的渲染段。**保留 l10n getter `timelineHabitBackfill`**（避免改动 l10n 计数与 A2 的 l10n 写集冲突；getter 失去引用不算 lint 错误则保留，否则登记待 A2 后续清理）。
- **C5 配色方案（新增 token，禁止改 `slotHabit` 语义）**：
  - `slotHabitCheckin`（打卡回填行）起始建议 `#E6EDE4`（淡青绿）
  - `slotRecurring`（循环任务行）起始建议 `#E5EBF1`（淡蓝）
  - `slotLearning`（学习回填行）起始建议 `#EBE6EF`（淡紫）
  - 要求：与 `slotPlan/slotDone/slotBackfill` 两两可辨；**深色档必须同步给出**；同调 `design-demos\TOKENS.md`；最终 hex 由 A1 在回执中给出并由控制器回读复核（允许在保持可辨前提下微调）。
- **C6 单圆圈控件**：在 `LedgerCheckbox` 增加**可选**单圆圈形态（默认形态与既有 6 处调用点保持逐字不变），仅 `day_grid.dart:1045-1059` 调用点启用；外形占位保持 22×22（避免网格重排）；未勾选 = 空心圆描边，已勾选 = 同形圆 + ✓（保持「圆」形不变）。
- **C7 存量边界（须在台账登记）**：① 已物化的循环任务行无 `origin_ref`，不会自动变新色；② 学习回填依赖新列，老库升级后生效；③ 种子 `INSERT OR IGNORE` ⇒ 已存在库的 actlog 必读文章不会被新正文覆盖。
- **C8 l10n 写集归属**：A2 独占 l10n 四文件；A1/B 禁止改 l10n（A1 的 C4 保留 getter；B 沿用 mood_page 现有硬编码风格）。
- **C9 版本号**：安装包 1.2.9。
- **C10 A2 复用既有 l10n，零新增键**：右栏新面板标题复用 `learningPlanModuleTitle`（zh「学习计划」/ en「Learning Plan」）、按钮复用 `learningTabStudy`（zh「学习」/ en「Study」）、空态复用 `learningPlanAdd`。**A2 默认不碰 l10n 四文件**；只有在确实无法用既有 getter 表达时才走「4 文件手续 + 同步 `l10n_base_test.dart` 计数」。
- **C11 A2 切页走 `todayRailPanels` 的可选回调**：不引入全局 Intent / 不改 `_NavIntent`（私有类）/ 不做 import 环。`todayRailPanels(BuildContext context, {void Function(String navId)? onGo})` 增加**可选**命名参数，`app.dart` 的 `_railPanels(context)` 传 `_go`；既有 6 个测试调用点（`todayRailPanels(context)` 单参）**无需改签名**。面板自身是 `ConsumerWidget`，先 `ref.read(learningPageControllerProvider.notifier).studyNow(planId:, materialId:)` 再 `onGo?.call('learning')`。
- **C12 学习回填行按「完成」态呈现**：用户明确不要「回填」字样。`slotKindOf` 的 backfill 判定（`isBackfill`）**对来源为 learning 的行不生效** ⇒ 学习行 `kind=done`（✓ 勾选框），底色仍由 A1 的 `fillOfSlot` 优先级取 `slotLearning`（来源优先于完成态）。实现位置 `apps\desktop\lib\src\widgets\timeline\slot_state.dart`（A1 已完成，无写集冲突），A2 写集**扩展一行**。
- **C13 学习回填落库口径**：`plan_item` 行 —— `title = 学习内容标题`（**不加任何「回填」等字样**）、`detail = ''`、`status = 'done'`、`source_type = 'manual'`、`origin_ref = 'learning:<materialId>:<sectionId>'`、`planned_start = 本次学习会话开始时刻（当日分钟）`、`planned_end = 触发时刻`（同分钟则 +1，保证 `planned_end > planned_start` 的仓储校验）。幂等键 = **(date, materialId, sectionId)**：同一��同节当天只写一条；换一天再学同一节**会**再记一条（学习进度本就按天记）。写入经 `packages\core_data\lib\src\repositories.dart` 新增的 `PlanItemRepository.createLearningBackfill(...)`（A2 写集**扩展一行**），桌面侧只调仓储公开方法。

---

## §4 写集表（R1：行内路径独占；越界 = 回滚）

| Task | Owner | 独占写集 |
|---|---|---|
| **A1** 意见3 + 意见2（网格复选框 / 打卡回填时段 / 去徽标 / 打卡与循环底色 / 来源标记机制） | worker-A1 | `apps\desktop\lib\src\widgets\ledger_checkbox.dart`；`apps\desktop\lib\src\widgets\timeline\day_grid.dart`；`apps\desktop\lib\src\widgets\timeline\slot_state.dart`；`apps\desktop\lib\src\theme\theme_tokens.dart`；`design-demos\TOKENS.md`；`packages\core_data\lib\src\repositories.dart`；`packages\core_data\lib\src\recurring.dart`；`packages\core_db\lib\src\tables.dart`；`packages\core_db\lib\src\migrations.dart`；`apps\desktop\test\**`（仅 A1 触及的既有测试文件 + 新增 `apps\desktop\test\b44_day_grid_visual_test.dart`）；`packages\core_data\test\**`（仅 A1 触及的既有测试 + 新增 `packages\core_data\test\b44_habit_backfill_time_test.dart`）；`packages\core_db\test\**`（除 `b43_learning_seed_test.dart`） |
| **B** 意见1（心态页两组折线 + 去除备注/近30天） | worker-B | `apps\desktop\lib\src\pages\mood_page.dart`；`apps\desktop\lib\src\providers_p1.dart`；`packages\core_data\lib\src\mood_dimensions.dart`；新增 `apps\desktop\test\b44_mood_curves_test.dart`；新增 `packages\core_data\test\b44_mood_dimension_agg_test.dart` |
| **B（补录，控制器追认）** | worker-B | `apps\desktop\test\b43_b_forms_chart_mood_test.dart`（见 §10.3：AC1 必挂的既有断言，改动 17 行） |
| **C** 意见5（文章重写） | worker-C | `docs\learning\actlog_guide.md`；`apps\desktop\assets\learning\actlog_guide.md`；`packages\core_db\lib\src\learning_seed.dart`；`packages\core_db\test\b43_learning_seed_test.dart`；新增 `packages\core_db\test\b44_learning_guide_test.dart` |
| **A2** 意见4（右栏学习计划列表 + 学习回填） | worker-A2（**A1 完成后再起**） | `apps\desktop\lib\src\app.dart`；`apps\desktop\lib\src\widgets\learning\learning_rail_panels.dart`；`apps\desktop\lib\src\data\learning_store.dart`；`apps\desktop\lib\src\widgets\learning\learning_study_view.dart`；`apps\desktop\lib\src\widgets\learning\learning_plan_section.dart`；l10n 四文件（`l10n_keys.dart`、`l10n/parts/learning.dart`、`test\l10n_harness.dart`、`test\l10n_base_test.dart`）；新增 `apps\desktop\test\b44_learning_backfill_test.dart` |
| **A2（补录-1，控制器追认，C11/C12/C13 扩展）** | worker-A2 | `apps\desktop\lib\src\widgets\timeline\slot_state.dart`（C12：学习来源行 `kind=done`，`isBackfill` 对 `learning:` 来源不生效；**不得回退 A1 改动**）；`packages\core_data\lib\src\repositories.dart`（C13：新增 `PlanItemRepository.createLearningBackfill(...)`；**不得回退 A1 改动**）；新增 `packages\core_data\test\b44_learning_backfill_test.dart` |
| **A2（补录-2，控制器追认，右轨面板数变更）** | worker-A2 | `apps\desktop\test\task61_l10n_shell_test.dart`（右轨面板由 **5 → 6**，`_zhPanelTitles` / `_enPanelTitles` 为**逐字等值**断言，必同步；该文件同时被 `l10n_*` 计数口径间接约束） |
| **A2（补录-3，控制器追认，学习页承接）** | worker-A2 | `apps\desktop\lib\src\pages\learning_page.dart`（仅当承接 `studyNow` 意图或 60 秒计时触发点确需改动时；**不得回退 A1/B 改动**） |

**串行约束**：A1 与 A2 均需 `day_grid.dart` / `slot_state.dart` / `theme_tokens.dart` / `repositories.dart` ⇒ A2 必须在 A1 完成并合入后启动，且**不得回退** A1 的改动。
**l10n 约束**：A2 独占 l10n 四文件；A1、B、C 禁止触碰。
**控制器可写**：仅 `docs\**`（本计划、`docs\B1_验收记录.md` 等）、`progress.md` / `handoff.md`、`reports\**`、`AGENTS.md`、git 元数据。控制器**不得**修改 `apps\**` 与 `packages\**`（R1）。

---

## §5 各 Task 验收判据（worker 必须逐条自证）

### A1（意见3 + 意见2）
- **AC1 单圆圈**：网格内未完成条目渲染为**单个圆形**勾选控件（无外方框），已完成为同形圆（filled/✓）；`LedgerCheckbox` 的**默认形态逐字不变**（其余调用点与既有断言全绿）。
- **AC2 回填时段**：打卡回填新建行 `planned_end = 传入的打卡时刻（当日分钟）`、`planned_start = max(0, end - 15)`；已有回填行时**不覆盖**用户编辑过的时段；打卡时刻由调用方显式传入。
- **AC3 无徽标**：网格不再渲染「习惯回填」文本；`find.text('习惯回填')` 在网格中 0 命中（既有断言 `p1_e2e_test.dart:266` 同步更新）。
- **AC4 底色可辨**：新增 `slotHabitCheckin` / `slotRecurring` / `slotLearning` 三个 token（含深色档）+ `design-demos\TOKENS.md` 同步；四类槽位底色两两不相等（测试断言 hex 不等）。
- **AC5 来源标记**：循环任务物化的计划项携带 `origin_ref='recurring:<id>'`；`GridEntry` 能据此解析来源；学习前缀 `learning:` 的解析通道已就绪（供 A2 使用，**A1 不写学习回填逻辑**）。
- **AC6 迁移**：schema 8 → 9，`addColumn` 可空 `origin_ref`；旧库升级后可读写；新增迁移测试。
- **AC7 回归**：A1 触及的既有测试全部更新并通过；新增测试覆盖 AC1/AC2/AC3/AC4/AC5/AC6。
- **AC8 自检**：`flutter analyze` 在 `apps\desktop` 逐字 `No issues found!`；`dart analyze` 在 core_data / core_db 逐字 `No issues found!`；`dart test` 在 core_data / core_db 全绿。

### B（意见1）
- **AC1 移除**：`mood-page-note`（备注）与 `mood-page-curve` / `mood-page-curve-empty`（近 30 天）两个模块**不再渲染**。
- **AC2 日组折线**：3 条线（履约负责 / 高效高质 / 积极思维），逐日点，缺评分处断线。
- **AC3 周组折线**：2 条线（自我效能 / 利他贡献），按周聚合。
- **AC4 口径**：数据来自真实评分（复用 `scoreMoodDimensionsOfDayLog`），与写入页口径一致；周维度聚合规则写进代码注释并在测试中钉死。
- **AC5 可读**：图例、坐标轴、空态可见；与现有暖色主题协调。
- **AC6 无 l10n 改动**：不触碰 l10n 四文件（mood_page 现有 0 处 l10n，沿用硬编码风格）。
- **AC7 测试**：新增测试覆盖两组折线与两模块移除；既有 mood 相关测试全绿。

### C（意见5）
- **AC1 内容**：文章重写，**纳入个人蓝图规划 / 习惯管理 / 待办事项管理 / 复盘**四大块，并明确写出「模块之间如何联动让填写、记录、复盘更便捷」；不再以五项管理为唯一骨架（不得让读者觉得是《五项管理——行动日志》电子版）。
- **AC2 双份一致**：`docs\learning\actlog_guide.md` 与 `apps\desktop\assets\learning\actlog_guide.md` **逐字节一致**（sha256 相同）。
- **AC3 种子同步**：`learning_seed.dart` 的 `learningSeedActlogGuideSha256` / `learningSeedActlogGuideBytes` / 5 条分节标题常量与新文件实测值**逐字一致**；分节标题与文章小节一一对应。
- **AC4 测试**：`packages\core_db\test\b43_learning_seed_test.dart` 通过（必要时更新断言值），并新增内容一致性测试（双份 sha256 相等 + 种子常量等于实测值）。
- **AC5 门槛**：`dart analyze` + `dart test` 在 core_db 全绿。

### A2（意见4）
- **AC1 右栏面板**：日志主页面右栏新增「学习计划」面板，列出已加入学习计划的学习内容，每行显示**学习内容标题** + 「学习」按钮。
- **AC2 跳转**：点「学习」切到学习页并定位到该内容（复用 `LearningPageController.studyNow`），并能处理 `ShellHost._nav` 切换。
- **AC3 自动回填**：学习页停留 **> 60 秒** 或点击「标记本节已学完」⇒ 在日志主页面写入一条学习回填：`plan_item.title = 学习标题`（**不追加「回填」等字样**）、`status='done'`、`origin_ref='learning:<materialId>:<sectionId>'`、底色为 `slotLearning`。
- **AC4 幂等**：同一 `material + section` 只回填一次（重复进入 / 重复标记不重复写）。
- **AC5 计时**：新增计时能力（内存态即可，但须在离开学习页/标记完成时也做一次判定）。
- **AC6 l10n（C10 优先零新增）**：**默认不新增任何 l10n 键** —— 右栏面板标题复用 `learningPlanModuleTitle`（zh「学习计划」/ en「Learning Plan」）、按钮复用 `learningTabStudy`（zh「学习」/ en「Study」）、空态复用 `learningPlanAdd`；**只有**既有 getter 确实无法表达时才走「4 文件手续」（`l10n_keys.dart` 常量 + `byGetter`、`l10n/parts/learning.dart` zh/en、`test\l10n_harness.dart` 登记表、`test\l10n_base_test.dart` 计数：普通 getter 改 `:28/:29/:132`，插值 getter 改 `:45` 并补 `:46-123` 名字集合）。
- **AC7 测试**：新增测试覆盖面板渲染、跳转触发、回填写入、幂等。

---

## §6 门禁（R2，收口前必跑，数字必须逐字相等）

```powershell
$ErrorActionPreference = 'Stop'
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
# 跑前必须 Move-Item 改名挪走（不删）：
#   apps\desktop\build\test_cache\build → apps\desktop\build\test_cache\build_stale_b44gate_<ts>
& 'F:\soft\flutter\flutter\bin\flutter.bat' analyze            # 期望逐字 No issues found!
& 'F:\soft\flutter\flutter\bin\flutter.bat' test --reporter compact   # desktop 全量
# core_data / core_db / core_domain 用 dart.bat analyze / test
```

- **基线（改动前）**：desktop **+1369** / core_data **+318** / core_db **+158** / core_domain **+94**（B43 终判 `reports\task51-gate\summary.txt`，`RUN_AT=2026-12-03 00:31:59`）。
- **改动后**：desktop = 1369 + 本批新增用例数（取 compact 输出**末尾** `+(\d+)`；静态扫 `testWidgets(` 不算数），其余三包同法。
- 越界比对：`VIOLATIONS=0`、`OUT_OF_SET=0`；`.ps1` 全 ASCII / CRLF / 无 BOM（`PS1_ASCII_VIOLATIONS=0`）。

## §7 出包 / 装机 / 取证（R3、R5）

1. `flutter build windows --release`（**必须在 `apps\desktop` 目录内跑**）→ `tools\build\make_installer.ps1 -Version '1.2.9'`（该脚本 `:16` 默认 `1.0.0`，**必须显式传版本号**；它只打包不编译）。
2. 旧包 `Move-Item` 改名归档到 `reports\_release_archive_b44\`；`release\` 顶层 exe 计数恒为 **1**。
3. 装机前 `Get-Process actlog | Stop-Process -Force`；静默安装；核对 `INSTALLED_APPSO_SHA16 == BUILD_APPSO_SHA16`、`USERDATA_HASH_SAME=1`。
4. 打包态真机取证：复用 `reports\b43-capture.ps1` 与 `reports\b43-closeout\b43-capture4.ps1`（三模式 probe/isoprobe/steps；窗口几何强制 **2472×1551**；取帧用 `GetDC(child)+BitBlt`，**不得**对顶层窗口 `PrintWindow`；**必须真实鼠标点击**切页，键盘注入无效；破坏性交互走 `--data-dir=reports\b43-closeout\sandbox`）。硬判据：**0 空白帧**（每帧采样颜色数 ≥ 8），`CAPTURE_VERDICT=PASS`。
5. 关键帧另存 `docs\evidence\b44\INDEX.md`（逐文件：原路径 + 字节数 + sha256 前 16）——`reports\` 被 `.gitignore` 忽略。
6. **本轮不做** git tag / 站内替换 / GitHub Release（R3/R8，需用户当轮明确授权）。

## §8 台账与文档（R6、R7）

- 台账只走 `docs\relay\relay-ledger.ps1`：`-Action status` → 取 sha256 → 写 patch JSON（单键 `notes_append`）→ `-DryRun`（须 `LEDGER_CAS_OK` / `LEDGER_RULES_OK` / `verified=true`）→ `-Action commit -ExpectSha256 <sha> -Patch <file>`。**不改** `status`/`current_stage`/`max_stages`/`stages`/`sessions`（链已 `cap_reached=true`）。
- 台账条目正文自带完整背景·目标·进度·计划·裁决；具体值（节号/字节数/sha/测试数/包名/行号）**当场回读盘上产物**，落盘后再独立回读复核。
- 复选框只由控制器打：`- [ ] ` → `- [x] ` 长替换，改后字节数不变、sha16 当场重测。
- 交接产物：**handoff 文档落盘 `docs\handoff-b44-20261203.md`**（含背景/目标/进度/下阶段 + 已验证·推断·未验证 + 证据路径 + 本轮工具坑）+ **一句话接力 prompt 写在最终回答正文**（不另建 prompt 文件；prompt 只给指针、不复述 handoff 内容、给完整路径）。

## §9 已知易碎点（实现时须正面处理）

1. `ledger_checkbox_test.dart:9-11` 的 `_boxFinder()` 取「第一个子孙 Container」⇒ 单圆圈实现若在网格侧包壳，不要让共享控件的默认结构变化。
2. `b25_day_grid_label_optical_test.dart:65` 的 `_kRuleCoverage=0.9` 显式假设 22×22 **方框**是满宽直线 ⇒ 改圆后必须更新该测试的判据（不能只改断言数值绕过）。
3. `slotHabit` 被 `mood_page.dart:361`、`habit_manager_page.dart:359` 复用 ⇒ 新配色走新 token，不动旧 token 语义。
4. `p1_e2e_test.dart:266` 断言「习惯回填」存在 ⇒ 必须改为不存在并同步。
5. 活库含大量历史脏行（`B39FIXTURE`/`B40FIXTURE`/多条「早会」）⇒ 判回填行是否新建要用 `is_habit_ref=1 AND source_type='habit'` 精确过滤，不能靠标题猜。
6. 「点选后选中环出现」类断言必须过 ~480ms 假时钟（hold 手势竞技场），参考 `b23_timeline_test.dart:95-104` 的 `_settle`。
7. 静态扫 `testWidgets(` ≠ 运行期用例数；门禁只认 compact 输出末尾的 `+(\d+)`。
8. 种子 `INSERT OR IGNORE` + 固定 id ⇒ 改文章常量只影响新库 / 新安装。
9. 工作区当前有**未提交**改动：`AGENTS.md`、`docs\handoff-b43-20261202.md`（B43 收尾）+ 未跟踪 `docs\evidence\` + 未跟踪中文名文件 `docs\行动日志说明（五项管理·行动日志）.md`（用户素材，**不删不改不提交**，登记为已知边界）。
10. `migrations.dart` 的 `currentSchemaVersion = 8` ⇒ 本批加列后为 9；`packages\core_db\test\migration_test.dart` 可能断言版本号，需同步。

---

## §10 执行记录（控制器运行时补录）

### §10.1 Task B 已交付（2026-12-03，worker-B，session `mvs_f004ed4076694e848dbf44b9b3b66a0c`）
- 落盘改动：`packages\core_data\lib\src\mood_dimensions.dart`（新增 `MoodDimensionPoint` :315 / `moodWeekStartOf` :336 / `moodDailyDimensionPoints` :351 / `moodWeeklyDimensionPoints` :390）、`apps\desktop\lib\src\providers_p1.dart`（新增 `MoodDimensionHistory` + `moodDimensionHistoryProvider`，原 `moodHistoryProvider`/`MoodDayPoint` 未动）、`apps\desktop\lib\src\pages\mood_page.dart`（删 `_CurveSection` / `_MoodCurvePainter` / 备注块；新增 `_MoodCurveSection` + `MoodCurvesPainter`；新 key `mood-page-curve-daily` / `mood-page-curve-weekly` / 各自 `-empty` / `mood-page-legend-*` / `<curveKey>-yaxis` / `-x-first` / `-x-last`）、新增 `apps\desktop\test\b44_mood_curves_test.dart`（2 例）、新增 `packages\core_data\test\b44_mood_dimension_agg_test.dart`（**12** 例）。
- worker 自证：core_data `dart analyze` 逐字 `No issues found!`、`dart test` `+330` 全绿；desktop `flutter analyze` 逐字 `No issues found!`；`flutter test b44_mood_curves_test.dart b43_b_forms_chart_mood_test.dart` `+6` 全绿；`nav_shortcut_test.dart` `+4` 全绿。
- 控制器独立复核（盘上实测）：两个新文件存在（9,209 B / 7,620 B，聚合测试实为 **12** 例）；`mood_page.dart` 已无 `mood-page-note` / `mood-page-curve` / `mood-page-curve-empty`；四个新聚合函数在位；新 key 齐备。
- **数字警告**：B 的 `+330` 系与 A1 并发改动**同期**读取，**非权威值**；权威数字在收口门禁统一复跑时取（§6）。
- 周聚合口径（已写进代码注释 + 测试钉死）：ISO 周（周一 00:00 起 7 天），桶名 = 该周周一 `YYYY-MM-DD`；桶内取**已评出分的天**的算术平均，**未评的天不进分母**（绝不补 0）；整周未评 ⇒ `null` ⇒ 断线。

### §10.2 对 §2 两条实测事实的订正（被 worker-B 实测推翻，控制器认账）
1. 「`mood_page.dart` 当前 0 处 l10n 使用」**不成立**：该页用 `AppLocalizations` getter（`final AppLocalizations t = ref.watch(appLocalizationsProvider);` 后 `t.xxx`），**不是** `l10n.` 前缀；控制器当时的 `l10n\.\w+` 正则误判为 0 处。B 已按「复用既有 getter、零新增、不碰 l10n 四文件」执行，AC6 实质满足。
2. 心态维度分值落库区间是 **0..10**（`packages\core_data\lib\src\mood.dart:15-18` `moodScoreMin=0 / moodScoreMax=10`，写入面 `mood_section.dart:360` 渲染 0..10 共 11 档），**不是维度卡显示的 5 点阵** ⇒ 折线纵轴取 0..10（否则 6..10 被截顶）。B 已按 0..10 实现并写进注释与测试。

### §10.3 写集表补录（控制器追认，R1）
| Task | Owner | 独占写集（补录） |
|---|---|---|
| **B（补录）** | worker-B | `apps\desktop\test\b43_b_forms_chart_mood_test.dart` —— 既有测试 `:288-293` 断言「备注 / 曲线」存在，按 AC1 必挂；实际改动仅 2 处断言 `findsOne`→`findsNothing` + 补 2 个新空态 key + 文件头注释（diff 17 行）。worker 在回执中主动报出，控制器据此追认；**属先改后报，已在此留档**。 |

### §10.4 遗留登记（B 未改，超出 AC，诚实登记）
- `_DimensionCard` 的分数点阵仍是固定 5 点，分值 6..10 时 5 点全亮，与 0..10 口径不一致（B43 遗留展示问题）；本批 AC 只覆盖折线 ⇒ 建议另开条目。
- `moodHistoryProvider` / `MoodDayPoint` 现无 UI 调用方（按 R4 不删既有 API，保留未删）。
- B 未跑 desktop 全量 `flutter test`（按派工禁令），全量数由控制器收口时统一取。

### §10.5 A2 派工、门禁基线前移与现场快照（控制器）
- **A2 写集补录（R1：先补后派）**：控制器先在 §4 追加 3 行，再起 worker-A2 ——「补录-1」`apps\desktop\lib\src\widgets\timeline\slot_state.dart`（C12）+ `packages\core_data\lib\src\repositories.dart`（C13）+ 新增 `packages\core_data\test\b44_learning_backfill_test.dart`；「补录-2」`apps\desktop\test\task61_l10n_shell_test.dart`（右轨面板 5 → 6 必改，标题为逐字等值断言）；「补录-3」`apps\desktop\lib\src\pages\learning_page.dart`（承接 `studyNow` 意图 / 计时触发点）。worker-A2 = session `mvs_abc32eacea0948338c20e6c18442904d`，task `bg_c387a189-ad6a-4aab-b946-100700742c16`，模型 `custom_provider:provider-aa5659/deepseek-v4.1-flash-1017` + effort `high`。
- **AC6 修订（消除与 C10 的冲突）**：原 AC6 写「按 4 文件手续新增 l10n getter」，与 C10「零新增」互相矛盾 ⇒ 改为 **C10 优先零新增**（复用 `learningPlanModuleTitle` / `learningTabStudy` / `learningPlanAdd`），确需新增时才走 4 文件手续并同步 `l10n_base_test.dart` 计数。
- **门禁路径登记核查（结论：登记脚本无需改）**：实测 `reports\task51-gate.ps1` 的 `$patterns` 基线**已覆盖** A2 全部路径 —— `apps/desktop/lib/src/app.dart`(:151,:572)、`apps/desktop/lib/src/pages/learning_page.dart`(:548)、`apps/desktop/lib/src/widgets/learning/*`(:549)、`apps/desktop/lib/src/widgets/timeline/*`(:274)、`apps/desktop/test/task61_l10n_shell_test.dart`(:539)、`apps/desktop/test/task61_*.dart`(:264)、`apps/desktop/test/l10n_*`；而 `packages\core_data\lib\src\repositories.dart` 与 `packages\core_data\test\b44_learning_backfill_test.dart` 已在 `reports\b44-register-gate-patterns.ps1` 的 `$pkgPaths` 内 ⇒ 两份登记脚本**无需追加任何路径**（只登路径、不改判据）。
- **门禁基线前移**：`$baseline` 1352 → **1369**（沿用 596→1255→1352 的「批次基线」约定，使 `DESKTOP_DELTA` 只报本批增量），两行注释同步改写；改后回读 `LEN=45443 / NON_ASCII=0 / BOM=0 / CRLF=887 / LFONLY=0`。
- **包级用例数实测（控制器自跑，非 worker 自报）**：`core_db` = **171**（EXIT=0；B43 收口值为 158 ⇒ +13，本批新增 `b44_origin_ref_migration_test.dart`、`b44_learning_guide_test.dart` 两个文件并同步了 6 个既有迁移测试文件的版本断言；**逐文件差额未逐项归因**，此处只登记权威总数）、`core_domain` = **94**（EXIT=0，不变）。⇒ `$expect`：`core_db.test` 158 → **171**；`core_domain.test` 94 保持；`core_data.test` 待 A2 落地后复测再填（B43 收口值 318）。
- **现场快照（出包/取证前）**：`release\` 顶层 exe 计数 = **1**（`actlog-Setup-1.2.8_20261203-003327.exe`，23,057,044 B ⇒ R3 满足）；`actlog` 进程 **1 个**（PID 159772，装机前须 `Stop-Process -Force`）；`apps\desktop\build\test_cache\build` **存在**（跑门禁前须 `Move-Item` 改名挪走，不删）；HEAD = `aa4d823`；`git status --porcelain -uall` = **49** 行。
- **B43 遗留阻塞解除**：实测 `LogonUI` 进程数 = **0** ⇒ 控制台**已解锁**（B43「打包态像素证据」当时的阻塞条件消失）⇒ 本轮可一并执行打包态取证。

### §10.6 出包/装机/取证装置就位（控制器，A2 仍在跑时预先备好）
- **出包脚本**：已生成 `reports\b44-build.ps1`（由 `reports\b43-build.ps1` 派生，版本 1.2.8 → **1.2.9**、日志目录 `reports\b44-build`、缓存挪走名 `build_stale_b44_`、新增**旧安装包归档**步骤：`Move-Item` 把 `release\` 顶层 exe 挪到 `reports\_release_archive_b44\`，保证 `release\` 顶层 exe 计数恒为 1（R3））。回读：**bytes=4177 / NON_ASCII=0 / BOM=0 / CRLF=98 / LFONLY=0 / `[scriptblock]::Create()` 解析通过**。
- **装机脚本**：直接复用 `reports\b43-closeout\b43-install.ps1`（无版本耦合）——先 `Stop-Process -Force` 杀 actlog 进程，再以 `ProcessStartInfo` 跑 NSIS `/S`，前后对比 `userdata\actlog.db` 的 SHA256，核对 `INSTALLED_APPSO_SHA16 == BUILD_APPSO_SHA16` 与 `USERDATA_HASH_SAME=1`。
- **取证装置**：`reports\b43-closeout\b43-capture4.ps1`（参数 `Root/Exe/OutDir/Mode(probe|steps|isoprobe)/StepFile/MinColors/DataDir`）。步骤文件 schema（实测自脚本解析逻辑）：`{ id, wait, shot, nav, click:[x,y], wheel:[dx,x,y], wy, drag:[x1,y1,x2,y2], key }`；`nav` 按名点侧栏，坐标取自 nav-map。
- **nav-map（B43 实测，2472×1551 几何下沿用）**：`log` (110,242) / `todo` (110,314) / `habit` (110,383) / `blueprint` (110,453) / `goal` (110,524) / `project` (110,594) / **`learning` (110,663)** / `calendar` (110,732) / **`mood` (110,803)** / `settings` (110,1486) ⇒ B44 取证需覆盖 `mood`（意见1 双折线）与 `learning`（意见4 学习页/回填），`log`（意见2/3 网格与底色）。
- **A2 进度快照（写集内文件已落盘改动）**：`app.dart`、`data\learning_store.dart`、`widgets\learning\learning_rail_panels.dart`、`widgets\learning\learning_study_view.dart`、`widgets\timeline\slot_state.dart`、`packages\core_data\lib\src\repositories.dart` 均已出现修改（与 §4 A2 写集一致，未见越界文件）。

### §10.7 终版门禁 / 出包 / 装机 / 取证 / 证据归档（控制器实测，2026-12-03）
- **门禁首跑**：四包 analyze 逐字 `No issues found!`；计数**全部达标**（`DESKTOP_TESTS=1382` / `CORE_DATA_TESTS=340` / `CORE_DB_TESTS=171` / `CORE_DOMAIN_TESTS=94`），但 `VIOLATIONS=6` / `OUT_OF_SET=10` —— 列出的 10 条**全是 B44 新增路径** ⇒ 定性为**门禁白名单未登记**，**不是**代码回归。
- **路径登记**：`reports\b44-register-gate-patterns.ps1`（`PATTERNS_REGISTERED=1` / `PKG_ALLOWED_ADDED=5` / `LEN 45443→47076` / `CRLF=920` / `LFONLY=0` / `BOM=0` / `NON_ASCII=0`）；控制器再补两处（`$pkgAllowed` 末尾追加 `'packages/core_data/lib/src/mood_dimensions.dart'`；`$patterns` 的 `'docs/b44-*'` 后追加 `'docs/handoff-b44-*'`）⇒ 改后回读 `PARSE=OK / LEN=47187 / NON_ASCII=0 / BOM=0 / CRLF=920 / LFONLY=0`。
- **终版门禁**：`GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `DESKTOP_TESTS=1382`（基线 1369 ⇒ `DESKTOP_DELTA=13`）/ `CORE_DATA_TESTS=340` / `CORE_DB_TESTS=171` / `CORE_DOMAIN_TESTS=94` / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0`（权威读数 `reports\task51-gate\summary.txt`）。
- **出包**（`reports\b44-build.ps1 -Version 1.2.9`，后台任务 `bg_5e5f2932-c17e-4e6e-a361-11dec30fe7e5`）：`BUILD_EXIT=0` / `BUILD_STAGE=PASS` / `BUILD_VERDICT=PASS` / `PACKAGE_EXIT=0` / `makensis_exit=0` / `RELEASE_TOP_EXE_COUNT=1`；构建树 `actlog.exe` 484,352 B / sha16 `9CFD9C29AE226B62`、`data\app.so` 9,995,144 B / sha16 `82928F8C58161163`；新包 `release\actlog-Setup-1.2.9_20261203-124719.exe` **23,070,778 B** / sha16 `680FAB7687A3C0FB`；旧包 1.2.8 已 `Move-Item` 归档到 `reports\_release_archive_b44\`（R4 未删）。
- **装机**（`reports\b43-closeout\b43-install.ps1`）：**首跑失败** —— 旧 `actlog` 进程 PID 159772 占用 `userdata\actlog.db`，脚本**先哈希 userdata 再杀进程** ⇒ `Get-FileHash` 报「being used by another process」；先 `Stop-Process -Force` 后重跑 ⇒ `INSTALLER_EXIT=0` / `INSTALL_ELAPSED_S=6.8` / `PAYLOAD_MATCH=1` / `USERDATA_HASH_SAME=1`（前后 sha256 均 `9EE988D43DA73AAF7B7964D208328A89EBCBDCB6D807966A5D4E2D0A6BB939D8`）/ `INSTALLED_APPSO_SHA16=82928F8C58161163` / `INSTALLED_APPSO_BYTES=9995144` / `INSTALLED_EXE_SHA16=9CFD9C29AE226B62` / `INSTALL_VERDICT=PASS`。
- **打包态取证**（`reports\b43-closeout\b43-capture4.ps1 -Mode steps`，后台任务 `bg_c0c74c35-faf6-44ce-a74d-e8537b411988`）：`DPI_AWARE_SET=True` / `DESKTOP=Default` / `SCREEN=3840x2160` / `CHILD_RECT=52,20 2472x1551` / `GEOMETRY_OK=1` / `NAV_LAYOUT=side`；13 帧全部 `OK=True`，采样颜色数 101–142，`FRAME_TOTAL=13` / `FRAME_UNIQUE_SHA=9` / `FRAME_BLANK_COUNT=0` / `CAPTURE_VERDICT=PASS`；nav 命中 `log→110,242` / `mood→110,803` / `learning→110,663`。
- **像素肉眼复核**（控制器逐帧读图）：`b44-01-log.png` 右栏出现「学习计划」面板（两行「用日志帮助精进 —— actlo…」/「100小词走天下」，各带「学习」按钮）、网格行前为**单个圆圈**、习惯行浅绿底色与循环任务行不同、**无「习惯回填」徽标**、右栏共 6 块面板（与 `task61_l10n_shell_test.dart` 的 6 面板断言一致）；`b44-07-mood.png` 每日 3 卡 + 每周 2 卡，**「备注」与「近 30 天」两个模块均已消失**；与 `docs\evidence\b43\b43-04-mood-page.png` 构成前后对比。
- **沙箱补拍（曲线实绘）**：真实库近 30 天有 `day_log` 行但 `mood_*` **全为 NULL** ⇒ 真实库帧只显示空态文案、**曲线本体不会被像素覆盖**。新增 `reports\b44-closeout\b44-seed-mood.py`（只读拷贝真实库到 `reports\b44-closeout\sandbox\actlog.db` 副本，写入 61 天 `mood_1..mood_8`）＋ `reports\b44-closeout\b44-steps-sandbox.json`（log → mood → 2 次滚轮），以 `--data-dir=<沙箱>` 启动打包态补拍：4 帧全 PASS、`b44-s02-mood.png` 颜色数 149，**每日 3 线 + 每周 2 线实际绘出**（x 轴 2026-11-04→2026-12-03 / 2026-11-02→2026-11-30）。**用户真实库零写入**。
- **证据归档**（`reports\b44-evidence.ps1`）：`EVIDENCE_COPIED=5` ⇒ `docs\evidence\b44\{5 png + INDEX.md}`，`INDEX.md` 逐文件记录原路径 + 字节数 + sha256 前 16。
- **遗留登记**（同时写入 handoff §9.3 与台账）：① 存量已物化循环任务行无 `origin_ref` ⇒ 不会自动变新色；② 种子 `INSERT OR IGNORE` ⇒ 存量库文章不覆盖；③ `_DimensionCard` 5 点阵与 0..10 口径不一致（B43 遗留）；④ `moodHistoryProvider` / `MoodDayPoint` 无 UI 调用方（R4 未删）；⑤ A2 回执 AC2「定位到该内容」本批**未新增**断言；⑥ `task51-gate.ps1` 的 `$expect` 块上方 B43 旧注释数字未改写；⑦ 真实库 `mood_*` 全 NULL ⇒ **用户本机当前看不到折线**，需先评心态分；⑧ 打包态**未**做「学习停留 1 分钟 ⇒ 回填」的长时取证。
- **交接产物**：`docs\handoff-b44-20261203.md`（12 节完整结构）+ 一句话接力 prompt 写在最终回答正文（**不另建 prompt 文件**）。
- **复选框**：本计划**未设任何 `- [ ] ` 复选框**（AC 与裁决均以编号条目呈现）⇒ R6 的「长替换打勾」在本批**无适用对象**（**不是漏打**）。
