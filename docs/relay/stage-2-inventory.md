# Relay Stage 2 · B39 门禁（full authoritative gate）

| 项 | 值 |
|---|---|
| 环次 | stage 2 / `max_stages = 6`（`current_stage=2`） |
| 本环会话 | `mvs_04f0d48c192e4b5d95b6001f059176bf` |
| 锁 | `LOCK_STATE state=LIVE holder=mvs_04f0d48c192e4b5d95b6001f059176bf stage=2`（`relay-lock.ps1 -Action adopt` 接管自 stage 1 的 `mvs_dc75ca8917804f7d8da809e924f20958`） |
| 时间 | 2026-12-01 01:16–01:2x +08:00（门禁 `RUN_AT=2026-12-01 01:21:22`） |
| 类型 | 门禁判据（控制器亲跑）· **零手写 `apps\**` / `packages\**`**（R1） |
| 权威契约 | `docs\b39-plan.md` §5 第 2 行 + `AGENTS.md` R2 |
| 判绿真值 | `reports\task51-gate\summary.txt`（`GATE_VERDICT=PASS`，逐字见 §3） |
| 上一链同号文件 | `docs\relay\stage-2-inventory.md`（B32 链所写）→ `Move-Item` 到 `docs\relay\stage-2-inventory.prev-chain-b32-20261201.md`（**未删除**，R4） |

> 裁决顺序（`docs\RELAY-ADAPTATION.md` §1）：用户当轮指令 > `AGENTS.md` 硬规则 > `docs\relay.json` 状态机 > `docs\AGENT-RELAY.md` > `docs\b39-plan.md` > 本会话口头推断。

---

## 0. 背景与目标（**完整内容，不依赖外部转述**）

**批次背景**：B39 = 「待办池表单精简 + 列表完成勾选」。B38 已发布 1.2.3（`release\actlog-Setup-1.2.3_20261130-205847.exe`，23,007,426 B / sha16 `E6D8C745859541EF`）。B39 在不改 schema（`packages\core_db` / `packages\core_domain` 本批零改动）的前提下做两件事：① 待办池「新建待办」表单从 8 个输入精简到 4 个（标题 + 截止日期 + 紧急单选 + 重要单选），唯一动作按钮改为「加入主页计划」并**同时**建待办与落计划；② 列表最左侧新增「完成」列，可勾选完成，完成后行内显示 `✅` 且该待办从右栏消失。

**上一环（stage 1）已完成**：M1–M5 五条盘上事实逐条复核通过；门禁白名单登记 4+1 行（只加行）；worker 两轮交付 `listWithDone()` / `markDone()` / 表单精简 / 「完成」列 / 8 个新 core_data 用例 / 3 个新 desktop 用例；控制器源码级复核 C2/C3/C4/C5/C6/C7/C9/C10/C11/C12 与 §4.3-A 全部达标；写集零越界（`PATHS=45 / PACKAGES_TOUCHED=0 / OUT_OF_SET=0`）。详见 `docs\relay\stage-1-inventory.md`。

**本环目标**（stage 2 = 门禁）：把 `reports\task51-gate.ps1` 的 `$expect` 与实测数对齐，然后**亲跑**一次全量门禁（四包 analyze + 四包全量测试 + 写集越界对拍 + `.ps1` ASCII 判据），产出 `GATE_VERDICT=PASS` 的运行时产物。

**本环写集**：
- `reports\task51-gate.ps1`：**只改 `$expect` 的 core_data 一行**（258 → 266）。规则 / 阈值 / 白名单 / 注释一律未动。
- `reports\task51-gate\*`：门禁运行时产物。
- `docs\relay\stage-2-inventory.md`（本文件）、`docs\relay\stage-2-patch-*.json`、`docs\relay\next-relay-prompt.txt`（改写为 stage 3 版）、`docs\relay.json`（**仅经 `relay-ledger.ps1` CAS 通道**）。
- **未碰** `apps\**` / `packages\**` 任何一行。

