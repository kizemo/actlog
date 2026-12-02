# B40 计划 · 待办池页四项调整（用户亲列）

> 本文件是 B40 的**唯一实现契约**。worker 只按本文件的裁决与写集动手，不自行加项、不自行改口径。
> 控制器（root）不碰 `apps\**` / `packages\**`（R1），产品代码只经 worker 子会话实现。

## §1 背景与目标

B39 已把「新建待办表单精简 + 列表完成勾选」落地并发布（v1.2.4，官网 + GitHub Release 已发，台账 §11.62）。
用户在 2026-12-01 23:14 当轮**亲列** B40 待办池页 4 项调整（原文见下，不代拟、不加项）：

> B40待办清单：待办池页
> 1. 新建待办的"加入主页计划"按钮，修改为"确认"按钮，添加"取消"按钮，点击确认收录新建的待办事项，或取消收录。按钮不要占据一整行，缩小宽度，和到期日期、分级设置为一行，靠右排列（如屏幕宽度不足，则换行，居中）。填写框中 "待办标题（必填）"，修改为"待办内容（必填）"。到期日期，点击应可以弹出日历盘，可以点击选择
> 2. 待办列表，已经勾选完成的待办事项，可以再次点击对号，取消完成状态；
> 3. 待办列表，去除"捞入"按钮，添加"删除"按钮；两个按钮在一行并列显示，尽量不要换行。
> 4. 待办列表，去除优先级、预估、象限，添加重要性、紧急性。

**目标**：4 项在待办池页（`apps/desktop/lib/src/pages/todo_pool_page.dart`）全部落地，带判别性用例，全量门禁 PASS，
出本地安装包 + 装机真机取证，**停在人工验收点**（git commit/push/tag、站内替换、GitHub Release 均不在本批授权内）。

## §2 盘上勘察（控制器 2026-12-01 实读，值均为盘上回读）

