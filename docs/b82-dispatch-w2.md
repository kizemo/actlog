# B8-W2 派工书 · 目标页（月/周/年）获得目标编辑能力

- 批次：B8（`docs/plan-goals-ui-batch8.md`）第 2 棒
- 派工时间：2026-11-25 夜
- 派工方：控制器会话 `mvs_2fe482da85314d7584b1abcdfc0d19d3`
- 上一棒：B8-W1 已完成并提交 `fcf1cee`（蓝图页格内新建 + 卡片编辑/删除）
- 顺序锁：W1 → **W2** → W3 → W4（D-8-h），一棒一 commit，**只 commit 不 push**

---

## §0 开工前必读（按顺序，不许跳）

1. `AGENTS.md`（唯一真源）：§2 铁律 R1–R8、§3 验证装置地图、§5 本机工具坑、§6 权威导航
2. 本派工书（最高优先，与任何转述冲突时以本书为准）
3. `docs/plan-goals-ui-batch8.md`（B8 计划全文，注意 §2 有三处事实已被本书 §2 推翻）
4. `docs/handoff-ledger-b8-w1.md`（上一棒台账，含 W1 的 ValueKey 契约与写库范式）
5. `docs/b8-scope-decision.md`（B8 范围与裁决 D-8-a…D-8-h）

> 纪律：**不许把计划正文的转述当实测**。W1 与 W2 的取证都已证明 `plan` §2 存在失真，
> 凡本书 §2 列出的行号都是盘上实测值，可直接采信；本书没给的行号必须自己 grep 确认后再写码。

---

## §1 任务目标

**一句话**：让目标页三页（月 / 周 / 年页签）里**已经存在的目标行**具备「编辑」与「删除」能力，
并把 W1 在蓝图页写的私有表单抽出为**一个共享组件**，供四处复用（蓝图页 + 三页）。

### 1.1 本棒做什么

| # | 交付物 | 说明 |
|---|---|---|
| A | 共享编辑表单 | 从 `goals_blueprint_page.dart` 抽出 `_GoalFormDialog` / `_GoalFormResult` / 删除确认框，落到 `widgets/goals/`，蓝图页改为复用（行为与外观零变化） |
| B | 月页行级编辑/删除 | `goals_month_page.dart` 的 `_monthRow`（`:373-436`）每行加编辑/删除 |
| C | 年页行级编辑/删除 | `goals_year_page.dart` 的 `_goalRow`（`:225-278`）每行加编辑/删除 |
| D | 周页行级编辑/删除 | `goals_week_page.dart` 的周目标表行加编辑/删除（数据源 `GoalWeekView.items[i].goal`，是完整 `GoalRow`） |
| E | 测试 | 新增 `apps/desktop/test/task74_*.dart`，覆盖共享组件与三页入口 |
| F | 台账 | 新建 `docs/handoff-ledger-b8-w2.md` |

### 1.2 本棒明确**不做**（越界即废）

- ❌ **不新增「新建目标」入口**。新建面唯一保留在 07 蓝图页（D-8-e：由所在格子预填 `domain`+`horizon`）。
  理由：月页/年页的既有写入是**派生流**（`saveWeeklyDrafts` 写 `GoalDraft`），加裸新建会冲掉
  「派生 vs 新建」的界限，违反 D-8-g「派生语义不动」。W1 已覆盖 L74 指出的真空窗。
- ❌ 不改 `packages/**`（R1）。不新增 store 方法（D-8-d）。不直连 DAO / 不写裸 SQL。
- ❌ 不改 `l10n/parts/goals.dart`（见 §4.6），**本棒新增 l10n 键数必须为 0**。
- ❌ 不动 `goal_week_table.dart` 之外的派生统计口径、不动矩阵归属（D-8-f）。
- ❌ 不删任何文件（R4）。不动今日页（那是 W3）。
- ❌ 不 `git push`、不打 tag、不动 `docs/relay.json`。

---

## §2 盘上实测事实（可直接采信，行号为本派工时刻真值）

### 2.1 计划正文的三处失真（已证伪，不许再按它写码）

| 计划原文说法 | 盘上真值 |
|---|---|
| 「月/年页已有 `_quickAdd`，补编辑/删除即可」 | `_quickAdd` 在月页 / 周页 / 年页命中数 **0 / 0 / 0**（三页都没有） |
| 「年页文件不存在，需新建」 | `pages/goals_year_page.dart` **存在**，19,474 B / **598 行**，且 `goals_page.dart:29` 真的 import 了它 |
| 「三页已能写目标」 | 三页 `createGoal` / `updateGoal` / `deleteGoal` / `showDialog` 命中数**全为 0**；月页 `:295` 与 `:596`、年页 `:502` 的写库是 `saveWeeklyDrafts`（写 `GoalDraft` 派生草稿），不是写目标 |

