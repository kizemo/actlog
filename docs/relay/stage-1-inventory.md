# Relay Stage 1 · B39 待办池表单精简 + 列表完成勾选（inventory + 派工实现）

| 项 | 值 |
|---|---|
| 环次 | stage 1 / `max_stages = 6`（`current_stage=1`） |
| 本环会话 | `mvs_dc75ca8917804f7d8da809e924f20958` |
| 锁 | `LOCK_STATE state=LIVE holder=mvs_dc75ca8917804f7d8da809e924f20958`（`relay-lock.ps1 -Action renew` 续心跳，最后一次 2026-12-01T00:57:41+08:00；`ttl_s=1800`） |
| 时间 | 2026-12-01 00:25–01:1x +08:00 |
| 类型 | 代码实现（**经 worker 子会话**）+ 控制器源码级判据亲跑。**控制器零手写 `apps\**` / `packages\**`**（R1） |
| 上一链盘点文档归档 | `docs\relay\stage-1-inventory.md`（B32 链所写，7027 B）→ `Move-Item` 到 `docs\relay\stage-1-inventory.prev-chain-b32-20261201.md`（**未删除**，R4） |
| 权威契约 | `docs\b39-plan.md`（B39 唯一实现契约）+ `AGENTS.md`（R1–R9 / §8 接力硬规则） |

> 裁决顺序（`docs\RELAY-ADAPTATION.md` §1）：用户当轮指令 > `AGENTS.md` 硬规则 > `docs\relay.json` 状态机 > `docs\AGENT-RELAY.md` > `docs\b39-plan.md` > 本会话口头推断。

---

## 0. 背景与目标（**完整内容，不依赖外部转述**）

**批次背景**：B39 = 「待办池表单精简 + 列表完成勾选」。B38 已发布 1.2.3（`release\actlog-Setup-1.2.3_20261130-205847.exe`，23,007,426 B / sha16 `E6D8C745859541EF`）。B39 在不改 schema（`packages/core_db` / `packages/core_domain` 本批零改动）的前提下，做两件事：① 把待办池「新建待办」表单从 8 个输入精简到 4 个（标题 + 截止日期 + 紧急单选 + 重要单选），唯一动作按钮改为「加入主页计划」并**同时**建待办与落计划；② 列表最左侧新增「完成」列，可勾选完成，完成后行内显示 `✅` 且该待办从右栏消失。

**本环目标**（stage 1 = inventory + 派工实现）：① 复核计划 §2.1 列出的 M1–M5 五条盘上事实（对不上就写 blocked）；② 登记门禁白名单（只加行，不改判据）；③ 派 worker 子会话实现并回收报告；④ 写集零越界对拍。

**本环写集**：
- 控制器：`reports\task51-gate.ps1`（只加白名单行）、`reports\b39-w1-report.md`（收 worker 报告）、`docs\relay\**`、`docs\relay.json`（经 `relay-ledger.ps1` CAS 通道）。
- worker：见 §3。**控制器全程未手写 `apps\**` / `packages\**` 任何一行。**

**验收判据**（plan §5 第 1 环）：M1–M5 复核通过；worker 报告落地；写集零越界（`git status --porcelain -uall` 对拍）。

---

## 1. M1–M5 盘上事实复核（控制器亲读，全部对得上）

| # | 计划写的 | 控制器实测（2026-12-01） | 判定 |
|---|---|---|---|
| M1 | `todo_pool_page.dart` 表单含 `todo-new-title` / `todo-new-est`+`EstUnitPicker` / `todo-new-start` / `todo-new-due` / 两处 `ChipRow` / `todo-new-submit`（label `l10n.dialogPoolNew`） | 文件 **799 行**；上述控件与 key **逐字在册**，`todo-new-submit` 的 label 确为 `l10n.dialogPoolNew` | ✅ |
| M2 | `repositories.dart` 里 `TodoRepository` 有 `listOpen()`，无 `listWithDone` / `markDone` | 文件 **1634 行**，`final class TodoRepository` 起于 **772 行**（计划写 763–948，**口径偏差**，不影响结论）；**只有** `listOpen()`（`status='open' AND deleted_at IS NULL`，按 `created_at,id` 升序），**确无** `listWithDone` / `markDone`；`create()` 空标题抛 `ArgumentError`；`pullToPlan` 要求 `status='open'`、**不写 todo 完成态**、同日幂等守卫 `_hasTodoPlanItem` 抛 `StateError` | ✅ |
| M3 | `todo_rail_panel.dart` 消费 `todoPoolProvider` | 文件 **408 行**（计划写 409，一行之差）；第 29 行消费 `todoPoolProvider`；`providers_p1.dart:81` 定义该 provider → `todo.listOpen()` | ✅ |
| M4 | `quadrantOf` + 6 个 l10n 键齐全 | `priority_marks.dart:210` 有 `quadrantOf({required bool important, required bool urgent})`；`commonAxisUrgent` / `commonAxisNotUrgent` / `commonAxisImportant` / `commonAxisNotImportant` / `dialogPoolAddToToday` / `timelineTodoDoneAction` / `timelineKindDoneLabel` 中英**齐全** | ✅ |
| M5 | `todo` 表已有 `status` / `completed_at` / `quadrant` / `due_date` / `est_minutes` / `priority_abc` | `packages\core_db\lib\src\tables.dart` `class Todo`（行 **357–426**）：`status`（默认 `'open'`，CHECK open/done/cancelled/archived）、`completedAt` nullable、`quadrant`（CHECK Q1–Q4）、`dueDate`、`estMinutes`、`priorityAbc` ⇒ **schema 无需改**；`packages\core_domain\lib\src\entities.dart` `final class Todo`（行 458+）已含 `status` / `completedAt`，`TodoStatus` 含 open/done | ✅ |

