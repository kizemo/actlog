# B39 · 待办池表单精简 + 列表完成勾选（接力链计划文档）

> 本文件是 B39 批次的**唯一实现契约**。接力链每一环都是新的会话，必须先读本文件再动手。
> 裁决顺序：`用户当轮指令` > `AGENTS.md` > `docs\relay.json` > `docs\AGENT-RELAY.md` > 本文件 > `docs\RELAY-ADAPTATION.md`。
> 真源一律在仓库内 `F:\soft\00selfmade\practilog`。**禁止**读取 `E:\Users\Duanyi\.minimax\.minimax\maintenance\task-state\LATEST.md`（那是别的项目的交接卡，R7）。

---

## 1 背景与目标

用户 2026-12-01 当轮原话（两项页面优化 + 跑接力链）：

> 添加待办表单精简：只保留「待办事项、截止日期（可选）、单选【紧急、不紧急】、单选【重要、不重要】（对标计划中任务的分类）」，动作只保留一个按钮「加入主页计划」。
> 待办列表加完成勾选框：点击显示 ✅ 表示已完成；已完成的待办从日志主页面右边栏待办列表中消失；未完成的全部显示在右栏。
> 用 /agentask-relay 接力链持续运行完成全部任务；MiniMax token 耗尽时自动切 deepseek。

拆成两个可验收的产品目标：

- **G1 表单精简**：新建待办表单只剩 4 个输入（标题 / 截止日期（可选）/ 紧急单选 / 重要单选）+ 1 个动作按钮「加入主页计划」。
- **G2 完成勾选**：待办列表每行可勾选完成，勾选后该行显示 ✅；已完成的待办不再出现在**日志主页面右栏待办列表**；未完成待办**全部**出现在右栏。

收尾标准路径（B38 同款）：门禁 → 出包 → 装机 → 真机取证 → 台账回写 → **停在 git commit/push 人工验收点**。

---

## 2 盘上勘察（控制器 2026-12-01 实测；链上**只复核 M1–M5**，其余按本节直接用）

### 2.1 M1–M5 必须复核的 5 条事实（链上第 1 环先复核，任何一条对不上就停下写 blocked）

| 编号 | 事实 | 复核方式 |
|---|---|---|
| M1 | `apps/desktop/lib/src/pages/todo_pool_page.dart`（799 行）现有新建表单含：标题 `todo-new-title`、预估 `todo-new-est` + `EstUnitPicker`、起始 `todo-new-start`、截止 `todo-new-due`、ABC `ChipRow`、Q1–Q4 `ChipRow`、提交按钮 `todo-new-submit`（文案 l10n `dialogPoolNew`） | 读该文件 `_buildCreateForm` / `_submit` / `_buildTable` |
| M2 | `packages/core_data/lib/src/repositories.dart` 的 `TodoRepository`（763–948 行）只有 `listOpen()`（`status='open' AND deleted_at IS NULL`，按 `created_at,id` 升序），**没有**写完成态的方法，**没有**含 done 的查询 | 读 `TodoRepository` |
| M3 | `apps/desktop/lib/src/widgets/timeline/todo_rail_panel.dart`（409 行）数据源是 `todoPoolProvider`（= `listOpen()`），全量显示不按日期过滤；已排期渲染只读条目、未排期渲染可拖条目 | 读该文件 + `providers_p1.dart` |
| M4 | `quadrantOf({required bool important, required bool urgent})` 在 `apps/desktop/lib/src/widgets/priority_marks.dart`（q1 重要+紧急 / q2 重要不紧急 / q3 不重要+紧急 / q4 都不）；l10n 键 `commonAxisUrgent` / `commonAxisNotUrgent` / `commonAxisImportant` / `commonAxisNotImportant` / `dialogPoolAddToToday` / `timelineTodoDoneAction` / `timelineKindDoneLabel` **已存在**（中英齐全） | grep 上述符号 |
| M5 | `packages/core_db/lib\src\tables.dart` 的 `todo` 表已有 `status`（默认 'open'，CHECK 允许 open/done/cancelled/archived）、`completed_at`（nullable）、`quadrant`（CHECK Q1–Q4）、`due_date`、`est_minutes`、`priority_abc` ⇒ **schema 不需要改** | 读 `tables.dart` |

