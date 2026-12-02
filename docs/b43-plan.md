# B43 派工契约（2026-12-02）

> 本文件是 B43 批次**唯一实现契约**。所有 worker 必须先读本文件，再读源码。
> 真源：`AGENTS.md`（铁律 R1–R9）。控制器不得改 `apps\**` / `packages\**`（R1）。

---

## 0. 本批次目标

### 0.1 用户 2026-12-02 当轮亲列 7 条反馈（原话要点）

| # | 用户原话要点 | 交付目标 |
|---|---|---|
| ① | 「已经新建了周习惯，可以进行测试」 | 周习惯「按周」桶的**打包态像素样本**（补 B42 遗留） |
| ② | 「建立的新习惯，要和日志主页面形成联动，自动添加到主页面右边栏习惯列表中，且无论在哪个位置打卡，都可以形成联动，应关联数据库中相同的字段。并且打卡要在打卡时段自动回填到日志中。」 | 习惯 ↔ 日志主页面联动；右栏习惯列表自动收录新建习惯；任一处打卡三处一致；打卡在打卡时段自动回填到日志 |
| ③ | 「在日志主页面，添加新的习惯、待办，应该和习惯、待办页面中添加、编辑新习惯、待办的字段相同、格式相同，关联数据库相同字段，同步变化。」 | 日志主页面新增习惯/待办入口，字段与格式与专页**一致**，同库同字段 |
| ④ | 「在日志中，勾选待办，在右边栏和待办页面，也同步显示待办已经完成，状态要同步。」 | 主区勾选待办 ⇒ 右栏 + 待办页同步显示已完成 |
| ⑤ | 「在习惯页面，不同习惯的折线图，应该分开。在图片区上部，显示不同习惯的按钮，进行切换。切换按钮只显示习惯文本内容，不用显示"按周"、"按日"等，这些体现在图中。」 | 习惯记录图谱按习惯分开 + 图上方切换按钮（只显习惯文本） |
| ⑥ | 「日志中的计划、回填内容，可以选中后点击键盘 delete 或拖出图表区进行删除。」 | 计划/回填条目：选中 + Delete 键删除；或拖出图表区删除 |
| ⑦ | 「撰写一份类似参考文献的《用日志帮助精进 ——actlog必读》的文章，去除AI味，逻辑清晰，重点突出，充分体现使用我们这个软件对个人自我管理和提升的价值，放入学习栏目中，并且添加为学习计划，分为合适的3-5节。」 | 文章入库学习栏目 + 挂学习计划（分 5 节） |

### 0.2 上一轮 handoff §8 遗留（本批一并做）

- **「心态」页正式设计**（当前仅 53 行占位页 `apps\desktop\lib\src\pages\mood_page.dart`）。
- **周习惯「按周」桶打包态像素样本**（= 上表 ①，控制器收口阶段取证）。

---

## 1. 写集表（R1 硬约束：写集外任何改动 = 违规）

### 控制器（root session，唯一能写下列路径的角色）
```
docs\b43-plan.md                    （本文件）
docs\learning\actlog_guide.md        （文章正文，控制器亲笔）
docs\handoff-b43-20261202.md        （收口 handoff）
docs\relay.json                     （仅 notes_append，先 dry-run）
reports\**                          （门禁、取证脚本与产物）
AGENTS.md                           （§7 回填）
```
控制器**不得**改 `apps\**` / `packages\**` 任何文件。

