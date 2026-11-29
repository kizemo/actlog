# B15 接力链 stage 6 / 6 收口报告（`agents-writeback`）

> 本环 = 无人值守接力链 **第 6 环（末环）**，标题 `agents-writeback`。
> 会话 `mvs_f712185d1fd2431c8cb2c10868e2dde9` · 模型 `minimax/MiniMax-M3` · 工作区 `F:\soft\00selfmade\practilog`。
> 派工书：`docs\relay\stage-6-prompt.md`（5,382 B / sha16 `1A84E412346D2849`）· 上游授权：台账 `docs\handoff-ledger-b9-w4.md` §11.23。

---

## 0. 一句话结论

本环把 `AGENTS.md` 的**授权段**（§2 R2 基线阶梯行末位、§7 当前状态快照、§8 本链口径条）按门禁产物逐字回写完毕，**未做任何 git 写操作**（`HEAD` 全程 `1b42e7c`），落盘指纹 **370,772 B / 655 行 / sha16 `C29E7A4CB653652E`**；但链上仍有 **3 项必须由人拍板**（git commit/push、C1 观感肉眼验收、门禁白名单补录），故按 §B.10 写 `status="blocked"` + note，**停链、不起新会话**，并释放接力锁。

---

## 1. 本环身份与授权边界

| 项 | 内容 |
|---|---|
| 阶段 | `stages[5]`（id=6，title=`agents-writeback`） |
| 起环校验 | `docs\relay.json` 回读：`status=running`、`current_stage=6`、`max_stages=6`、`stages[5].status=pending`；`HEAD=1b42e7c` |
| 唯一写集 | ① `AGENTS.md`（**仅授权段**）② `docs\relay\b15-stage-6-report.md`（新建）③ `docs\relay.json`（终态回写） |
| 明令只读 | `docs\relay\stage-6-report.md`（上一批链遗留 tracked 文件，31,197 B，**未覆盖**） |
| 明令不碰 | `apps\**`、`packages\**`、`release\**`、`reports\task51-gate.ps1`；`AGENTS.md` 的 §2 R1/R3/R4–R8 正文、§3 装置地图、§5 坑表、§7.1 设计标准正文、RELAY-PORT 托管块 |
| git | commit / push / tag / stash / checkout **一律未碰**（人工验收点） |

---

## 2. `AGENTS.md` 指纹对照（改前 / 改后）

| 口径 | 改前（stage 1 回读值） | 改后（本环落盘后独立回读） |
|---|---|---|
| 字节数 | **367,562 B** | **370,772 B** |
| 行数 | **652** | **655**（净增 3 行：§7.1 标题 + 空行 2 行、§8 口径条 1 行） |
| sha16 | `3905CD3D26E28B9A` | `C29E7A4CB653652E` |
| BOM | False | False |
| 行尾 | LF（CRLF=0） | LF（CRLF=0） |
| RELAY-PORT `<!-- BEGIN RELAY-PORT -->` | 1 | **1** |
| RELAY-PORT `<!-- END RELAY-PORT -->` | 1 | **1** |

改前值与门禁产物 `reports\task51-gate\summary.txt` 的 `FP_AGENTS_MD=AGENTS.md|367562|3905CD3D26E28B9A` **逐字相同** ⇒ 本环开工前文件**无漂移**，未覆盖他人改动。

回读装置（字节级，ASCII 化）：

