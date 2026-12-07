# B63 · W2 派工书 — 移动端「待办池」＋「循环任务」（G2+G3）

> 本文件是 W2 批的唯一实现依据。冲突优先级：用户当轮决定 > 本派工书 > `docs\b63-plan.md` 正文 > handoff > README。
> 证据优先级：实测 > 运行时产物 > 源码 > 文档转述。
> 上一批：W1b（移动端今天页图形化时间轴三缺陷修复）已交付、门禁 PASS、**判据⑥＝用户真机装机确认已通过（2026-12-06）⇒ P1 完成 ⇒ W2 解除暂缓**。
> 本批性质：只补移动端缺的两个模块，**不改数据层**（数据层已完备，见 §2）、**不改桌面端**、**不做同步**（同步另立 B64 批次，见 `docs\b64-sync-plan.md`）。

---

## 1. 目标（用户当轮原话与批次定位）

- 用户 2026-12-06 原话：「app和PC端差异过大……也缺少待办、学习、循环任务、复盘等等模块或页面。请继续进行完善」。
- D2 裁决 = (a)：四批串行 **核心(G1) → 待办+循环(G2+G3) → 复盘(G4) → 学习(G5)**，每批出 arm64 取证包交用户真机确认后再下一批。
- 本批 = 第二棒 **W2**：移动端补齐「待办池」与「循环任务」两块。

## 2. 已坐实的事实（控制器实读，worker 不必重读全量，可按需定位）

### 2.1 数据层已完备 ⇒ **本批禁止改 `packages\**`**

`packages\core_data\lib\src\repositories.dart`（`TodoRepository`）：

| 方法 | 行号 | 语义 |
|---|---|---|
| `listOpen()` | :1113 | 待办池未完成列表 |
| `listWithDone()` | :1135 | 含已完成（移动端按需用） |
| `create(title, estMinutes, dueDate, quadrant, priorityAbc)` | :1166 | 建待办（走 oplog，`uuidV7`+`nowMillis`+`deviceId`） |
| `markDone(id)` | :1233 | 完成（幂等） |
| `markUndone(id)` | :1282 | 取消完成 |
| `softDelete(id)` | :1329 | 软删（墓碑，不物理删） |
| `pullToPlan(todoId, date)` | :1373 | 捞入某日计划（写 `plan_item`，同事务） |

`packages\core_data\lib\src\recurring.dart`（`RecurringTaskRepository`）：

| 方法 | 行号 | 语义 |
|---|---|---|
| `watchAll()` | :79 | 全部规则（流） |
| `listActive()` | :70 | 启用中的规则 |
| `create(title, weekdayMask, startMinute, durationMinutes, note)` | :106 | 建规则（校验 title/mask/start/duration） |
| `setActive(id, bool)` | :172 | 启用/停用 |
| `archive(id)` | :194 | 软删规则（墓碑） |
| `materializeDate(date)` | :218 | 物化某日的循环实例（写 `plan_item` + `recurring_occurrence`） |
| `watchOccurrencesByDate(date)` | :323 | 某日的循环实例 |

表：`recurring_task`（`packages\core_db\lib\src\tables.dart`:1065，字段 `weekdayMask/startMinute/durationMinutes/active/note`）、`recurring_occurrence`（:1127，`UNIQUE(task_id,date)`）。

### 2.2 桌面端参照实现（**只读参照，不得改**）

| 参照物 | 路径 | 要点 |
|---|---|---|
| 待办池页 | `apps\desktop\lib\src\pages\todo_pool_page.dart` | 六列表格（完成/标题/重要性/紧急性/到期/动作）；新建表单 `_buildCreateForm()`:142（标题 `todo-new-title`、到期 `todo-new-due`、4 枚象限芯片、提交 `todo-new-submit`）；`_submit()`:380 → `todo.create` + `todo.pullToPlan`；`_complete` :431 / `_uncomplete` :497 / `_delete` :521（软删）/ `_planToMain` :559 |
| 快速添加待办弹窗 | `apps\desktop\lib\src\widgets\quick_todo_dialog.dart` | `showQuickTodoDialog()`:17；字段：标题、预估时长（`EstUnit`）、到期（`quick-todo-due`）、象限（`PriorityMarkPicker`）、是否捞入今日；`showPullFromPoolDialog()`:301（从池子捞取） |
| 循环任务面板 | `apps\desktop\lib\src\widgets\recurring_rail_panel.dart` | 只列规则；`_toggleActive` :84 / `_archive` :100（先确认再归档） |
| 循环任务弹窗 | `apps\desktop\lib\src\widgets\recurring_task_dialog.dart` | 字段集：**星期掩码**（bit0=周一…bit6=周日）+ 起始时刻 `HH:mm` + 时长(分钟) + 标题 + 备注；**无「周期类型/间隔」枚举**；掩码不含创建日星期时并入并提示；时刻早于 06:00 时夹到 `_timelineFirstMinute = 6*60` 并提示；保存 = `repos.recurring.create` + `repos.recurring.materializeDate(date)` |
| 数据层 provider | `apps\desktop\lib\src\providers_recurring.dart`（44 行） | `recurringRulesProvider`:28 / `recurringMaterializeProvider`:41 / `recurringOccurrencesProvider`:11 / `activeRecurringTasksProvider`:18；**日期口径是 `selectedDateProvider`（桌面用）**，移动端勿直接复用（见 §3.4） |

