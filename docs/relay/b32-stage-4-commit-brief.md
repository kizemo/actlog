# B31/B32 提交简报（接力链 stage 4 · commit-brief-and-stop）

> 面向**人工验收点**：链上零 git 写操作，`commit` / `push` 由你授权后自己执行。
> 产出环：`mvs_65d4969420af4008815a780e46132b3b`（stage 4），台账 `docs\relay.json`，仓库 `F:\soft\00selfmade\practilog`。
> 采集时点：2026-11-29 19:40（`git status --porcelain --untracked-files=all` = 86 行）。

---

## 0. 一句话结论

B31+B32 批次**已全量门禁通过**，代码与权威文档全部落盘，**只差你授权后的 commit + push**。

**诚实边界（请与结论一起读）**：B32 **未打包、未装机、未被人工肉眼验收**；`release\` 顶层唯一可分发包仍是 B30 的 `actlog-Setup-1.0.1.exe`（22,913,052 B / sha16 `F846077360581B70`）。本简报**不**主张 B32 已可发布。

---

## 1. 你要跑的命令（在仓库根 `F:\soft\00selfmade\practilog` 下执行）

```powershell
# 1) 精确暂存 A 组（批次载荷，39 个路径）
git add -- AGENTS.md
git add -- apps/desktop/lib/src/app.dart apps/desktop/lib/src/data/learning_store.dart
git add -- apps/desktop/lib/src/l10n/app_localizations.dart apps/desktop/lib/src/l10n/l10n_keys.dart apps/desktop/lib/src/l10n/parts/learning.dart apps/desktop/lib/src/l10n/parts/shell.dart
git add -- apps/desktop/lib/src/pages/learning_page.dart
git add -- apps/desktop/lib/src/widgets/learning
git add -- apps/desktop/test/b16_nav_learning_test.dart apps/desktop/test/b17_nav_seven_test.dart apps/desktop/test/b19_learning_page_test.dart apps/desktop/test/b19_learning_plan_dialog_test.dart apps/desktop/test/l10n_base_test.dart apps/desktop/test/l10n_harness.dart apps/desktop/test/nav_shortcut_test.dart apps/desktop/test/task61_l10n_shell_test.dart
git add -- packages/core_data/lib/src/learning.dart packages/core_data/lib/src/repositories.dart packages/core_data/test/learning_repository_test.dart
git add -- packages/core_db/lib/core_db.dart packages/core_db/lib/src/connection.dart packages/core_db/lib/src/connection.g.dart packages/core_db/lib/src/learning_seed.dart packages/core_db/lib/src/migrations.dart packages/core_db/lib/src/tables.dart packages/core_db/test/learning_v4_migration_test.dart packages/core_db/test/migration_test.dart packages/core_db/test/schema_consistency_test.dart
git add -- docs/b32-plan.md docs/b81-dispatch-w1-retry.md docs/b82-dispatch-w2.md docs/b83-dispatch-w3.md docs/handoff-ledger-b9-w4.md docs/schema_v5.sql

# 2) 提交（消息逐字取自盘上文件，不要手敲）
git commit -F reports\b32-stage-4\commit-message-A.txt

# 3) 推送（远程 origin = https://github.com/kizemo/actlog.git ，分支 main）
git push origin main