**结论**：M1–M5 全部对得上 ⇒ 链上不停，可继续派工（plan §5.1 第 1 环第 1 条已勾）。

---

## 2. 门禁白名单登记（控制器，只加行）

按 plan §5.2，`reports\task51-gate.ps1` 两处各加行，**未改任何判据 / 阈值 / 规则**：

- `$patterns` 追加 4 条：`'docs/b39-plan.md'`、`'reports/b39-*'`、`'apps/desktop/test/b39_*.dart'`、`'packages/core_data/test/todo_repository_test.dart'`。
- `$pkgAllowed` 追加 1 条：`'packages/core_data/test/todo_repository_test.dart'`。
- `packages/core_data\lib\src\repositories.dart` 两处原本均已在册（计划 §5.2 注），**不重复登记**。

**登记后校验**（盘上回读）：编辑后 SHA256 = `76D856519701022E3DF1F0D2036CAB38CBE5EE9A3240A106D7F8D8E327E74FE3`，编码 `NON_ASCII=0 / LF=781 / CR=781 / BOM=False`。

---

## 3. worker 派工与交付

| 轮 | task_id | session | 模型 | 结果 |
|---|---|---|---|---|
| 第 1 轮 | `bg_09e4114e-a4b1-4965-b7df-f2580e840dbe` | `mvs_e80870d94c2c447bb755b3bb4b3785f0` | `custom_provider:provider-aa5659/deepseek-v4.1-flash-1017` + 显式 `effort=max`（R8） | 已交付，报告落盘 `reports\b39-w1-report.md`（15,318 B，sha16 `CA29CBC7D0E2978D`） |
| 第 2 轮（扩写集后） | `bg_3ede0dcd-de8f-4362-88b9-379acfb59f53` | 同上（`mode=append`） | 同上 | **已交付**：desktop 全量 **1313** 全绿 / 0 失败；core_data **266**、core_db **144**、core_domain **91** 全绿；四包 analyze 逐字 `No issues found!`；报告就地改写为 **25,548 B** / sha16 `647B0783E9EC6C34`，无占位残留 |

**第 1 轮改动清单**（全部落在 plan §4.2 写集内）：
`packages/core_data/lib/src/repositories.dart`（新增 `listWithDone()` :805、`markDone()` :903）；`packages/core_data/test/todo_repository_test.dart`（新建，19 → 27 例）；`apps/desktop/lib/src/providers_p1.dart:91`（新增 `todoPoolWithDoneProvider`）；`apps/desktop/lib/src/pages/todo_pool_page.dart`（表单精简 + 「完成」列 + `todo-done-<id>` / `todo-done-mark-<id>`）；新建 `apps/desktop/test/b39_todo_pool_test.dart`（3 例）；重写 `apps/desktop/test/todo_pool_page_test.dart`（3 例）与 `todo_pool_schedule_test.dart`（4 例）；**`todo_rail_panel.dart` 零改动**（C11）。

**第 1 轮实测**：四包 analyze 逐字 `No issues found!`；core_data **266**（258+8）全绿、core_db **144** 全绿、core_domain **91** 全绿；desktop 全量 **1313**（1310+3）但 **exit 1、5 例失败**。5 例全在写集外两文件：`apps/desktop/test/task39_todo_pool_test.dart`（2 例，依赖已删的 `todo-new-est` / `todo-pool-est-unit-hour`）、`apps/desktop/test/task63_w7_l10n_test.dart`（3 例，zh/en 找旧按钮文案 `＋ 新建待办` / `＋ New todo` + en 三条行内错误串）。已核实 `＋ 新建待办` 就是 HEAD 里 `todo_pool_page.dart:234` 的按钮 label（`l10n.dialogPoolNew`）⇒ 换文案是 **C5 既定裁决**，属契约既定变更，非回归。

