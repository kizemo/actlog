# B80 派工书 · W2 · 桌面端四项 + 同步页可见性

> 唯一实现契约。本文件优先于计划正文（AGENTS.md §2 R8）。
> 真源规范：`F:\soft\00selfmade\fluxlog\AGENTS.md`。动手前至少读完 §2 铁律 R1–R9、§3 验证装置地图、§5 本机工具坑 164–190、§7.1 设计标准。
> 仓库根：`F:\soft\00selfmade\fluxlog`。一切产出落在该目录内。

## 0. 硬约束（不可协商）

1. **R1 写集纪律**：你只能改 §2 列出的文件。**不得**改 `packages\**`（依赖 W1 的数据层成果，见 §3）、**不得**改 `docs\**`、`reports\**`、`AGENTS.md`、**不得**改日历相关文件（W3 的写集）。
2. **R3 分发禁令**：不得抬版本、出包、站内替换、打 tag、发 GitHub Release、发 APK、`git commit`、`git push`。
3. **R4 不删文件**：永久删除禁止。清理一律 `Rename-Item` 改名归档。
4. **R7 项目边界**：仓库根 = `F:\soft\00selfmade\fluxlog`（`00selfmade` 带 d）。一律绝对路径 + `git -C <repo>`，不要 `Set-Location`。**禁止读取 `maintenance\task-state\LATEST.md`**。
5. **R9 对外可见文本一律英文**（README / commit subject / Release 标题 / 文件名）；本仓库内部 docs 可中文。**UI 新增文案走既有 l10n 体系**：`apps\desktop\lib\src\l10n\`，key 用英文（既有命名风格，如 `todoEditTitle`），中文值放进既有 `l10n\parts\*.dart`。**严禁**在 widget 里写死中文字面量。
6. **门禁硬判据**：`apps\desktop` 的 `flutter analyze` 必须**逐字** `No issues found!`；你负责的测试文件必须全绿。**不得放宽判据**。
7. **本机工具坑**：
   - 跑任何联网 Flutter/Dart 命令前先清 5 个代理环境变量（`ALL_PROXY` / `http_proxy` / `https_proxy` / `HTTP_PROXY` / `HTTPS_PROXY` 指向未运行的 `127.0.0.1:49183` ⇒ errno 1225）；desktop 段加 `--no-pub`。
   - 跑 desktop 全量测试前把 `apps\desktop\build\test_cache\build` 用 **Rename-Item** 改名挪走（`Move-Item` 会被安全策略拦 ⇒ 坑 178）。
   - 不要裸跑 `git status`（0xE9 崩）：`& git --no-pager -C <repo> status --porcelain -uall`。
   - desktop 测试**不预载字体** ⇒ 断言结构与 token 值，不断字形/像素；断言一律断**字面量**（如 `'今'`、`'24'`），不要断 `find.text(t.xxx)`（l10n 值会变，测试会脆）。
8. **既有测试会被打断的已知点**（改坏要连带修好，且要**保住测试的原始意图**）：
   - `apps\desktop\test\timeline_day_grid_test.dart:382-387` 靠 `find.byTooltip('结束 加一格')` 点 +（tooltip 源 `l10n\parts\timeline.dart:352` `timelineStepUp`）。
   - `apps\desktop\test\todo_pool_page_test.dart`（209 行，真库 + `LedgerShell(content: TodoPoolPage(), currentNavId: 'inbox')` + `l10nScope` 四铁律）。

## 1. 背景与目标

B80 批次用户需求：②手填计划起止时间支持下拉选时/分；③待办池列表项就地编辑；④复盘可保存到当日且不设项目归属；①PC 同步页「看起来是空的」。本任务做 ②③④ + ①的可见性加固。

**关于①的事实（控制器已坐实，不要重复调查）**：
- `apps\desktop\lib\src\pages\sync_page.dart` 833 行 / 27,466 B，六张卡片全部实现（本机身份 / 口令 / 发现+配对 / 已配对设备 / 本机服务端 / 冲突箱），已挂左导航第 10 项 `id: 'sync'`（`widgets\shell\nav_rail.dart:89` zh / `:108` l10n / `:128` 图标 `Icons.sync_alt`），路由 `app.dart:392-394` `'sync' => const SyncPage()`。
- 1.2.20 安装包的 `data\app.so` 实测含 `SyncPage` / `syncPeer` / `同步` ⇒ **发布包里有同步页**；用户看到空白多半是**装的旧包**（1.2.18 早于 B69 同步页落盘）+ 导航项在可滚动 `SingleChildScrollView` 里排在最末。
- ⇒ 本任务**不做 WebDAV**（推翻 B69-1 用户裁决需用户另行授权），只做**页内可见性加固**：让页面顶部一眼就有内容，而不是"看起来是空的"。

## 2. 写集（只有这些）

| 文件 | 动作 |
|---|---|
| `apps\desktop\lib\src\pages\sync_page.dart` | 改（顶部概览条） |
| `apps\desktop\lib\src\widgets\timeline\slot_range_dialog.dart` | 改（时间下拉） |
| `apps\desktop\lib\src\pages\todo_pool_page.dart` | 改（就地编辑） |
| `apps\desktop\lib\src\widgets\review_section.dart` | 改（保存到当日） |
| `apps\desktop\lib\src\l10n\l10n_keys.dart` | 改（仅在需要登记新 key 时） |
| `apps\desktop\lib\src\l10n\parts\*.dart` | 改（仅本任务涉及的 parts：timeline / todo / review / sync 等） |
| `apps\desktop\test\sync_page_test.dart` | **改**（此文件 B69 已存在，493 行；加概览条断言，**不要**新建同名文件） |
| `apps\desktop\test\todo_pool_page_test.dart` | 改（就地编辑用例） |
| `apps\desktop\test\review_section_test.dart` | 新建或改（保存到当日用例） |
| `apps\desktop\test\slot_range_dialog_test.dart` | 新建或改（时间下拉用例；先找已有同名/同类文件，勿造重复文件） |

**不得**改：`packages\**`、`apps\desktop\lib\src\pages\calendar_page.dart`、`apps\desktop\lib\src\widgets\calendar_month_view.dart`、`apps\desktop\test\calendar_*.dart`、`apps\desktop\test\task61_calendar_*.dart`、`apps\desktop\lib\src\theme\**`（W3 的写集）、其它 `apps\desktop\test\*.dart`（除非确有必要且在报告里逐条说明）。

## 3. 对 W1 数据层的依赖（已落地，按真签名调用）

W1 **已收口**：`packages\core_data\lib\src\repositories.dart` 的 `TodoRepository` 已有三个字段级更新方法 + 私有 `_patch`（主表写入与 oplog 记账同事务，抛错回滚）。**签名以盘上真身为准**：

```dart
Future<void> setTitle(String todoId, String title);          // 空/空白标题抛 ArgumentError；值未变则幂等不写 oplog
Future<void> setQuadrant(String todoId, Quadrant quadrant);  // 只写 quadrant 列（important/urgent 是枚举派生，无冗余列）
Future<void> setDueDate(String todoId, String? dueDate);     // null = 真 SQL NULL；非法日期抛 ArgumentError
```

> **口径订正（控制器）**：本文件早前版本写的 `int todoId` **是错的** —— `todo.id` 真实列类型是 TEXT（uuid 字符串，`packages\core_db\lib\src\tables.dart:386`），`create()` 返回 `Future<String>`，本类 `markDone` / `markUndone` / `softDelete` / `pullToPlan` 与同类 `PlanItemRepository.setTitle(String id, ...)` 全部用 `String`。W1 已按 `String todoId` 落地。**你必须按 `String todoId` 调用**。
> 另：W1 对**已软删**（墓碑）todo 调这三个方法抛 `StateError`（与本类其它四个变更方法口径一致）；待办池列表不显示已删项，故正常路径遇不到，但**编辑失败时必须给出可见提示**，不要静默吞异常。
> W1 证据：`packages\core_data` analyze（带与不带 `--no-pub`）均逐字 `No issues found!`；`flutter test` 全绿，**380 passed / 0 failed**（新增 8 条用例）。

- **不要**自己在 `packages\**` 里实现这三个方法（那是 W1 的写集，你改了会撞写）。若盘上找不到这三个方法 ⇒ **停下来在报告里说明"依赖未就绪"**，不要自己写替代实现。

## 4. 功能要求

### 4.1 ② 手填计划起止时间：点数字弹出下拉选时/分

落点：`apps\desktop\lib\src\widgets\timeline\slot_range_dialog.dart`（260 行）。
- `_StepperRow`（约 `:205`）中间数字是 `Text(formatMinute(value), key: fieldKey)`（约 `:239-251`）；`_start` / `_end` 是**当日分钟数 int**（约 `:95-97`）。
- 步幅 `kSlotMinutes = 15`（`widgets\timeline\slot_state.dart:22`）；文件头约 `:41-45` 写明硬约束「Esc 取消 / Enter 确认 / **起止永远落 15 分钟格线**」。

**裁决（已定，照做）**：
- 保留现有 `+` / `-` 按钮与 15 分钟步幅，**新增**点击数字的**下拉选择**作为第二条输入路径。
- **小时**下拉 = `00`–`23`（24 小时制，与 `formatMinute` 现有一致）。
- **分钟**下拉 = `00` / `15` / `30` / `45` —— **必须保持 15 分钟格线不变量**（既有 `alignMinuteDown/Up`、`kSlotMinutes`、既有测试都锁着这条）。**不要**引入任意分钟。
- 两个下拉用既有范式：`PopupMenuButton` + `InputDecorator`（参考 `widgets\goal_form_dialog.dart:440-465`），或 `DropdownButtonHideUnderline + DropdownButton<int>`（参考 `widgets\add_learning_plan_dialog.dart:135-136`）。**下拉必须是真下拉菜单**（弹出菜单列表），不是 `showTimePicker` 弹层。
- 下拉里选中后要立即反映到 `_start` / `_end` 与界面上显示的 `HH:mm`。
- 保持 Esc 取消 / Enter 确认语义不变；保持 `fieldKey` 之类的稳定 key（若结构变化必须换 key，则**同步更新**受影响的既有测试并在报告里写明）。
- 入口链（供你理解上下文，不必改动）：`slot_context_menu.dart:114-120`（`slot-menu-manual`）→ `day_grid.dart:2323` `SlotRangeDialog.show` → `:2332-2347` `case SlotMenuManual()` → `_askTitle` `:2504` → `createManual`。
- 同口径复制品 `widgets\timeline\plan_item_detail_dialog.dart:499-516` + `_DetailStepperRow` `:557-611`（文件头 `:19-21` 明说"不去改那个文件"）⇒ **本任务不改该文件**。

### 4.2 ③ 待办池列表项就地编辑

落点：`apps\desktop\lib\src\pages\todo_pool_page.dart`（995 行）。
- 列表项 `_TodoRow`（约 `:649`）是 `StatelessWidget`、带 11 个 required 回调 ⇒ 就地编辑需要把相关交互下沉到可持有临时状态的位置（可把 `_TodoRow` 改成 `StatefulWidget` 或把编辑态提到页面层，**任选其一**，但不要为此重写整个页面）。
- 四个字段当前渲染位置：标题 `:725-743`、重要性 `:744-756`、紧急性 `:757-767`、到期 `:768-774`；列宽常量 `:595-606`。
- 领域：实体 `packages\core_domain\lib\src\entities.dart:457-528`（`dueDate` `:491` 是 `YYYY-MM-DD` **纯日期字符串**、`quadrant` `:497`）；枚举 `packages\core_domain\lib\src\enums.dart`（`Quadrant` `:19-40`，`isImportant`/`isUrgent` 为派生）；唯一映射点 `apps\desktop\lib\src\widgets\priority_marks.dart:210` `quadrantOf({required bool important, required bool urgent})`。

**交互要求**：
- **标题**：点击标题文字 ⇒ 原地变成 `TextField`（可编辑），`Enter`/失焦提交、`Esc` 取消；提交调用 `TodoRepository.setTitle`（§3）。空标题按 W1 的口径被拒 ⇒ 提交失败时**保持编辑态并给出可见提示**，不要静默吞掉。
- **重要性 / 紧急性**：各用**一个下拉**（`PopupMenuButton`）选择 是/否（文案走 l10n），落库用 `setQuadrant(todo.id, quadrantOf(important: x, urgent: y))`，或直接用 `Quadrant` 枚举值（W1 的签名是 `setQuadrant(int, Quadrant)`，按实际枚举语义对齐）。
- **到期时间**：用**既有** `widgets\date_picker_sheet.dart`（`:15`，全站唯一日期选择组件，支持 `allowNoDeadline`）弹出选择日期 / 清除到期 ⇒ 落库 `setDueDate(todo.id, 'YYYY-MM-DD' | null)`。
  - **裁决**：到期时间本批**维持纯日期**（不引入时分，不需要 schema 迁移）；若用户想要"日期+时刻"，属下一批范围。
- **下拉必须是真下拉**（弹出菜单），到期用日期网格弹层（既有组件），不要自造第三种交互。
- 可复用既有件：`widgets\priority_marks.dart:304` `PriorityMarkPicker`、`widgets\chip_row.dart:7/32` `ChipRow`/`ChipOption`、`todo_pool_page.dart:943/968/983` 的 `_fieldDecoration` / `_bodyStyle` / `_monoStyle`。
- 样式硬约束：圆角只准 `AppTokens.radius = 4`（`theme\app_tokens.dart:19`），禁胶囊化；正文 ≥14px、标签 ≥12px；可交互边界必须 `hairStrong`（≥3:1）；**不得在 widget 里写死像素**（`theme\density_profile.dart:4`）；状态 = 形状 + 文字双通道；禁 emoji 当功能图标。

### 4.3 ④ 复盘「保存到当日，不设项目归属」

落点：`apps\desktop\lib\src\widgets\review_section.dart`（366 行），挂在 `pages\today_page.dart:205-213`（`ReviewSection()` 在 `:209`）。
- 现状：「→ 记到项目」按钮 `:297-301`（key `review-increment-to-project`）→ `ProjectStore.appendIncrement`（`:214-220`）→ 表 `project_increment`。
- **已存在的事实**：复盘本体早已**自动**落 `day_log`（`saveReview`，防抖 700 ms + dispose 冲刷，`:105-141`）；`day_log` **没有 project_id 列** ⇒ "保存到当日且不设项目归属"的数据路径**已经存在**（`packages\core_db\lib\src\tables.dart:151-234`；仓储 `packages\core_data\lib\src\repositories.dart:184-205` `saveReview`；草稿 `packages\core_data\lib\src\models.dart:141-195` `ReviewDraft`）。
- **裁决（已定）**：**不新建表、不做 schema 迁移**（新表 + 仓储要动 `project_increment.project_id NOT NULL` + 级联删除，代价与收益不成比例）。改为**显式 UI 入口**：
  - 在「记到项目」旁新增一个动作（例如「保存到当日」，key 如 `review-save-to-day`）：点击 ⇒ **立即冲刷**当前复盘草稿到 `day_log`（与自动保存同一条写入路径），**不创建** `project_increment` 行，**不设任何项目归属**。
  - 成功后显示可见状态（例如「已保存到当日 HH:mm」），失败时显示可见错误。
  - 页面里补一句轻量说明：内容自动保存到当日、不带项目归属；「记到项目」是**额外**记一条项目增量。
  - 保留「记到项目」原行为不变（它是并行的另一种动作，不是二选一替换）。
- **不要**改 `widgets\mood_section.dart:72-73`（心态 8 维，独占 `next_action`）、`widgets\timeline\plan_item_detail_dialog.dart:460-464`（那是回填 `result_note`，不是复盘）、`widgets\goal_month_review.dart`（目标复盘，独立体系）、`mobile\mobile_review_sheet.dart:109-131`（移动端，本批不动）。

### 4.4 ① 同步页可见性加固

落点：`apps\desktop\lib\src\pages\sync_page.dart`。
- 在页面顶部（现有 `ListView` 之前）加一条**概览条**：本机身份（设备名 / 机器码短串）、本机服务端状态（运行中 / 未启动 + 端口）、已配对设备数、待处理冲突数。数据来自页面现有 state（`_deviceId` / `_machineCode` / `_hasCredential` / `_serverRunning` / `_serverPort` / `_peers` / `_conflicts`），**不要**新开 provider 或新开 DB 查询。
- 加载中（`_loading == true`）时也给一行骨架/文案，不要整页只有转圈。
- 文案走 l10n（新增 key 放既有 sync 相关 parts；中文值）。
- **不要**改导航结构、不要把同步页挪位、不要新增 WebDAV / 云同步入口。

## 5. 测试要求

1. **同步页可见性证据**（`apps\desktop\test\sync_page_test.dart`，**该文件 B69 已存在**（493 行，已覆盖导航第 10 项 / 机器码 / 扫描超时 / 配对错误码 / 冲突箱））：在**已有**文件里追加概览条断言，**不要新建同名文件**。沿用该文件既有的 `_newDb()` / `_container()` / `_pumpPage()` / `_settle()` 夹具范式（真库 + `ProviderScope` + `l10nScope`）。断言**六张卡片各自的关键文案可见**（断字面量或既有 key，不断 `find.text(t.xxx)`），并断言概览条上的关键字段可见。**这是 R5 证据要求**：不能只靠"grep 到 6 个类"就说页面不空。
2. **时间下拉**（`slot_range_dialog_test.dart` 或既有同类文件）：断言点数字会**弹出下拉菜单**（`find.byType(PopupMenuButton)` / `PopupMenuItem` 出现），选中某小时后界面上小时数字变化；分钟下拉只提供 00/15/30/45 四个值；`+`/`-` 仍然工作（保住 `timeline_day_grid_test.dart` 的 tooltip 断言）。
3. **待办就地编辑**（`todo_pool_page_test.dart`）：断言点击标题出现编辑框、提交后**重读数据库**看到新标题；重要性下拉能改；紧急性下拉能改；到期能选日期与清除。断字面量。
4. **复盘保存到当日**（`review_section_test.dart`）：断言点「保存到当日」后 `day_log` 有当天记录、**`project_increment` 没有新增行**（这是本项的核心判据，不能只断言按钮存在）。
5. 所有新测试断**结构 / 数据 / token**，不断字形像素；desktop 测试不预载字体。

## 6. 验证装置（你必须自己跑，并贴真实输出）

```powershell
$ErrorActionPreference = 'Continue'
$B = 'F:\soft\00selfmade\fluxlog'
$env:http_proxy=$null; $env:https_proxy=$null; $env:ALL_PROXY=$null; $env:HTTP_PROXY=$null; $env:HTTPS_PROXY=$null
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
& 'F:\soft\flutter\flutter\bin\flutter.bat' analyze --no-pub        # 在 apps\desktop 下跑，期望逐字 No issues found!
& 'F:\soft\flutter\flutter\bin\flutter.bat' test --no-pub test\sync_page_test.dart test\todo_pool_page_test.dart test\review_section_test.dart test\slot_range_dialog_test.dart
```
（`flutter` 路径以本机实际为准，报告里写明你用的路径。）
- **不需要**跑 desktop 全量测试（控制器在收口时统一跑全量并更新门禁期望值）；但你必须把你负责的测试文件跑绿。
- 若跑了全量，事先用 `Rename-Item` 把 `apps\desktop\build\test_cache\build` 改名挪走。

## 7. 报告格式（贴进最终回答，别写文件）

1. 实际改动的文件清单（相对仓库根）+ 每个文件改了什么（类/方法级）。
2. `flutter analyze` 真实输出摘要（是否逐字 `No issues found!`）+ 你负责的测试文件的**真实结果**（用例数 / 失败数）。
3. 新增 l10n key 清单（英文 key → 中文值）。
4. 明确写出**未做 / 未验证**的事（例如"未动 packages\**""未改 date_picker_sheet""未跑全量 desktop 测试"）。
5. 与 §3 契约的偏差（没有就写"无偏差"）。
6. 自检：是否改过 §2 写集之外的文件？逐条回答（应为"否"；若为"是"必须给出路径和原因）。

## 8. 不要做的事

- 不要动 `packages\**`、日历文件、`theme\**`。
- 不要给到期时间加时分（不需要迁移，也禁止引入迁移）。
- 不要新建表 / 做 schema 迁移（复盘按 §4.3 的裁决走）。
- 不要做 WebDAV / 云同步。
- 不要 commit / push / 出包 / 抬版本。
- 不要读 `maintenance\task-state\LATEST.md`。