```powershell
$p='F:\soft\00selfmade\practilog\AGENTS.md'
$b=[System.IO.File]::ReadAllBytes($p)
$enc=New-Object System.Text.UTF8Encoding($false)
$s=$enc.GetString($b)
'BYTES='+$b.Length
'LF='+([regex]::Matches($s,"`n")).Count
'CRLF='+([regex]::Matches($s,"`r`n")).Count
'BOM='+($b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF)
$h=[System.Security.Cryptography.SHA256]::Create().ComputeHash($b)
'SHA16='+(($h[0..7] | ForEach-Object { $_.ToString('X2') }) -join '')
'BEGIN='+([regex]::Matches($s,'<!-- BEGIN RELAY-PORT -->')).Count
'END='+([regex]::Matches($s,'<!-- END RELAY-PORT -->')).Count
```

---

## 3. 改动的授权段清单（逐条 + 落点行号）

行号为**改后盘上回读**（1 基）。

### 3.1 §2 R2 门禁判据 · desktop 全量测试基线阶梯行（**L49**）

| 位置 | 改前 | 改后 |
|---|---|---|
| 阶梯末位 | `**1039(B14 收口 +3)**` | `**1039(B14 收口 +3)** → **1041(B15 链 stage 4 收口 +2)**` |
| 同行「当前基线」 | `当前基线 **+882**` | `当前基线 **+1041**` |
| 同行「以…为准」 | `以 **+1039** 为准` | `以 **+1041** 为准` |

- 阶梯末位 **1041** = stage 5 门禁**同一轮实测数**（`DESKTOP_TESTS=1041`），`+2` = stage 4 相对 B14 基线 1039 新增的两条余量断言（T3/T6）。
- **`1039` 一档保留是本环的一次主动修正**：上轮曾把 `1039(B14 收口 +3)` 整档替换成 `1041(...)`，导致阶梯变成 `1036 → 1041(+2)`（算术不成立，1036+2=1038≠1041）。本环把 1039 一档补回，使阶梯连续可加；1039 是盘上已验证值（§7 的 B14 条 `DESKTOP_TESTS=1039` 与 B14 门禁产物），非新造数。
- **同行一致性两处附带改动须人工复核**：`当前基线` 与 `以…为准` 若不改，会与同一行末位 1041 自相矛盾（同一行两个基线数）。派工书只点名「阶梯末位」，这两处属**同行自洽**的必要连带，已在此显式声明。

### 3.2 §7 当前状态快照（**标题 L449** / **B15 条 L579**）

- 标题：`## 7. 当前状态快照（批次 **B14 收口**，最新读数见本节末「批次 B14 收口」条与 §7.1；…`
  → `## 7. 当前状态快照（批次 **B15 收口**，最新读数见本节末「批次 B15 收口」条与 §7.1；…`（其余正文逐字未动）
- 新增 **L579** 条：`- **批次 B15 收口（2026-11-27 上午 · 无人值守接力链 6 环 · 只 commit 不 push）**：…`（1,126 字符），内含门禁读数 1041、760 宽余量 1.1973px、不等式守卫口径（3:1 已撤回）、勘误口径、仍挂账清单、证据路径。

### 3.3 §8 维护本文件 · 本链口径条（**L627**）

在 §8 原有三条维护 bullet 之后、`<!-- BEGIN RELAY-PORT -->` 之前**新增一条**：

`- **批次 B15 新增口径（2026-11-27 立；真源 = docs\b15-plan.md + 台账 §11.21–§11.23）**：① 余量判据 … ② 底色分离守卫用不等式 … ③ 契约与实现不一致时改文档不改产品代码 … ④ 门禁白名单陈旧 … ⑤ git 写操作 …`

五条子口径对应的盘上依据（**均已核实文件真实存在**）：

| 子口径 | 依据 | 存在性核实 |
|---|---|---|
| ① 余量 ≥ 1.00px / 中文态 1.000000 / 必重跑 `b14_tab_scale_test.dart` | `docs\b15-plan.md` L26、L46 + `docs\relay\stage-4-report.md` 实测 `margin=1.1973`、`scale=1.000000` | `apps\desktop\test\b14_tab_scale_test.dart` EXISTS=True / 24,223 B |
| ② 底色分离用不等式、3:1 已撤回 | `docs\relay.json` 的 `resolved_blocker` + `docs\relay\stage-2-blocked.md` | `docs\relay\stage-2-blocked.md` EXISTS=True / 19,696 B |
| ③ 改文档不改产品代码 | 台账 §11.21 / `docs\b14-dispatch.md`（stage 3 追加三条勘误） | `docs\b14-dispatch.md` EXISTS=True / 25,427 B |
| ④ 门禁白名单用 `-ExcludePaths` 排除、不改脚本 | `reports\task51-gate\summary.txt` 的 `GATE_EXCLUDED=8`（含 `EXCLUDED: apps/desktop/test/b13_polish_test.dart` 逐字可见） | `reports\task51-gate\summary.txt` 已回读 |
| ⑤ git 写操作人工验收点 / 不删文件 / 具体值盘上回读 | 台账 §11.23「七、移交 stage 6」 | — |

