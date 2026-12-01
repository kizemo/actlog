# Relay Stage 3 · B32 台账与 AGENTS 补登（ledger-and-agents-writeback）

- 链：`F:\soft\00selfmade\practilog\docs\relay.json`（`status=running` / `current_stage=3` / `max_stages=4` / stages 1–2 done）
- 本环会话：`mvs_545bf303007345a3ae10f86568f8d4b9`
- 报告：`docs/relay/b32-stage-3-report.md`
- 写集：`AGENTS.md`（§2 R2 + §2 core 行 + §7）、`docs/b32-plan.md`（§5 等长替换）、`docs/handoff-ledger-b9-w4.md`（追加 §11.46）

## 0. 背景与目标（**完整内容，不依赖外部转述**）

B32 = 「学习管理页」大改（W1 core_db v5 schema + W2 core_data 学习数据层 + W3 l10n 41 键 + W4 UI 组装 + B31 小修）。

- **stage 1**（`fix-nav-placeholder-regression`）：W4 把左导航第 06 项（学习管理，快捷键 `Ctrl+6`）的占位组件 `_LearningPlaceholder`（`ValueKey('learning-placeholder')`）换成真页面 `LearningPage`（`ValueKey('learning-page-root')`，`apps\desktop\lib\src\pages\learning_page.dart`），两处既有测试仍断言已死的 key ⇒ 修回归。
- **stage 2**（`full-authoritative-gate`）：控制器亲跑 `reports\task51-gate.ps1 -ExpectDesktopTests 1245 -ExcludePaths preview.png`，run#1 唯一红 `OUT_OF_SET=3`（白名单**名录遗漏**），只补名录不动判据，run#2 **PASS**。
- **stage 3（本环 = ledger-and-agents-writeback）**：把全量门禁的实测数字回写到权威文档（`AGENTS.md` §2 / §7、`docs\b32-plan.md` §5、`docs\handoff-ledger-b9-w4.md` §11.46），并把台账 `docs\relay.json` 回写两笔。

**本环明确不做**：不改 `apps\**` / `packages\**`（R1）、不删文件（R4）、不碰 §2 R3 分发真源行、**零 git 写操作**（commit / push / tag / stash / checkout 全禁，属人工验收点）。

## 1. 执行方式（R1 合规）

- 控制器未直接编辑三个目标文件；写盘由两个**纯 ASCII + CRLF** 脚本执行：
  - `reports\b32-stage-3\writeback-final.ps1`（AGENTS.md 部分；它同时是整链第一个写盘脚本）
  - `reports\b32-stage-3\writeback-plan-ledger.ps1`（plan §5 + 台账 §11.46）
- 中文文本来自 UTF-8 片段文件 `reports\b32-stage-3\fragments.md`（`===AGENTS_HEADING===` / `===AGENTS_ENTRY===` / `===LEDGER_SECTION===` 三段），脚本按标记切片拼装。
- 每个脚本内置三道闸：**写前 sha16 基线比对**（不符即中止不写）→ **写后内容校验**（不符即回滚原始字节并中止）→ **R3 区块哈希前后比对**（不等即回滚并中止）。

## 2. §2 R2 与 core 行改动（逐条）

| 项 | 改前 | 改后 |
|---|---|---|
| 当前基线 | `当前基线 **+1236**` | `当前基线 **+1245**` |
| 过期提示 | `以 **+1236** 为准` | `以 **+1245** 为准` |
| 阶梯补登末步 | `… → 1225(B28 +8)）` | `… → 1225(B28 +8) → 1236(B30 +11) → 1245(B32 +9)）` |
| core_data 行 | `**+204**（2026-11-20 实测；旧记 +175 已过期）` | `**+230**（2026-11-29 实测；旧记 +204 已过期）` |
| core_db 行 | **（不存在）** | `**+111**（2026-11-29 实测；旧记 +98 已过期）` |

**裁决 1（新增 vs 订正）**：派工写「core_db +98 → +111」，但 §2 R2 表**原本没有 core_db 行**，而 `+98` 只存在于 §2 R3 真源行（禁动）。故按**新增一行**落地，不改 R3。

**裁决 2（阶梯补两段）**：`1236(B30 +11)` 这一步此前只在 R3 真源行里、R2 阶梯本身缺失，按派工要求把 `1236(B30 +11)` 与 `1245(B32 +9)` **两段一起**补齐。

## 3. §7 当前状态快照

- §7 标题改指 B32（保留「最新读数见本节末『批次 B32 收口』条与 §7.1」的指路结构）。
- §7 末尾（B30 条目之后、§7.1 之前）新增 **批次 B32 收口** 条目：W4 真页面、schema v5、core_data 230、l10n 41 键、B31 小修、门禁读数、本环补登范围、以及**未打包/未装机/未肉眼验收 + B31/B32 未 commit/push** 的诚实边界。

## 4. §5 复选框裁决（勾 6 留 1）

勾：B31 小修 / W1 core_db / W3 l10n / W2 core_data / W4 UI / 全量门禁 PASS + 台账 AGENTS 补登。
不勾：**B31/B32 commit+push（须用户当轮授权）**——本轮未获授权，属人工验收点，由 stage 4 请授权。
差异登记：§5 文案写「W1 core_db **v4** 收口」，实际口径是 schema **v5**（§11.45 已裁决）；受等长替换与 §6 禁触约束**不改文案**。
等长验证：文件字节数 **11,628 → 11,628** 不变。

## 5. R3 真源行复核（硬判据，写前写后各取一次）

