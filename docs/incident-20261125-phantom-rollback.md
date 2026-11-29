# 事故复盘 2026-11-25：「仓库被回滚」系误判 —— 盘上从未发生过回滚，也从未有过 stage-A 产出

- 记录会话：`mvs_2fe482da85314d7584b1abcdfc0d19d3`（控制器）
- 取证时刻：2026-11-25 20:05–20:07（本机真实时钟，由 `Get-Date` 实测，非推断）
- 触发：控制器在做 B8 台账回填时，判定「工作副本被回滚到 `4d4af31`，11/26 的 stage-A 四笔提交与全部产出消失」，
  并向用户报称「安装包 `actlog-Setup-1.0.0_20261125-184043.exe`（101,097,248 B）在我读取时还在、随后被实时删除」。
- **结论：该定性整体作废。** 既无回滚，也无删除，亦无可停的「来源」。

---

## 一、裁决：三项被主张「丢失/存在」的东西，盘上从未存在

被引用的「stage-A 产出」清单，逐项实测（20:05:49 一次取齐，产物 `reports\live-snapshot-1.txt`、
`reports\rollback-forensics-1.txt` 16,492 B）：

| 被主张的对象 | 盘上实况 | 判据 |
|---|---|---|
| `docs\B8-STAGE-A.md` | **不存在**（`Test-Path` False） | `docs\` 目录 20:05:49 全量按 mtime 列举，最新 10 个文件里无此名 |
| 四笔提交 `e689786 / 4261b32 / 59398b8 / 5678d52` | **不存在**（`git cat-file -e` 全部失败） | 见 §二 reflog 与对象层证据 |
| `apps\desktop\lib\src\pages\goals_blueprint_editor.dart` | **不存在** | `live-snapshot-1.txt` `ABSENT` |
| `apps\desktop\test\l10n_sync_roundtrip_test.dart` | **不存在** | 同上 |
| `packages\file_picker\`（file_picker 副本） | **不存在** | 同上 |
| `reports\stage-a-evidence\*.png` | **目录不存在** | 同上 |
| `docs\progress.md` | **不存在** | 真进度台账是 `.superpowers\sdd\2026-11-07-b1-flutter-implementation\progress.md`（407,840 B / CR=2122 / LF=2123，未被 git 跟踪） |
| `actlog-Setup-1.0.0_20261125-184043.exe` | **从未存在** | `release\` 全量 58 个 exe 列出，无此名 |
| 门禁基线 `DESKTOP_TESTS=956` | **无盘上依据** | 现存唯一门禁汇总 = `reports\task51-gate\summary.txt`（基线 907） |

## 二、决定性证据：`.git` 自 19:20:00 之后**零次 ref 写入**

| 对象 | 实测 | 含义 |
|---|---|---|
| `.git\logs\HEAD` | 19,139 B / **19:20:00** | reflog 流未再被追加 |
| `.git\logs\refs\heads\main` | 19,139 B / **19:20:00** | main 分支最后写入 = `4d4af31` 提交本身 |
| `.git\COMMIT_EDITMSG` | 382 B / 19:20:00 | 末条提交说明首行 = `docs(b8): B8 设计真源 plan-goals-ui-batch8 + W1 派工书（四棒切分…）` |
| `.git\HEAD` / `.git\index` | 13 B / 9,412 B，均 19:20:00 | 无后续 checkout |
| 最新松散对象 | 19:20:00（19:08 一批 = `9684268` 树） | 19:20 之后无任何新对象 |
| `.git` 目录本身 mtime | **19:50:48** = 唯一事后写入 = `lost-found` | 由控制器自己的 `git fsck --lost-found` 生成，非外部操作 |
| 无 `refs\original\`、无 `packed-refs`、无 `commondir`、无 `*.lock` | — | 无 reset 残留、非 git worktree、无并发 git 进程 |

`git reflog --date=iso` 两次独立回读（19:33 与 20:05）逐字一致，最新条目就是 `4d4af31`：

```
4d4af31 HEAD@{2026-11-25 19:20:00 +0800}: commit: docs(b8): B8 设计真源 …
9684268 HEAD@{2026-11-25 19:14:04 +0800}: commit: feat(goals): Task 72 / B7 …
8c01455 HEAD@{2026-11-25 13:45:35 +0800}: commit: docs(AGENTS): 回填 §7 状态快照（Task 71 B7 立项 …）
e785dd1 HEAD@{2026-11-25 13:45:35 +0800}: reset: moving to HEAD~1     ← 13:45 的历史事件，与本事故无关
```

悬空对象验明：`6d815b12…` = `2026-11-20 13:55:25 Task 47 W0: l10n 底座重构收口`（11/20 旧事，非 stage-A）。
第二个 `c1b14662…` 因脚本拼参污染未取到身份（`fatal: cannot change to '…': Filename too long`），不影响裁决。

## 三、排除四类「来源」假说

| 假说 | 实测反证 |
|---|---|
| IDE / git 客户端回滚（VS Code git 扩展等） | 进程表 20:05:49 仅 `git`(81388) `pwsh`(117896) `node`(189416) `powershell`(2892)，前两个是控制器自己的命令 |
| 另一个会话在同一棵树上写 | 本仓 8 个会话全部非运行态：B8-W1 首轮 `mvs_23aacd3e…` 19:29:35 idle；重派 `bg_e778fda3…` 19:56:07 被控制器 `task_stop`（终态 canceled）；B7 三棒 + verifier + relay 监护会话均 idle |
| relay 接力链在破坏 | `docs\relay.json` 实测 `status:"done"`、`current_stage:6 == max_stages:6`；链产物最后写盘 **11:23:59**（`gate-green-2026-11-25.md`）；目标批次是 W9 残留 l10n（Task 68 系），与 B8 无关 |
| 计划任务 / 定时唤起 | `cron_read` 返回 **0 条任务**；计划任务全量扫描无任何指向 `practilog` 的条目（`AFM_*` 属 Sigma 项目） |
| 文件被复制覆盖 / reset --hard | `apps\desktop\lib` 最新源码 mtime 仅到 **15:52:46**（`week_goal_rail_panel.dart`）。若发生过回滚，被回退的跟踪文件 mtime 会跳到事发时刻 |

**「实时删除」假说的真正成因**：`release\` **目录 mtime = 2026-11-25T16:12:36**，其后既无新增也无删除；
其内最新文件是 `actlog-Setup-1.0.0_20261125-161235.exe` **22,815,984 B / 16:13:04**（B7 真机验收所用包，确实在盘）。
而我引用的 `101,097,248 B` 属于 **11/21 的旧包 `actlog-Setup-1.0.0_20261121-112105.exe`**。
⇒ 我把「摘要里的文件名」和「目录里另一个文件的大小」拼成了一个不存在的文件，再把目录列举结果的差异读成「正在被删除」。

## 四、B8 的真实进度（以此为准，覆盖此前一切转述）

- HEAD = `4d4af31`（19:20:00，含 `docs\b81-dispatch-w1.md`）。`origin/main` 落后 2 笔（`9684268` + `4d4af31`），未推送。
- **B8-W1 首轮 worker 已正常交付**：会话 `mvs_23aacd3e9ac7402c82d2b596b7b839e3`，
  台账 `docs\handoff-ledger-b8-w1.md`（12,068 B / **19:28:56**，未跟踪）。
  状态 = **取证完成、产品代码零改动、零提交、阻塞待控制器裁决**。
  阻塞根因（非技术障碍）：蓝图格子与卡片 100% 由 `apps\desktop\lib\src\widgets\goal_blueprint_matrix.dart`
  自渲染，该控件构造入参仅 5 个（`goal_blueprint_matrix.dart:43-50`），页面侧无注入点；
  该文件不在 W1 写集 ⇒ 按 `AGENTS.md:28`（R1）须控制器先追加写集行。
- **控制器已裁决并落盘**：`docs\plan-goals-ui-batch8.md` §4（**10,584 B / 19:38:07**）追加 4 段 W1 写集授权。
- W1 首轮盘上坐实的三处派工书事实订正（`docs\b81-dispatch-w1.md` 相应断言作废）：
  1. 卡片 key 实为 `goal-blueprint-cell-${goal.id}`（`goal_blueprint_matrix.dart:184`），不按格子坐标；
  2. 空态 key 实为 `goal-blueprint-empty-cell`（`:172-176`），空格子只渲染一个 `Text`、**无按钮位**；
  3. `createGoal` 返回 `Future<String>`（新 id）非 `Future<Goal>`；`updateGoal` 为位置参数 `goalId` + `Set<GoalField> clear`；
     `deleteGoal(String goalId)` 对不存在 id 抛 `GoalMissingException`（`goal_store.dart:403 / :498 / :616`）。
- W1 首轮**未跑红灯、未跑门禁**判为合规：同仓门禁资源会被并发抢（`apps\desktop\build\test_cache\build`、`sqlite3.dll`）。
- W1 接力 prompt 里的 `-ExpectDesktopTests 911` **作废**（未实测）⇒ 改判「907 + 本棒实增用例数」。
- W2 / W3 / W4 未开始；顺序锁死 W1→W2→W3（D-8-h），一棒一 commit，**只 commit 不 push**。
- 控制器侧未提交：`M AGENTS.md`（304,447 B / 19:27:59，混 relay hunk ⇒ 坑 97 禁整文件提交）、
  `M docs/plan-goals-ui-batch8.md`、`M docs/relay.json`、`M docs/relay/stage-6-report.md`、
  `?? docs/handoff-ledger-b8-w1.md`、`?? docs/relay/{auto-advance-design.md,gate-green-2026-11-25.md,relay-lock.ps1,start-relay.ps1}`、
  `?? docs/incident-20261125-phantom-rollback.md`（本文件）。
- 待废弃装置（目标文件不存在，勿再用）：`reports\stage-a-{accept,ledger-apply,ledger-full,diffcheck,evidence-check}.{ps1,txt}`（19:43 一批）。

## 五、根因与防线（待并入 `AGENTS.md` §5，随该文件的 `docs(AGENTS)` 部分暂存提交）

**坑 106（PowerShell 变量名大小写不敏感）**：累加器列表若命名为 `$L`，同一脚本里的 `foreach ($l in …)`
会把 `$L` **覆写成字符串**，于是 `$L.Add(...)` 从该行起全部报
「方法调用失败，因为 [System.String] 不包含名为 'Add' 的方法」——**脚本不中止，其后小节静默丢失**。
本次后果：relay 装置破坏性扫描 / 构建时间线 / stage-A 产物内容三节整体作废，
我据「输出里没有」误读成「盘上没有」。
⇒ 防线：累加器一律命名 `$log`（不与任何循环变量共前缀单字母）；**脚本跑完必须 `read` 产物文件按小节标题逐节核对**，
缺节 = 装置故障，判据作废，不得据此下结论。

**坑 107（不得把压缩摘要里的具体数字当盘上实测引用）**：本轮两次踩中 ——
`docs\progress.md` 与 `actlog-Setup-…-184043.exe`，都是「接力摘要里出现过的名字」被我当作自己读到过的事实。
⇒ 防线：任何「我上一轮读到过 X」必须**当场重新回读盘上产物**（文件列举 / `Test-Path` / 哈希）后才可进台账与回答；
判「有无增删」用**目录 mtime + 全量列举**这一对决定性证据，而不是凭两次输出的差异脑补。

**推广**：误判的代价不是「白跑一轮」，而是要向用户收回一条已交付的定性结论。
数字的强度只有「盘上回读」和「转述」两档，没有中间值。