### 3.4 未触碰（已实测确认）

`git diff -U0 -- AGENTS.md` 的 hunk 头共 6 处，全部落在授权段内：`-49` / `-449` / `-578,0 +579,2` / `-624,0 +627,18` / `-625,0 +646,7` / `-626,0 +654`。
其中后三个 hunk 属**本环开工前就存在于工作树的未提交 RELAY-PORT 托管块**（B14 批刻意不随批提交，台账 §11.22 记载）**加上**本环新增的 §8 口径条；托管块内容本环**一字节未改**，`BEGIN`/`END` 标记各 1（实测）。

> 派工书把托管块记作 `L627–L651`；本环新增 3 行后实际为 **`L630–L654`**。判据按派工书原文取「BEGIN/END 标记各 1」，**成立**；行号平移属预期。

---

## 4. 门禁结论字段原文（`reports\task51-gate\summary.txt` 逐字回读）

```
GATE_VERDICT=PASS
GATE_FAILURES=0
DESKTOP_TESTS=1041
DESKTOP_BASELINE=596
DESKTOP_DELTA=445
DESKTOP_EXPECTED=1041
CORE_DATA_TESTS=204
CORE_DB_TESTS=96
CORE_DOMAIN_TESTS=91
DESKTOP_ANALYZE=VERBATIM
CORE_DATA_ANALYZE=VERBATIM
CORE_DB_ANALYZE=VERBATIM
CORE_DOMAIN_ANALYZE=VERBATIM
VIOLATIONS=0
OUT_OF_SET=0
GATE_EXCLUDED=8
  EXCLUDED: docs/relay/*
  EXCLUDED: docs/relay.json
  EXCLUDED: docs/AGENT-RELAY.md
  EXCLUDED: docs/RELAY-ADAPTATION.md
  EXCLUDED: docs/RELAY-SOP.md
  EXCLUDED: docs/plan-relay.md
  EXCLUDED: docs/b15-plan.md
  EXCLUDED: apps/desktop/test/b13_polish_test.dart
STATUS_LINES=42
HEAD=1b42e7c
AHEAD=16
GIT_EXIT=0
PS1_SCAN_EXIT=0
PS1_MODE=Check
PS1_SCANNED=536
PS1_NON_ASCII_TOTAL=62
PS1_ASCII_CLEAN=474
PS1_NEW_NON_ASCII=0
PS1_ASCII_FLIPPED=0
PS1_RESOLVED=0
PS1_CHANGED_SAME_FLAG=1
PS1_MISSING_FROM_BASELINE=0
PS1_ASCII_VIOLATIONS=0
PS1_BASELINE=F:\soft\00selfmade\practilog\reports\task57-ps1-ascii-baseline.txt
PS1_BASELINE_SHA16=5247D49A400CC3F9
STATUS_PATHS:
  AGENTS.md
  apps/desktop/lib/src/pages/goals_blueprint_page.dart
  apps/desktop/lib/src/widgets/goal_blueprint_matrix.dart
  apps/desktop/test/b14_tab_scale_test.dart
  apps/desktop/test/b14_theme_test.dart
  docs/b14-dispatch.md
  docs/b81-dispatch-w1-retry.md
  docs/b82-dispatch-w2.md
  docs/b83-dispatch-w3.md
  docs/incident-20261125-phantom-rollback.md
FP_AGENTS_MD=AGENTS.md|367562|3905CD3D26E28B9A
FP_HANDOFF=handoff.md|816617|5CF568AF501F1EA7
FP_PROGRESS=progress.md|428120|343856B7BE7C970A
FP_PLAN=2026-11-07-b1-flutter-implementation.md|687890|3E84FD8BAADF9907
FP_T50REPORT=task50-w2-report.md|14085|EAB2D577A00169C4
RUN_AT=2026-11-27 09:48:33
```