⇒ **本棒实质 = 给三页已有的 `GoalRow` 列表补真实写库的编辑/删除，并抽共享表单。**

### 2.2 三页锚点（实测）

| 文件 | 行数 | 目标行渲染点 | 数据 | 已有 ValueKey |
|---|---|---|---|---|
| `pages/goals_month_page.dart` | 678 | `_buildMonthGoals :338-370`（表头 `:355-364`）→ `_monthRow :373-436`（调用点 `:367`） | `data.view.monthGoals`（`List<GoalRow>`） | `goal-month-row-${goal.id}` `:407` |
| `pages/goals_year_page.dart` | 598 | `_buildTableOne :174-222`（表头 `:191-216`）→ `_goalRow :225-278`（调用点 `:219`） | `data.view.yearlyGoals`（`List<GoalRow>`） | `goal-year-row-${goal.id}` `:249` |
| `pages/goals_week_page.dart` | 411 | 周目标表由 `widgets/goal_week_table.dart`（204 行）渲染 | `GoalWeekView.items` → `List<GoalWeekItem>` | 见 §2.4 |

### 2.3 数据层已够用（不必新增方法）

`data/goal_store.dart`（1,314 行）：

```
updateGoal  :498   Future<void> updateGoal(...)   位置参 goalId + Set<GoalField> clear
deleteGoal  :616   Future<void> deleteGoal(String goalId)   不存在抛 GoalMissingException
findGoal    :642   Future<GoalRow?> findGoal(String goalId)
createGoal  :403   Future<String> createGoal(...)
```

`class GoalRow`（`:64`）字段：`id/kind/title/note/keywords/parentId/domain/horizon/facet/
periodStart/periodEnd/dueDate/quadrant/priorityAbc/status/selfScore/reviewNote/improveNote/
archivedAt/createdAt/updatedAt/rev`。

### 2.4 周页可行性已定论（关键）

```dart
// data/goal_store.dart:239-259
class GoalWeekItem {
  const GoalWeekItem({required this.goal, required this.stats, required this.order, this.servedGoal});
  final GoalRow goal;          // ← 目标本体，是完整 GoalRow
  final GoalExecutionStats stats;
  final int order;
  final GoalRow? servedGoal;
}
// data/goal_store.dart:262-271
class GoalWeekView { final GoalPeriod period; final List<GoalWeekItem> items; }
```

⇒ **周表每行都能直接拿到完整 `GoalRow`**，编辑/删除不需要新增 store 方法，也不需要 `findGoal` 回查。

`widgets/goal_week_table.dart` 当前是**纯只读控件**（`onEdit` / `onDelete` / `onTap` 命中数 0）。
本棒允许给它**加回调参数**（该文件在门禁白名单 `apps/desktop/lib/src/widgets/goal*` 内），
调用点在 `goals_week_page.dart`；也可以改由周页自己渲染行级按钮——**二者择一，选定理由写进台账**。

注意区分：周页里另有 5 处 `GoalRow`（`:53/:56/:57/:102/:164`）属「上游月目标」区与
`_addFromMonthly` 派生逻辑（`:164-196`）。**那部分是派生入口，不许改语义**。

### 2.5 W1 表单原文（抽取的唯一来源）

`pages/goals_blueprint_page.dart`（28,198 B）：

- `_GoalFormResult` 收尾于 `:626`（字段 `title/note/keywords/domain/horizon/dueDate`）
- `class _GoalFormDialog` `:629-652`：入参 `t`(required)、`domainKey`、`horizon`、`existing`(`GoalRow?`)
- `class _GoalFormDialogState` `:654-848`：`_title/_note/_keywords/_due` 四个 controller；
  `initState :670`（`_domain` 预填：`existing.domain` 不在 `projectDomainKeys` 里就退回 `''`，
  否则 dropdown value 断言崩）；`dispose :692`；`_onTitleChanged :702`；`build :705`；
  `_submit :801`（**不写库**，只 `pop(_GoalFormResult(...))`）；`_parseDay :820`；`_formatDay :829`；`_horizonLabel :840`
- 三个入口：`_openCreateGoal :394-412`、卡片编辑 `:414-431`、删除确认 `:433-477`