### 2.2 既有行为（实现时不得破坏）

- `TodoRepository.pullToPlan()` **不动 todo 状态**，只建 `plan_item`（快照 `source_todo_id` + title/est/quadrant/priority）；同日幂等守卫 `_hasTodoPlanItem`，重复捞入会抛 `StateError`；**要求 todo `status='open'`**。
- `TodoRepository.create()` 走 `OplogWriter.writeWithOplog`；标题空抛 `ArgumentError`；`dueDate` 非日历日抛 `ArgumentError`。
- `todoPoolProvider`（`listOpen`）当前被 `todo_pool_page.dart` / `todo_rail_panel.dart` / `day_grid.dart` / `quick_todo_dialog.dart` 消费；`projects_page.dart` 有 4 处 `ref.invalidate(todoPoolProvider)`。
- 待办池页面既有动作列两按钮：`todo-pull-<id>`（捞入）/ `todo-plan-<id>`（加入主页计划）；`_planToMain` 落点规则 = `todo.dueDate ?? todayProvider`。
- `Todo` 实体（`packages/core_domain/lib\src\entities.dart` 457–540 行）已含 `status` / `completedAt`；`TodoStatus` 枚举含 open/done ⇒ **core_domain 不需要改**（保持 91）。
- **l10n 零新增键**：本批全部文案复用既有键 ⇒ l10n 硬计数（713 / 778）不变。

### 2.3 门禁装置现状（`reports\task51-gate.ps1`）

