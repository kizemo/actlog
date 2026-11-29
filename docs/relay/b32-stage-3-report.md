# B32 收口第 2 段报告 · ledger-and-agents-writeback（接力链 stage 3 / max_stages=4）

- 链台账：`F:\soft\00selfmade\practilog\docs\relay.json`（`status=running` / `current_stage=3` / `max_stages=4` / stages 1–2 done）
- 本环会话：`mvs_545bf303007345a3ae10f86568f8d4b9`（stage 3 的 `session_id`）
- 交付：`docs/relay/b32-stage-3-report.md`（本文）· `docs/relay/stage-3-inventory.md`（完整台账）
- 写集（仅此三处 + 证据/报告）：`AGENTS.md`、`docs/b32-plan.md`、`docs/handoff-ledger-b9-w4.md`

---

## 0. 背景与目标（完整内容，不依赖外部转述）

B32 = 「学习管理页」大改（W1 core_db v5 schema + W2 core_data 学习数据层 + W3 l10n 41 键 + W4 UI 组装 + B31 小修）。接力链 stage 1（`fix-nav-placeholder-regression`）修掉 W4 换真页面 `LearningPage` 造成的 2 个红用例；stage 2（`full-authoritative-gate`）由控制器亲跑全量门禁并转绿（`reports/task51-gate/summary.txt`，`RUN_AT=2026-11-29 19:06:10`）。

stage 3 的职责**只是台账与文档补登**，不碰产品代码、不做 git 写操作：

1. `AGENTS.md` §2 R2 基线阶梯末步补登 `1236(B30 +11) → 1245(B32 +9)`、当前基线 **+1236 → +1245**；
2. `AGENTS.md` §2 core 行订正 core_data **+204 → +230**、补上 core_db **+111**；
3. `AGENTS.md` §7 当前状态快照补登「批次 B32 收口」条目；
4. `docs/b32-plan.md` §5 按实勾选（**等长替换**，只勾真正达成者）；
5. `docs/handoff-ledger-b9-w4.md` 追加 **§11.46**；
6. 台账 `docs/relay.json` 两笔回写（先 `append_stage id=3`，再 `stage_done=3`），交棒 stage 4。

**硬约束**：§2 R3「分发禁令 · 真源更新」各行**逐字节禁动**；R4 零删除；R1 控制器不改 `apps\**` / `packages\**`；**零 git 写操作**（commit / push / tag / stash / checkout 全禁，属人工验收点）。

---

## 1. 执行方式（R1 合规）

- 控制器本环**未改任何** `apps\**` / `packages\**` 文件；产品代码自 stage 1–2 起保持不动。
- 写盘动作全部由 `reports/b32-stage-3\writeback-final.ps1`（AGENTS.md 部分）与 `reports\b32-stage-3\writeback-plan-ledger.ps1`（plan + 台账部分）两个**纯 ASCII** 脚本执行，中文文本从 UTF-8 片段文件 `reports\b32-stage-3\fragments.md` 读入后拼装（符合「`.ps1` 纯 ASCII、中文一律片段拼装」口径）。
- 两个脚本都内置**写前基线校验**（sha16 不符即中止，不写）、**写后校验**（不等即回滚原始字节并中止）、**R3 区块哈希前后比对**（不等即回滚并中止）。
- 三个新 `.ps1` 全部归一为 **CRLF + 无 BOM + 纯 ASCII**（`nonascii=0` / `barelf=0`），避免污染 `PS1_ASCII_VIOLATIONS` 判据。

---

## 2. `AGENTS.md` 改动（三处，逐条）

### 2.1 §2 R2 行（desktop 基线阶梯 + 当前基线）

| 位置 | 改前 | 改后 |
|---|---|---|
| 当前基线 | `当前基线 **+1236**` | `当前基线 **+1245**` |
| 过期提示 | `以 **+1236** 为准` | `以 **+1245** 为准` |
| 阶梯补登末步 | `… → 1225(B28 +8)）` | `… → 1225(B28 +8) → 1236(B30 +11) → 1245(B32 +9)）` |

`1236(B30 +11)` 这一步此前**只存在于 §2 R3 真源行**，R2 阶梯本身缺失，本次按派工要求把两段补齐。

### 2.2 §2 core 行

```text
| core_data 全量 `dart test` | **+230**（2026-11-29 实测；旧记 +204 已过期） |
| core_db 全量 `dart test`   | **+111**（2026-11-29 实测；旧记 +98 已过期） |
```