**8 个 ValueKey 一字不许改**（W1 测试 `task73_*` 锚定）：
`goal-blueprint-form-title` `:718`、`-note` `:723`、`-keywords` `:730`、`-domain` `:737`、
`-horizon` `:757`、`-due` `:773`、`-cancel` `:786`、`-save` `:792`；
删除框 `goal-blueprint-delete-cancel` `:444`、`goal-blueprint-delete-confirm` `:449`。

> 裁决：抽成共享组件后，**这 10 个键名原样保留**，即使键名带 `blueprint` 字样也不再改名。
> 理由：改名等于撕毁 W1 的测试契约，收益只有命名美观；本棒优先级是零回归。

---

## §3 写集授权（超出即 `OUT_OF_SET`，门禁会红）

### 3.1 允许新建

```
apps/desktop/lib/src/widgets/goals/goal_form_dialog.dart      # 共享表单 + 结果类型 + 删除确认
apps/desktop/test/task74_goal_edit_shared_test.dart           # 共享组件测试
apps/desktop/test/task74_goal_pages_edit_test.dart            # 三页入口测试
docs/handoff-ledger-b8-w2.md                                  # 台账
```

`widgets/goals/` 目录当前**不存在**，本棒创建它（与 plan L78 一致）。

### 3.2 允许修改

```
apps/desktop/lib/src/pages/goals_blueprint_page.dart   # 删私有表单，改 import 共享组件（行为零变化）
apps/desktop/lib/src/pages/goals_month_page.dart       # 月行加编辑/删除
apps/desktop/lib/src/pages/goals_week_page.dart        # 周行加编辑/删除
apps/desktop/lib/src/pages/goals_year_page.dart        # 年行加编辑/删除
apps/desktop/lib/src/widgets/goal_week_table.dart      # 仅在择「加回调参数」时需要
```

门禁白名单已覆盖：`apps/desktop/lib/src/pages/goal*` 与 `apps/desktop/lib/src/widgets/goal*`
（PowerShell `-like` 的 `*` 可跨 `/`，故 `widgets/goals/*.dart` 自动放行），
`apps/desktop/test/task74_*` 与 `docs/handoff-ledger-b8*` 由控制器本轮已补入 `$patterns`。
**若你发现需要写集外的文件，停止并回报，不要自行扩权。**

---

## §4 实现要求

### 4.1 抽取共享组件（先做，且必须先让 W1 测试保持全绿）

新建 `widgets/goals/goal_form_dialog.dart`，公开：

```dart
class GoalFormResult { final String title, note, keywords; final String domain;
                       final GoalHorizon horizon; final int? dueDate; }

class GoalFormDialog extends StatefulWidget { ... }   // 参数与 _GoalFormDialog 一一对应

Future<GoalFormResult?> showGoalFormDialog(BuildContext context,
    {required AppLocalizations t, String domainKey = '', GoalHorizon? horizon, GoalRow? existing});

Future<bool> confirmDeleteGoal(BuildContext context, AppLocalizations t);  // 沿用两个 delete 键
```

规矩：

- `showDialog` 的调用点必须在**页面 context**取 `t`（overlay 里没有 `L10nScope`）——W1 已踩过。
- 领域下拉用 `projectDomainKeys` + `t.projectDomainLabel(key)` + `t.goalBlueprintFieldUnset`；
  档位下拉用 `GoalBlueprintMatrix.horizons` + `_horizonLabel` ⇒ 共享组件要 import
  `widgets/goal_blueprint_matrix.dart`。
- 保存按钮：`onPressed: _title.text.trim().isEmpty ? null : _submit`（空标题禁用）。
- **共享组件只产结果，不写库**。写库留在各页面（各页已有自己的 store 访问与反馈态）。
- 抽完先跑 `apps/desktop/test/task73_*.dart`，必须仍全绿。

### 4.2 月页（`goals_month_page.dart`）

- 在 `_monthRow`（`:373-436`）的 `Row` 尾部追加定宽操作列（建议 `SizedBox(width: 56)`），
  内含编辑 + 删除两个 `IconButton`（`Icons.edit_outlined` / `Icons.delete_outline`），
  并在**表头 `:355-364` 追加等宽空列**保持对齐（否则表头与行错位）。
- 新增键：`goal-month-row-edit-${goal.id}` / `goal-month-row-delete-${goal.id}`。
- 编辑：`showGoalFormDialog(t: t, domainKey: goal.domain ?? '', horizon: goal.horizon, existing: goal)`
  → 结果非空则 `ref.read(goalStoreProvider).updateGoal(...)`，保留未改字段（用 `clear` 集合处理清空）。
- 删除：`confirmDeleteGoal` → `deleteGoal(goal.id)`。
- 成功后 `ref.invalidate` 相关 provider（沿用本页既有刷新口径，`:295-305` 附近即为范式）；
  失败走本页既有反馈块（`:440-490`），不要新造一套。