**控制器第 1 环裁决（扩写集）**：按 AGENTS.md R1「控制器在写集表显式追加一行并留档」，额外授权 worker 改 `apps/desktop/test/task39_todo_pool_test.dart` 与 `apps/desktop/test/task63_w7_l10n_test.dart`；口径 = 例数不减、断言强度不降、已删控件改为「控件已撤场 + `estMinutes == null`」、旧按钮文案断言改为 `dialogPoolAddToToday` 中英逐字、C9 表头列数 +1、完成列表头复用既有 `goalsColumnDone` 字面量、en 三条错误串改为 0 出现。依据 = C2/C5/C9 早已定稿，这 5 条断言按裁决即失效。

**第 2 轮要求**：desktop 5 例失败清零；补 `todo_pool_page_test.dart` / `todo_pool_schedule_test.dart` **整文件重写**的逐条「原断言 → 新断言 → 理由」对照表；确认 `todo-done-<id>` 存在；重跑四包并把实测数字回填 `reports\b39-w1-report.md`。

**第 2 轮结果（控制器盘上回读，不采信 worker 自述）**：

| 判据 | 盘上证据 | 逐字结果 |
|---|---|---|
| desktop 全量（最终） | `apps\desktop\build\b39_full3.log`（834,237 B，mtime 01:11:19） | `11:01 +1313: All tests passed!` |
| desktop 全量（补强断言前那一次） | `apps\desktop\build\b39_full2.log`（381,700 B） | `02:31 +1313: All tests passed!` |
| core_data | `apps\desktop\build\pkg_core_data.log` | `00:05 +266: All tests passed!` |
| core_db | `apps\desktop\build\pkg_core_db.log` | `00:16 +144: All tests passed!` |
| core_domain | `apps\desktop\build\pkg_core_domain.log` | `00:01 +91: All tests passed!` |
| 四包 analyze | `an_core_data.log` / `an_core_db.log` / `an_core_domain.log` / `an____apps_desktop.log` | 四份末行均 `No issues found!` |
| 第 1 轮 5 例失败的原始日志（对照留证） | `apps\desktop\build\b39_full.log` | `02:14 +1308 -5: Some tests failed.` |

第 2 轮同步的 5 条陈旧断言（逐条对照表见 `reports\b39-w1-report.md` §4.1 / §5.1 / §5.2，HEAD 用例名与行号均取自 `git show HEAD:`）：`task39_todo_pool_test.dart` 例 2 / 例 3，`task63_w7_l10n_test.dart` zh 表头 / en 表头 / en 行内错误 三例；另按控制器 C.1 把两处被削弱的**逐字**断言补回（`必须是合法的 YYYY-MM-DD 日历日`），并补两条后果/阴性断言（`plannedEnd isNull`、重试时旧错误已清除）。**例数不减**：task39 仍 3 例、`todo_pool_page_test.dart` 仍 3 例、`todo_pool_schedule_test.dart` 仍 4 例。

**worker 自登记的未决项（本环如实登记，不推断）**：① 两轴芯片的 key 挂在 `KeyedSubtree` 外壳上而非芯片自身（`ChipRow` 的 `_ChipButton` 不透传 per-chip key，`chip_row.dart` 不在写集内）；② 新增「完成」列后固定列宽合计 470，真机窄窗横向溢出行为本批未取证。

---

## 4. 控制器独立复核（不采信 worker 自述，逐条源码级判读）