**裁决说明**：派工要求「core_db +98 → +111」，但 §2 R2 表**原本不存在 core_db 行**（`core_db` 的 `+98` 只出现在 §2 R3 真源行，而 R3 真源行禁动）。因此按**新增一行**处理，不去改 R3。新行的中文措辞由既有 core_data 行派生，与全表口径一致。

### 2.3 §7 当前状态快照

- §7 标题改指 B32：`## 7. 当前状态快照（批次 **B32 收口（学习管理页真页面 + core_db schema v5 + core_data 学习数据层 + l10n 41 键 + B31 小修；代码与门禁全闭合；未打包、未装机、界面观感待用户肉眼验收）**，…）`
- §7 末尾（B30 条目之后、§7.1 之前）新增 **批次 B32 收口** 条目，含实测读数与诚实边界。

---

## 3. R3 真源行未动的复核证据（硬判据）

| 检查 | 写前 | 写后 | 结论 |
|---|---|---|---|
| R3 区块 sha16（`### R3` → 下一 `### `） | `0C932429AC143FEE`（行 58..168） | `0C932429AC143FEE`（行 60..170，行号因插入 2 行位移） | **逐字节相等** |
| R3 区块内含 `2026-11-29` 的行集合 sha16 | 写前取样 | 写后取样 | **相等** |
| 最新真源行（`B30-release` / `2026-11-29 15:26:01`） | 命中 1 | 命中 1 | **内容未动** |
| `AGENTS.md` CRLF 计数 | 0（纯 LF） | 0（纯 LF） | 行尾未混 |

行号位移 `58..168 → 60..170` 来自本环在 §2 新增 core_db 行（+1）与 §7 新增条目（+1），属**内容不变、位置平移**。

---

## 4. `docs/b32-plan.md` §5 复选框裁决（勾 6 留 1）

```text
- [x] B31 小修收口
- [x] W1 core_db v4 收口
- [x] W3 l10n 收口
- [x] W2 core_data 收口
- [x] W4 UI 收口
- [x] 全量门禁 PASS + 台账/AGENTS 补登
- [ ] B31/B32 commit+push（须用户当轮授权）
```

- **不勾**最后一条：B31/B32 的 git commit / push **未获用户当轮授权**，属人工验收点，由 stage 4 出简报并正式请授权。
- **文案差异登记（不改）**：该行写的是「W1 core_db **v4** 收口」，实际版本口径是 schema **v5**（§11.45 已裁决）；受「等长替换、§6 禁触」约束**不改文案**，只登记差异。
- **等长验证**：`- [ ] ` → `- [x] ` 等长（各 6 字符），文件字节数 **11,628 → 11,628** 不变 ✓。

---

## 5. 门禁与分析复核证据

**权威门禁值（stage 2 控制器亲跑，非本环转述）**：`reports/task51-gate/summary.txt`（`RUN_AT=2026-11-29 19:06:10` / `HEAD=3f3ae2d` / `AHEAD=0` / `STATUS_LINES=80`）