### Worker A —— 数据层 + 学习资料入库（`packages\**` + 学习正文链路）
```
packages\core_data\lib\src\repositories.dart        （HabitRepository 打卡回填联动 / Todo 读取辅助）
packages\core_data\lib\src\learning.dart            （如需补正取文/资料接口）
packages\core_data\test\b43_*.dart                    （新增）
packages\core_db\lib\src\learning_seed.dart          （新增栏目/资料/分节/计划种子）
packages\core_db\test\b43_*.dart                      （新增）
apps\desktop\lib\src\widgets\learning\learning_study_body.dart   （asset: 取文链）
apps\desktop\lib\src\data\learning_store.dart        （如需）
apps\desktop\pubspec.yaml                            （assets 声明 + 版本号）
apps\desktop\assets\learning\actlog_guide.md          （文章正文副本，从 docs 复制）
apps\desktop\lib\src\app_version.dart                （版本号）
apps\desktop\test\b43_learning_seed_test.dart         （新增）
```
> 允许新增 `packages\core_data\test\b43_*.dart`、`packages\core_db\test\b43_*.dart`、`apps\desktop\test\b43_*.dart`；每新增一个文件，**必须在报告里列出绝对路径**，控制器要登记进门禁脚本 `$patterns` + `$pkgAllowed`（`packages\` 下新文件**两处都要登记**）。

### Worker B —— 习惯图表 / 表单统一 / 今日页习惯联动 / 心态页（`apps\desktop`）
```
apps\desktop\lib\src\pages\habit_manager_page.dart
apps\desktop\lib\src\widgets\habits\habit_completion_chart.dart
apps\desktop\lib\src\pages\today_page.dart
apps\desktop\lib\src\providers_p1.dart                （活跃习惯 provider / 打卡联动失效）
apps\desktop\lib\src\app.dart                          （右栏装配：习惯面板改活跃习惯）
apps\desktop\lib\src\widgets\habit_quick_dialog.dart
apps\desktop\lib\src\widgets\quick_todo_dialog.dart
apps\desktop\lib\src\pages\mood_page.dart
apps\desktop\lib\src\widgets\mood_section.dart
apps\desktop\lib\src\l10n\l10n_keys.dart              （l10n 唯一 owner）
apps\desktop\lib\src\l10n\l10n_parts\*.dart           （本棒涉及的取值文件）
apps\desktop\test\l10n_harness.dart                    （同上）
apps\desktop\test\l10n_base_test.dart                  （同上，硬编码计数）
apps\desktop\test\b43_*.dart                          （新增）
```

### Worker C —— 计划/回填删除 + 待办勾选同步（`apps\desktop`）
```
apps\desktop\lib\src\widgets\timeline\day_grid.dart
apps\desktop\lib\src\widgets\timeline\todo_rail_panel.dart
apps\desktop\lib\src\widgets\timeline\plan_item_detail_dialog.dart
apps\desktop\test\b43_*.dart                          （新增）
```

### Worker D —— reconcile：学习种子引起的既有断言过期（`packages\core_db\test`）
```
packages\core_db\test\learning_v4_migration_test.dart
packages\core_db\test\learning_v6_migration_test.dart
packages\core_db\test\learning_v7_split_test.dart
```
> 起因：Worker A 在 `packages\core_db\lib\src\learning_seed.dart` 追加了 B43 学习种子（分类 3→4 / 资料 1→2 / 分节 100→105），使上述三个既有测试文件的 16 条断言过期。
> 这是**新增功能的必然连带**，不是回归。D **只**把这 16 条断言的期望值更新到**实测到的真实值**，**不得**放宽为「≥ 基线」，**不得**删断言，**不得**改 `learning_seed.dart`。

### 写集冲突检查（控制器已核对）
- A ∩ B = ∅、A ∩ C = ∅、B ∩ C = ∅（`l10n` 全部归 B；`pubspec.yaml` / `app_version.dart` 全部归 A）。
- **l10n 单点规则**：C 若需要新文案，**用 B 已加的 getter**（清单见 C7）；C **不得**改任何 `l10n` 文件。B 必须把 C 需要的 getter 一并加上。
- 三棒**可并行**。

---

## 2. 裁决（必须遵守；与源码冲突时以源码事实回报，不得臆造字段名）

### C1 习惯 ↔ 日志主页面联动（对应 ②）

- **右栏习惯列表**：现订阅 `habitsForTodayProvider`（= `habit.listScheduledFor(date)`）。本批改为**全部活跃习惯**（`habit.listActive()`）——「建立的新习惯自动添加到主页面右边栏习惯列表中」。
  - 新增 provider（建议名 `activeHabitsProvider`，放 `apps\desktop\lib\src\providers_p1.dart`）—— ✅ **该文件已列入 Worker B 写集表**（见 §1），B 直接实现。
  - 习惯管理页与右栏**共用同一个习惯列表 provider**，避免两套数据源。
- **「无论在哪个位置打卡都联动」**：三处打卡入口（习惯管理页、右栏、主区回填行）必须**走同一个仓储方法**（见 C2 的 `incrementCheckinAndBackfill`），且写库后**统一失效同一组 provider**：
  `habitProgressProvider` / `habitCheckinsProvider` / `habitManagerListProvider` / `habitManagerTodayCheckinsProvider` / `habitManagerRangeCheckinsProvider` / 新的活跃习惯 provider / `planItemsProvider`。
  ⇒ 三处显示的分子分母**必然一致**（同一 `habit_checkin.value`）。
- **打卡时段自动回填到日志（核心）**：
  - 「打卡时段」定义 = **今日该习惯的排程时段**：
    - 若该习惯今日已有排程（间隔型习惯 `materializeUpcoming` 未来 14 天 09:00–09:30）⇒ 用该时段；
    - 日频 / 每周指定几天 ⇒ 今日排程时段 = **09:00–09:30**（沿用既有 `autoPlanStartMinute` / `autoPlanEndMinute` 常量，**不新增 habit 列、不改 schema**）。
  - 行为（打卡 ⇒ 日志回填）：
    1. 查今日该习惯的**回填行**：`plan_item` 中 `source_type='habit'` AND `is_habit_ref=1` AND 日期 = 今日；
    2. **存在** ⇒ 把该行 `status` 置 `done`（并写 `result_note` = 打卡次数摘要）；
    3. **不存在** ⇒ 新建一条今日回填行：`title` = 习惯名、`result_note` = 打卡摘要、起止时刻 = 该习惯今日排程时段、`is_habit_ref=1`、`source_type='habit'`、`status='done'`。
  - **不得**新增 habit 表列、**不得**改 `docs\schema_v1.sql`（冻结件）、**不得**新增表。
  - 实现落点：`packages\core_data\lib\src\repositories.dart` 的 `HabitRepository` 新增方法（签名可微调，语义必须一致）：
    ```
    Future<double> incrementCheckinAndBackfill({required String habitId, required String date});
    Future<double> decrementCheckinAndBackfill({required String habitId, required String date});
    ```
    返回**新的打卡计数**；写库与回填**同一事务**（drift `transaction`）。
  - **撤销不自动回退回填行**：`decrement` 只减计数，**不**把回填行改回 planned（已回填是既成事实）。在 worker 报告里写明该口径。

### C2 日志主页面新增习惯/待办入口（对应 ③）

- 入口落点：`apps\desktop\lib\src\pages\today_page.dart` 的 `_TodayBody`（:110 起）——在 `_AddPlanItemBar`（手写一条）**附近**加两个入口按钮：「添加习惯」「添加待办」。
  - Key 建议：`today-add-habit` / `today-add-todo`。
- **字段统一（硬判据）**：
  - 习惯：日志页入口打开的表单，字段集必须与 `habit_manager_page.dart` 的 `_HabitEditorDialog`（:910 起）**逐字段一致**：名称、描述、频次单位（`frequencyUnit`）、频次次数（`frequencyTimes`）、排程、开始日期。
    ⇒ 落地方式（**二选一，B 自选并在报告说明**）：把 `_HabitEditorDialog` 抽成共用 widget 由两页共用；或把 `habit_quick_dialog.dart` 的字段集升级到与正式表单一致，并让**正式表单也走同一份 draft**。
    **禁止**出现「日志页字段比专页少」的情况。
  - 待办：日志页入口字段集必须与 `todo_pool_page.dart` 的新建表单**逐字段一致**：标题、到期日期、象限两轴（重要/紧急）。
    ⇒ 同样二选一：抽共用 dialog；或升级 `quick_todo_dialog.dart` 到一致字段集。
  - **同库同字段**：两处都必须调用**同一个仓储方法**（`repos.todo.create(...)` / `repo.createHabit(...)`），**不得**各自拼参数。
  - **同步变化**：因两处写同一张表的同一行 ⇒ 任一处编辑后另一处刷新即一致。刷新靠 `ref.invalidate` 对应 provider（不是重启）。
- **保存后行为**：待办保存后**加入今日计划**（与待办池页一致：`create` + `pullToPlan(today)`）；习惯保存后**出现在右栏习惯列表**（C1 的活跃习惯 provider）。

### C3 待办勾选三处同步（对应 ④）

- 主区勾选：计划条目中来源为待办的行（`plan_item` 由 `TimelineStore.createFromTodo` 生成）加勾选控件；勾选 ⇒ `TodoRepository.markDone(id)` / 取消 ⇒ `markUndone(id)`。
  - `markDone` **只写 `todo` 表**（不碰 `plan_item`）——**沿用既有语义，不得改**。
- 右栏 `TodoRailPanel`（`apps\desktop\lib\src\widgets\timeline\todo_rail_panel.dart`）：**新增「已完成」分组**，显示已完成待办（标题 + 完成标记）；数据源 = `todoPoolWithDoneProvider`（`providers_p1.dart`）——⚠ 该 provider 已在库中存在，**C 不得**改 `providers_p1.dart`（C 只**消费**它）；`providers_p1.dart` 属 **B** 写集。
- 待办池页：既有完成态显示**保持不变**。
- 勾选后统一 invalidate：`todoPoolProvider` / `todoPoolWithDoneProvider` / `slottedTodosProvider`。

### C4 习惯记录图谱按习惯分开 + 切换按钮（对应 ⑤）

- `habit_completion_chart.dart`：新增**按习惯过滤**能力（`buildHabitChartSeries` 增加可选 habitId 过滤参数，或新增 `buildSingleHabitSeries`）。
- 切换按钮行：`habit_manager_page.dart` 的图表区**上方**（现 `habit-chart-range-*` 选择段附近）加一排按钮：
  - **按钮文字 = 习惯文本内容**（习惯名），**不得**显示「按日」「按周」；
  - Key 建议：`habit-chart-switch-<habitId>`；
  - 「按日 / 按周」只体现在**图内**（沿用既有 `habit-chart-legend-unit-<habitId>` 单位标注）。
- 习惯表**无颜色列** ⇒ 单习惯图的线色用既有 `theme_tokens.dart` token，禁止新色板 / 第三方依赖。
- 空态、单习惯、多习惯三种情况都要有断言。

### C5 计划/回填条目删除（对应 ⑥）

- 两种删除方式**都走软删**（`PlanItemRepository.softDelete`，`packages\core_data\lib\src\repositories.dart:673` 附近）——**不得物理删**（R4）。
- **方式一（键盘）**：点条目 ⇒ 进入**选中态**（可断言的选中态样式 + Key）⇒ 按 `Delete` / `Backspace` ⇒ 弹**二次确认**（复用 `apps\desktop\lib\src\widgets\confirm_dialog.dart:23`，key `confirm-dialog-cancel` / `confirm-dialog-confirm`）⇒ 确认后软删。
- **方式二（拖出）**：把条目**拖出图表区边界** ⇒ 即时软删（不弹确认，符合「拖出即删」直觉）+ 右下角 notice 提示「已删除」。
  - 「图表区边界」= `DayGrid` 自身可绘制区域的边界（`day_grid.dart` 的 `DayGrid` widget 尺寸），拖出边界即触发。
  - 拖拽手势**不得**与既有拖拽（拖习惯/待办入格、拖手柄改时刻）冲突；不得让条目**永久丢失**（软删可恢复）。
- 删除后：`planItemsProvider` 重推 ⇒ 主区立即移除该行。

### C6 学习资料入库 + 学习计划（对应 ⑦）

- **文章正文由控制器亲笔写在 `docs\learning\actlog_guide.md`**（含 5 个 `## ` 级节标题）。A 的任务是把该文件**复制**到 `apps\desktop\assets\learning\actlog_guide.md`（**逐字节副本**，控制器在收口时比对 sha256）。
- 正文取文链新增 **`asset:` 前缀**优先级（`learning_study_body.dart` 现有四级回退 `downloadedPath → source → sourceUrl 自动下载`）：
  ```
  asset:assets/learning/actlog_guide.md  →  downloadedPath  →  source  →  sourceUrl 自动下载
  ```
  `asset:` 用 `rootBundle.loadString` 读取；`pubspec.yaml` 的 `assets:` 必须登记 `assets\learning\`。
- **学习栏目**：新增一个学习分类（栏目）`行动日志`（`learning_category`），并在 `learning_seed.dart` 登记：
  - 资料（`learning_material`）：标题 `用日志帮助精进 —— actlog必读`；
  - 分节（`learning_section`）：**5 节**，节标题 = 正文的 5 个 `## ` 标题**逐字**；`minutes` 每节 **12** 分钟（合计 60）；`sort_order` 1..5；
  - 学习计划（`learning_plan`）：`weekday_mask` = 周一/周三/周五（bit0+bit2+bit4 = **21**）、`daily_minutes` = **12**、`start_day` = 固定常量、`status='active'`。