| 裁决 | 判据 | 盘上证据 | 判定 |
|---|---|---|---|
| C2 表单删除项 | `todo-new-est` / `todo-new-start` **零命中** | `todo_pool_page.dart` 全文 grep：`todo-new-est`、`todo-new-start` **0 命中**；`estMinutes` 仅出现在**列表第 5 列**（`:570` `formatEstDuration`），不属表单 | ✅ |
| C3 两轴默认 ⇒ Q4 | `quadrantOf` 调用在位 | `todo_pool_page.dart:320` `final Quadrant quadrant = quadrantOf(` | ✅ |
| C4 两轴单选形态 | 4 个固定 key + 复用既有 `ChipRow` | `:176` `todo-new-urgent-urgent` / `:182` `todo-new-urgent-noturgent` / `:188` `todo-new-important-important` / `:194` `todo-new-important-notimportant`；`:230` `child: ChipRow(`（未新造控件），**零新增 l10n 键** | ✅ |
| C5 唯一动作按钮 | key 与 label | `:201` `key: const ValueKey<String>('todo-new-submit')` + `:202` `label: l10n.dialogPoolAddToToday` | ✅ |
| C6 按钮语义（落点日期） | 新建 + 立即落计划 | `:336` `await repos.todo.pullToPlan(todoId, dueDate ?? ref.read(todayProvider));` | ✅ |
| C7 完成语义 | 只写 todo 本体，**零 plan_item 写入** | `repositories.dart:903–937` `markDone`：仅 `TodoCompanion(status: done, completedAt: ts, updatedAt: ts)`，**未触碰任何 `plan_item` 表** | ✅ |
| C9「完成」列位置与 key | 在 5 列 + 动作列**之前**，每行一勾选框 | 行内子节点顺序 = 完成（`:517`）→ 标题（`:543`）→ 优先级（`:562`）→ 预估（`:576`）→ 象限（`:583`）→ 到期（`:587`）→ 动作（`:594`）；`:531` `ValueKey<String>('todo-done-${todo.id}')`；勾完显示 `✅`（`:522–525`，key `todo-done-mark-<id>`） | ✅ |
| C10 已完成行动作列 | done 行**不渲染**捞入 / 加入主页计划 | `:599` `if (todo.status != TodoStatus.done) ...<Widget>[ _PoolButton('todo-pull-…'), _PoolButton('todo-plan-…') ]` | ✅ |
| C11 右栏零改动 | `todo_rail_panel.dart` **零改动** | `git status` 中该文件**不在**改动清单内；右栏仍消费 `todoPoolProvider`（`listOpen`）⇒ 已完成项天然消失 | ✅ |
| C12 列表数据源 | 新增含 done provider，旧 provider 不许动 | `providers_p1.dart` diff **纯新增**：`todoPoolWithDoneProvider` → `todo.listWithDone()`；`todoPoolProvider`（`listOpen`）**逐字未改** | ✅ |
| §4.3 A `listWithDone()` | 过滤与排序 | `repositories.dart:805–822`：`status.isIn([open, done]) & deleted_at IS NULL`，`orderBy([createdAt, id])`（与 `listOpen` 同序） | ✅ |
| §4.3 A `markDone()` | 幂等 + 不存在抛 `StateError` | `:911` 已是 done 直接 `return`（幂等不写不抛）；`:905` 不存在 → `throw StateError`；`:908` 已软删 / `:914` 非 open → 亦抛 `StateError` | ✅ |

---

## 5. 写集零越界对拍（控制器复刻门禁算法，逐字照抄 `reports\task51-gate.ps1`）

做法：原样求值门禁脚本里的 `$excluded` / `$patterns` / `$pkgAllowed` 三个数组，再按门禁原文的 `$paths` 收集规则（`git status --porcelain -uall` 取 `Substring(3).Trim()`，逐条按 `$excluded` 的 `-like` 剔除）与判据（`-like '^packages/'` 且不在 `$pkgAllowed` → `PACKAGES_TOUCHED`；无 `$patterns` 命中 → `OUT_OF_SET`）跑全量路径。

**口径说明**：只对 **worker 写集（plan §4.2）+ 继承基线**对拍，**不对 clean tree**；继承基线（B35–B38 学习链遗留、并发会话遗留）**不触碰、不回退、不清理**。

**实测**（worker 两轮收尾后复跑，结论不变）：`PAT=353 / PKG=27 / EXCL=7 / PATHS=45` ⇒ **`PACKAGES_TOUCHED=0` / `OUT_OF_SET=0`**。

**worker 改动后仍在 `git status` 里的路径**（全部命中白名单或属继承基线，无一越界）：`apps/desktop/lib/src/pages/todo_pool_page.dart`、`apps/desktop/lib/src/providers_p1.dart`、`apps/desktop/test/task39_todo_pool_test.dart`、`apps/desktop/test/todo_pool_page_test.dart`、`apps/desktop/test/todo_pool_schedule_test.dart`、`apps/desktop/test/b39_todo_pool_test.dart`、`packages/core_data/lib/src/repositories.dart`、`packages/core_data/test/todo_repository_test.dart`。**`apps/desktop/lib/src/widgets/timeline/todo_rail_panel.dart` 不在改动清单内** ⇒ C11「右栏零改动」坐实。

**继承基线不动**：B35–B38 学习链遗留与并发会话遗留的 dirty 路径（B38 收口基线 28 modified + 14 untracked）本环**一律不触碰、不回退、不清理**，对拍只保证「不新增越界」。