**验收判据**（plan §5 第 2 行）：`GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `VIOLATIONS=0` / `OUT_OF_SET=0` / 四包 analyze 逐字 `No issues found!` / desktop = 实测数 / core_data = 258+M / core_db = 144 / core_domain = 91。判绿只认 `reports\task51-gate\summary.txt` 里的字面 `GATE_VERDICT=PASS`，**不接受退出码或控制台摘要转述**。

---

## 1. 跑前前置：缓存改名（R2）

| 项 | 值 |
|---|---|
| 旧路径 | `apps\desktop\build\test_cache\build` |
| 新路径 | `apps\desktop\build\test_cache\build_stale_b39_gate_20261201-0120` |
| 手法 | `Move-Item -LiteralPath ... -Destination ...`（**改名，不删**，R4） |
| 盘上回读 | 旧路径 `Test-Path = False`；新路径 `Test-Path = True` |

不挪则 desktop 全量测试会以 **OS Error 183** 挂死（R2 前置）。门禁脚本自带同样的挪缓存逻辑，本环已先行改名，故脚本输出 `CACHE_MOVED=NONE_ALREADY_MOVED`。

---

## 2. 本环唯一的脚本改动（`$expect` 同步）

| 判据 | 改前 | 改后 | 依据 |
|---|---|---|---|
| `$expect['core_data.test']` | `258` | **`266`** | stage 1 实测 core_data 全量 **266**（258 + 8 例 `todo_repository_test.dart`） |
| `$expect['desktop.test']` | `$ExpectDesktopTests`（运行时传入） | **未改** | 命令行传 `1313`（stage 1 实测全量 1313） |
| `$expect['core_db.test']` | `144` | **未改** | C13 schema FROZEN，core_db 本批零改动 |
| `$expect['core_domain.test']` | `91` | **未改** | C13，core_domain 本批零改动 |

**改动面自证**（盘上回读 `reports\task51-gate.ps1`）：
- 全文 `266` 出现 **1** 次（= `$expect` 那一行）；`258` 出现 **1** 次（= B35 那条历史注释 `core_data 242 -> 258`，**按写集要求未动**）。
- `$patterns` 末项仍是 `'reports/task51-gate.ps1'`；`$pkgAllowed` / `$excluded` / `$baseline` 均未动。
- 编码：39,425 B / `NON_ASCII=0` / `BOM=False` / `CRLF=781` / `LF=781` / 裸 LF=0（`.ps1` 纯 ASCII + CRLF + 无 BOM，R2）。

**为什么 `$expect` 能改而其它规则不能改**：`AGENTS.md` / `RELAY-ADAPTATION.md` §4「门禁脚本的阈值与白名单属人工验收点，agent 不得自行修改」针对的是**阈值与白名单**；plan §5 第 2 行把「`$expect` 同步」明确划为本环写集，且只允许改 core_data 一行。⇒ 本环改动在授权范围内，规则 / 阈值 / 白名单 / 注释零改动。

---

## 3. 门禁结果（**盘上回读 `reports\task51-gate\summary.txt`，逐字**）

```
GATE_VERDICT=PASS
GATE_FAILURES=0
DESKTOP_TESTS=1313
DESKTOP_BASELINE=1255
DESKTOP_DELTA=58
DESKTOP_EXPECTED=1313
CORE_DATA_TESTS=266
CORE_DB_TESTS=144
CORE_DOMAIN_TESTS=91
DESKTOP_ANALYZE=VERBATIM
CORE_DATA_ANALYZE=VERBATIM
CORE_DB_ANALYZE=VERBATIM
CORE_DOMAIN_ANALYZE=VERBATIM
VIOLATIONS=0
OUT_OF_SET=0
GATE_EXCLUDED=7
STATUS_LINES=55
HEAD=ac2baa4
AHEAD=4
GIT_EXIT=0
PS1_SCAN_EXIT=0
PS1_SCANNED=655
PS1_NEW_NON_ASCII=0
PS1_ASCII_FLIPPED=0
PS1_MISSING_FROM_BASELINE=0
PS1_ASCII_VIOLATIONS=0
PS1_BASELINE_SHA16=5247D49A400CC3F9
RUN_AT=2026-12-01 01:21:22
```

**逐条对照期望**：

| 判据 | 期望 | 实测（盘上） | 判定 |
|---|---|---|---|
| `GATE_VERDICT` | `PASS` | `PASS` | ✅ |
| `GATE_FAILURES` | `0` | `0` | ✅ |
| `DESKTOP_TESTS` | `1313` | `1313`（`DESKTOP_EXPECTED=1313`） | ✅ |
| `CORE_DATA_TESTS` | `266` | `266` | ✅ |
| `CORE_DB_TESTS` | `144` | `144` | ✅ |
| `CORE_DOMAIN_TESTS` | `91` | `91` | ✅ |
| 四包 analyze | 逐字 `No issues found!` | `VERBATIM` ×4 | ✅ |
| `VIOLATIONS`（越界写 packages） | `0` | `0` | ✅ |
| `OUT_OF_SET`（越界写白名单外） | `0` | `0` | ✅ |
| `PS1_ASCII_VIOLATIONS` | `0` | `0` | ✅ |

**`DESKTOP_DELTA=58` 的口径**：脚本内建 `$baseline=1255` 是历史常量，其输出**不是本轮增量**（AGENTS.md R2 明写）。本批真实增量 = **1313 − 1310（B38 基线）= +3 例**（stage 1 新增 `b39_todo_pool_test.dart` 3 例）；core_data 真实增量 = **266 − 258 = +8 例**。

**门禁日志末行（独立佐证，四个日志文件 mtime 均为本轮）**：

| 产物 | mtime | 末行 |
|---|---|---|
| `reports\task51-gate\desktop.analyze.txt` | 2026-12-01 01:17:17 | `No issues found! (ran in 7.7s)` |
| `reports\task51-gate\desktop.test.txt` | 2026-12-01 01:20:53 | `03:29 +1313: All tests passed!` |
| `reports\task51-gate\core_data.analyze.txt` | 2026-12-01 01:20:55 | `No issues found!` |
| `reports\task51-gate\core_data.test.txt` | 2026-12-01 01:20:59 | `00:02 +266: All tests passed!` |
| `reports\task51-gate\core_db.analyze.txt` | 2026-12-01 01:21:02 | `No issues found!` |
| `reports\task51-gate\core_db.test.txt` | 2026-12-01 01:21:16 | `00:11 +144: All tests passed!` |
| `reports\task51-gate\core_domain.analyze.txt` | 2026-12-01 01:21:17 | `No issues found!` |
| `reports\task51-gate\core_domain.test.txt` | 2026-12-01 01:21:19 | `00:00 +91: All tests passed!` |
| `reports\task51-gate\ps1-ascii-check.txt` | 2026-12-01 01:21:22 | `PS1_ASCII_VIOLATIONS=0` |
| `reports\task51-gate\summary.txt` | 2026-12-01 01:21:22 | `GATE_VERDICT=PASS` |

**一次跑即绿**：期望值与实测值完全一致 ⇒ **无需第二次测量**（“计数不符才需二跑”的条款不触发）。

---

## 4. 写集零越界（门禁自带对拍）

- `VIOLATIONS=0`（无越界写 `packages\**`）—— B39 新增的 `packages\core_data\lib\src\repositories.dart` 与 `packages\core_data\test\todo_repository_test.dart` 两处均在 `$pkgAllowed` 内（stage 1 已登记）。
- `OUT_OF_SET=0`（无越界写白名单外路径）。
- `STATUS_PATHS` 共 **45** 条，与 stage 1 对拍口径（`PATHS=45`）**一致** ⇒ 本环**未新增任何**改动路径；`GATE_EXCLUDED=7`（`docs\relay/*` / `docs\relay.json` / `docs\AGENT-RELAY.md` / `docs\RELAY-ADAPTATION.md` / `docs\RELAY-SOP.md` / `docs\plan-relay.md` / `docs\b15-plan.md`）。
- `HEAD=ac2baa4 / AHEAD=4 / GIT_EXIT=0` —— 与 B38 收口时的 HEAD 一致；**本环零 git 写操作**（git commit / push / tag 属人工验收点）。

**注**：`reports\` 在 `.gitignore` 第 46 行 ⇒ `reports\task51-gate.ps1` 的改动**不进入** `git status`，故不出现在 `STATUS_PATHS`（脚本 `$patterns` 末项对它已冗余但无害）。本环改动的可核对方式就是本文件 §2 的盘上回读。

---

## 5. 三档结论

- **已验证**：`GATE_VERDICT=PASS`（`reports\task51-gate\summary.txt`，`RUN_AT=2026-12-01 01:21:22`）；`GATE_FAILURES=0`；desktop **1313** / core_data **266** / core_db **144** / core_domain **91** 全绿（四个测试日志末行逐字 `All tests passed!`）；四包 analyze 逐字 `No issues found!`（四个 analyze 日志末行）；`VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0`；缓存已改名保留（`build_stale_b39_gate_20261201-0120`）；本环唯一脚本改动 = `$expect` core_data 258 → 266（盘上回读确认，规则 / 阈值 / 白名单 / 注释零改动）；本环零手写 `apps\**` / `packages\**`、零 git 写操作。
- **推断**：窄窗横向溢出行为 —— 新增「完成」列后固定列宽合计 470，1400/1600 宽 surface 下测试通过，**真机窄窗未取证**（stage 1 登记项，本环沿用，不重复推断）。
- **未验证**：1.2.4 出包（stage 3）；装机 + 真机取证（stage 4）；台账 §11.60 与 `AGENTS.md` §7 / R2 基线补登（stage 5）；git commit / push / tag / 站内替换（人工验收点，stage 6）。`docs\b39-plan.md` §5.1 第 2 环的两个复选框**本环未勾** —— 该文件的复选框与 §7 收口记录归 stage 5 写集（plan §5 第 5 行），避免双写者竞态。

---

## 6. 工具坑（写给后续环）

1. **本机 shell 是 PowerShell** —— `if [ -d ... ]`、`2>/dev/null`、`&&` 链会直接报错（`Out-File: Could not find a part of the path 'F:\dev\null'` / `if 语句中的 if 后缺少 ( )`）。用 PowerShell 语法。
2. **`cd` 会被本地硬安全策略拦** —— `bash: Local hard safety policy blocked bash: write/delete targets cannot be verified safely after a command working directory change`；改用 `git -C <绝对路径>` + 绝对路径参数。
3. **目录 `Move-Item` 带变量会被拦** —— 报 `recursive write/delete target cannot be verified inside the workspace`；改成两条**字面路径**、`-LiteralPath`、单条命令即可通过。
4. **别整目录列举 `apps\desktop\build`** —— 有几百个历史 `build_*` 残留，一次 `Get-ChildItem` 就能把上下文打爆；只看具体文件名 + `-Tail`。
5. **`reports\` 被 `.gitignore` 第 46 行忽略** ⇒ `reports\` 下的改动**永远不进** `git status` / `OUT_OF_SET`；要证明改了，只能盘上回读文件内容 + 编码自证。
6. **`relay-ledger.ps1` 的 `stage_done` 查找发生在 `append_stage` 之前** —— 同一个 patch 里不能既 `append_stage` 又 `stage_done`（会 `stage_not_found`），必须拆成两次 commit（先 append，后 done）。
7. **上一链可能已占用 `docs\relay\stage-N-inventory.md`** —— 写前先 `Test-Path`；命中则 `Move-Item` 改名归档（`.prev-chain-<批次>-<日期>`），**不删**（R4），再写本环文件。
8. **判绿只认产物文件** —— 控制台 `GATE_VERDICT=PASS` 与退出码 0 都不算证据，必须 `Get-Content reports\task51-gate\summary.txt` 回读到字面行。

---

## 7. 下一环（stage 3 = 出包 1.2.4）

- **写集**（plan §5 第 3 行）：`release\*`、`reports\b39-*`。
- **验收**：① `release\actlog-Setup-1.2.4_*.exe` 存在；② 字节数 + sha256 / sha16 **当场盘上回读**；③ 1.2.3 改名归档到 `reports\_release_archive_b39\`（R4 不删）。
- **可复用装置（不要重造，plan §2.4）**：`reports\b38-pkg-build.ps1`（改版本号即用）、`tools\build\make_installer.ps1 -Version '1.2.4'`。
- **铁律**：`flutter build windows --release` 与打包是**严格两步**；`make_installer.ps1` **从不编译**，只打包现有构建树 ⇒ 必须先 build 再 installer，否则会打出旧树（坑 110：启动器 `actlog.exe` 恒定，**不得作判据**，判据取 `data\app.so` 字节数 + sha16）。
- **人工验收点**：`release\` 下的包**不自动分发**、不做站内替换、不做 git commit / push / tag（stage 6 停在人工验收点）。