# 4) 复核
git status --porcelain --untracked-files=all
git log --oneline -3
```

> **不要用 `git add -A` / `git add .`**：那会把 B 组（接力装置产物 45 条）和 C 组（`preview.png` 删除、`docs\incident-20261125-phantom-rollback.md`）一并卷入。

---

## 2. 文件清单（三组，逐条可核）

### A 组 = B31+B32 批次载荷（39 条，本次提交对象）

| 区域 | 路径 | 状态 | 来源 |
|---|---|---|---|
| 文档 | `AGENTS.md` | M | stage 3 台账/基线补登（§2 R2 阶梯、core 行、§7 快照） |
| 文档 | `docs/b32-plan.md` | ?? | B32 派工契约（§5 复选框 6 勾 1 留） |
| 文档 | `docs/b81-dispatch-w1-retry.md` | ?? | B32 W1 派工单 |
| 文档 | `docs/b82-dispatch-w2.md` | ?? | B32 W2 派工单 |
| 文档 | `docs/b83-dispatch-w3.md` | ?? | B32 W3 派工单 |
| 文档 | `docs/handoff-ledger-b9-w4.md` | M | stage 3 追加 §11.46 |
| 文档 | `docs/schema_v5.sql` | ?? | W1 DDL 真源 |
| desktop lib（13） | `apps/desktop/lib/src/app.dart` | M | W4 接线（Ctrl+6 → learning） |
| | `apps/desktop/lib/src/data/learning_store.dart` | ?? | W4 learning_store |
| | `apps/desktop/lib/src/l10n/app_localizations.dart` | M | W3 |
| | `apps/desktop/lib/src/l10n/l10n_keys.dart` | M | W3（41 新键登记） |
| | `apps/desktop/lib/src/l10n/parts/learning.dart` | ?? | W3 |
| | `apps/desktop/lib/src/l10n/parts/shell.dart` | M | B31（`Learning Management` → `Learning`） |
| | `apps/desktop/lib/src/pages/learning_page.dart` | ?? | W4 真页面（key `learning-page-root`） |
| | `apps/desktop/lib/src/widgets/learning/add_learning_plan_dialog.dart` | ?? | W4 |
| | `apps/desktop/lib/src/widgets/learning/learning_button_style.dart` | ?? | W4 |
| | `apps/desktop/lib/src/widgets/learning/learning_module_header.dart` | ?? | W4 |
| | `apps/desktop/lib/src/widgets/learning/learning_plan_section.dart` | ?? | W4（上部「学习计划」） |
| | `apps/desktop/lib/src/widgets/learning/learning_resource_section.dart` | ?? | W4（下部「学习资源」） |
| desktop test（7） | `apps/desktop/test/b16_nav_learning_test.dart` | M | B31/B32 |
| | `apps/desktop/test/b17_nav_seven_test.dart` | M | B31 + stage 1 回归修复 |
| | `apps/desktop/test/b19_learning_page_test.dart` | ?? | W4 |
| | `apps/desktop/test/b19_learning_plan_dialog_test.dart` | ?? | W4 |
| | `apps/desktop/test/l10n_base_test.dart` | M | W3 |
| | `apps/desktop/test/l10n_harness.dart` | M | W3（41 键登记） |
| | `apps/desktop/test/nav_shortcut_test.dart` | M | stage 1 回归修复 |
| | `apps/desktop/test/task61_l10n_shell_test.dart` | M | B31 |
| core_data（3） | `packages/core_data/lib/src/learning.dart` | ?? | W2 |
| | `packages/core_data/lib/src/repositories.dart` | M | W2 聚合 |
| | `packages/core_data/test/learning_repository_test.dart` | ?? | W2 |
| core_db（9） | `packages/core_db/lib/core_db.dart` | M | W1 export |
| | `packages/core_db/lib/src/connection.dart` | M | W1 |
| | `packages/core_db/lib/src/connection.g.dart` | M | W1 生成物 |
| | `packages/core_db/lib/src/learning_seed.dart` | ?? | W1 种子（50 Day 分节） |
| | `packages/core_db/lib/src/migrations.dart` | M | W1（v4→v5） |
| | `packages/core_db/lib/src/tables.dart` | M | W1（18→23 表） |
| | `packages/core_db/test/learning_v4_migration_test.dart` | ?? | W1 v5 测试 |
| | `packages/core_db/test/migration_test.dart` | M | W1 |
| | `packages/core_db/test/schema_consistency_test.dart` | M | W1 |

（A 组 39 条与门禁 `reports\task51-gate\summary.txt` 的 `STATUS_PATHS` 40 条**逐条对齐**，唯一差集 = `docs/incident-20261125-phantom-rollback.md`，它属 C 组。）

### B 组 = 接力装置产物（采集时点 45 条，**本次不要提交**；链锁释放后 `.relay.lock` 已被移除，当前工作区为 44 条）

| 路径 | 状态 | 说明 |
|---|---|---|
| `docs/relay.json` | M | 链台账本体（stage 4 收口后 status=blocked） |
| `docs/RELAY-ADAPTATION.md` | M | 项目裁决 |
| `docs/RELAY-SOP.md` | ?? | 作业规程 |
| `docs/plan-relay.md` | ?? | 链设计 |
| `docs/relay/stage-1-inventory.md` | M | **旧链**产物 |
| `docs/relay/stage-6-report.md` | M | **旧链**产物 |
| `docs/relay/` 下 39 个未跟踪文件 | ?? | `relay-ledger.ps1`、`relay-lock.ps1`、`relay-spawn.ps1`、`start-relay.ps1`、各 stage 清单/提示/patch、上一批台账快照、安装与门禁记录等（采集时点在列的 `.relay.lock` 已由本环的链锁释放动作按设计移除，起链时会重建） |

这组是**工具链与链过程产物**，不是 B32 批次载荷。若你确实想把装置入库，单独走一次提交：

```powershell
git add -- docs/relay.json docs/RELAY-ADAPTATION.md docs/RELAY-SOP.md docs/plan-relay.md docs/relay
git commit -F reports\b32-stage-4\commit-message-B.txt
```

（`docs/AGENT-RELAY.md` 已在库中且本次未改动，不在清单内。）

### C 组 = 与 B32 无关的既有工作区改动（2 条，**不要动**）

| 路径 | 状态 | 说明 |
|---|---|---|
| `preview.png` | ` D` | 工作区里**本来就**处于删除状态（门禁也把它列入 `GATE_EXCLUDED`）。**不要 restore，也不要随本次提交带出去。** |
| `docs/incident-20261125-phantom-rollback.md` | ?? | 2026-11-25 的旧事故文档，不属 B31/B32；是否入库由你定。 |

---

## 3. commit message（逐字草案，磁盘同版：`reports\b32-stage-4\commit-message-A.txt`）

```text
feat(learning): B31+B32 learning management page closeout