**对拍脚本的坑（写给后续环）**：
1. 用 PowerShell AST 的 `.SubExpression` 取 `ArrayExpressionAst` 会得到**空数组**（PAT=0 是假结果）；
2. 用正则只抓「行首引号」会漏掉「行首逗号续行」样式的白名单条目（如 `,  'packages/core_db/lib/src/migrations.dart'`）；
3. 正解 = 用 `Invoke-Expression` 原样求值整段数组语句（注释剥离 + 括号配平扫描后求值），或用正确的 AST `.Elements`。

---

## 6. 三档结论

- **已验证**：M1–M5 五条盘上事实逐条对得上；门禁白名单 4+1 行登记完成且只加行；控制器源码级逐条复核 C2/C3/C4/C5/C6/C7/C9/C10/C11/C12 与 §4.3 A 全部达标；**desktop 全量 1313 全绿 / 0 失败（两轮日志逐字）**、**core_data 266 / core_db 144 / core_domain 91 全绿**、**四包 analyze 逐字 `No issues found!`**（均盘上回读日志）；写集零越界对拍 `PACKAGES_TOUCHED=0 / OUT_OF_SET=0`。
- **推断**：窄窗横向溢出行为 —— 新增「完成」列后固定列宽合计 470，1400/1600 宽 surface 下测试通过，真机窄窗未取证（worker §9 登记，本环不推断）。
- **未验证**：全量门禁 `GATE_VERDICT` / `VIOLATIONS` / `OUT_OF_SET` / `PS1_ASCII_VIOLATIONS`（属 **stage 2**）；1.2.4 出包、装机、真机取证（stage 3 / 4）；台账 §11.60 与 `AGENTS.md` §7 补登（stage 5）；git commit / push / tag / 站内替换（人工验收点，stage 6）。

---

## 7. 工具坑（写给后续环）

1. **本机 shell 是 PowerShell，不是 bash** —— `<<'PS1'` heredoc 会被当成重定向符报错（`重定向运算符后缺少文件规范`）；多行脚本要用 PowerShell here-string `@' … '@` 配 `pwsh -NoProfile -NonInteractive -Command $script`。
2. **别整目录列举 `apps\desktop\build`** —— 该目录有几百个历史 `build_*` 残留，一次 `Get-ChildItem` 就能把上下文打爆；只看具体文件名 + `-Tail`。
3. **改已有文件前先 read**（坑 138）；`.ps1` 必须纯 ASCII + CRLF + 无 BOM；Dart 源 LF + 无 BOM + 无 `print(`。
4. **台账 `docs\relay.json` 里没有 `notes` 键** —— `relay-ledger.ps1 -Action status` 报的 `notes=1` 是 `@($null).Count` 的假象；用 `stage_fields` 承载阶段摘要，不要用 `notes_append`（会把 `$null` 变成 `""` 混进数组）。
5. **`relay-ledger.ps1` 的 `stage_done` 查找发生在 `append_stage` 之前** —— 同一个 patch 里不能既 `append_stage` 又 `stage_done`（会 `stage_not_found`），必须拆成两次 commit（先 append，后 done）。
6. **`relay-lock.ps1` 的 `adopt` 需要 `-SessionId`**；`renew` 在属主不是自己时返回 `LOCK_NOT_MINE`（exit 5）。

---

## 8. 下一环（stage 2 = 门禁）

- **写集**：`reports\task51-gate.ps1`（**只改 `$expect` 的 core_data 一行** = 实测数）、`reports\task51-gate\*`。
- **命令**：`pwsh -NoProfile -ExecutionPolicy Bypass -File 'F:\soft\00selfmade\practilog\reports\task51-gate.ps1' -ExpectDesktopTests <desktop 实测数>`。
- **跑前必做**：`Move-Item 'F:\soft\00selfmade\practilog\apps\desktop\build\test_cache\build' 'F:\soft\00selfmade\practilog\apps\desktop\build\test_cache\build_stale_b39_gate_<ts>'`（**改名不删**，R2 前置，否则 OS Error 183 挂死）。
- **期望**：`GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0` / 四包 analyze 逐字 `No issues found!` / `DESKTOP_TESTS = DESKTOP_EXPECTED` / `CORE_DATA_TESTS = 258+M` / `CORE_DB_TESTS = 144` / `CORE_DOMAIN_TESTS = 91`。
- **判绿只认** `reports\task51-gate\summary.txt` 里的 `GATE_VERDICT=PASS`，不接受脚本退出码或摘要转述。
- **不得再碰** worker 已交付的 `apps\**` / `packages\**` 写集（stage 2 只动 `reports\`）。
