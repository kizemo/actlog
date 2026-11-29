# B8-W1 重派补书（2026-11-25 20:15，控制器）

> 本文件**只补差异**，不取代 `docs\b81-dispatch-w1.md`。两者冲突时以本文件 + `docs\plan-goals-ui-batch8.md` §4 为准。
> 派工书原文另有三处事实错误已在 `docs\plan-goals-ui-batch8.md:80` 作废，读派工书前先读那一行。

## 0. 仓库实况（控制器 20:13 盘上回读，非转述）

| 项 | 值 |
|---|---|
| HEAD | `4d4af31`（19:20:00，`docs(b8)`）；父 `9684268` = B7 载荷。**未 push** |
| desktop 基线 | **907**（`reports\task51-gate\summary.txt` 盘上回读，W1 首轮台账 §1 表第 5 行已坐实） |
| 门禁白名单 | `reports\task51-gate.ps1` **21,277 B / 19:37:07**，`:303` = `'apps/desktop/test/task73_*'` ⇒ **已放行，无需你改**（`reports\**` 你也改不了） |
| 工作树脏文件 | `M AGENTS.md`、`M docs/plan-goals-ui-batch8.md`、`M docs/relay.json`、`M docs/relay/stage-6-report.md`、`?? docs/relay/{auto-advance-design.md,gate-green-2026-11-25.md,relay-lock.ps1,start-relay.ps1}`、`?? docs/incident-20261125-phantom-rollback.md` ⇒ **全部属他链或控制器台账，一律不得 `git add`、不得进你的提交** |

## 1. 上一轮已落盘、**不要重做**的部分

`apps\desktop\test\task73_b8_w1_blueprint_edit_test.dart` —— **530 行 / 19,269 B / 19:55:15**，未跟踪。
内含 T1（格内新建落所在格 domain+horizon）、T1b（取消零写入）、T2（编辑预填 + 领域选「未设置」写回 NULL）、
T3（删除二次确认：取消不触库 / 确认写墓碑且卡片消失）、T4a（三回调全不传 ⇒ 矩阵一个新按钮都不渲染），
以及英文态确认框无中文的断言。**判据全部读 SQLite，不看像素。**

⇒ **本棒唯一续点 = 写产品代码让这些测试由红转绿。** 产品代码当前零改动（`git status` 里 `apps\desktop\lib` 无任何条目）。

## 2. 测试文件就是契约（key 逐字照它实现）

它要求的 key：`goal-blueprint-add-<domainKey>-<horizonName>`（实测用到 `career-ultimate` / `family-long` / `learning-short` / `social-mid`）、
`goal-blueprint-edit-<id>`、`goal-blueprint-delete-<id>`、`goal-blueprint-form-{title,note,keywords,domain,horizon,due,save,cancel}`、
`goal-blueprint-delete-{confirm,cancel}`、`goal-blueprint-goal-saved`、`goal-blueprint-goal-deleted`。

⚠️ `docs\plan-goals-ui-batch8.md:76-80` 里我写的 `goal-blueprint-add-${domainKey}-${horizon.value}` 与测试实际用的 **名字段形态不一致** ⇒ **以测试为准**，不要回头改测试来迁就我的文档。

**若某条测试断言与盘上源码事实/裁决相冲突**（例如 `expect(g.horizon, GoalHorizon.ultimate.value + 3)` 这类存值口径），
**停下来在台账写清冲突点并回报**，不得自行改弱、删除或 `skip` 任何断言 —— 断言是判据，改判据等于没验收。

## 3. 写集（授权全文见 `docs\plan-goals-ui-batch8.md:76-82`）

允许改：
1. `apps\desktop\lib\src\widgets\goal_blueprint_matrix.dart` —— 加三个**可选**回调（`onAddGoal` / `onEditGoal` / `onDeleteGoal`）。全仓唯一构造点 = `pages\goals_blueprint_page.dart:247` ⇒ 加可选参数零外溢。**只做加法**，默认（不传回调）时渲染必须与现状**逐字一致**（AGENTS.md §5 坑 48），否则 task66 既有用例会红。
2. `apps\desktop\lib\src\pages\goals_blueprint_page.dart` —— 私有实现编辑表单（**不要**新建 `widgets\goals\`，那是 W2 写集），复用本页写库范式 `_saving:101`/`_saved:104`/`_error:107` + `_confirmTodos:317-354`；**不得改** `:148-166` 取数口径（D-8-f）。
3. `apps\desktop\lib\src\l10n\parts\goals.dart`（abstract `:22` + zh `:312` + en `:582` ⇒ 每条新词条写 3 处）
4. `apps\desktop\lib\src\l10n\l10n_keys.dart`
5. `apps\desktop\test\l10n_base_test.dart`（`:27-29` 硬断 `511`，随新增数上跳）
6. `apps\desktop\test\l10n_harness.dart`（`l10nAccessors` 表 `:28`）
7. `apps\desktop\test\task73_b8_w1_blueprint_edit_test.dart`（仅限补 harness 装配，不许改断言）
8. `docs\handoff-ledger-b8-w1.md`（你的台账）
9. `reports\task73-*.ps1` / `.txt`（你的判据产物与红灯原文；`reports\**` 被 gitignore，不用提交）

禁止：`packages\**` 任何改动（R1）、新增 store 方法、直连 DAO/裸 SQL（D-8-d）、改 `goal` 表结构、push。

## 4. 必须照做的顺序

1. 先跑 **红灯**（只跑 `task73_b8_w1_blueprint_edit_test.dart`），原文落 `reports\task73-red.txt` 并回读确认非空。
2. 动产品代码实现；l10n 先 grep `l10n_keys.dart` 有无现成「编辑/删除/取消/保存」词条可复用，**尽量少加词条**（每条都要 3 处联动 + 计数上跳）。
3. `apps\desktop\build\test_cache\build` 用 `Move-Item` 挪走再跑全量（**不得删除**，R4；控制器侧这条路被安全网关拦，worker 侧可用）。
4. `reports\task51-gate.ps1 -ExpectDesktopTests <907 + 你实增用例数>`；逐包 analyze 必须逐字 `No issues found!`。
5. 绿灯后**立即** `git add` 你的写集（新文件必须显式 add，坑 82）并**一笔提交**（坑 97：绝不整文件提交混链文件；`git -C <绝对路径>`，勿用 `git commit -F -`）。
6. 回填台账 `docs\handoff-ledger-b8-w1.md` 新增「第二轮收口」节。

## 5. 环境风险（控制器 20:13 实测）

本机挂着计划任务 **`\AutoShutdown-2026-11-25`（Ready，今日定时关机）** —— 用户已知情并选择直接开工。
⇒ 所以：**每完成一个里程碑就落盘一次**（红灯原文 → 实现 → 门禁 → 提交 → 台账），不要攒到最后；
若你被中断，盘上产物必须处于「下一个会话能直接续」的状态。

## 6. 回报格式（≤25 行）

结论一句 / commit SHA / `DESKTOP_TESTS` 实数 / l10n 新增条数与 `511→?` / 红灯原文路径 /
你改了哪些文件 / **未决项与需要你裁决的冲突点**。数字必须是盘上回读值，不许写「约」。