要点：
- `GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `DESKTOP_TESTS == DESKTOP_EXPECTED == 1041`（**同一轮实测**，非估计）。
- `DESKTOP_BASELINE=596` 是脚本内建历史常量，`DESKTOP_DELTA=445` **不是本轮增量**（AGENTS.md R2 已明示）。
- `VIOLATIONS=0`（`packages\**` 越界判据）+ `OUT_OF_SET=0`。
- `FP_AGENTS_MD` 记录的仍是**本环写前**指纹（`367562|3905CD3D26E28B9A`）——门禁跑在写前，**不代表写后**；写后指纹见本报告 §2。
- `PS1_ASCII_VIOLATIONS=0`（链上新增脚本无非 ASCII 违规）。

---

## 5. 自纠记录（本环自身的三处缺陷与修复）

诚实起见，本环**中途出过 2 次错误**，均由本环自行发现并修复，**未留残留**：

| # | 症状 | 真因 | 修复 | 判据 |
|---|---|---|---|---|
| E1 | §7.1 标题 `### 7.1 设计标准（真源）与 Material 图标例外（批次 B12 建 · B14 扩充）` 被**误删**（`C71_MARK=0`） | 上一条 PowerShell 命令里 `$b7+$nl+$nl+$h7` 与 `$b8` 两段在 shell 传输中被吞，B15 条目**替换**而非**前插** | 用 `edit` 工具以短唯一锚点（`全链证据：…台账 §11.23。`）**前插**标题 | 回读 `M_S71=1`（`### 7.1 ` 命中 1 次）；标题原文从 `git diff` 的 `-` 行逐字取回 |
| E2 | §8 口径条**未落盘**（`C8_MARK=0`） | 同一次 shell 传输吞掉 `$b8` 段 | 用 `edit` 工具在 §8 第三条 bullet 后**追加** | 回读 `M_EXCL` / `M_INEQ` / `M_TAILSCALE` 均命中；L627 为新增条 |
| E3 | 阶梯 `1036 → 1041(+2)` **算术不成立** | 上轮把 `1039(B14 收口 +3)` 整档替换掉了 | 补回 1039 一档 | 回读 `LADDER_1039=1` / `LADDER_1041=1`，阶梯 `…1036 → 1039(+3) → 1041(+2)` 连续 |

**教训（已入 §5 坑表的同类口径）**：**长串中文正文经 shell 传输不可靠**——PowerShell 数组字面量 / 字符串拼接在跨 shell 传递时会静默丢字（本环亲历）。凡中文正文写入，一律改用 `edit` / `write` 工具，或「先落文件、再按路径读入」，**不要内联长中文串**。

---

## 6. 与派工书的差异（3 处，均为「以盘上实况为准」）

| # | 派工书原文 | 盘上实况 | 处置 |
|---|---|---|---|
| D1 | 「AGENTS.md 必须保持：无 BOM、原行尾（**CRLF**）」 | 改前盘上 **CRLF=0 / 纯 LF**（652 行全 LF） | **保持盘上实况 LF**，未转 CRLF（转换会改写 652 行字节、且与「其余段落一个字节都不许改」冲突）；差异在此显式声明 |
| D2 | 写集含 `docs\relay\stage-6-report.md` | 该文件是**上一批链遗留 tracked 文件**（31,197 B）；派工书正文自己注明「不许覆盖，只许读」 | 本环报告**新建** `docs\relay\b15-stage-6-report.md`；遗留文件**只读未动** |
| D3 | 「§2 R2 阶梯行**阶梯末位**改成 stage 5 实测数」 | 同行另有「当前基线」与「以…为准」两处同数字，若不改则同行自相矛盾；且上轮覆盖掉了 1039 一档 | 同行两处改为 1041（同行自洽）；1039 一档**补回**（保持阶梯可加）。两处均已在 §3.1 显式声明待人工复核 |

---

## 7. 写集与越界检查

- `git status --porcelain`（本环开工时与收尾时一致）：`AGENTS.md` 处于 ` M`，其余 ` M`/`??` 条目均为**上游各环与 B14 批遗留**（`apps\desktop\**`、`docs\**`、未跟踪的 `docs\relay\*` 等）。
- 本环**新增/修改的文件**：仅 `AGENTS.md`（授权段）、`docs\relay\b15-stage-6-report.md`（新建）、`docs\relay.json`（终态回写）。
- `apps\**` / `packages\**` / `release\**` / `reports\task51-gate.ps1`：**零改动**（本环未运行任何写入这些路径的命令）。
- **无 git 写操作**：`HEAD` 全程 `1b42e7c`（commit / push / tag / stash / checkout 一律未碰）。
- **无文件删除**：本环未删除任何文件（接力锁文件由 `relay-lock.ps1 -Action release` 处置，属装置正常动作）。