- 种子纪律沿用既有文件头：幂等（`INSERT OR IGNORE` + 固定 seed id）、固定时间戳、不改源文件。
- **「学习栏目」在 UI 可见**：`learning_resource_section.dart` 消费 `learningCategoriesProvider` / `learningMaterialsProvider` ⇒ 种子入库后**自动出现**，无需新建 UI。
- **正文必须能真正读到**：seed 登记后，`learning_study_view` 的正文读取必须命中 `asset:` 分支（不可落到 `fileMissing`）。

### C7 心态页正式设计（handoff §8 遗留）

- **口径铁律**：心态页只使用 `packages\core_data\lib\src\mood_dimensions.dart` 的 **3+2 结构**（每日 3 项 + 每周 2 项，`MoodDimensionDef` :87-125）。
  **禁止**使用 `packages\core_domain\lib\src\entities.dart:15-62` 的 8 维 `MoodDimension` 枚举（那是另一套，会造成数据错位）。
- 页面内容：标题「心态」+ 当日 3 项打分 + 本周 2 项打分 + 备注 + 汇总（已评数 / 均分）+ 近 30 天曲线。
- 落库：复用 `DayLogRepository.saveMood`（`packages\core_data\lib\src\repositories.dart:201`）与 `day_log.mood_1..8` + `mood_failed`；**不改 schema**。
- 与今日页 `MoodSection`（`apps\desktop\lib\src\widgets\mood_section.dart`，挂在 `today_page.dart:185`）**共用同一份 `moodProvider` 数据** ⇒ 今日页改了心态，心态页同步显示；**不得**造第二个数据源。
- Key 建议：`mood-page`（保留既有根 key）、`mood-page-placeholder`（占位文案**移除**）、`mood-page-dim-<key>`、`mood-page-average`、`mood-page-note`。