### 4.3 年页（`goals_year_page.dart`）

- 同构处理 `_goalRow`（`:225-278`）+ 表头 `:191-216`。
- 新增键：`goal-year-row-edit-${goal.id}` / `goal-year-row-delete-${goal.id}`。

### 4.4 周页（`goals_week_page.dart`）

- 数据源 `GoalWeekView.items[i].goal`（`GoalRow`）。
- 新增键：`goal-week-row-edit-${goal.id}` / `goal-week-row-delete-${goal.id}`。
- 实现路径二选一（理由写台账）：① 给 `goal_week_table.dart` 加 `onEdit` / `onDelete` 回调；
  ② 周页自建行级操作。**不许**改周表已有的列序、列宽语义与派生统计显示。
- 删/改完成后 `ref.invalidate(goalWeekViewProvider)`（与 `_addFromMonthly :187` 同口径）。
- **不许**碰 `_addFromMonthly`（`:164-196`）与 `_alreadyServedMonthly`（`:199`）的派生语义。

### 4.5 ValueKey 契约汇总

已有（禁改）：`goal-month-row-${id}`、`goal-year-row-${id}`、
`goal-month-serves-yearly-${id}`、`goal-month-ad-hoc-${id}`、`goal-year-goals-empty`、
`goal-month-goals-empty`、W1 的 10 个表单/删除键。

新增（必须逐字实现，测试会锚定）：
`goal-month-row-edit-${id}`、`goal-month-row-delete-${id}`、
`goal-year-row-edit-${id}`、`goal-year-row-delete-${id}`、
`goal-week-row-edit-${id}`、`goal-week-row-delete-${id}`。

### 4.6 l10n：**新增键数必须为 0**

可直接复用的现有 getter（zh 行 / en 行都在 `l10n/parts/goals.dart`）：

- `goalBlueprintEditGoal`（zh `:621` / en `:934`）
- `goalBlueprintDeleteGoal`（zh `:624` / en `:937`）
- `goalBlueprintGoalDeleted`（zh `:630` / en `:943`）
- `goalBlueprintAddGoal`、`goalBlueprintFieldUnset`、`goalStatusDone`、`goalStatusActive`
- 通用：`t.cancel`、`t.commonDelete`、`t.commonSave`、`t.operationFailed`

理由：`test/l10n_base_test.dart` 有 **5 处硬编码键数**（`:27/:28/:29/:111/:117`，当前 523），
该文件**不在写集**；加键必然连带改它 ⇒ 越界。**若确有表达缺口，停下来回报，不要自行加键。**

---

## §5 TDD 协议（硬性）

1. **先写测试并跑出红灯**，把红灯原文存 `reports/task74-red.txt`（含 `EXITCODE=`）。
2. 红灯必须**有判别性**：删掉实现就必红。至少覆盖
   - 共享组件：8 个表单键存在、空标题禁用保存、取消返回 null、删除框返回 false/true；
   - 月/年/周页：行级 edit/delete 键存在；点 edit 弹出表单且标题预填为该行 title；
     点 delete 弹确认框，确认后该行从列表消失（用假 store / 注入 provider 的口径，**不要连真库**）。
3. 实现后跑单文件绿，存 `reports/task74-green.txt`。
4. 再跑全量：`reports/task74-full.txt`，末行必须是 `All tests passed!`。
5. **不许**为了让测试绿而放宽断言、删测试、跳测试。

测试环境：**不碰活库**。既有测试用内存库/临时目录，照抄邻近测试（`task73_*` / `task64_*`）的搭法。

---

## §6 门禁与验收判据（R2，逐字判）

```powershell
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
$R='F:\soft\00selfmade\practilog'

# 1) 逐包 analyze —— 期望逐字 No issues found!
& 'F:\soft\flutter\flutter\bin\flutter.bat' analyze

# 2) 全量测试 —— 记录末行 +N 里的 N（基线 913，本棒后应为 913+新增）
& 'F:\soft\flutter\flutter\bin\flutter.bat' test --reporter compact

# 3) 门禁 —— 必须显式给期望数（AGENTS.md §5 坑 86），N 用上一步实测值
& pwsh -NoProfile -ExecutionPolicy Bypass -File "$R\reports\task51-gate.ps1" -ExpectDesktopTests <913+新增>
```

验收必须全部成立：