| # | 事实 | 证据位置 |
|---|---|---|
| M1 | 待办池页 809 行。表单 = 标题 `TextField`(key `todo-new-title`) + `Wrap` 内到期 `TextField`(key `todo-new-due`, 宽 148) + 4 枚轴芯片(`todo-new-urgent-urgent` / `todo-new-urgent-noturgent` / `todo-new-important-important` / `todo-new-important-notimportant`) + 提交按钮(key `todo-new-submit`, 文案 `l10n.dialogPoolAddToToday`「加入主页计划」) | `todo_pool_page.dart` L130–211 |
| M2 | 表单提交 `_submit()` = `repos.todo.create(title, dueDate, quadrant)` + `repos.todo.pullToPlan(todoId, dueDate ?? todayProvider)`（B39 C6 一步落主页计划） | `todo_pool_page.dart` L310–354 |
| M3 | 表格列 = 完成(34) / 标题(Expanded) / 优先级(72) / 预估(72) / 象限(64) / 到期(96) / 动作(132)；行内动作 = `Wrap` 内「捞入」`todo-pull-<id>` + 「加入主页计划」`todo-plan-<id>`，**已完成行不渲染动作** | `todo_pool_page.dart` L436–442、L562–616 |
| M4 | 已完成行渲染 `Text('✅')`(key `todo-done-mark-<id>`)，未完成渲染 `Checkbox`(key `todo-done-<id>`)；`_complete()` 调 `markDone` | `todo_pool_page.dart` L516–541、L361–379 |
| M5 | `TodoRepository`：`listOpen()`(status=open 且 deleted_at IS NULL)、`listWithDone()`(open+done 且未删)、`create({title,detail,estMinutes,dueDate,projectId,quadrant,priorityAbc,status})`、**`markDone()` 单向**（注释原文：「没有『取消完成』，勾错只能重建一条（本批不做回滚）」）、`pullToPlan()`(要求 status=open + 同日幂等守卫) | `packages/core_data/lib/src/repositories.dart` L772–1057 |
| M6 | `todo` 表**已有 `deleted_at` 墓碑列**，`listOpen/listWithDone` 都过滤 `deleted_at IS NULL` ⇒ 软删基础设施现成，无需 schema 改动 | `packages/core_data/lib/src/repositories.dart` L786/814、L1040–1050；`packages/core_db/lib/src/tables.dart` L357+ |
| M7 | `PlanItemRepository.softDelete` 是项目软删先例：写 `deleted_at` 墓碑 + `op=delete` oplog + `rev+1`，**绝不物理删除** | `repositories.dart` L673–697 |
| M8 | l10n 可复用键（**已存在，零新增**）：`timelineConfirmAction`=确认/Confirm、`common.cancel`=取消/Cancel、`common.commonDelete`=删除/Delete、`commonAxisImportant/NotImportant/Urgent/NotUrgent`=重要/不重要/紧急/不紧急（含英文） | `parts/timeline.dart` L235/415；`parts/common.dart` L82/109/121–130、L145/172/184–193 |
| M9 | l10n 计数硬断言：`l10n_base_test.dart` L28–29 = 713 getter、L36–37 = 6 list、L45 = 59 method、L122 = 合计 778 | `apps/desktop/test/l10n_base_test.dart` L27–122 |
| M10 | 全站唯一日期组件 `DatePickerSheet.show(context, initial:, weekStart:, allowNoDeadline:)` → `String?`；`initial` 必须 `YYYY-MM-DD`（`initState` 取 `substring(0,7)`）；`allowNoDeadline=true` 时「无期限」返回 null。**项目铁律：任何页面不得自造日期选择控件** | `apps/desktop/lib/src/widgets/date_picker_sheet.dart` |
| M11 | 确认弹窗组件 `showConfirmDialog(context, title:, message:, confirmLabel:, cancelLabel:, destructive:)` → `Future<bool>`，确认/取消键 `confirm-dialog-confirm` / `confirm-dialog-cancel` | `apps/desktop/lib/src/widgets/confirm_dialog.dart` |
| M12 | 象限映射唯一入口 `quadrantOf({important, urgent})`（`apps/desktop/lib/src/widgets/priority_marks.dart` L210）；`Quadrant.isImportant` = q1\|q2，`isUrgent` = q1\|q3 | `packages/core_domain/lib/src/enums.dart` L19–42 |
| M13 | 门禁脚本 `$expect`：`desktop.test` = `$ExpectDesktopTests`（命令行传入）、`core_data.test` = **硬编码 266**、`core_db.test` = 144、`core_domain.test` = 91；判据只认 `reports\task51-gate\summary.txt` 的 `GATE_VERDICT` | `reports/task51-gate.ps1` L692–697 |
| M14 | 门禁 `$patterns` 白名单已含：`apps/desktop/lib/src/pages/todo_pool_page.dart`、`apps/desktop/test/todo_pool_*`、`apps/desktop/test/task63_*.dart`、`apps/desktop/lib/src/l10n/l10n_keys.dart`、`apps/desktop/lib/src/l10n/parts/dialog.dart`、`apps/desktop/test/l10n_base_test.dart`、`apps/desktop/test/l10n_harness.dart`、`apps/desktop/pubspec.yaml`、`apps/desktop/lib/src/app_version.dart`、`apps/desktop/test/task46_*`、`apps/desktop/test/b39_*.dart`、`packages/core_data/lib/src/repositories.dart`、`packages/core_data/test/todo_repository_test.dart`、`apps/desktop/lib/src/providers_p1.dart`、`apps/desktop/lib/src/widgets/date_picker_sheet.dart` | `reports/task51-gate.ps1` L144+ |
| M15 | 既有待办池测试：`b39_todo_pool_test.dart`（L33 `_kSubmit = ValueKey('todo-new-submit')`、L167 断言 `find.text('加入主页计划')`、L282–283 断言 `todo-pull-<id>` / `todo-plan-<id>`）、`task39_todo_pool_test.dart`（L189 tap `todo-new-submit`）、`task56_todo_pool_refresh_test.dart`、`todo_pool_page_test.dart`、`todo_pool_schedule_test.dart`、`task63_w7_l10n_test.dart`（L190/193–198/204/212/240/271 断言旧文案） | 各测试文件 |