| 检查 | 写前 | 写后 |
|---|---|---|
| R3 区块 sha16（`### R3` → 下一 `### `） | `0C932429AC143FEE`（行 58..168） | `0C932429AC143FEE`（行 60..170） |
| R3 内含 `2026-11-29` 行集合 sha16 | 写前取样 | 写后取样（相等） |
| 最新真源行 `B30-release` / `2026-11-29 15:26:01` | 命中 | 命中（内容未动） |
| `AGENTS.md` CRLF | 0 | 0 |

行号位移仅由本环插入的 2 行（§2 core_db 行、§7 条目）造成，**内容逐字节未变**。

## 6. 门禁与分析复核证据

- 权威门禁（stage 2 亲跑）：`reports\task51-gate\summary.txt`（`RUN_AT=2026-11-29 19:06:10` / `HEAD=3f3ae2d` / `AHEAD=0` / `STATUS_LINES=80`）：`GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `DESKTOP_TESTS=1245` = `DESKTOP_EXPECTED=1245` / `CORE_DATA_TESTS=230` / `CORE_DB_TESTS=111` / `CORE_DOMAIN_TESTS=91` / 四包 analyze 逐字 / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0`。
- 本环复核：`reports\b32-stage-3-verify.ps1` → `ANALYZE_VERDICT=PASS count=4/4`（desktop / core_data / core_db / core_domain 均 `VERBATIM=YES`、`EXIT=0`），日志 `reports\b32-stage-3\*.analyze.txt`。
- 口径提醒：`DESKTOP_BASELINE=596` / `DESKTOP_DELTA=649` 是脚本内建历史常量，本批真实增量 = 1236 → 1245（**+9**）。

## 7. 文件指纹（写前 / 写后）

| 文件 | 写前 | 写后 | 行尾 |
|---|---|---|---|
| `AGENTS.md` | `9FB64ECD370080BB` / 462,263 B | `A08E56E964D6B8FA` / 465,216 B | 纯 LF，0 CRLF，无 BOM |
| `docs/b32-plan.md` | `97C92DC76B3E0498` / 11,628 B | `5F040024669643D5` / 11,628 B | 纯 LF，0 CRLF |
| `docs/handoff-ledger-b9-w4.md` | `3A13B9AD8571E1D2` / 409,103 B | `B7D98348376A254A` / 415,985 B | 纯 CRLF（2765 → 2785），裸 LF=0 |

## 8. 三档结论

**已验证**
- 四包 analyze 仍逐字（`ANALYZE_VERDICT=PASS count=4/4`）。
- `AGENTS.md` 三处改动落盘正确；R3 区块 sha16 前后相等；真源行未动。
- `docs/b32-plan.md` §5 = 6 勾 1 留，字节数不变。
- `docs\handoff-ledger-b9-w4.md` §11.46 已追加、行尾仍纯 CRLF。

**推断**
- B32 的界面观感符合预期（只有 widget 契约与几何断言，模型不可读图，不据此判 PASS）。

**未验证 / 挂账**
- B32 未打包、未装机、未肉眼验收；`release\` 唯一可分发包仍是 B30 的 `actlog-Setup-1.0.1.exe`（22,913,052 B / sha16 `F846077360581B70` / 2026-11-29 15:25:48）。
- B31/B32 的 git commit / push 未做（人工验收点，stage 4 请授权）。
- 本环零 git 写操作、零删除。

## 9. 本轮工具坑（写给后续环）

1. PowerShell 变量**大小写不敏感**：`$a` 与 `$A` 是同一个变量，预检循环会把路径变量冲掉，报错形如 `Could not find file '…\<sha16>'`。
2. 新 `.ps1` 落盘后必须回读 **CRLF / 裸 LF / 非 ASCII** 三个计数：扫描面是 `reports\**\*.ps1` + `tools\**\*.ps1`，纯 LF 会被判红。
3. 中文进 ASCII 脚本：UTF-8 片段文件 + `===NAME===` 标记拼装（片段放 `reports\`，整目录 gitignore，不进 `STATUS_LINES`）。
4. 正则按真实文本写：阶梯末步是 `1225(B28 +8)`，`(B27 +5)` 与 `(B28 +8)` 之间还隔着 `→ 1225`。
5. 等长替换用**字节数**当判据：`- [ ] ` / `- [x] ` 是 6 字符，按 5 截断会让每行少 1 字节（脚本守卫当场拦下并回滚）。
6. 改大文件按**内容锚点**定位行；行号会漂、内容不能变，比对用区块内容哈希。
7. 脚本写盘后必须**回读盘上产物**再断言，不采信生成装置自己的说法（本环即因此发现并修正了 core_data 行「旧记」数字）。

## 10. 台账写回记录（本环）

- `docs\relay.json`：先 `append_stage id=3`（`title=ledger-and-agents-writeback`，`session_id=mvs_545bf303007345a3ae10f86568f8d4b9`），再 `stage_done=3` + `notes_append` + `ledger_docs_append` + `bump_current_stage` + `next_session_id`。
- 每次提交前 `-DryRun`、提交后回读新 sha256。
- patch 文件：`docs\relay\b32-stage-3-patch-append.json` / `docs\relay\b32-stage-3-patch-done.json`。

## 11. 下一环（stage 4 = commit-brief-and-stop）

1. `git status --porcelain --untracked-files=all` 精确清单 → 切成 (a) B31+B32 产品代码/文档/报告/`AGENTS.md` 与 (b) 台账仍挂账的 relay 装置产物。
2. commit message 草案 + push 目标；**零 git 写操作**。
3. 台账 `set_status=blocked` + `blocked_on_append`「git commit and push require user authorization in the initiating session」。
4. `relay-lock.ps1 -Action release` 释放链锁，停链等用户当轮授权。