### 2.3 移动端现状

- `apps\desktop\lib\src\mobile\mobile_home.dart`：`MobileShellHome` :56；`IndexedStack` :125-132 **3 个 child**（`MobileTodayTab`/`MobileRecordsTab`/`MobileCaptureTab`）；底栏 `_MobileBottomBar` :229，tab 列表 :239-253，click key `mobile-tab-<id>` :263；契约行 :88 用 `kMobileTabIds.length` 拼 `b58.mobile.ready=OK screens=N tabs=...`。
- `apps\desktop\lib\src\mobile\mobile_data.dart`：`kMobileTabIds` 定义在 :24 = `['today','records','capture']`；provider 写法 = `FutureProvider`/`StreamProvider` + `ref.watch(repositoriesProvider)`；**移动端目前没有任何 todo/recurring provider**（`mobile\` 目录 grep `todo|recurring` = 0 命中）。
- `apps\desktop\lib\src\mobile\mobile_capture_tab.dart`：`_save()` :42 → `repo.create(date,title,detail)` 写的是 **`plan_item`，不是 `todo`** ⇒ 移动端目前**没有待办写入通道**，W2 必须新走 `repos.todo.create` + `repos.todo.pullToPlan`。
- `apps\desktop\lib\src\mobile\mobile_strings.dart`：`extension MobileStrings on AppLocalizations` :20，内部 `bool get _en => language == AppLanguage.en;` :21，每个 getter 手写两份字面量（`_en ? 'English' : '中文'`），命名统一 `mobile` 前缀。**加文案只改本文件**，不要动 `l10n\parts\*`。

### 2.4 平台纯净性（已实读，可直接复用）

`apps\desktop\lib\src\widgets\timeline\{timeline_store,slot_state,slot_layout}.dart` 三件**只 import** `dart:ui` / `core_data` / `core_db` / `core_domain` / `drift` / 同目录 / 桌面 `l10n`+`theme`（非插件）⇒ 平台纯净，Android 可用。`apps\desktop\lib\src\providers.dart` 亦无桌面插件。

### 2.5 域规则与常量

- `PlanStatus`：`packages\core_domain\lib\src\enums.dart`:92，取值 `pending`/`done`/`cancelled`/`deferred`，`.code` :110；`TodoStatus` 同文件 :134（`open`/`done`/`cancelled`/`archived`）。
- `kHabitBackfillSpanMinutes = 15`：`packages\core_data\lib\src\repositories.dart`:59。
- 时间轴网格窗口 `06:00–24:00`（`kGridStartHour=6`/`kGridEndHour=24`），**本批不得改动这些常量**。

---

## 3. 范围与形态（控制器已定，不许自选）

### 3.1 底栏从 3 tab 扩到 5 tab

- 目标顺序与 id：`today` / `records` / `capture` / `todo` / `more`。
  - `today` ＝ 今日（含 W1b 已完成的时间轴，**本批不改**）。
  - `records` ＝ 记录（**本批不改**）。
  - `capture` ＝ 记一条（**本批不改**）。
  - `todo` ＝ **本批新增**：待办池页。
  - `more` ＝ **本批新增**：更多页，承载「循环任务」入口与列表（P3 复盘 / P4 学习 后续批次挂进同一页）。
- `kMobileTabIds`（`mobile_data.dart`:24）必须与 `IndexedStack` 顺序、底栏 `_TabSpec` 顺序**三者逐字一致**。
- **「更多」页不许是占位页**：本批必须放真数据（循环任务列表 + 新增入口），否则违反 handoff-b62 §6「每个可见 tab 必须全功能真数据、无占位页」。

### 3.2 移动端交互形态

- 移动原生：**点按 / 长按**，**不复刻鼠标拖拽 / hover**（与 W1 一致）。
- 待办池用**竖排卡片列表**（不用桌面六列表格），每张卡显示：标题、象限、到期、状态。
- 卡片操作：点按 = 展开详情/编辑弹层；长按 = 上下文菜单（完成 / 取消完成 / 捞入今日计划 / 删除）；卡片左侧勾选圆点 = 切完成态。
- 循环任务用**竖排卡片列表**（每条：标题、星期组合、时刻、时长、启用开关）。

### 3.3 必须复用、不得另造第二套

- 字段集复用桌面（§2.2）：待办新建的字段 = 标题 / 预估时长 / 到期 / 象限 / 是否捞入今日；循环规则的字段 = 标题 / 星期掩码 / 起始 `HH:mm` / 时长 / 备注。
- 状态口径复用 `PlanStatus.code` / `TodoStatus.code`，**不新增第二套状态映射**。
- 写入一律走 `repositoriesProvider` 拿到的仓储（`repos.todo.*` / `repos.recurring.*`），**不许裸 `db.execute`**（那会绕过 oplog 账本）。
- l10n：文案加在 `mobile_strings.dart`，中英双份，`mobile` 前缀。

### 3.4 移动端 provider 落点（**不改桌面 provider 文件**）

- `apps\desktop\lib\src\providers_recurring.dart` 的日期口径是 `selectedDateProvider`（桌面选中日），移动端语义是「今天」⇒ **不要直接复用它的 `recurringMaterializeProvider` / `recurringOccurrencesProvider`**。
- 做法：在 `mobile_data.dart` 内自建移动端 provider，数据源用 `repos.recurring.watchAll()` / `repos.todo.listOpen()` / `repos.todo.listWithDone()`，日期用 `todayProvider`。
- **不要 import `apps\desktop\lib\src\providers_p1.dart`**：它 :13 import 了 `pages\habit_manager_page.dart`（widget 层），会把桌面页面依赖链拖进移动端。

### 3.5 明确不做（越界即回滚）

- 不改 `packages\**`（数据层已完备）。
- 不改桌面端任何页面/组件（含 `todo_pool_page.dart`、`quick_todo_dialog.dart`、`recurring_rail_panel.dart`、`recurring_task_dialog.dart`、`providers_recurring.dart`、`providers_p1.dart`）。
- 不改 `mobile_timeline.dart` / `mobile_timeline_rules.dart` / `mobile_today_tab.dart` / `mobile_records_tab.dart` / `mobile_capture_tab.dart` / `mobile_shell.dart`（除非 §3.1 导航改造必需 ⇒ 只有 `mobile_home.dart` 可改）。
- 不做同步（另立 B64）。
- 不做目标/项目/心情/日历/设置/关于（G6，用户未裁决）。
- 不删文件（R4）。不做 git 写操作（`git add/commit/push/tag` 一律禁止；`git status`/`git diff` 只读可用）。

---

## 4. 写集表（**只有本表内文件可改**；表外任何改动 = 违规）

| # | 文件 | 动作 | 归属 |
|---|---|---|---|
| 1 | `apps\desktop\lib\src\mobile\mobile_todo_tab.dart` | 新增 | 子任务 A |
| 2 | `apps\desktop\lib\src\mobile\mobile_todo_sheet.dart` | 新增 | 子任务 A |
| 3 | `apps\desktop\lib\src\mobile\mobile_recurring_tab.dart` | 新增 | 子任务 B |
| 4 | `apps\desktop\lib\src\mobile\mobile_recurring_sheet.dart` | 新增 | 子任务 B |
| 5 | `apps\desktop\lib\src\mobile\mobile_more_tab.dart` | 新增 | 子任务 B |
| 6 | `apps\desktop\lib\src\mobile\mobile_data.dart` | 改（新增移动端 provider + `kMobileTabIds` 扩到 5） | A+B（**同一 worker 独占**） |
| 7 | `apps\desktop\lib\src\mobile\mobile_home.dart` | 改（IndexedStack 5 child + 底栏 5 项 + 契约行） | A+B（**同一 worker 独占**） |
| 8 | `apps\desktop\lib\src\mobile\mobile_strings.dart` | 改（新增 `mobile*` 文案 getter） | A+B（**同一 worker 独占**） |
| 9 | `apps\desktop\test\b63_mobile_todo_test.dart` | 新增 | 子任务 A |
| 10 | `apps\desktop\test\b63_mobile_recurring_test.dart` | 新增 | 子任务 B |
| 11 | `apps\desktop\test\b58_mobile_shell_test.dart` | 改（**仅**随 `kMobileTabIds` 变化的契约行字面量） | 收尾项 |

- 写集 #6/#7/#8 涉及两个子任务 ⇒ **本批派 1 个 worker 顺序做完 A 再做 B**（R8：重叠即串行，同一文件只允许一个写者）。
- #11 是**收尾项**：`b58_mobile_shell_test.dart`:100-108 / :264 硬编码 `'b58.mobile.ready=OK screens=3 tabs=today,records,capture db=ok'`。`kMobileTabIds` 变成 5 项后该断言必红 ⇒ 必须在 #7/#6 改完的同一轮把该测试的字面量同步为新值（`screens=5 tabs=today,records,capture,todo,more`），**只改这一处字面量，不许改断言结构、不许删用例**。
- 控制器专属（worker 不得写）：`docs\*`、`AGENTS.md`、`reports\*\*`、`release\*`、`.superpowers\*\*`。

## 5. 出口判据（控制器核，**复选框只控制器打**）

1. 四包 `analyze` 逐字 `No issues found!`（镜像必须在进程内设置；desktop 用 `flutter analyze`，core 三包用 `dart analyze`）。
2. desktop 全量 `flutter test` 全绿，**用例数须报给控制器**（控制器据此设 `-ExpectDesktopTests`，沿用旧数会判红）。
3. core 三包测试全绿（363 / 177 / 94 或有解释的抬升）。
4. 新增 widget 测试覆盖新功能，**判据有鉴别力**：好样本绿 **且** 坏样本红（变异探针：把关键常量/调用改坏，断言必须红）。
5. b57 模拟器门禁 `GATE_VERDICT=PASS`（控制器在 arm64 分包构建后跑；release 纯 arm64 包，plain install 须选中 arm64-v8a）。
6. arm64 release 取证包交用户手动装机确认（**不进 `release\`、不上传、不抬版本**；R3）。

## 6. 硬性纪律

- **移动壳三纪律**（B57/B58 遗产，违反即回滚）：
  ① **不 import 桌面插件**（`path_provider` / `window_manager` / `tray_manager` 等一律禁止）；
  ② **数据全真**（不许假数据/占位数据充数，列表必须读真库）；
  ③ **不写死高度**（200% 字号下不许 overflow；`tester.takeException()` 必须为 null）。
- **R5 证据纪律**：判据要打到运行时产物上，不打「源码看着对」；「搜不到 X」不能证明 X 消失。
- **判据要有鉴别力**（好/坏样本各跑一次；0 命中 ≠ 生效）。
- **Dart 源**：LF、无 BOM、无 `print(`。
- **中文文案**：一律进 `mobile_strings.dart`，不硬编码在 widget 里。
- 新增文件/改动文件**不得带中文文件名**（R9）。
- 本模型不能读图 ⇒ 观感裁决交用户；像素判据用数值统计。

## 7. 交付物（worker 必须交的东西）

1. **改动清单**：`文件:行` 前后对照 + 每个文件的磁盘字节数 / sha16（盘上回读，不抄摘要）。
2. **判别性测试证据**：每个新功能至少有 1 条「坏样本红 → 好样本绿」的真实运行输出（含日志路径）。变异探针跑完必须把常量还原，并回读还原后的值。
3. **analyze 逐字输出**（`No issues found!`）+ **测试用例总数**（desktop 与三包分列）＋ 跑过的测试文件清单。
4. **越界自证**：`git status --porcelain -uall` 输出 + 逐条归属说明（哪些属本批、哪些属 W1/W1b 遗留）。
5. **诚实边界**：明确写「未做/未验证」的项（例如真机观感、时区/跨日边界、循环任务在次日的物化时机）。
6. **交付报告落盘**：`docs\b63-w2-report.md`（新建，纯 UTF-8、LF）。
7. 若改动超出 §4 写集 ⇒ **停手标红，交回控制器裁决**，不得默默改。

## 8. 控制器随后（不在 worker 范围）

控制器在 worker 交付后依次做：① 核对 porcelain 写集（`VIOLATIONS=0`）→ ② 官方门禁 `reports\task51-gate.ps1 -ExpectDesktopTests <新用例数>`（**跑前先把 `apps\desktop\build\test_cache\build` 改名挪走，不删**）→ ③ arm64 纯分包构建（旧包先改名归档留作负控）→ ④ 新设备装置 `reports\b63-android\b63_device_accept.py` 跑同一测量的负控/好样本对照 → ⑤ 交用户真机装机确认判据⑥ → ⑥ 用户确认后控制器打勾 P2 并派 W3（复盘）。