### C8 l10n 登记规则（漏一处就红）

新增任何 getter 必须**同时**改四处：
1. `apps\desktop\lib\src\l10n\l10n_keys.dart` —— 加常量**且**在 `byGetter` 加一行；
2. `apps\desktop\test\l10n_harness.dart` —— 在 `l10nAccessors` 加一行；
3. 中英文取值 —— 走既有 `l10n/parts\*.dart` 结构；
4. `apps\desktop\test\l10n_base_test.dart` 的**硬编码计数**（`byGetter.length` / `l10nAccessors.length` / `all.length`；另有 `byListGetter.length` / `byMethod.length`）**必须同步改**。

**钉死的 getter 名（B 落地、C 直接引用，名称逐字一致，编译期即可对齐）**：
- `todoRailGroupDone`（值 `todo-rail-group-done`）→ C：右栏「已完成」分组标题
- `planItemDeletedNotice`（值 `plan-item-deleted-notice`）→ C：拖出删除后的 notice「已删除」
- C 复用**既有** getter（不得新造同义项）：`timelineDeletePlanItemTitle` / `timelineDeletePlanItemMessage`（删除二次确认，已存在）、`commonDelete`、以及取消按钮 getter **`cancel`**（⚠ 真名是 `cancel`，**不是** `commonCancel` —— 源码 `apps\desktop\lib\src\l10n\parts\common.dart:12`；`commonDelete` 才带 `common` 前缀）。

**B 必须一并新增的 getter（C 依赖，不得漏）**：
- 删除确认标题 / 正文（可复用 `common.commonDelete`、`common.cancel`）；
- 右栏「已完成」分组标题；
- 拖出删除后的 notice 文案「已删除」；
- 日志页入口按钮「添加习惯」「添加待办」；
- 心态页标题、维度分组标题（每日 / 每周）、汇总与备注标签。
- 若 B 判断 C 还需要别的 getter，**在报告里列出并补齐**。

### C9 版本与门禁

- 版本：`1.2.8+9`（`apps\desktop\pubspec.yaml` + `apps\desktop\lib\src\app_version.dart` `kAppVersion` = `1.2.8` / build `9`）——**由 A 统一改**，B/C 不得改。
- 门禁（控制器亲跑）：
  ```
  & pwsh -NoProfile -ExecutionPolicy Bypass -File F:\soft\00selfmade\practilog\reports\task51-gate.ps1 -ExpectDesktopTests <实测值>
  ```
  期望：`GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0`。