---

## 8. 诚实边界（三档）

### 8.1 已验证（本环亲跑 / 亲读盘上产物）

- `AGENTS.md` 落盘后独立回读：370,772 B / 655 行 / sha16 `C29E7A4CB653652E` / BOM=False / CRLF=0 / `BEGIN=1` / `END=1` / `M_S71=1` / `LADDER_1039=1` / `LADDER_1041=1`。
- `reports\task51-gate\summary.txt` 全文逐字回读（见 §4）。
- `docs\relay.json` 开工前回读（`status=running` / `current_stage=6` / `stages[5].status=pending`）与收尾回写后回读（stages 条数 = 6、本环署名在列）。
- §8 条引用的 4 个盘上文件存在性实测（§3.3 表）。
- `git diff -U0 -- AGENTS.md` 的 hunk 头实测（6 处，全在授权段）。
- 接力锁：本环 `-Action renew -SessionId mvs_f712185d1fd2431c8cb2c10868e2dde9` 成功（`LOCK_RENEWED ... heartbeat_at=2026-11-27T10:05:59`），收尾 `-Action release` 成功。

### 8.2 推断（已标注依据，未实测）

- 「§7 B15 条与 §8 口径条中引用的 1.1973px / 1.000000 / +2 例」来自 stage 4 报告与 stage 5 门禁产物的**转述**，本环**未重跑** `flutter test`（纯文档环，门禁已由 stage 5 同轮实测 1041 覆盖）。
- 「白名单陈旧是 `OUT_OF_SET=1` 的根因」沿用 stage 5 的推断（本链未跑「补录白名单后再跑一轮」的对照实验，改脚本属人工验收点）。

### 8.3 未验证 / 仍挂账

- **C1 B14 观感最终验收**（标签内边距、浅绿/浅蓝主题、就地编辑等）仍需**用户肉眼**——本环**未假装闭合**。
- **门禁白名单补录**（把 `apps/desktop/test/b13_polish_test.dart` 补进 `reports\task51-gate.ps1` 的 `$patterns`）属人工验收点，**未做**。
- **git commit / push** 属人工验收点，本链**一律不碰**，全部改动留在工作树。
- 跨屏 DPI / 系统缩放下的观感、跨页合成取帧通道（stage 4 已判死路）。
- 本环**未重跑** `flutter analyze` / `flutter test`（文档环无代码改动；门禁结论沿用 stage 5 同轮产物）。

---

## 9. 未闭合 / 移交人类的清单

| # | 事项 | 类别 | 为什么链上做不了 | 需要谁做什么 |
|---|---|---|---|---|
| H1 | **git commit / push**（B15 全链改动 + 本环 `AGENTS.md` 回写） | `human_checkpoints`（git commit / push / tag） | 派工书与 AGENTS.md R 家规都把它定成人工验收点；链上零 git 写操作 | 用户审阅 `git status` / `git diff` 后自行 commit；**注意**：是否连同 `AGENTS.md` 的 RELAY-PORT 托管块一起提交，是 B14 刻意留的待追认项（B14 那批就是「块不随批提交」） |
| H2 | **C1 B14 观感最终验收** | 需人工肉眼 | 模型不能读像素；合成注入通道已判死路 | 用户肉眼过一遍清单（`docs\relay\stage-1-inventory.md` §5 C1 / 台账 §11.21） |
| H3 | **门禁白名单补录** `apps/desktop/test/b13_polish_test.dart` | 人工验收点（改门禁脚本阈值/白名单） | 链上不得改 `reports\task51-gate.ps1`；本链改用脚本自带 `-ExcludePaths` 排除并在 `summary.txt` 的 `GATE_EXCLUDED` 内逐字留痕（`GATE_EXCLUDED=8`） | 用户把该路径补进脚本 `$patterns`，后续轮次即可免用排除项 |
| H4 | 跨屏 DPI / 系统缩放观感、跨页合成取帧 | 技术通道 | 合成取帧已判死路 | 需另立装置或真机人工取证 |