- `$patterns`（写集白名单）**已含**：`apps/desktop/lib/src/pages/todo_pool_page.dart`、`apps/desktop/lib/src/widgets/timeline/*`、`apps/desktop/lib/src/providers_p1.dart`、`apps/desktop/lib/src/l10n/parts/dialog.dart`、`apps/desktop/lib/src/l10n/parts/common.dart`、`apps/desktop/lib/src/l10n/l10n_keys.dart`、`apps/desktop/test/todo_pool_*`、`apps/desktop/test/rail_todo_list_test.dart`、`packages/core_data/lib/src/repositories.dart`。
- `$pkgAllowed`（packages 豁免）**已含**：`packages/core_data/lib/src/repositories.dart`。
- `$expect`：`desktop.test = $ExpectDesktopTests`（运行时传入）、`core_data.test = 258`、`core_db.test = 144`、`core_domain.test = 91`。
- 当前基线（AGENTS.md §7 / R2）：desktop **1310**、core_data **258**、core_db **144**、core_domain **91**。
- `flutter analyze` 必须逐字 `No issues found!`；判据 `GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `VIOLATIONS=0` / `OUT_OF_SET=0`。

### 2.4 可复用的 B38 取证装置（不要重造）

| 用途 | 装置 |
|---|---|
| 出包驱动（flutter build + make_installer 两步） | `reports\b38-pkg-build.ps1`（改版本号即用） |
| 装机验证（`INSTALL_EXIT` / `PAYLOAD_MATCH` / `APP_LAUNCHED`） | `reports\b38-install-verify.ps1` |
| 真机驱动（点击/按键） | `reports\b38-drive.ps1` |
| 取帧 | `reports\b38-learn-frames.ps1`、`reports\b38-align-measure2.ps1` |
| Default 桌面探针 | `reports\task29-desktop-check.ps1` |
| 推送（gh api Git Data API 通道） | `reports\b38-push.ps1` |
| 出包 | `tools\build\make_installer.ps1 -Version '1.2.4'` |

### 2.5 现状落差（为什么要动 packages）

`listOpen()` 只查 open ⇒ 右栏天然只显未完成（M3 成立）。但要同时做到「列表能看到 ✅」与「右栏不显示已完成」，仓储层必须补上**含 done 的查询**与**写完成态的方法** ⇒ `packages/core_data` 要改，core_data 测试数 258 → 258+M，`$expect` 同步（**不放宽任何其它判据**）。

---

## 3 裁决（控制器已定稿，链上不得自行改方向；要改先写 blocked）

- **C1 表单保留项**：标题（必填）、截止日期（可选）、紧急单选【紧急 / 不紧急】、重要单选【重要 / 不重要】。
- **C2 表单删除项**：预估时长（`todo-new-est` + `EstUnitPicker`）、起始时间（`todo-new-start`）、ABC 优先级 `ChipRow`、Q1–Q4 象限 `ChipRow`。**不保留「未分级」选项**。
- **C3 两轴默认值**：紧急 = 不紧急、重要 = 不重要 ⇒ 象限恒为 **Q4**（`quadrantOf(important: false, urgent: false)`），表单产出的待办 `quadrant` 恒非空。
- **C4 两轴控件形态**：复用页面既有 `ChipRow` 组件做**单选**（选中态高亮、互斥），不新造控件；文案用既有 l10n 键（`commonAxisUrgent` / `commonAxisNotUrgent` / `commonAxisImportant` / `commonAxisNotImportant`），**零新增 l10n 键**。
- **C5 唯一动作按钮**：按钮文案 = 既有 l10n `dialogPoolAddToToday`（「加入主页计划」/「Add to today's plan」），key 保持 `todo-new-submit`。
- **C6 按钮语义（落点日期）**：点击「加入主页计划」= **新建待办 + 立即加入主页计划**，落点日期 = `todo.dueDate ?? todayProvider`，与页面既有逐行「加入主页计划」动作（`_planToMain`）**完全一致**（有截止日就落截止日，无截止日就落今天）。新待办不可能命中 `_hasTodoPlanItem` 同日幂等守卫。
- **C7 完成语义**：`todo.status='done'` + `completed_at` 写入；**不碰 `plan_item`**，**不置 `plan_item.done_at`**。
- **C8 完成态可逆性**：本批只做**单向勾选完成**（沿用 `timelineTodoDoneAction`「勾选完成」语义），**不做取消勾选回滚**。若实现中发现回滚必须同批做，须在 worker 报告里写明理由，控制器裁决后才准加。
- **C9 列表结构**：在现有 5 列（标题 / 优先级 / 预估 / 象限 / 到期）+ 动作列之前**新增一列「完成」**；每行一个勾选框，key `todo-done-<id>`；勾选后该格显示 `✅`。
- **C10 已完成行的动作列**：**不渲染**「捞入」「加入主页计划」按钮（留空）。理由：`pullToPlan` 要求 `status='open'`，给已完成项留按钮会直接抛异常；已完成项也不应再进计划。
- **C11 右栏**：行为**零改动**。`todo_rail_panel.dart` 继续消费 `todoPoolProvider`（`listOpen`），因此已完成项天然从右栏消失，未完成项全部显示（现状即全量、不按日期过滤）。**除非 worker 改名 provider，否则该文件不得改动。**
- **C12 列表数据源**：待办池页面列表改用**新增的含 done provider**；`todoPoolProvider`（`listOpen`）保留且继续被右栏 / `day_grid` / `quick_todo_dialog` 消费，不许删、不许改语义。
- **C13 schema FROZEN**：`packages/core_db` 本批**零改动**（core_db 保持 144）；`packages/core_domain` 本批**零改动**（保持 91）。
- **C14 版本号**：出包 **1.2.4**（B38 已发布 1.2.3：`release\actlog-Setup-1.2.3_20261130-205847.exe`，23,007,426 B / sha16 `E6D8C745859541EF`）。1.2.3 本地文件按 **R4 改名归档**（`Move-Item` 到 `reports\_release_archive_b39\`，**不删**）。
- **C15 站内替换**：**不在本批范围**。站内替换 / GitHub Release / git commit / push / tag 均属人工验收点，链上只出简报并 `status=blocked` 等用户当轮授权。

---

## 4 派工契约

### 4.1 R1 写集纪律（硬）

- 接力链每一环都是**控制器**：**不得**直接修改 `apps\**` 与 `packages\**` 下任何文件；产品代码改动**必须**经 worker 子会话完成。
- 控制器自己的写集：`docs\**`、`reports\**`、`AGENTS.md`、`release\**`。
- 每环只写自己 `scope` 声明的写集（见 §5）。

### 4.2 worker 派工书（控制器发给 worker 的唯一契约，逐字照抄以下要点）

| 项 | 值 |
|---|---|
| 派工模型 | `custom_provider:provider-aa5659/deepseek-v4.1-flash-1017`，**显式 `effort=max`**（R8） |
| 通道 | `task` 工具（`agent_name=worker`），**单写者**，控制器不与 worker 并行改同一文件 |
| worker 写集（**唯一允许改动的路径，不得越界**） | ① `packages/core_data/lib/src/repositories.dart`（仅 `TodoRepository`）<br>② `packages/core_data/test/todo_repository_test.dart`（新建）<br>③ `apps/desktop/lib/src/providers_p1.dart`（仅新增 provider，不动既有 provider 语义）<br>④ `apps/desktop/lib/src/pages/todo_pool_page.dart`<br>⑤ `apps/desktop/test/b39_todo_pool_test.dart`（新建）<br>⑥ `apps/desktop/test/todo_pool_*.dart`（**仅在**旧断言因 C2 的表单删除而必须同步时，允许最小改动；不得放宽任何断言强度，不得改任何计数/阈值）<br>⑦ `apps/desktop/lib/src/widgets/timeline/todo_rail_panel.dart`（**默认不得改**；仅当 worker 改了 provider 名才允许同步改引用，且必须在报告里说明） |
| 禁止 | 改 `packages/core_db`（schema FROZEN）/ `packages/core_domain` / l10n 键表 / `apps/desktop/lib/src/l10n/**` / `docs/**` / `reports/**` / 任何 `AGENTS.md` |
| Dart 源纪律 | LF 行尾、无 BOM、**无 `print(`** |
| 交付物 | worker 报告写盘：`reports\b39-w1-report.md`（改动清单 + 逐条对应 §3 裁决 + 自测输出 + 未决问题） |

### 4.3 实现契约（worker 必须照做，控制器按此验收）

**A. `packages/core_data\lib\src\repositories.dart`（`TodoRepository`）**

```dart
// 含完成的待办查询：open + done，按 created_at, id 升序（与 listOpen 同序）
Future<List<Todo>> listWithDone();

// 标记完成：status='done' + completed_at=now，走 OplogWriter.writeWithOplog
// 幂等（已是 done 则不写不抛）；todo 不存在抛 StateError
Future<void> markDone(String todoId);
```

- `listWithDone()` 过滤：`status IN ('open','done') AND deleted_at IS NULL`；排序 `created_at, id` 升序。
- `markDone` 不得写 `plan_item`，不得改 `plan_item.done_at`。
- `listOpen()` 语义**一字不改**（右栏依赖）。
- `create()` 语义**一字不改**。

**B. `apps/desktop\lib\src\providers_p1.dart`**

- 新增 `todoPoolWithDoneProvider`（名称固定）→ 调 `repos.todo.listWithDone()`。
- `todoPoolProvider`（`listOpen`）保留原样；不得改其过滤语义。

**C. `apps/desktop\lib\src\pages\todo_pool_page.dart`**

- 新建表单按 C1–C5：标题 + 截止日期（可选）+ 紧急单选 + 重要单选 + **唯一**按钮「加入主页计划」（`todo-new-submit`）。
- 两轴单选控件 key（固定）：`todo-new-urgent-urgent` / `todo-new-urgent-noturgent` / `todo-new-important-important` / `todo-new-important-notimportant`。
- 象限由 `quadrantOf(important:, urgent:)`（`priority_marks.dart`）算出，C3 默认 ⇒ Q4。
- 提交（`_submit` 改写）：标题必填 → 建待办（`dueDate` 可选，必须是日历日）→ 落点日期 `todo.dueDate ?? todayProvider` → 调 `pullToPlan`（与既有 `_planToMain` 同一路径）→ 成功后清空标题/截止日期、两轴复位默认 → 刷新列表 provider；失败要出错误提示，不许崩。
- 列表数据源改 `todoPoolWithDoneProvider`；列表最左侧新增「完成」列，勾选框 key `todo-done-<id>`；点击调 `markDone` 成功后该格显示 `✅`，并 invalidate/refresh 列表 provider。
- 已完成行（`status='done'`）：完成格显示 `✅`；动作列**不渲染**「捞入」「加入主页计划」（C10）。
- 其余 5 列与既有行样式保持不变。

**D. `apps/desktop\lib\src\widgets\timeline\todo_rail_panel.dart`**

- **默认零改动**（C11）。验收方式是**行为**：已完成待办不出现在右栏，未完成待办全部出现在右栏。

**E. 测试**

- `packages/core_data/test/todo_repository_test.dart`（新建）至少覆盖：`create` → `markDone` ⇒ `status='done'` 且 `completedAt` 非空；`listOpen` 不含它、`listWithDone` 含它；二次 `markDone` 幂等；`markDone` 不存在 id 抛 `StateError`；`listWithDone` 排序与 `listOpen` 一致。
- `apps/desktop/test/b39_todo_pool_test.dart`（新建）至少覆盖：表单只有 1 个动作按钮且无预估/起始/ABC/Q 控件；两轴默认不紧急不重要（⇒ Q4）；提交后待办与 plan_item 落在期望日期；勾选后行内出现 `✅`；完成后该待办不再出现在右栏。
- `apps/desktop/test/todo_pool_*.dart` 旧文件若因 C2 删除字段而失败，只允许最小同步（删/改对应断言），并在 worker 报告里逐条列「旧断言 → 新断言 + 理由」。

---

## 5 阶段划分、每环写集与验收判据（复选框只由控制器勾，必须 `- [ ] ` → `- [x] ` 长替换）

| 环 | 标题 | 写集 scope | 验收判据 |
|---|---|---|---|
| 1 | inventory + 派工实现 | `reports\task51-gate.ps1`（只加白名单行）、`reports\b39-w1-report.md`（收 worker 报告） | M1–M5 复核通过；worker 回报落地且写集零越界（`git status --porcelain -uall` 对拍） |
| 2 | 门禁 | `reports\task51-gate.ps1`（`$expect` 同步）、`reports\task51-gate\*` | `GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `VIOLATIONS=0` / `OUT_OF_SET=0` / 四包 analyze 逐字 `No issues found!` / desktop=实测数 / core_data=258+M / core_db=144 / core_domain=91 |
| 3 | 出包 1.2.4 | `release\*`、`reports\b39-*` | `release\actlog-Setup-1.2.4_*.exe` 存在；字节数 + sha256/sha16 记盘上；1.2.3 改名归档到 `reports\_release_archive_b39\`（R4 不删） |
| 4 | 装机 + 真机取证 | `reports\b39-*` | `INSTALL_EXIT=0` / `PAYLOAD_MATCH=1` / `APP_LAUNCHED=1`；Default 桌面探针通过；≥3 张关键帧：① 新表单（4 输入 + 1 按钮）② 勾选后 ✅ ③ 右栏（已完成项不在、未完成项在） |
| 5 | 台账回写 | `docs\handoff-ledger-b9-w4.md`（新增 §11.60）、`AGENTS.md`（§7 + R2 基线 + R3 真源行）、`docs\b39-plan.md`（§7 收口记录 + 勾选框） | 所有具体值（节号 / 字节数 / sha / 测试数 / 版本）**当场盘上回读**再写，不许从摘要抄 |
| 6 | 提交简报 + 停 | `reports\b39-*-brief.md`、`docs\relay.json`（`status=blocked` + `blocked_on`） | 简报含改动清单 / 门禁数字 / 安装包信息 / 未决项；**不执行** git commit / push / tag / 站内替换 |

### 5.1 复选框清单（控制器逐环勾）

- [x] 第 1 环：M1–M5 复核通过并记盘
- [x] 第 1 环：worker 报告 `reports\b39-w1-report.md` 落地，写集零越界
- [x] 第 1 环：`reports\task51-gate.ps1` 白名单登记 4 项（`docs/b39-plan.md` / `reports/b39-*` / `apps/desktop/test/b39_*.dart` / `packages/core_data/test/todo_repository_test.dart`）
- [x] 第 2 环：`$expect` 的 core_data 同步为实测数（258+M），core_db=144 / core_domain=91 未动
- [x] 第 2 环：全量门禁 `GATE_VERDICT=PASS`、`VIOLATIONS=0`、`OUT_OF_SET=0`
- [x] 第 3 环：出包 1.2.4 成功（严格两步），字节数 + sha 盘上回读
- [x] 第 3 环：1.2.3 改名归档（未删）
- [x] 第 4 环：装机验证 `INSTALL_EXIT=0 / PAYLOAD_MATCH=1 / APP_LAUNCHED=1`
- [x] 第 4 环：真机关键帧 ≥3 张且判绿（Default 桌面 + `PrintWindow`）
- [x] 第 5 环：台账 §11.60 落地（数字盘上回读）
- [x] 第 5 环：`AGENTS.md` §7 / R2 基线 / R3 真源行补登
- [x] 第 6 环：提交简报落地，链停在人工验收点（`status=blocked`）

### 5.2 门禁白名单登记（控制器在第 1 环做，两处都要改，坑 98）

`reports\task51-gate.ps1` 的 `$patterns` 追加：

```
'docs/b39-plan.md',
'reports/b39-*',
'apps/desktop/test/b39_*.dart',
'packages/core_data/test/todo_repository_test.dart'
```

`$pkgAllowed` 追加：

```
'packages/core_data/test/todo_repository_test.dart'
```

（`packages/core_data/lib/src/repositories.dart` 两处均已在册，不重复登记。**只加行，不改任何判据/阈值/规则。**）

---

## 6 调整点登记（B38 遗留 / 本批新增）

| 编号 | 来源 | 内容 | 处置 |
|---|---|---|---|
| AJ-01 | B38 遗留 | 全角括号 marker 溢出孤立 `)` 行 | **只登记，不混入本批写集**（B39 不碰文本排版） |
| AJ-02 | 本批 | 右栏对已完成项的行为 | 由 `listOpen` 天然满足，无需改动右栏代码；取证以真机帧为准 |

---

## 7 收口记录（第 6 环填写；所有数字盘上回读）

- **worker**：第 1 轮 `bg_09e4114e-a4b1-4965-b7df-f2580e840dbe` / 第 2 轮（扩写集后）`bg_3ede0dcd-de8f-4362-88b9-379acfb59f53`，worker 会话 `mvs_e80870d94c2c447bb755b3bb4b3785f0`（模型 `custom_provider:provider-aa5659/deepseek-v4.1-flash-1017` + 显式 `effort=max`，R8）/ 报告 `reports\b39-w1-report.md`（25,548 B / sha256 `647B0783E9EC6C34F9A7E5A1E697C1380FD7EF4E59133F9685EA22C6C902BAA8`）/ 写集对拍结论：**零越界**，控制器手改 `apps\**`、`packages\**` = 0 处（R1）
- **门禁**：`reports\task51-gate\summary.txt` ⇒ `GATE_VERDICT=PASS` / `DESKTOP_TESTS=1313`（= `DESKTOP_EXPECTED`）/ `CORE_DATA_TESTS=266` / `CORE_DB_TESTS=144` / `CORE_DOMAIN_TESTS=91` / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0` / `RUN_AT=2026-12-01 01:38:26` / `HEAD=ac2baa4` / `AHEAD=4`
- **出包**：`release\actlog-Setup-1.2.4_20261201-013949.exe`（23,006,194 B / sha256 `CE438B55F13A15753F1DA678A8BD08B5E9F00C0702408937EEDB01BCEBC6F244` / sha16 `CE438B55F13A1575` / mtime 2026-12-01 01:40:19）；`release\` 顶层 exe 计数 = 1；1.2.3 改名归档至 `reports\_release_archive_b39\actlog-Setup-1.2.3_20261130-205847.exe`（23,007,426 B / sha16 `E6D8C745859541EF`，**未删**，R4）
- **装机**：`reports\b39-install\b39-install-verify.txt` ⇒ `INSTALL_EXIT=0` / `PAYLOAD_MATCH=1` / `APP_LAUNCHED=1`（PIDS=104224）/ `DB_TABLE_COUNT=24` / `DB_INTEGRITY=ok` / `DESKTOP_NAME=Default` / `DESKTOP_IS_DEFAULT=1`；装机 app.so 9,814,920 B / sha16 `C2E93BD1A4DAD046`
- **真机**：`reports\b39-frames\b39-s4x-frame-manifest.txt`（91 行指纹清单，目录 98 个 png）/ 判绿依据 `FRAME_TOTAL=6 / FRAME_DUP=1 / FRAME_BLANK=0`，判绿帧含 `b39-s4x-01-pool-form.png`（130,049 B / sha16 `59A5664E5DE34E1B`）/ **取证偏离已如实登记**：父窗 `PrintWindow(hwnd,hdc,2)` 恒白（sha16 `70BD5B6F1881DCEC`），真像素取自 `FLUTTERVIEW` 子窗自有 DC 的 `BitBlt`（进程内 `SetProcessDpiAwarenessContext(-4)`）
- **窄窗**：**未取证（证据断点）**——两说并列保留（源码侧「不成立」／第 4 环实测侧「疑似成立」），本批**不判成立也不判不成立**；即便成立亦属既有缺陷（列宽常量与表头结构非 B39 改动），**不计 B39 回归**
- **台账**：`docs\handoff-ledger-b9-w4.md` §11.60 / `AGENTS.md` §7 快照 / `AGENTS.md` §5 坑 146 / `AGENTS.md` R2 基线行 / `AGENTS.md` R3 真源行；本环台账 `docs\relay.json` 经 `relay-ledger.ps1` 两次独立 CAS commit（先 `append_stage`，再 `stage_done` + `set_status=blocked`；**未带** `bump_current_stage`）
- **活库三项变更**：**已裁决（2026-12-01 11:47:15，用户当轮原话「保持现状，不动活库」）= 选项 A 保持现状**，三选项原样保留——A（建议·保持现状，**已选**）／B（回滚到 `reports\b39-install\backup-20261201-b39\actlog.db`，**未选**）／C（只清夹具行，且**必须同时清** todo 层 `B39FIXTURE` 与 `plan_item` rowid 30 **两层**，**未选**）；本环对用户活库 `D:\Program Files\actlog\userdata\actlog.db` **零改动**（只读回读）；裁决已 CAS 追加进台账 note（`docs\relay.json` sha256 `FEB6A94DC8622D7C895D8A5C69B52FDC0453DC4750DADDB280AF94725017A924`，notes 4→5）；已接受的后果：夹具 B39FIXTURE 仍挂在今日计划里
- **简报**：`reports\b39-brief.md`（**15,682 B** / sha256 `CDC7F7334EA18446940EAF832CA777CAB0EC52708FF75293BFD53858C2FDC2FE`；收口时因工作树计数口径校正而改过一次，此处为定稿指纹）
- **诚实边界**：未做 / 未验证项逐条列出——`git commit`/`push`/`tag`、站内替换（站点仍供 v1.2.3）、GitHub Release 均属**人工验收点**，未获当轮授权故未做；工作树 70 条未提交（`docs\` 32 / `apps\` 27 / `packages\` 11 / `AGENTS.md` 1）；窄窗取证补证未做。完整清单见 `reports\b39-brief.md`「未做（人工验收点）」与 `docs\relay\stage-6-inventory.md` §6

---

## 8 站内替换收口（第 5 环只留空位，授权后另开）

- 站内现状基线：https://www.aiec.fun/actlog/ 供 v1.2.3（`actlog-Setup_1.2.3_x64-setup.exe`，23,007,426 B / sha16 `E6D8C745859541EF`），`SITE_VERIFY=PASS 29/29`。
- 站内替换**须用户当轮授权**（R3 + 人工验收点）。授权后：`reports\b38-site-publish.py` 同款流程 + `reports\b38-site-verify.py` 公网回读（`SITE_VERIFY=PASS`）。

---

## 9 硬约束速查（每环动手前扫一眼）

- **R1** 控制器不碰 `apps\**` / `packages\**`；产品代码只能经 worker 子会话。
- **R2** 门禁硬数字：`reports\task51-gate.ps1 -ExpectDesktopTests <当轮实测数>`；**跑前必须 `Move-Item` 挪走 `apps\desktop\build\test_cache\build`（不删）**，否则 OS Error 183 挂死；`flutter analyze` 必须逐字 `No issues found!`。
- **R3** 可分发包真源行（`AGENTS.md` §7）在第 5 环才更新；站内替换另需授权。
- **R4** 不删文件：「清掉」一律 `Move-Item` 改名。
- **R5** 证据纪律：结论必须打到运行时产物；替代手段不算证据；拿不到证据如实登记「未做 + 遗留」，不许编。
- **R6** 复选框只控制器打，必须等长替换 `- [ ] ` → `- [x] `。
- **R7** 项目边界：所有产出落在 `F:\soft\00selfmade\practilog` 内；一律绝对路径、不 `Set-Location`；不读别的项目的交接卡。
- **R8** 派工契约：worker 子会话显式指定 `custom_provider:provider-aa5659/deepseek-v4.1-flash-1017` + 显式 `effort`。
- **R9** 对外可见文本一律英文（README / commit subject / Release / tag / 文件名）；内部文档可中文。
- **Relay 硬规则**（`AGENTS.md` §8）：`session_create` 只传 `agent_name` / `title` / `workspace_dir`（反斜杠绝对路径）/ `model` / `content`，**禁传** `effort` / `project` / `defer_first_turn` / `parent_session_id`；每环只写自己 scope；git commit / push / tag 属人工验收点；台账回写用 `docs\relay\relay-ledger.ps1 -Action commit -ExpectSha256`（CAS，只追加）。
- **模型策略**（`docs\RELAY-ADAPTATION.md` §9）：起环优先 `minimax/MiniMax-M3`；出现失败信号（创建报错 / 首轮额度报错 / 零工具空转）**同跳降级一次**到 `custom_provider:provider-aa5659/deepseek-v4.1-flash-1017`，并在 `docs\relay.json` 记录触发信号原文；百炼显式模型不传 effort。
- **工具坑**：`.ps1` 纯 ASCII + CRLF + 无 BOM；Dart 源 LF + 无 BOM + 无 `print(`；改已有文件前先 `read`（否则行尾规范化触发「文件已变更」保护，坑 138）；`Set-Location` 后向旧路径写/删会被硬安全策略拦；`List[string].AddRange()` 曾把 `AGENTS.md` 截成 2 行（改文件用 `ArrayList.Add()` 逐行 + 写后回读，坑 132）；改 `AGENTS.md` 前先落字节级备份并校验 §6/§7 标题行在位（坑 99）；出包以 `data\app.so` sha16 判重编，`actlog.exe` 恒定不作判据（坑 110）；git 传输通道断 ⇒ 走 `gh api` Git Data API，push 需 SOCKS5 代理 `socks5h://127.0.0.1:7897`（坑 131/134/139）；点击须用物理像素 2560×1356 坐标（坑 133/134）；`SetForegroundWindow` 失败会吞点击（坑 135）；WinRT OCR 对灰色小字失读（坑 136）；判绿前须先证明探针真到被测对象（坑 137）；抓屏必须在 Default 桌面、优先 `PrintWindow`（影刀虚拟桌面取帧失真）。