- 跑门禁前必须把 `apps\desktop\build\test_cache\build` **改名挪走**（不删）。
- 控制器必须把 B43 新增文件登记进 `$patterns`（**`$patterns` 不是 `$pkgAllowed`**；`packages\` 下新文件两处都要登记）。

---

## 3. 验收判据

### 3.1 静态
- 四个包 `flutter analyze` / `dart analyze` 输出**逐字** `No issues found!`。
- Dart 源：**LF、无 BOM**。`.ps1`：**纯 ASCII、CRLF、无 BOM**。

### 3.2 测试（**实测值精确等值**）
基线（B42 门禁读数 `reports\task51-gate\summary.txt`）：
```
desktop 1352 / core_data 312 / core_db 152 / core_domain 94
```
- `apps\desktop`：`1352 + 本批次新增用例数`（精确等值）。
- `packages\core_data`：`312 + 本批次新增用例数`；`packages\core_db`：`152 + 本批次新增用例数`（若 A 新增 core_db 测试）。
- `core_domain` 94：**不变**。
- ⚠ 静态扫 `testWidgets(` 得出的数**不等于**运行期用例数，**不可**当判据。

### 3.3 功能判据（必须新增测试覆盖）
| 判据 | 断言要点 |
|---|---|
| 右栏习惯列表 | 新建习惯后**立刻**出现在右栏习惯速览（活跃习惯 provider） |
| 打卡三处联动 | 右栏打卡 / 习惯管理页打卡 / 主区打卡 ⇒ 同一 `habit_checkin` 行、同一计数 |
| 打卡回填 | 打卡后日志今日出现该习惯的回填行（`is_habit_ref=1`、`status='done'`）；再打卡不重复建行 |
| 日志页加习惯 | 入口存在；字段与习惯页一致（name/description/frequencyUnit/frequencyTimes/排程/开始日期）；保存后右栏出现 |
| 日志页加待办 | 入口存在；字段与待办页一致（title/dueDate/象限两轴）；保存后待办池与右栏都可见 |
| 待办勾选同步 | 主区勾选 ⇒ 右栏「已完成」分组出现该待办 ⇒ 待办池页显示完成 |
| 图谱切换 | 图上方按钮**只有习惯文本**（断言不含「按日」「按周」）；切换后图内只出现该习惯的线；图内含单位标注 |
| 计划删除 | 选中条目 → 按 Delete → 确认 → `plan_item` 行 `deleted_at` 非空（软删）；拖出图表区 → 同样软删 |
| 学习入库 | 新栏目「行动日志」+ 资料 + **5 个分节** + 计划（weekday_mask=21）；分节标题与正文 `## ` 标题逐字一致 |
| 正文可读 | `asset:assets/learning/actlog_guide.md` 分支命中，正文**非空**且含正文首句（⚠ Flutter `rootBundle` 的键 = 包根相对路径，**必须带 `assets/` 前缀**） |
| 心态页 | 每日 3 项 + 每周 2 项；可打分并落 `day_log`；今日页与心态页数值一致；`mood-page-placeholder` **消失** |
| l10n | `l10n_base_test.dart` 键数 == getter 数 |

### 3.4 打包态证据（控制器收口阶段做，worker 不做）
- 出包 `1.2.8` → 装机 → 真机取帧，证明：① 习惯页图谱切换按钮（只有习惯文本）；② 日志页新增习惯/待办入口；③ 右栏习惯列表 + 打卡；④ 主区计划条目选中态；⑤ 心态页非占位；⑥ 学习页「行动日志」栏目 + 资料 + 5 节 + 学习计划；⑦ **周习惯「按周」桶**（用户已建周习惯 → 补 B42 遗留像素样本）。
- `release\` 顶层**只允许 1 个可分发 exe**（R3）。

---

## 4. 工具坑（worker 必读）

1. **只用绝对路径**、**不 `Set-Location`**（安全策略会拦）。
2. **flutter 命令**：`& 'F:\soft\flutter\flutter\bin\flutter.bat'`；镜像**必须在同一进程内**设：
   ```powershell
   $env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
   ```
3. **一次只跑一套 `flutter test`** —— 并发跑两套会互杀 dart 编译 isolate。
4. 跑全量前把 `apps\desktop\build\test_cache\build` **改名挪走**（`Move-Item`，不删），否则 OS Error 183 挂死。
5. `flutter analyze` 在 `apps\desktop` 内跑；三个纯 Dart 包在各自包目录内跑。
6. **`.ps1` 纯 ASCII + CRLF + 无 BOM**；中文用 `[char]0x....` 构造。
7. `edit` 工具一次调用只吃一组 `old_string`/`new_string`；同一文件多处改动**分次调用**，改完 `grep` 逐处复核。
8. 仓库根逐字符比对：`F:\soft\00selfmade\practilog`（`00selfmake` 少 d / `practilog.superpowers` 多点 = 历史事故）。
9. 不删文件：需要「删」就 `Move-Item` 改名归档。
10. 不碰 `docs\schema_v1.sql`；不改既有具名 CHECK；不新增表 / 不新增 habit 列。
11. **判别性用例**：新增测试必须「撤掉修复即失败」；判红先分清「探针缺陷」与「产品缺陷」，**不得**放宽阈值。
12. **并发跑测试会互杀 isolate** ⇒ 三棒 worker **各自**跑全量时错开时段（建议 A 先跑 packages，B/C 跑 desktop 时串行）。

---

## 5. 派工书（三份，逐字下发）

### 5.1 Worker A（数据层 + 学习入库）
> 你是 B43 批次的 Worker A，写集**仅限** `F:\soft\00selfmade\practilog\docs\b43-plan.md` §1 的 Worker A 段所列文件。**不得**改 `apps\desktop\lib\src\pages\habit_manager_page.dart` / `today_page.dart` / `mood_page.dart` / `widgets\habits\habit_completion_chart.dart` / `widgets\habit_quick_dialog.dart` / `widgets\quick_todo_dialog.dart` / `widgets\timeline\day_grid.dart` / `widgets\timeline\todo_rail_panel.dart` / `widgets\mood_section.dart` / 任何 `l10n` 文件。
>
> 任务一（**C1 后半：打卡回填**）：在 `packages\core_data\lib\src\repositories.dart` 的 `HabitRepository` 新增 `incrementCheckinAndBackfill` / `decrementCheckinAndBackfill`（语义见 C1）：打卡计数与「日志回填行」**同一事务**写入；打卡时段 = 该习惯今日排程时段（沿用 `autoPlanStartMinute` / `autoPlanEndMinute` = 09:00–09:30，不新增 habit 列）；回填行复用 `plan_item`（`source_type='habit'`、`is_habit_ref=1`、`status='done'`）；已存在回填行则**更新不新建**；`decrement` **不回退**回填行。
>
> 任务二（**C6：学习资料入库**）：
> ① 把 `F:\soft\00selfmade\practilog\docs\learning\actlog_guide.md` **逐字节复制**到 `apps\desktop\assets\learning\actlog_guide.md`；
> ② `apps\desktop\pubspec.yaml` 登记 assets（`assets\learning\`）**并**把版本抬到 `1.2.8+9`；`apps\desktop\lib\src\app_version.dart` `kAppVersion` = `1.2.8`、build = `9`；
> ③ `apps\desktop\lib\src\widgets\learning\learning_study_body.dart` 的取文链加 `asset:` 前缀（最高优先级），用 `rootBundle.loadString` 读取；
> ④ `packages\core_db\lib\src\learning_seed.dart` 登记：栏目「行动日志」、资料《用日志帮助精进 —— actlog必读》、**5 个分节**（标题 = 正文 5 个 `## ` 标题逐字，每节 12 分钟，sort_order 1..5）、学习计划（weekday_mask=21、daily_minutes=12、status='active'、固定时间戳）；沿用既有幂等 + 固定 seed id 纪律；
> ⑤ 如 `learning_store.dart` 需要暴露正文读取入口，只做**最小**改动。
>
> 任务三：新增测试（`packages\core_data\test\b43_*.dart`、`packages\core_db\test\b43_*.dart`、`apps\desktop\test\b43_learning_seed_test.dart`）覆盖：打卡回填（新建行 / 重复打卡不重复建行 / 撤销不回退回填行 / 计数一致）、种子入库（栏目 + 资料 + 5 分节 + 计划 weekday_mask=21）、`asset:` 取文命中且正文非空。
>
> 自验：`packages\core_data` 全量 = **312 + 你新增的用例数**（实测精确等值）；`packages\core_db` = **152 + 你新增的用例数**；`apps\desktop` = **1352 + 你新增的用例数**；四个包 analyze 逐字 `No issues found!`；`core_domain` 不变。
>
> 交付报告必须含：① 新增/修改文件**绝对路径清单**；② 新增 API 的**精确签名**；③ 「打卡时段」与「回填行」的实现口径（用了哪些既有常量 / 字段）；④ 文章副本与源文件的 **sha256 比对**；⑤ 实测用例数与 analyze 末行。

### 5.2 Worker B（习惯图表 / 表单统一 / 今日页习惯联动 / 心态页）
> 你是 B43 批次的 Worker B，写集**仅限** `F:\soft\00selfmade\practilog\docs\b43-plan.md` §1 的 Worker B 段所列文件。**不得**改 `packages\**`、`widgets\timeline\day_grid.dart`、`widgets\timeline\todo_rail_panel.dart`、`pubspec.yaml`、`app_version.dart`。
>
> 任务：
> ① **C4（图谱分开 + 切换按钮）**：`habit_completion_chart.dart` 支持按习惯过滤；`habit_manager_page.dart` 图表区**上方**加切换按钮行，按钮文字**只有习惯文本**（断言不含「按日」「按日」以外内容，且不含单位），Key `habit-chart-switch-<id>`；「按日 / 按周」只体现在图内。
> ② **C2（日志页新增习惯/待办）**：`today_page.dart` 主区加「添加习惯」「添加待办」入口（Key `today-add-habit` / `today-add-todo`）；表单字段与习惯页 / 待办页**逐字段一致**（共用组件或升级 quick dialog 二选一，报告说明）；两处**调用同一仓储方法**；待办保存后 `pullToPlan(today)`。
> ③ **C1（右栏习惯列表 + 三处打卡联动）**：右栏习惯速览改为订阅**活跃习惯** provider（若需改 `providers_p1.dart`，先在报告里说明，控制器会把它补进写集表）；三处打卡统一走 A 交付的 `incrementCheckinAndBackfill` / `decrementCheckinAndBackfill`（A 未交付前**先按你这边签名实现，报告里标注「待 A 交付后核对」**）；写库后统一失效同一组 provider。
> ④ **C7（心态页正式设计）**：`mood_page.dart` 从占位改为正式页（每日 3 项 + 每周 2 项 + 备注 + 汇总 + 近 30 天曲线），只使用 `core_data\mood_dimensions.dart` 的 3+2 结构，**禁止**用 core_domain 的 8 维枚举；与今日页 `MoodSection` 共用同一 `moodProvider`；移除 `mood-page-placeholder`。
> ⑤ **C8（l10n）**：新增 getter 四处同改，并**一并加上 C7 清单里 C 需要的 getter**（删除确认 / 「已完成」分组 / 「已删除」notice / 「添加习惯」「添加待办」/ 心态页相关）。
>
> 自验：`apps\desktop` 全量 = **1352 + 你新增的用例数**（实测精确等值，含 A/C 的新增时按当时实测数）；`flutter analyze` 逐字 `No issues found!`。
>
> 交付报告必须含：① 文件绝对路径清单；② 实测用例数与 analyze 末行；③ 「字段一致」是怎么做到的（共用组件 or 升级 dialog，附字段对照表）；④ 心态页用的维度口径来源（行号）；⑤ 你新增的全部 l10n getter 名单。

### 5.3 Worker C（计划/回填删除 + 待办勾选同步）
> 你是 B43 批次的 Worker C，写集**仅限** `F:\soft\00selfmade\practilog\docs\b43-plan.md` §1 的 Worker C 段所列文件。**不得**改任何 `l10n` 文件（l10n 单点归 B）、`packages\**`、`today_page.dart`、`habit_manager_page.dart`、`mood_page.dart`、`pubspec.yaml`。
>
> 任务：
> ① **C5（删除）**：`day_grid.dart` 的计划/回填条目支持 ① 点选进入**选中态**（可断言 Key）⇒ 按 `Delete` / `Backspace` ⇒ `showConfirmDialog` 二次确认 ⇒ `PlanItemRepository.softDelete`（**软删，不物理删**）；② 条目**拖出图表区边界** ⇒ 即时软删 + notice「已删除」（文案用 B 加的 getter，Key 名见 B 报告）。两种方式都不得与既有拖拽（拖习惯/待办入格、拖手柄改时刻）冲突。
> ② **C3（待办勾选同步）**：主区来源为待办的计划行加勾选控件 ⇒ `TodoRepository.markDone` / `markUndone`（**沿用既有语义：只写 `todo` 表，不碰 `plan_item`**）；`todo_rail_panel.dart` 新增「已完成」分组，显示已完成待办（数据源 = `todoPoolWithDoneProvider`，**不得**改 `providers_p1.dart`）；勾选后 invalidate `todoPoolProvider` / `todoPoolWithDoneProvider` / `slottedTodosProvider`。
>
> 自验：`apps\desktop` 全量 = **1352 + 你新增的用例数**（实测精确等值）；`flutter analyze` 逐字 `No issues found!`。
>
> 交付报告必须含：① 文件绝对路径清单；② 选中态 Key、删除确认流程、拖出删除的边界判定口径；③ 实测用例数与 analyze 末行；④ 你用到但**尚未存在**的 l10n getter 名单（若 B 未加，在此列出）。

---

## 6. 状态

- 本批次编号 **B43**，版本号 **1.2.8+9**。
- 本轮**不执行**站内替换 / GitHub Release / `git tag`（需用户当轮明确授权）。
- 台账只走 `notes_append`（先 dry-run），**不起新链、不 bump `current_stage`**。

### 6.1 2026-12-02 收口进度（控制器回填）

**交付状态**：Worker A / B / C / D 均已终态并落盘；Worker E（B 报告的补漏棒）在跑。

**裁决补记（证据驱动，无需再问用户）**：
- B43 学习分节 `sort_order=1..5` 与既有 100 小词前 5 片同值一事，**经查证不构成产品缺陷**：
  `packages\core_data\lib\src\learning.dart` 中全部 `learning_section` 排序查询都按
  `material_id` 过滤（:510-512 单资料分节、:729-731 计划内分节、:1094-1095 原始 SQL
  `WHERE s.material_id = ? ORDER BY s.sort_order ASC, s.id ASC`），
  **不存在跨资料全局 ORDER BY sort_order**，故两组不会交错显示。
  ⇒ `sort_order` 的作用域本就是「资料内序号」，B43 种子保持 1..5 **不改**；
  Worker D 用「按 material_id 过滤」修既有断言的方向正确。

**门禁基线变更（控制器，`reports\task51-gate.ps1`）**：
- `core_data.test` 312 -> **318**（+6，`b43_habit_backfill_test.dart`，`dart test` 实测）
- `core_db.test`   152 -> **158**（+6，`b43_learning_seed_test.dart`，`dart test` 实测）
- `core_domain.test` 94 不变；`desktop.test` 由控制器按实测传入 `-ExpectDesktopTests`
  （B42 基线 1352 + 本批新增）。
- `$patterns` / `$pkgAllowed` 已登记 B43 全部新增文件（含 `docs/learning/actlog_guide.md`
  与用户原中文名文件的中文通配登记）。

**本轮不做**：`git tag` / 站内替换 / GitHub Release（须当轮明确授权）。
### 6.2 2026-12-02 路径订正（R9：不得新增中文文件名）

- 文章正文落盘名由 `docs\learning\actlog-必读.md` **改名**为 `docs\learning\actlog_guide.md`
  （`Move-Item` 改名归档，R4；内容与 sha256 未变）。
- 理由：R9「不新增中文文件名 / 目录名」。本批新增的文档一律 ASCII 命名。
- 逐字节副本仍在 `apps\desktop\assets\learning\actlog_guide.md`；
  两端 sha256 = `030D1D49F2FD02B1E67E526AA0C34EB0C74145B81FE588B5B3BC6B68F83986D8`。
- 用户提供的原始参考文件 `docs\行动日志说明（五项管理·行动日志）.md` **保持原样、不改名、不提交**
  （门禁用 `('docs/*' + [char]0x884C + '*')` 通配登记通过 OUT_OF_SET 检查）。
- 连带订正：`apps\desktop\test\b43_learning_seed_test.dart` 的 `_repoSourceRelPath`、
  `apps\desktop\pubspec.yaml` 注释、`packages\core_db\lib\src\learning_seed.dart` 注释
  中的旧中文路径已一并改为 `actlog_guide.md`（Worker F 落，测试须实测通过）。

### 6.3 收口进度（控制器实时）

- **门禁首跑（RUN_AT=2026-12-02 23:51:39）= FAIL**：DESKTOP_TESTS=1348 / 期望 1369 / **21 条失败**（desktop.test EXIT=1）；core_data **318** / core_db **158** / core_domain **94** 三包全绿；四包 analyze 逐字 No issues found!；VIOLATIONS=0 / OUT_OF_SET=0 / PS1_ASCII_VIOLATIONS=0 / PS1_SCANNED=695。
- **失败定性**：21 条失败点**不漂移**，全部指向 B43 的具体改动（版本号抬升 / 学习种子新增改变空态与目录 / l10n 新键 todo-rail-group-done 前缀不自洽 / quick_todo_dialog 保存路径 / 未来日勾选框被放开 / 右栏新增「已完成」分组）⇒ 判定为 **真回归 + 连带过期断言的混合**，**不是环境争用**（若失败点每轮漂移才是环境问题）。
- 失败清单已落盘：reports\b43-closeout\gate-failures-21.md（控制器实测原文 + 逐条分类 + 修法方向）。
- 已派 **Worker G** 独占写集修这 21 条（类别 A 6 条改产品代码 / 类别 B 15 条按实测真实值改测试，禁删禁放宽断言）；完成后由**控制器复跑全量门禁**，并以实测末尾 +N 更新 -ExpectDesktopTests。
- **门禁 PASS 之前不出包、不装机、不取证**（R2 顺序纪律）。
### 6.4 Worker G 收口回执与两处偏离（2026-12-03 控制器回填）

**Worker G 已终态**（task `bg_b7468d98-5344-4ace-a990-f9346d2f16ea`），门禁首跑的 21 条红全部清零。

- 桌面全量实测：`02:43 +1369: All tests passed!`（`FULL_EXIT=0`，`[E]` 行 0 条）——**与期望 1369 逐字一致，未增删用例**。
- `flutter analyze`（`apps\desktop`）：`No issues found! (ran in 8.9s)`，EXIT=0。
- 21 条逐条 `--plain-name` 复跑：21/21 每次 `All tests passed!` 且每次 `+1`（`+1` 即证明选择器精确命中 1 条，不是整文件跑过就算）。
- 越界自查：G 只写 13 个文件（3 产品 + 10 测试），全在派工写集内；未改 `packages\**` / `docs\**` / `reports\**` / `AGENTS.md`；未做 git 写操作。

**偏离一（分类订正）：A4 / A5 / A6 不是产品回归，是测试定位器过期。**
B43 需求 C2 给手写待办面板新增了「到期日」输入框，预估输入框由第 2 个 `TextField` 变成第 3 个，
测试里的 `find.byType(TextField).at(1)` 打到了到期日字段（填 `25` 被当作非法日期 ⇒ 建待办抛错 ⇒
面板不关、库里 0 条）。**产品行为正确**。修法：**产品加稳定 key** `quick-todo-est`
（`apps\desktop\lib\src\widgets\quick_todo_dialog.dart:215`，行为零变化）**+ 测试改用 key 定位**
（`quick_todo_dialog_test` 的 `_quickField(1)` → `_quickEst()`；`task39_est_unit_test` 的 `_estField()`）。
比「按下标定位」更有鉴别力：下标会随字段增删漂移，key 不会。

**偏离二（b35 六条定性）：不是产品缺陷，是夹具未隔离种子计划。**
根因：`apps\desktop\lib\src\widgets\learning\learning_study_view.dart:193` 取计划用 `plans.first`
（**不带排序** ⇒ 先入库者优先），而 B43 的幂等种子 `seedLearningModule()` 无条件灌入
`lmat-seed-actlog-guide` + 计划 `lplan-seed-actlog`（周一/三/五 12 分钟），种子计划抢占了测试自建计划
⇒ b35「上一节/下一节」等 6 条 + b19 两条空态断言连锁过期。
种子资料/计划属 B43 需求 ⑥ 的**预期行为**，故**不改产品、不改断言**，只在夹具里
`setPlanStatus(learningSeedActlogPlanId, done)` 收尾种子计划（不删行、不改库结构、可逆）。

**l10n 键值订正（契约变更，控制器备案）**：C 棒当初钉的是 `todo-rail-group-done` /
`plan-item-deleted-notice`，但 `l10n_base_test` 的硬判据是「getter 键必须命中本 part 的前缀白名单」。
这两个 getter 归属 `timeline` part，故键值订正为 `timeline-rail-todo-group-done` /
`timeline-plan-item-deleted-notice`（**getter 名不变** ⇒ 调用方零改动）。
旧字面量在 `apps\desktop` 全树已无残留引用（已 grep 验证）。

**A2 / A3 修复位置**：`apps\desktop\lib\src\widgets\timeline\day_grid.dart:1045-1056`（`_chipBody` 的
`LedgerCheckbox`），`onChanged` 改为 `_future ? null : …`。交互裁定 §H-1「未来日只可预排」不区分条目来源；
勾掉待办写的是 `todo.status = done`，放到未来日等于给未发生的事提前盖章。
拦在控件层而不是在 `_toggleSourceTodo` 内早退，是因为门禁断言的是
`LedgerCheckbox.onChanged == null`（控件禁用），只拦写入会留下可点的假入口。

**B3 契约变更（唯一允许改断言含义处）**：需求 ④ 落地后右栏新增「已完成」分组，
故 `b39_todo_pool_test` 的旧断言「勾选完成后该条从右栏消失」已非新契约。改写为
`rail-todo-<id>` findsNothing（未完成列表里必须消失，**负断言保留**）+ `rail-todo-group-done`
findsOneWidget + `rail-todo-done-<id>` findsOneWidget + `railText` findsOneWidget —— **非纯放宽**。