---

## 10. `docs\relay.json` 终态回写

**回写前重读盘**（原文见本报告 §4 之外的回读记录）确认仍在 `status=running` / `stages[5].status=pending`，**只改本环条目**，不碰前 5 环条目。

终态字段：

| 字段 | 值 | 依据 |
|---|---|---|
| `status` | **`"blocked"`** | AGENTS.md RELAY-PORT §B.10「命中 `human_checkpoints` ⇒ 写 `status="blocked"` + `note`，不起新会话」；派工书第 3 步同义 |
| `note` | 列明缺 H1/H2/H3（git 人工验收、C1 肉眼验收、门禁白名单补录）+ RELAY-PORT 块是否随批提交待追认 + 门禁已全绿 + 本环 acceptance 全达成 | §9 |
| `current_stage` | **保持 `6`** | 派工书：末环不再 +1；RELAY-PORT §B.11（`current_stage == max_stages`，不起新会话） |
| `next_session_id` | **`null`** | 不起新会话 |
| `stages[5].status` | **`"done"`** | 本环 acceptance 全达成（授权段落盘、指纹回读入报告、无 git 写操作） |
| `stages[5].session_id` | `"mvs_f712185d1fd2431c8cb2c10868e2dde9"` | 本会话 |
| `sessions[]` | **本会话 id 已在列（不重复追加）** | 回读盘上 `sessions[]` 末位即本会话 id |
| `updated_at` | 刷新为回写时刻 | — |

回写后**独立回读**核对：`stages` 条数 = 6、`stages[5].status="done"`、`stages[5].session_id` = 本会话、`sessions[]` 含本会话、`current_stage=6`、`next_session_id=null`、顶层 `status="blocked"` + `note` 存在。

---

## 11. 本轮工具坑

1. **长串中文经 shell 传输会被静默吞字**（本环亲历，见 §5 E1/E2）。PowerShell 数组字面量与字符串拼接跨 shell 传递时不可靠。⇒ 中文正文写入一律用 `edit` / `write` 工具，或「先落文件再按路径读入」。
2. **`edit` 工具的锚点唯一性自带保护**：`old_string` 不唯一会直接报错，等价于「先断言后替换」的 exit 3，比脚本手写断言更省事。
3. **派工书里的行尾/行号是计划值，不是盘上实况**：本环派工书写 CRLF，盘上实际 LF；派工书写托管块 `L627–L651`，加行后为 `L630–L654`。**一切以盘上回读为准**。
4. **判据不要用固定行号**：插入会使下游行号平移，用「BEGIN/END 标记各 1」这类**结构性判据**才稳。
5. **接力锁 `renew` 要求 holder 匹配**：锁已被上游 adopt 到本会话（`holder=mvs_f712185d1fd2431c8cb2c10868e2dde9`，`prev_holder=mvs_c6f8f86fe81048d4a4c954cb64a687b7`），用本会话 id renew 成功。

---

## 12. 证据路径

| 产物 | 路径 |
|---|---|
| 本环报告（本文件） | `docs\relay\b15-stage-6-report.md` |
| 本环派工书 | `docs\relay\stage-6-prompt.md` |
| 上一环报告（stage 5 门禁复跑 + 台账追加） | `docs\relay\b15-stage-5-report.md` |
| 上一环报告（stage 4 余量加固） | `docs\relay\stage-4-report.md` |
| 阶段↔写集映射 | `docs\relay\stage-1-inventory.md` |
| stage 2 阻塞分析（3:1 撤回依据） | `docs\relay\stage-2-blocked.md` |
| 本链计划 | `docs\b15-plan.md` |
| 台账（授权源） | `docs\handoff-ledger-b9-w4.md` §11.21 / §11.22 / §11.23 |
| 权威门禁产物 | `reports\task51-gate\summary.txt` 及同目录各 `.txt` |
| 被回写的家规 | `AGENTS.md`（§2 L49 / §7 L449+L579 / §7.1 L581 / §8 L627） |
| 状态机 | `docs\relay.json` |
| 互斥锁 | `docs\relay\relay-lock.ps1`（锁文件 `docs\relay\.relay.lock`，收尾已 release） |