B31 small-fix batch:
- l10n shell: "Learning Management" -> "Learning" (en only; zh text and nav bar width untouched)
- narrow week-table wrapping margin re-verified, no hard change

B32 learning management page:
- W1 core_db schema v5 (18 -> 23 tables): learning_category / learning_material /
  learning_section / learning_plan / learning_session; no body column, no hard FK;
  schemaVersion 4 -> 5; idempotent category seed + first material seed (50 Day sections)
- W2 core_data learning layer: learning.dart + repositories aggregation
- W3 l10n: 41 new learning keys (zh/en)
- W4 UI: real LearningPage (key learning-page-root) replaces _LearningPlaceholder;
  learning plan module on top, learning resources module below with vertical category tabs
- nav regression fix: 5 assertion sites now assert the real LearningPage

Gate (reports/task51-gate/summary.txt, RUN_AT=2026-11-29 19:06:10):
GATE_VERDICT=PASS, GATE_FAILURES=0, DESKTOP_TESTS=1245, CORE_DATA_TESTS=230,
CORE_DB_TESTS=111, CORE_DOMAIN_TESTS=91, four analyze verdicts verbatim
"No issues found!", VIOLATIONS=0, OUT_OF_SET=0, PS1_ASCII_VIOLATIONS=0

Docs:
- AGENTS.md section 2 R2 ladder / core rows / section 7 snapshot updated to the
  measured baseline (+1245 desktop, +230 core_data, +111 core_db); the section 2
  R3 distribution truth rows stayed byte-identical (sha16 0C932429AC143FEE)
- docs/b32-plan.md section 5 checkboxes (6 ticked; the commit+push line stays unticked
  until the user authorizes commit and push)
- docs/handoff-ledger-b9-w4.md section 11.46
- docs/schema_v5.sql (W1 DDL)

Deliberately NOT included:
- B32 is NOT packaged, NOT installed and NOT visually accepted by a human;
  release/ still holds only the B30 actlog-Setup-1.0.1.exe
- relay-kit artifacts under docs/relay/ and reports/ (gitignored) stay out
```

---

## 4. 如何验证

**权威门禁复跑（最省事，一条命令给全判据）**

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File reports\task51-gate.ps1 -ExpectDesktopTests 1245 -ExcludePaths preview.png
```

期望逐字：`GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `DESKTOP_TESTS=1245` / `CORE_DATA_TESTS=230` / `CORE_DB_TESTS=111` / `CORE_DOMAIN_TESTS=91` / 四包 analyze 逐字 `No issues found!` / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0`。

**逐包 analyze + 测试（本批实测数）**

```powershell
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
& 'F:\soft\flutter\flutter\bin\flutter.bat' analyze          # 期望逐字 No issues found!
& 'F:\soft\flutter\flutter\bin\flutter.bat' test --reporter compact
```

本批**实测**计数（非估算）：desktop **1245**（B30 基线 1236 → +9）/ core_data **230** / core_db **111** / core_domain **91**。

> 跑全量前先把 `apps\desktop\build\test_cache\build` **改名挪走**（`Move-Item`，不删），否则 OS Error 183 挂死。镜像必须**进程内**设置。

---

## 5. 提交时的坑（已实测）

1. `reports\` 被 `.gitignore`（第 46 行）忽略 ⇒ 门禁证据/安装报告**不会**随 `git add` 进库；`release\` 同理（第 40 行）。想让证据入库需 `git add -f`，本简报**不主张**这么做。
2. `git diff` 会提示 `docs/handoff-ledger-b9-w4.md`、`docs/relay.json` 的 `CRLF will be replaced by LF` —— 真因是**仓库自带的 `.gitattributes`**（`*.md` / `*.json` → `text eol=lf`，`git check-attr` 实测 `text: set` / `eol: lf`），**不是** `core.autocrlf`（本机实测 `core.autocrlf=false`）。提交后索引里存 LF、工作区当前字节不变（该政策在下一次 checkout 才生效），`git status` 仍应干净 —— **预期现象，不是损坏**。
3. `docs\relay.json` 属 B 组，**不要**混进 A 组提交；它记录的是链状态，不是产品代码。
4. `docs\b32-plan.md` §5 最后一行 `- [ ] B31/B32 commit+push（须用户当轮授权）` 提交时仍会保持未勾选（等长替换、控制器独占打勾）。你完成 commit+push 后，由控制器打勾并单独提交即可。
5. A 组里 `packages\core_db\lib\src\connection.g.dart` 是 build_runner 生成物，随 W1 一起提交，不要手改。

---

## 6. 链的收口状态

台账 `docs\relay.json` 收口为 `status=blocked`、`current_stage=5`、`blocked_on=[git commit and push require user authorization in the initiating session]`，链锁已释放，**未开新会话**。授权后你在发起会话里说一句即可继续（例如把 §5 最后一行的复选框打勾并补一条提交）。