## §3 裁决（C1–C18，worker 不得自行翻案）

### C1 本批内容边界
只做用户亲列 4 项，**不加项、不代拟**。已知遗留（AJ-01 全角括号、窄窗溢出补证、`make_installer.ps1` 默认版本 1.0.0）**不在本批**，只登记不改。

### C2 「确认 / 取消 / 删除」三词的 l10n 口径
- 「确认」= 既有键 `timelineConfirmAction`（中文「确认」/ 英文 'Confirm'）。
- 「取消」= 既有键 `common.cancel`（「取消」/ 'Cancel'）。
- 「删除」= 既有键 `common.commonDelete`（「删除」/ 'Delete'）。
- 这三词**零新增 l10n 键**。行内「加入主页计划」按钮继续用既有 `dialogPoolAddToToday`（该键因行内按钮保留，**不得删键**）。

### C3 表单「确认」按钮的语义
沿用 B39 `_submit()` 行为，**只改文案与排布**：
1) `repos.todo.create(title:, dueDate:, quadrant:)`（标题去空后为空 ⇒ 抛 `ArgumentError`，页面照旧显示 `l10n.dialogTodoTitleRequired`，不落库）；
2) `repos.todo.pullToPlan(todoId, dueDate ?? ref.read(todayProvider))`（一步落主页计划，B39 C6 不翻案）；
3) 成功后清空标题/到期/两轴选择，失效 `todoPoolProvider` / `todoPoolWithDoneProvider` / `slottedTodosProvider`。
按钮 key 保持 `todo-new-submit`（既有测试靠它定位），文案换成 `l10n.timelineConfirmAction`。

### C4 表单「取消」按钮的语义
- **不落库**（不 create、不 pullToPlan）。
- 清空标题、到期、两轴选择；焦点回标题框（`FocusScope` 或 `_title.selection = TextSelection.collapsed(offset: 0)`）。
- 可重复点击，无副作用，无错误提示。
- 新按钮 key：`todo-new-cancel`。

### C5 表单控件排布（用户第 1 条的排版硬要求）
目标：**到期输入 + 分级（两轴 4 枚芯片）+ 「确认」「取消」两枚小按钮**。
- 宽裕时：同一行，按钮组**靠右**排列，**不占一整行**。
- 宽度不足时：按钮组换行并**居中**。
- 实现：用 `LayoutBuilder` 判可用宽度 —— 够宽走 `Row`（左 = 到期输入 + 芯片组 `Expanded`/`Wrap`，右 = 按钮组 `MainAxisSize.min`），不够宽走 `Column`（上 = 到期 + 芯片，下 = 按钮组 `Wrap` + `alignment: WrapAlignment.center`）。
- **禁止 `Row` 溢出**：项目既有铁律（表单注释 L128–129）—— 字号缩放到 200% 时 `Row` 会溢出、`Wrap` 只换行。
- 按钮用既有 `_PoolButton`（`dense: true`），缩小宽度，不加 `SizedBox(width: double.infinity)`。

### C6 到期日期 = 全站唯一日历盘
- 点击到期输入框（`todo-new-due`）弹出 `DatePickerSheet.show(context, initial: <YYYY-MM-DD>, allowNoDeadline: true)`。**禁止自造日历控件**（项目铁律）。
- `initial`：输入框当前值合法（非空且能解析成 `YYYY-MM-DD`）则用它，否则用今天（`ref.read(todayProvider)`）。**必须是 `YYYY-MM-DD`**，否则组件 `initState` 的 `substring(0,7)` 会炸。
- 返回值：`null`（取消）⇒ **保持原值不变**；若组件能区分「无期限」与「取消」，「无期限」清空输入框，「取消」不动。worker 须先读 `date_picker_sheet.dart` 全文确认 `null` 的两种来源可否区分，并在报告里写明采用哪种口径。**默认口径：无法区分时，null 一律保持原值不变**（宁可少一个清空入口，不误清用户已填日期）。

