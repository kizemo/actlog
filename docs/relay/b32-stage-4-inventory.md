# Relay Stage 4 · B32 提交简报与停链（commit-brief-and-stop）

- 链：`F:\soft\00selfmade\practilog\docs\relay.json`（`status=running` / `current_stage=4` / `max_stages=4` / stages 1–3 done）
- 本环会话：`mvs_65d4969420af4008815a780e46132b3b`（stage 4 的 `session_id`）
- 交付：`docs/relay/b32-stage-4-commit-brief.md`（面向用户的提交简报）· 本文（完整台账）
- 写集：`docs/relay/b32-stage-4-commit-brief.md` · `docs/relay/b32-stage-4-inventory.md` · `docs/relay.json`（仅经 `relay-ledger.ps1`）· `docs/relay/.relay.lock`（仅释放）· `reports/b32-stage-4/*.txt`（gitignored 证据/模板）
- **零 git 写操作**：commit / push / tag / stash / checkout 全未执行。

---

## 0. 背景与目标（完整内容，不依赖外部转述）

B32 =「学习管理页」大改（W1 core_db schema v5 + W2 core_data 学习数据层 + W3 l10n 41 键 + W4 UI 组装 + B31 小修批次）。链的 4 环：

| stage | 标题 | 会话 | 结果 |
|---|---|---|---|
| 1 | fix-nav-placeholder-regression | `mvs_fd5e90216a54464fb142d6d6c05bd5` | done：修 W4 换真页面导致的 5 处失效断言 |
| 2 | full-authoritative-gate | `mvs_d14a3762abee43abb3bee74d74d11af6` | done：全量门禁 PASS |
| 3 | ledger-and-agents-writeback | `mvs_545bf303007345a3ae10f86568f8d4b9` | done：`AGENTS.md` / `docs\b32-plan.md` / `docs\handoff-ledger-b9-w4.md` 补登 + 台账回写 |
| 4 | commit-brief-and-stop | `mvs_65d4969420af4008815a780e46132b3b` | 本环：产出提交简报 + 台账写 `blocked` + 释放链锁 |

stage 4 的职责（派工书 `docs\relay\next-relay-prompt.txt`，9,693 B）：**产出精确文件清单 + commit message 草案 + push 目标 + 停链**；**不提交、不推送**（commit/push 是人工验收点）。

---

## 1. 步骤 1 · 台账校验（通过）

`relay-ledger.ps1 -Action status` 读回（盘上原样）：

```text
LEDGER_STATE sha256=EF8919DCD70192995F3B18FC512E4E4BF11405E06FC070E1E99009C96EB74D83
            status=running current_stage=4 max_stages=4 stages=3 sessions=3 notes=7
LEDGER_CHAIN  current_stage=4 max_stages=4 cap_reached=true stages=1:done,2:done,3:done all_done=true open_stages=0
```

| 判据 | 要求 | 实测 | 结论 |
|---|---|---|---|
| `status` | `running` | `running` | ✅ |
| `current_stage` | `= 4` | `4` | ✅ |
| `current_stage ≤ max_stages` | 4 ≤ 4 | 4 ≤ 4 | ✅ |
| 链锁属主 | 本环会话 | `LOCK_STATE state=LIVE holder=mvs_65d4969420af4008815a780e46132b3b prev_holder=mvs_545bf303007345a3ae10f86568f8d4b9` | ✅ 已由 stage 3 过继给本环 |

> `cap_reached=true` 只是报告字段（`current_stage ≥ max_stages`），不是阻断条件；本环是第 4 环、也是最后一环。

**阶段 3 产物指纹复核（本环独立回读盘上，非转述）**

| 文件 | 期望 sha16 / 字节 | 实测 sha16 / 字节 | 结论 |
|---|---|---|---|
| `AGENTS.md` | `A08E56E964D6B8FA` / 465216 | `A08E56E964D6B8FA` / 465216 | ✅ |
| `docs\b32-plan.md` | `5F040024669643D5` / 11628 | `5F040024669643D5` / 11628 | ✅ |
| `docs\handoff-ledger-b9-w4.md` | `B7D98348376A254A` / 415985 | `B7D98348376A254A` / 415985 | ✅ |

> 指纹与 stage 3 自述（`docs\relay\b32-stage-3-report.md` §6）逐位相同 ⇒ stage 3 的写盘确实落盘，其台账回写也确已落盘（`stages[3].status=done`、`finished_at=2026-11-29T19:38:18`）。