- `GATE_VERDICT=PASS` / `GATE_FAILURES=0`
- `DESKTOP_TESTS=1245` = `DESKTOP_EXPECTED=1245`（B30 基线 1236 → 1245，本批真实 **+9**）
- `CORE_DATA_TESTS=230` / `CORE_DB_TESTS=111` / `CORE_DOMAIN_TESTS=91`
- 四包 analyze 逐字 `No issues found!` / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0`

**本环复核（analyze 仍逐字）**：`reports\b32-stage-3-verify.ps1` 逐包复跑 desktop / core_data / core_db / core_domain 的 analyze，日志 `reports\b32-stage-3\*.analyze.txt`，结论 **`ANALYZE_VERDICT=PASS count=4/4`**（四包 `VERBATIM=YES` / `EXIT=0`）。

> 口径提醒：门禁脚本内建常量 `DESKTOP_BASELINE=596` / `DESKTOP_DELTA=649` 是历史值，**本批真实增量口径 = 1236 → 1245（+9）**。

---

## 6. 台账回写与文件指纹

| 文件 | 写前 sha16 / 字节 | 写后 sha16 / 字节 | 行尾 |
|---|---|---|---|
| `AGENTS.md` | `9FB64ECD370080BB` / 462,263 | `A08E56E964D6B8FA` / 465,216 | 纯 LF（CRLF=0）、无 BOM |
| `docs/b32-plan.md` | `97C92DC76B3E0498` / 11,628 | `5F040024669643D5` / 11,628 | 纯 LF（CRLF=0） |
| `docs/handoff-ledger-b9-w4.md` | `3A13B9AD8571E1D2` / 409,103 | `B7D98348376A254A` / 415,985 | 纯 CRLF（2765 → 2785，裸 LF=0） |

台账 `docs/relay.json` 两笔 patch：先 `append_stage id=3`，再 `stage_done=3`（含 `notes_append` / `ledger_docs_append` / `bump_current_stage` / `next_session_id`）；每次**先 `-DryRun` 再正式提交**，提交后回读新 sha256。

---

## 7. 三档结论

**已验证（本环亲跑 / 盘上回读）**
- 四包 analyze 仍逐字 `No issues found!`（`ANALYZE_VERDICT=PASS count=4/4`）。
- `AGENTS.md` §2 R2 阶梯、core 行、§7 标题与新增条目落盘正确；R3 区块 sha16 前后**逐字节相等**。
- `docs/b32-plan.md` §5 = 6 勾 1 留，**字节数不变**。
- `docs/handoff-ledger-b9-w4.md` §11.46 已追加且**行尾仍纯 CRLF、裸 LF=0**。

**推断（由实测值推出，未单独实测）**
- B32 的 UI 观感符合预期（只有 widget 契约与几何断言，**模型不可读图**，不据此判 PASS）。
- 「学习管理页」在真实窗口下的排版与窄屏表现。

**未验证 / 仍挂账（不假装闭合）**
- B32 **未打包、未装机、未肉眼验收**；`release\` 顶层唯一可分发包仍是 B30 的 `actlog-Setup-1.0.1.exe`（22,913,052 B / sha16 `F846077360581B70` / 2026-11-29 15:25:48），**不是** B32 的包。
- B31/B32 的 **git commit / push 未做**（人工验收点，stage 4 请授权）。
- 本环**零 git 写操作**、**零文件删除**（R4）。

---

## 8. 本轮工具坑（写给后续环）

1. **PowerShell 变量名大小写不敏感**：`$a`（哈希）与 `$A`（AGENTS.md 路径）是**同一个变量**，预检循环把路径冲掉，报错形如 `Could not find file '…\<sha16>'`。写批处理脚本时，路径变量与临时变量务必用不同字母开头的名字（`$A` vs `$sha`）。
2. **`.ps1` 必须 CRLF**：`reports\b32-stage-3-verify.ps1` 初稿是纯 LF，被 `reports\task57-ps1-ascii-scan.ps1` 覆盖到（扫描面 = `reports\**\*.ps1` + `tools\**\*.ps1`），已归一为 CRLF（`crlf=27 / barelf=0`）。新脚本落盘后**必须回读 CRLF/裸 LF/非 ASCII 三个计数**。
3. **中文进 ASCII 脚本的唯一干净路径**：UTF-8 片段文件 + `===NAME===` 分段标记 + 脚本拼装；片段文件放 `reports\`（整目录 gitignore，不进 `STATUS_LINES`）。
4. **正则要按真实文本写**：阶梯末步是 `1225(B28 +8)`，`(B27 +5)` 与 `(B28 +8)` 之间还隔着 `→ 1225`，写成 `\(B27 \+5\)(.{1,4}?)\(B28 \+8\)` 匹配不到。
5. **等长替换的字节数就是判据**：`- [ ] ` / `- [x] ` 是 **6** 字符；按 5 字符截断会让文件**每行少 1 字节**，脚本内置的「字节数不变」守卫当场拦下并回滚。
6. **改大文件要按内容锚点定位行**：本环在 §2 插入 1 行，§2 之后所有行号 +1，R3 区块行号随之位移——**行号会漂，内容不能变**，所以比对必须按区块内容哈希，而不是行号。

---

## 9. 下一环（stage 4 = commit-brief-and-stop）

1. 产出 `git status --porcelain --untracked-files=all` 的**精确清单**，切成 (a) B31+B32 的产品代码 / 文档 / 报告 / `AGENTS.md` 与 (b) 台账上仍挂账的 relay 装置产物（`docs/relay/*`、`docs/b81-b83-dispatch-*` 等）。
2. 给出 commit message 草案与 push 目标，**零 git 写操作**（commit / push 由用户在当轮授权后才做）。
3. 台账 `set_status=blocked` + `blocked_on_append`「git commit and push require user authorization in the initiating session」。
4. `relay-lock.ps1 -Action release` 释放链锁，停链等用户当轮授权。
