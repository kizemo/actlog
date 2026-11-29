# Relay Stage 1 · B32 导航占位回归修复（fix-nav-placeholder-regression）

- **环次**：stage 1 / `max_stages = 4`
- **本环会话**：`mvs_fd5e90216a54464fb142d6d6c05bd5`
- **锁**：`LOCK_STATE state=LIVE holder=mvs_fd5e90216a54464fb142d6d6c05bd5 prev_holder=start-relay:256892 stage=1 ttl_s=3600`（`relay-lock.ps1 -Action adopt` 取得）
- **时间**：2026-11-29 17:39–18:1x +08:00
- **类型**：代码修复（经 worker 子会话执行）+ 判据亲跑。**控制器零手写 `apps\**` / `packages\**`**（R1）。
- **上一链盘点文档归档**：`docs\relay\stage-1-inventory.md`（B15 链所写）用 `Move-Item` 移到 `docs\relay\stage-1-inventory.prev-chain-b15-20261129.md`（**未删除**，R4）。

> 裁决顺序（`docs\RELAY-ADAPTATION.md` §1）：用户当轮指令 > `AGENTS.md` 硬规则 > `docs\relay.json` 状态机 > `docs\AGENT-RELAY.md` 通用协议 > 会话口头推断。

---

## 0. 背景与目标（**完整内容，不依赖外部转述**）

**批次背景**：B32 = 「学习管理页」大改（W1 core_db v5 schema + W2 core_data + W3 l10n 41 键 + W4 UI + B31 小修批次）。W4 已把左导航第 06 项（学习管理，快捷键 `Ctrl+6`）的占位组件换成真页面 `LearningPage`。全量测试因此红 2 个用例。

**本环目标**：修掉这 2 个用例的回归（**先做**），把 desktop 定向测试与 analyze 恢复全绿，为下一环的全量门禁清障。

**本环写集**：
- worker：`apps\desktop\test\b17_nav_seven_test.dart`、`apps\desktop\test\nav_shortcut_test.dart`（**仅此 2 个文件**）
- 控制器：`reports\**`、`docs\relay\**`

**验收判据**：定向两文件 `--concurrency 4` 逐字全绿；两文件 `learning-placeholder` 命中数 = 0；`b16_nav_learning_test.dart` 无回归；desktop analyze 逐字 `No issues found!`。

---

## 1. 根因与修法

**根因（实测坐实）**：B32 W4 把 `_LearningPlaceholder`（`ValueKey('learning-placeholder')`）换成真页面 `LearningPage`（`ValueKey('learning-page-root')`，`apps\desktop\lib\src\pages\learning_page.dart`）。两处既有测试仍断言已死的 key。

**修复前证据**：`reports\b32-desktop-test.log` 第 24-26、54-56 行 —— `Actual: _KeyWidgetFinder:<Found 0 widgets with key [<'learning-placeholder'>]: []>`，全量末值 `-2`。`apps\desktop\lib\**` 中 `learning-placeholder` 零命中 ⇒ 死 key 只活在测试期望里。

**修法**（照 `b16_nav_learning_test.dart:261-266` 既有写法）：应命中处改双断言 `find.byType(LearningPage)` + `find.byKey('learning-page-root')`；应缺席处**改写**（不删除，保留鉴别力）为 `find.byType(LearningPage)` 的 `findsNothing`；补 `import 'package:actlog/src/pages/learning_page.dart';`（按各文件既有字母序插入）；同步修正注释与用例名里「占位」等过时措辞。

**失效断言 5 处 / 2 文件**：`b17_nav_seven_test.dart` 339、349；`nav_shortcut_test.dart` 182、197、211。

---

## 2. 执行方式（R1 合规）

- `apps\**` 的改动**全部由 worker 子会话**完成（`task` 工具，`agent_name=worker`）；控制器只写 `reports\**` 与 `docs\relay\**`。
- **零 git 写操作**（无 commit / push / tag / stash / checkout）；**零删除**。
- **并发写者事件**：worker 首跑期间另一个同写集 worker（17:47 已取消）落盘了部分改动（b17 已完整、nav_shortcut 仅加 import）。worker 回读盘上后未推倒重写 b17，只补齐 nav_shortcut 剩余 3 处。**控制器复核**：盘上现状逐字符合规格、死 key 零命中 ⇒ 未造成越界或半成品，不回滚不重做。