---

## 2. 步骤 2 · 只读 git 采集（全部 read-only）

命令（`git -C F:\soft\00selfmade\practilog ...`）：

| 命令 | 用途 | 结果 |
|---|---|---|
| `git status --porcelain --untracked-files=all` | 精确文件清单 | **86 行**（见 §5 附录） |
| `git log --oneline -5` | 基线 HEAD | `3f3ae2d chore(release): v1.0.1` ← HEAD；前序 `6532095`(B30) / `24fb932` / `ddd120b` / `a574ec4` |
| `git remote -v` | 真实远程 | `origin  https://github.com/kizemo/actlog.git (fetch/push)` |
| `git branch --show-current` | 真实分支 | `main` |
| `git diff --stat` | 改动规模 | 25 个已跟踪文件，**+10722 / −6368** |

**⇒ push 目标（真实值，不是推测）**：`git push origin main`（远程 `origin` = `https://github.com/kizemo/actlog.git`，分支 `main`）。

清单切分为三组：A 组 39 条 = B31+B32 批次载荷；B 组 45 条 = 接力装置产物；C 组 2 条 = 与本批无关的既有工作区改动（`preview.png` 删除、`docs\incident-20261125-phantom-rollback.md`）。详见简报 §2 与 §5 附录。

---

## 3. 步骤 3 · 落盘产物

| 文件 | 作用 | 字节 |
|---|---|---|
| `docs\relay\b32-stage-4-commit-brief.md` | 面向用户的提交简报（命令 / 三组清单 / commit message / 验证方法 / 坑） | 12,238 |
| `docs\relay\b32-stage-4-inventory.md` | 本文：过程台账、证据、指纹 | 本文件 |
| `reports\b32-stage-4\commit-message-A.txt` | A 组 commit message 模板（逐字，避免 shell 引号地狱） | 1,862 |
| `reports\b32-stage-4\commit-message-B.txt` | B 组（可选）commit message 模板 | 583 |

> `reports\` 整目录被 `.gitignore` 第 46 行忽略 ⇒ 这两个模板**不会**污染 `git status` 的批次清单；`git commit -F reports\b32-stage-4\commit-message-A.txt` 仍能正常读取。

---

## 4. 步骤 4 · 台账回写（本环写 `docs\relay.json` 的**唯一**途径 = `relay-ledger.ps1`）

顺序：先 `-DryRun` 验证，再正式提交，每次提交后回读新 sha256。

| 笔 | 补丁键 | 内容 |
|---|---|---|
| 4a | `append_stage` | `id=4`、`title=commit-brief-and-stop`、`session_id=mvs_65d4969420af4008815a780e46132b3b`（**必须先于** `stage_done=4`，否则门禁报 `stage_not_found`） |
| 4b | `stage_done` + `stage_fields` + `notes_append` + `ledger_docs_append` + `bump_current_stage` + `set_status=blocked` + `blocked_on_append` | 收口：`current_stage` 4→5、`status=blocked`、`blocked_on=[git commit and push require user authorization in the initiating session]` |

回写记录见 §6（提交后回填）。

---

## 5. 附录 · `git status --porcelain --untracked-files=all` 全量 86 行（采集时点 19:40）

```text
 M AGENTS.md
 M apps/desktop/lib/src/app.dart
 M apps/desktop/lib/src/l10n/app_localizations.dart
 M apps/desktop/lib/src/l10n/l10n_keys.dart
 M apps/desktop/lib/src/l10n/parts/shell.dart
 M apps/desktop/test/b16_nav_learning_test.dart
 M apps/desktop/test/b17_nav_seven_test.dart
 M apps/desktop/test/l10n_base_test.dart
 M apps/desktop/test/l10n_harness.dart
 M apps/desktop/test/nav_shortcut_test.dart
 M apps/desktop/test/task61_l10n_shell_test.dart
 M docs/RELAY-ADAPTATION.md
 M docs/handoff-ledger-b9-w4.md
 M docs/relay.json
 M docs/relay/stage-1-inventory.md
 M docs/relay/stage-6-report.md
 M packages/core_data/lib/src/repositories.dart
 M packages/core_db/lib/core_db.dart
 M packages/core_db/lib/src/connection.dart
 M packages/core_db/lib/src/connection.g.dart
 M packages/core_db/lib/src/migrations.dart
 M packages/core_db/lib/src/tables.dart
 M packages/core_db/test/migration_test.dart
 M packages/core_db/test/schema_consistency_test.dart
 D preview.png