| 判据 | 期望 |
|---|---|
| `GATE_VERDICT` | `PASS` |
| `GATE_FAILURES` | `0` |
| `OUT_OF_SET` | `0` |
| `PS1_ASCII_VIOLATIONS` | `0` |
| `DESKTOP_TESTS` / `DESKTOP_EXPECTED` | 相等，且 = 913 + 本棒新增 |
| `CORE_DATA_TESTS` / `CORE_DB_TESTS` / `CORE_DOMAIN_TESTS` | `204` / `96` / `91` |
| 四包 `ANALYZE` | 逐字 `VERBATIM` |

门禁约 1.5–2 分钟；它自己会 `CACHE_MOVED` 挪走 `apps\desktop\build\test_cache\build`，
**不要手工预处理**。判进度读 `reports\task51-gate\summary.txt` 的 `GATE_VERDICT`，
不要读 `Tee-Object` 中途文件（会缓冲）。

---

## §7 台账要求

新建 `docs/handoff-ledger-b8-w2.md`，**纯 LF**（`CR` 计数必须为 0）。至少含：

1. 本棒范围与 §1.2 的「不做」清单（照抄）
2. 实际改动文件清单 + 每个文件的字节数 / 行数 / 新增键
3. 三页入口的**实测行号**（改后的最终行号）
4. 周页路径选定（① 还是 ②）与理由
5. 红灯 / 单文件绿 / 全量绿三份证据的路径与末行原文
6. 门禁 `summary.txt` 的关键字段抄录
7. 与计划正文冲突的事实清单（W1 台账已有三条，本棒 §2.1 三条）
8. 遗留问题与不确定项（**已验 / 推断 / 未验** 三档分开写）

台账里的每个具体值（行号 / 字节数 / 测试数 / SHA）必须**当场盘上回读**后写入，
不许从上下文摘要抄（AGENTS.md §5 坑 107）。

---

## §8 禁区速查

- R1：不写 `packages/**`。
- R4：不删文件。需要挪走构建缓存时用 `Move-Item`（不许用删除类命令）。
- 不 `git commit`、不 `git push`、不打 tag —— 提交由控制器统一做（一棒一 commit）。
- 不碰 `docs/relay*`、不碰 `AGENTS.md`、不碰 `docs/plan-goals-ui-batch8.md`。
- 不跑 `tauri build`（本棒不涉及打包）。
- 不写活库：任何测试/脚本的真实数据目录一律指向 `reports/` 下的副本。

---

## §9 本机坑（Windows / pwsh，已在项目里踩过）

1. 只用 `pwsh` 语法；`$env:VAR` 而非 `export`；不用 heredoc / `sed -i`。
2. 命令正文里**不要出现删除类命令字面量与 `print(`** —— 本地网关按内容匹配整次拦截（即使只是说明文字）。
3. `Set-Location` 后 git 写操作会被拒 ⇒ 一律 `git -C <绝对路径>`。
4. `Set-Location` 不改 .NET 进程 CWD ⇒ `[IO.File]::*` 一律传绝对路径。
5. 读正在被重定向写入的日志：必须 `[IO.File]::Open(...,'Open','Read','ReadWrite')` 共享读；
   `Get-Item .Length` 会回报过时非单调值，不能用来判进度。
6. 写 CJK 文件用 `write` 工具或
   `[IO.File]::WriteAllText(path, text, New-Object System.Text.UTF8Encoding($false))`；
   不要用 bash here-string 拼长中文（会被截断）。
7. `Select-String -Path '<dir>\**\*.dart'` **不递归**；要逐文件或先 `Get-ChildItem -Recurse`。
8. PowerShell 变量名大小写不敏感（坑 106）：`$p` 与 `$P` 是同一个变量。
9. 单行里 `"…$var中文标点"` 要写 `${var}`，否则变量名会把中文当标识符一部分而报错。

---

## §10 交付回报格式（回给控制器）

```
STATUS: succeeded | blocked
FILES: <每个文件一行，含字节数/行数/新增键>
WEEK_PATH: variant-1 | variant-2  + 一句理由
RED:   reports/task74-red.txt  EXITCODE=..  失败用例数=..
GREEN: reports/task74-green.txt  末行=..
FULL:  reports/task74-full.txt   末行=..   新增数=..
GATE:  GATE_VERDICT=.. FAILURES=.. OUT_OF_SET=.. PS1_ASCII_VIOLATIONS=.. DESKTOP_TESTS=.. DESKTOP_EXPECTED=..
LEDGER: docs/handoff-ledger-b8-w2.md  <字节数> / <行数> / CR=<n>
OPEN:  <未定项，一条一行>
```

`STATUS: blocked` 时，把卡点、已试过的方向、以及需要控制器裁决的具体问题写清楚，不要自行扩权绕过。