---

## 3. 验收证据（控制器亲跑，不采信 worker 自述）

脚本 `reports\b32-stage-1-verify.ps1`（纯 ASCII / CRLF / 无 BOM）三件事：挪走 worker 遗留在 `apps\desktop` 顶层的 4 个日志（R4，不删）；挪走 `build\test_cache\build`（R2 前置，不删）；跑定向 + b16 + analyze 并统计死 key 命中数。

| 判据 | 实测（逐字） |
|---|---|
| 定向两文件 | `02:00 +10: All tests passed!`（EXIT=0） |
| b16 无回归 | `00:38 +7: All tests passed!`（EXIT=0） |
| desktop analyze | `No issues found! (ran in 10.3s)`（EXIT=0，VERBATIM） |
| 死 key 命中 | `PLACEHOLDER_MATCHES_TOTAL=0` |
| 脚本总判据 | `STAGE1_VERDICT=PASS` |

**证据路径**：`reports\b32-stage-1\targeted.txt`、`b16.txt`、`analyze.txt`、`b32-w4-fix-red.log`、`b32-w4-fix-green-targeted.log`、`b32-w4-fix-green-b16.log`、`b32-w4-fix-analyze.log`；**报告全文** `reports\b32-stage-1-report.md`。

**诚实边界**：worker 未能独立复现 b17 那处红（其跑启动于 17:46:30，b17 在 17:46:44 被并发 worker 改掉，编译读到改后内容）⇒ b17 的红灯取自控制器自己的历史全量日志 `reports\b32-desktop-test.log`。5 处断言分布在 2 个用例里，首个失败点抛出即中止 ⇒ 失败用例数 2 而非 5，是用例粒度不是证据缺口。

---

## 4. 三档结论

- **已验证**：5 处死 key 断言全改真页面断言；死 key 命中 = 0；定向 + b16 + analyze 四道判据全绿且退出码全 0；写集边界合规（worker 仅动 2 文件、4 个日志已挪入 `reports\b32-stage-1\`）；零 git 写操作、零删除。
- **推断**：本环未跑 desktop 全量（属 stage 2）；desktop 用例总数 1245 **待 stage 2 实测坐实**。
- **未验证**：全量门禁 `GATE_VERDICT` / `VIOLATIONS` / `OUT_OF_SET` / `PS1_ASCII_VIOLATIONS`；core_data 230 / core_db 111 / core_domain 91；B31/B32 的 commit / push（人工验收点）。

---

## 5. 工具坑（写给后续环）

1. **worker 复现跑会被并发写者污染** ⇒ 复现红前先确认同写集无第二个写者。
2. **PowerShell 函数不能 `return $code` 同时 `Write-Output` 报告行**：输出行会进返回值，调用方拿到数组，与 `0` 比较必不等 ⇒ 绿色跑会打印 `STAGE1_VERDICT=FAIL`。修法：退出码走脚本作用域变量（本环脚本已改）。
3. **本地硬安全策略**：`cd` 后接写/删目标会被拦 ⇒ bash 层用绝对路径、不 `cd`；脚本内用 `Push-Location`/`Pop-Location`。
4. **worker 产物落 `apps\desktop` 顶层会被门禁 OUT_OF_SET 看见** ⇒ 日志类产物必须落 `reports\`（白名单含 `reports/b32-*`）。

---

## 6. 下一环（stage 2 = full-authoritative-gate）

- 写集：`reports\**`。
- 命令：`pwsh -NoProfile -ExecutionPolicy Bypass -File reports\task51-gate.ps1 -ExpectDesktopTests 1245 -ExcludePaths preview.png`。
- 期望：`GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `DESKTOP_TESTS=1245 = DESKTOP_EXPECTED=1245` / `CORE_DATA_TESTS=230` / `CORE_DB_TESTS=111` / `CORE_DOMAIN_TESTS=91` / 四包 analyze 逐字 `No issues found!` / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0`。
- 用例数与 1245 不符 ⇒ **以实测为准重跑一次并记录两轮**（R2 是精确等值比较）。
- 本环写集（两个测试文件）已在盘且全绿，stage 2 **不得再碰**。