### C7 表单标题提示文案
`dialogPoolTitleHint` 取值：中文「待办标题（必填）」⇒「**待办内容（必填）」**；英文 'Todo title (required)' ⇒ 'Todo content (required)'。
**改取值不新增键** ⇒ getter 713 / list 6 / method 59 / 合计 778 中，只有 C8 的两个新列头键带来增量。

### C8 列表列头新增 2 个 l10n 键
- `dialogPoolColImportant` = 键 `dialog-pool-col-important`，中文「**重要性**」，英文 'Importance'。
- `dialogPoolColUrgent` = 键 `dialog-pool-col-urgent`，中文「**紧急性**」，英文 'Urgency'。
- 同步 4 处：`l10n_keys.dart`（键常量 + `byGetter` 映射）、`parts/dialog.dart`（中文实现 + 英文实现）、`l10n_harness.dart`（登记表 `L10nKeys.xxx: (AppLocalizations t) => t.xxx`）、`l10n_base_test.dart`（计数 getter **713→715**、合计 **778→780**，共 3 处数字 + 键集断言）。
- 键名必须 kebab-case（`l10n_base_test.dart` 有 kebab 正则断言）。

### C9 列表列替换
- **删**「优先级」`_wPriority`(72)、「预估」`_wEst`(72)、「象限」`_wQuadrant`(64) 三列：表头 `_headCell(l10n.dialogPoolColPriority/ColEst/ColQuadrant)` 与行内 `Text(todo.priorityAbc?.code)` / `Text(formatEstDuration(...))` / `Text(todo.quadrant?.code)` 一并删；三个列宽常量删掉。
- **增**「重要性」`_wImportant`、`紧急性」`_wUrgent` 两列（各 64），表头用 C8 新键。
- 数据来源 = **既有 `todo.quadrant`**（`Quadrant.isImportant` = q1|q2；`isUrgent` = q1|q3，见 M12）。**`packages/core_db` 与 `packages/core_domain` 零改动**，不新增任何列/枚举/迁移。

### C10 重要性 / 紧急性单元格取值
- 重要性列：`重要`（`commonAxisImportant`）/ `不重要`（`commonAxisNotImportant`）；紧急性列：`紧急`（`commonAxisUrgent`）/ `不紧急`（`commonAxisNotUrgent`）。
- `todo.quadrant` 为 null 或非法码 ⇒ 显示 `'—'`（与既有列同一占位约定）。
- 值的推导走 `Quadrant.fromCode(todo.quadrant)`，不得在页面里手写 q1..q4 判断（唯一映射点在 `priority_marks.dart` / `enums.dart`）。

### C11 行内动作：去「捞入」、加「删除」
- **删**「捞入」按钮（key `todo-pull-<id>`）、`_pull()` 方法、`_pullingId` 状态、`todoPullTargetDateProvider` 的页面引用（provider 本身在 `providers_p1.dart`，**该文件零改动**，其它页面可能还在用）。
- **留**「加入主页计划」（key `todo-plan-<id>`，文案 `l10n.dialogPoolAddToToday` 不变）。
- **增**「删除」（key `todo-delete-<id>`，文案 `l10n.commonDelete`）。
- 两按钮**同一行并列、尽量不换行**：动作列内用 `Row` + `MainAxisSize.min`（或 `Wrap(spacing: 4)` 且确保两枚 dense 按钮总宽 < 列宽）。动作列宽从 132 调整为能容纳两枚按钮的实测值（**≥ 132**，worker 在报告里写死取值与理由）。

### C12 「删除」= 软删 + 二次确认
- 仓储新增 `TodoRepository.softDelete(String todoId)`：写 `deleted_at` 墓碑 + `op=delete` oplog + `rev+1`（照 M7 `PlanItemRepository.softDelete` 的写法与 `writeWithOplog` 约定），**绝不物理删除**。
- 错误约定与 `markDone` 一致（`StateError`）：不存在 / 已软删 ⇒ 抛 `StateError`，**不留下任何写入**。
- 页面删除前弹确认框：`showConfirmDialog(context, title:, message:, confirmLabel: l10n.commonDelete, cancelLabel: l10n.cancel, destructive: true)`；确认键 `confirm-dialog-confirm`，取消键 `confirm-dialog-cancel`。取消 ⇒ 不动数据。
- 删除成功后失效 `todoPoolProvider` / `todoPoolWithDoneProvider` / `slottedTodosProvider`。
- **连带**：`plan_item` 里指向该待办的计划行**不联动软删**（本批不做级联），但待办本体消失后计划行仍是独立快照 —— worker 在报告里写明这一口径。

### C13 取消完成
- 仓储新增 `TodoRepository.markUndone(String todoId)`：`status='open'` + `completed_at=NULL`，**幂等**（已是 open 直接返回，不写第二笔）；已软删 ⇒ `StateError`；状态非 open/done ⇒ `StateError`。
- 页面：已完成行的 `✅`（key `todo-done-mark-<id>`）**改为可点**（`GestureDetector` / `InkWell`，`key` 不变），点击 ⇒ 调 `markUndone` ⇒ 回退成 `Checkbox`(key `todo-done-<id>`) ⇒ 右栏（用 `listOpen()`）**自动重新出现**该待办。
- 取消完成后该行**重新获得**「加入主页计划」按钮（见 C14）。

### C14 已完成行的动作区
已完成行**只渲染「删除」**，不渲染「加入主页计划」—— `pullToPlan` 要求 `status='open'`，已完成行点它必然抛 `StateError`。（B39 C10 的精神延续：C10 说已完成行不给动作，本批因新增「删除」而部分放开，但「加入主页计划」仍不给。）

### C15 版本与出包
- 版本 **1.2.4+5 ⇒ 1.2.5+6**，三处一致：`apps/desktop/pubspec.yaml`、`apps/desktop/lib/src/app_version.dart`、以及**所有含版本字面量的测试**（worker 须 grep 全仓找齐，含 `apps/desktop/test/task46_font_version_test.dart` 及 B39 曾同步过的 `b37_` / `b38_` 测试）。
- 只做**本地出包 + 装机 + 真机取证**；**不做** commit / push / tag、站内替换、GitHub Release（本批未授权，R8 人工验收点）。

### C16 接力链口径
- **不起新链**：现链 6/6 done 且 `cap_reached=true`（不得重启），且用户本轮**未**下达「启动接力链 / 继续接力 / 自动推进」指令（AGENTS §A 起环权规则）。本批**单会话内派 worker** 完成。
- 台账回写仍走 `docs\relay\relay-ledger.ps1` 的 `notes_append`（notes 只追加，`status` 保持 `done`）。

### C17 右栏零改动
`apps/desktop/lib/src/widgets/todo_rail_panel.dart` **零改动**：`listOpen()` 天然满足「已完成从右栏消失、取消完成后重新出现」。`providers_p1.dart` **零改动**。

### C18 门禁与出包纪律
- 跑全量前先 `Move-Item` 把 `apps\desktop\build\test_cache\build` **改名挪走**（不删，R4），否则 OS Error 183 挂死。
- 镜像环境变量**进程内设置**：`$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'`；`$env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'`。
- 门禁 `--concurrency=4`；**成败只认** `reports\task51-gate\summary.txt` 的 `GATE_VERDICT`。
- 新增用例后**必须用当轮新数字**重跑：desktop 由 `-ExpectDesktopTests` 传入；`core_data` 期望值硬编码在 `reports\task51-gate.ps1` 的 `$expect`，**由控制器**按 worker 实测数字改（worker 只报数，不改 `reports\`）。

## §4 派工契约

### 4.1 写集（worker 可写，逐字；**写集外一律不动**）

| 文件 | 本批改动 |
|---|---|
| `packages/core_data/lib/src/repositories.dart` | 新增 `markUndone` + `softDelete`（C12/C13） |
| `packages/core_data/test/todo_repository_test.dart` | 新增仓储用例（**加在既有文件内**，避免新增门禁白名单条目） |
| `apps/desktop/lib/src/pages/todo_pool_page.dart` | 4 项全部（C3–C14） |
| `apps/desktop/lib/src/l10n/l10n_keys.dart` | +2 键常量 + `byGetter` 映射（C8） |
| `apps/desktop/lib/src/l10n/parts/dialog.dart` | +2 键中英实现；改 `dialogPoolTitleHint` 中英取值（C7/C8） |
| `apps/desktop/test/l10n_harness.dart` | +2 键登记（C8） |
| `apps/desktop/test/l10n_base_test.dart` | 计数 713→715、778→780 + 键集断言（C8） |
| `apps/desktop/test/task63_w7_l10n_test.dart` | 旧文案断言同步（C7）+ 新键断言（C8） |
| `apps/desktop/test/b40_todo_pool_test.dart` | **新建**：B40 行为用例 |
| `apps/desktop/test/b39_todo_pool_test.dart` | 因 B40 行为变更失效的断言最小化修正（如 L167「加入主页计划」→「确认」、L282「捞入」键移除） |
| `apps/desktop/pubspec.yaml` | version 1.2.5+6（C15） |
| `apps/desktop/lib/src/app_version.dart` | version 1.2.5+6（C15） |
| 含版本字面量的其它测试（grep 找齐） | 版本同步（C15） |
| `reports/b40-w1-report.md` | worker 唯一报告文件 |

**明令零改动**：`packages/core_db/**`（schema FROZEN，144 不动）、`packages/core_domain/**`（91 不动）、
`apps/desktop/lib/src/providers_p1.dart`、`apps/desktop/lib/src/widgets/todo_rail_panel.dart`、
`apps/desktop/lib/src/widgets/date_picker_sheet.dart`、`apps/desktop/lib/src/widgets/confirm_dialog.dart`、
`reports/**`（门禁脚本由控制器改）、`docs/**`（计划与台账由控制器写）、`AGENTS.md`。

### 4.2 验收判据（worker 自验，控制器复核）

1. `flutter analyze` 输出逐字 `No issues found!`（desktop + core_data 两个包）。
2. `flutter test` 全绿；desktop 与 core_data 的**实测用例数**写进报告（控制器据此改门禁期望值）。
3. `core_db` = 144、`core_domain` = 91 **不变**。
4. **B40 判别性用例**（至少覆盖，逐条独立断言）：
   - 表单存在「确认」(`todo-new-submit`) 与「取消」(`todo-new-cancel`) 两枚按钮；文案分别为「确认」「取消」。
   - 点「确认」：待办入库 **且** 进主页计划（`plan_item` 有对应行）。
   - 点「取消」：待办**未入库**、表单被清空、**无**错误提示。
   - 表单标题提示 = 「待办内容（必填）」。
   - 点到期输入弹出 `DatePickerSheet`（断言日历盘 widget 出现 / 关键 key），选择日期后输入框显示该日期。
   - 已完成行点 `✅`（`todo-done-mark-<id>`）⇒ 回到未完成（`todo-done-<id>` 出现），仓储 `status='open'`、`completed_at` 为 null。
   - 行内**无** `todo-pull-<id>` 按钮；有 `todo-delete-<id>` 与 `todo-plan-<id>`。
   - 删除按钮 ⇒ 先出确认框；取消则数据仍在；确认 ⇒ 该待办从列表消失且库里 `deleted_at` 非 null（软删，非物理删）。
   - 表头**无**「优先级」「预估」「象限」；**有**「重要性」「紧急性」；单元格按 quadrant 正确显示「重要/不重要」「紧急/不紧急」，空值显示 '—'。
5. 不残留 `print(`；Dart 源 LF、无 BOM；新增/改动文件风格与既有代码一致（注释写中文，英文注释只在对外部署文档语境）。

### 4.3 worker 报告格式（写入 `reports/b40-w1-report.md`）
逐条给出：改了什么（文件 + 关键行）、desktop 实测用例数、core_data 实测用例数、analyze 原文、4 项判别性用例的**名称与结果**、
遇到的坑与口径选择（尤其 C6 的 null 语义、C11 动作列宽取值）、未做/未验证项。

## §5 复选框清单（**只有控制器打勾**，worker 不得改本节）

- [x] W1 实现完成（4 项 + 仓储 2 方法 + l10n 2 键 + 版本号 + 用例）
- [x] W1 `flutter analyze` 逐字 No issues found!
- [x] W1 desktop / core_data 用例数已实测并报给控制器
- [x] W2 门禁 `$expect` 已按当轮新数字更新（controller）
- [x] W3 门禁 `GATE_VERDICT=PASS`（`reports\task51-gate\summary.txt`）
- [x] W4 安装包已出（`release\actlog-Setup-1.2.5_*.exe`，尺寸 + sha256 盘上回读）
- [x] W5 装机完成（安装目录 app 实际字节数 + sha256 落盘）
- [x] W6 真机取证完成（待办池页 4 项界面证据落 `reports\b40-frames\`，沿用 B39 的 `b39-frames` 惯例）
- [x] W7 台账 `notes_append` 提交成功（`LEDGER_COMMITED` + 新 sha 回读）
- [x] W8 `AGENTS.md` §7 快照与 R3 读数同步（controller）
- [x] W9 停在人工验收点（commit/push/tag/站内替换/GitHub Release **未**执行）

## §6 用户 4 项 → 裁决/写集/用例 映射

| 用户条目 | 裁决 | 主要写集 | 判别性用例 |
|---|---|---|---|
| 1 确认/取消按钮、缩小同行靠右、标题提示改名、日历盘 | C2/C3/C4/C5/C6/C7 | `todo_pool_page.dart`、`parts/dialog.dart`（取值） | 确认入库+入计划、取消不入库、提示文案、日历弹出选日期 |
| 2 已完成可再点取消完成 | C13 | `repositories.dart`(+markUndone)、`todo_pool_page.dart` | 点 ✅ 回退 Checkbox、status='open' |
| 3 去捞入、加删除、两按钮一行 | C11/C12/C14 | `repositories.dart`(+softDelete)、`todo_pool_page.dart` | 无捞入键、删除确认框、软删墓碑、两按钮同行 |
| 4 去优先级/预估/象限，增重要性/紧急性 | C8/C9/C10 | `todo_pool_page.dart`、`l10n_keys.dart`、`parts/dialog.dart`、`l10n_harness.dart`、`l10n_base_test.dart` | 表头集合、单元格取值、空值 '—' |

## §7 收口（控制器执行，标准路径）

1. W1：派 worker（模型 `custom_provider:provider-aa5659/deepseek-v4.1-flash-1017`，effort=max，通道 `task`，`agent_name=worker`，**单写者**）实现 §4 写集。
2. W2：控制器把 worker 实测的 desktop / core_data 用例数写进 `reports\task51-gate.ps1` 的 `$expect`（并把 `apps/desktop/test/b40_*.dart` 登记进 `$patterns` 白名单）。
3. W3：控制器亲跑门禁（挪走 `build\test_cache\build` + 镜像进程内设置 + `--concurrency=4`），判据 = `reports\task51-gate\summary.txt` 的 `GATE_VERDICT`。
4. W4：出包（`tools\build\make_installer.ps1`），尺寸 / sha256 盘上回读落盘。
5. W5：装机，安装目录实际字节数 + sha256 落盘，与包内 payload 对拍。
6. W6：真机取证（待办池页 4 项界面证据），落 `reports\b40-real\`。
7. W7：台账 `notes_append`（英文单条）+ 回读新 sha。
8. W8：`AGENTS.md` §7 快照同步（含 R3 读数）。
9. W9：**停在人工验收点**，把 commit/push/tag、站内替换、GitHub Release 三项作为待授权项交回用户。

## §8 不做清单（本批明确不做）

- git commit / push / tag（B40 收口时工作树保持未提交状态）
- 站内替换（官网下载页）、GitHub Release 发布
- 新起接力链（C16）
- `packages/core_db` / `packages/core_domain` 任何改动
- 窄窗（窄屏）溢出补证、AJ-01 全角括号、`make_installer.ps1` 默认版本 1.0.0 修正
- 已完成待办的 `plan_item` 级联软删（C12 明确不做）