?? apps/desktop/lib/src/data/learning_store.dart
?? apps/desktop/lib/src/l10n/parts/learning.dart
?? apps/desktop/lib/src/pages/learning_page.dart
?? apps/desktop/lib/src/widgets/learning/add_learning_plan_dialog.dart
?? apps/desktop/lib/src/widgets/learning/learning_button_style.dart
?? apps/desktop/lib/src/widgets/learning/learning_module_header.dart
?? apps/desktop/lib/src/widgets/learning/learning_plan_section.dart
?? apps/desktop/lib/src/widgets/learning/learning_resource_section.dart
?? apps/desktop/test/b19_learning_page_test.dart
?? apps/desktop/test/b19_learning_plan_dialog_test.dart
?? docs/RELAY-SOP.md
?? docs/b32-plan.md
?? docs/b81-dispatch-w1-retry.md
?? docs/b82-dispatch-w2.md
?? docs/b83-dispatch-w3.md
?? docs/incident-20261125-phantom-rollback.md
?? docs/plan-relay.md
?? docs/relay/.relay.lock
?? docs/relay/ACTIVATION-PROMPT.txt
?? docs/relay/adaptation-answers.json
?? docs/relay/adaptation-answers.template.json
?? docs/relay/adaptation-questions.json
?? docs/relay/adaptation-questions.md
?? docs/relay/auto-advance-design.md
?? docs/relay/b15-stage-5-report.md
?? docs/relay/b15-stage-6-report.md
?? docs/relay/b32-stage-1-patch-append.json
?? docs/relay/b32-stage-1-patch-done.json
?? docs/relay/b32-stage-1-patch-handoff.json
?? docs/relay/b32-stage-2-patch-append.json
?? docs/relay/b32-stage-2-patch-done.json
?? docs/relay/b32-stage-2-patch-handoff.json
?? docs/relay/b32-stage-3-patch-append.json
?? docs/relay/b32-stage-3-patch-done.json
?? docs/relay/b32-stage-3-report.md
?? docs/relay/gate-green-2026-11-25.md
?? docs/relay/install-dryrun.txt
?? docs/relay/install-report.md
?? docs/relay/next-relay-prompt.txt
?? docs/relay/relay-ledger-prev-batch-20261127.json
?? docs/relay/relay-ledger-prev-batch-20261129-b15.json
?? docs/relay/relay-ledger.ps1
?? docs/relay/relay-lock.ps1
?? docs/relay/relay-runtime.json
?? docs/relay/relay-spawn.ps1
?? docs/relay/stage-1-inventory.prev-chain-20261124.md
?? docs/relay/stage-1-inventory.prev-chain-b15-20261129.md
?? docs/relay/stage-2-blocked.md
?? docs/relay/stage-2-inventory.md
?? docs/relay/stage-3-inventory.md
?? docs/relay/stage-3-prompt.md
?? docs/relay/stage-4-prompt.md
?? docs/relay/stage-4-report.md
?? docs/relay/stage-5-prompt.md
?? docs/relay/stage-6-prompt.md
?? docs/relay/start-relay.ps1
?? docs/schema_v5.sql
?? packages/core_data/lib/src/learning.dart
?? packages/core_data/test/learning_repository_test.dart
?? packages/core_db/lib/src/learning_seed.dart
?? packages/core_db/test/learning_v4_migration_test.dart
```

> **收口后实际行数 = 89**（采集 86 + 本环新增 4 − 链锁释放时按设计移除的 `docs/relay/.relay.lock` 1 行）。
> **本环随后新增**（因此你执行 `git status` 时会多出这几行，属 B 组，不入 A 组提交）：
> `docs/relay/b32-stage-4-commit-brief.md`、`docs/relay/b32-stage-4-inventory.md`、
> `docs/relay/b32-stage-4-patch-append.json`、`docs/relay/b32-stage-4-patch-done.json`。
> （`reports/b32-stage-4/*.txt` 被 `.gitignore` 忽略，不出现。）

**分组计数**：A 组 39 + B 组 45 + C 组 2 = **86** ✓
（A 组 39 与门禁 `reports\task51-gate\summary.txt` 的 `STATUS_PATHS` 40 条逐条对齐，唯一差集 = `docs/incident-20261125-phantom-rollback.md`，归 C 组。）

---

## 6. 台账回写记录（提交后回填）

| 笔 | -DryRun | 正式提交 | 提交前 sha256 | 提交后 sha256 |
|---|---|---|---|---|
| 4a `append_stage id=4` | `LEDGER_DRYRUN verified=true`（stages 3→4 / sessions 3→3 / notes 7→7） | `LEDGER_COMMITED`（exit 0） | `EF8919DCD70192995F3B18FC512E4E4BF11405E06FC070E1E99009C96EB74D83` | `D8B25F2CEE4D72A46F64CFE8479BF3AE7774E16B9DB0742150C3EC234F552EEC` |
| 4b `stage_done=4` + `set_status=blocked` | `LEDGER_DRYRUN verified=true`（stages 4→4 / sessions 3→4 / notes 7→8，`LEDGER_SESSION_REGISTERED session=mvs_65d4969420af4008815a780e46132b3b stage=4 source=stage_field`） | `LEDGER_COMMITED`（exit 0，`current_stage=4->5`） | `D8B25F2CEE4D72A46F64CFE8479BF3AE7774E16B9DB0742150C3EC234F552EEC` | `B31D3C089851C28EB7A4DFF239812742D1CD8DA9F6B9451C2E5A375C90F21F09` |

最终台账状态（`relay-ledger.ps1 -Action status` 回读）：

```text
LEDGER_STATE sha256=B31D3C089851C28EB7A4DFF239812742D1CD8DA9F6B9451C2E5A375C90F21F09
            status=blocked current_stage=5 max_stages=4 stages=4 sessions=4 notes=8
LEDGER_CHAIN  current_stage=5 max_stages=4 cap_reached=true stages=1:done,2:done,3:done,4:done all_done=true open_stages=0
```

- `sessions[]` = 4 条（stage 4 会话由门禁 rule 5 自动登记）；`notes[]` = 8 条（本环追加 1 条 stage 4 记录）。
- `blocked_on` = `[null, "git commit and push require user authorization in the initiating session"]`：**首元素是 `null`**，这是 `relay-ledger.ps1` 在种子缺该数组时用 `@($null + $fresh)` 造数组留下的空位（与种子 `notes[0]=null` 同型），**不是**写入错误；真实阻塞原因在第 2 个元素。门禁只允许追加、不允许改写既有元素，故本环**未**去动它。

---

## 7. 步骤 5 · 链锁释放

`relay-lock.ps1 -Action release` → `LOCK_RELEASED holder=mvs_65d4969420af4008815a780e46132b3b`；
随后 `-Action status` → `LOCK_FREE path=…\docs\relay\.relay.lock`（无持有者）。

**未启动下一会话**（`status=blocked` ⇒ 按 `docs\AGENT-RELAY.md` §2 第 4 步停链，禁止 `session_create` / `start-relay.ps1`）。

---

## 8. 本环**刻意不做**的事

1. **零 git 写操作**：未 `commit`、未 `push`、未 `tag`、未 `stash`、未 `checkout`（人工验收点）。
2. **未跑 `start-relay.ps1`**，**未开新会话**。
3. 未触碰 `docs\relay\stage-4-prompt.md`、`stage-4-report.md`、`stage-4-implementation.md`、`stage-4-analyze.log`、`stage-4-full-suite.log`（旧链文件，须保持逐字节不变）。
4. 未触碰 `AGENTS.md`、`docs\b32-plan.md`、`docs\handoff-ledger-b9-w4.md`（stage 3 已定稿）。
5. 未修改任何 `apps\**` / `packages\**`（R1：控制器不改产品代码）。
6. **零文件删除**（R4）。`preview.png` 的删除是既有工作区状态，本环既未 `restore` 也未提交。
7. 未重新跑全量门禁（stage 2 已亲跑并落权威读数，本环只回读 `reports\task51-gate\summary.txt`）。

---

## 9. 三档结论

**已验证（本环亲跑 / 盘上回读）**

- 台账校验通过：`status=running` / `current_stage=4` / `max_stages=4` / stages 1–3 done / 链锁属主 = 本环会话。
- stage 3 三个交付文件的 sha16 与字节数**盘上回读**，与 stage 3 自述逐位相同。
- 权威门禁读数回读 `reports\task51-gate\summary.txt`：`GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `DESKTOP_TESTS=1245`=`DESKTOP_EXPECTED=1245` / `CORE_DATA_TESTS=230` / `CORE_DB_TESTS=111` / `CORE_DOMAIN_TESTS=91` / 四包 analyze 逐字 `VERBATIM` / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0` / `RUN_AT=2026-11-29 19:06:10` / `HEAD=3f3ae2d`。
- git 真实远程与分支：`origin` = `https://github.com/kizemo/actlog.git`，分支 `main`，HEAD `3f3ae2d`。
- 工作区精确清单 86 行，分组计数自洽（39+45+2=86）。
- 台账两笔写入实测通过（每笔先 `-DryRun` 再正式提交，`LEDGER_CAS_OK` / `LEDGER_RULES_OK` / `LEDGER_COMMITED`，退出码 0），终态 `status=blocked` / `current_stage=5` / stages 1–4 全 done / sessions=4 / notes=8 / sha256=`B31D3C08…1F09`；链锁 `LOCK_RELEASED` → `LOCK_FREE`；旧链 5 个 legacy 文件 mtime 仍为 11-24 / 11-27（未触碰）。
- 本环 6 份交付物落盘并回读指纹：简报 `A7F3C2CEF73BEDCB` / 12238 B、本文 `6FC5FB5B54612660`（§6 回填后已变，以盘上为准）、两个 patch JSON 纯 ASCII（313 B / 5505 B）、两个 commit message 模板纯 ASCII（1862 B / 583 B）。

**推断（由实测值推出，未单独实测）**

- 用户按简报 §1 执行后，A 组会以**一次提交**落在 `main` 上——依赖用户按清单逐条 `git add`，未预演（预演需要 git 写操作，本环禁止）。
- B32 的界面观感符合用户规格——只有 widget 契约与几何断言，**模型不可读图**，不据此判 PASS。

**未验证 / 仍挂账（不假装闭合）**

- B32 **未打包、未装机、未肉眼验收**；`release\` 顶层唯一可分发包仍是 B30 的 `actlog-Setup-1.0.1.exe`（22,913,052 B / sha16 `F846077360581B70`）。
- **B31/B32 的 commit / push 未做**（人工验收点，等用户当轮授权）。
- `docs\b32-plan.md` §5 最后一行的 `- [ ]` 仍未勾（等长替换、控制器独占打勾；授权后再打）。
- `docs\b32-plan.md` §5 文案仍写「W1 core_db **v4**」，实际口径是 schema **v5**（§11.45 已裁决；§5 等长替换 + §6 禁触 ⇒ 只登记差异，不改文案）。
- `preview.png` 的工作区删除状态**原样保留**，归属未定。

---

## 10. 本轮工具坑（写给后续环）

1. **本机 `bash` 工具实际执行的是 PowerShell**（`pwsh`，`C:\Users\Duanyi\AppData\Local\Microsoft\WindowsApps\...\pwsh.exe`）：`$(command -v pwsh)` 会被当成命令调用而返回空 ⇒ `"$PW" -NoProfile ...` 报「表达式或语句中存在意外的标记 -NoProfile」。**直接写 PowerShell 语法**（`;` 分隔、`Get-FileHash`/`Get-Item`/`Measure-Object`），别按 bash 写。
2. `relay-ledger.ps1 -Action status` 打印的 `path=` 字段来自脚本内的 `$LedgerPath` 变量名，**以 `sha256=` 与 `LEDGER_CHAIN` 行为准**；sha256 是正确的 `-ExpectSha256` 取值。
3. 门禁的 `DESKTOP_BASELINE=596` / `DESKTOP_DELTA=649` 是脚本内建历史常量；**本批真实增量口径 = 1236 → 1245（+9）**。
4. `git diff --stat` 对 `docs\handoff-ledger-b9-w4.md`、`docs\relay.json` 打 `CRLF will be replaced by LF` 警告 = **仓库 `.gitattributes` 的换行政策**（`*.md` / `*.json` → `text eol=lf`，`git check-attr` 实测 `text: set` / `eol: lf`）；**本机 `core.autocrlf` 实测为 `false`**，别归因到 autocrlf。提交后索引存 LF、工作区字节不变，**不是**损坏。
5. `reports\` 与 `release\` 都被 `.gitignore` 忽略（第 46 / 40 行）⇒ 想让证据入库必须 `git add -f`，否则 `git status` 永远看不见。

---

## 11. 本环交接

链已停在 stage 4、台账 `blocked`。**下一步由人触发**：授权后在发起会话里说「按 `docs\relay\b32-stage-4-commit-brief.md` 执行 commit + push」即可；控制器届时只补 §5 最后一行的复选框（等长替换）与一条补提交。
