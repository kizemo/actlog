# Relay Stage 2 · B32 全量权威门禁（full-authoritative-gate）

- **环次**：stage 2 / `max_stages = 4`
- **本环会话**：`mvs_d14a3762abee43abb3bee74d74d11af6`
- **锁**：`LOCK_RENEWED holder=mvs_d14a3762abee43abb3bee74d74d11af6`（stage 1 交棒时 adopt 给本环；TTL 3600s，本环两次 renew）
- **时间**：2026-11-29 18:31–19:06 +08:00（第 1 轮 18:31–18:47，第 2 轮 18:48–19:06）
- **类型**：判据亲跑（控制器位）。**零 `apps\**` / `packages\**` 改动**（R1）；**零 git 写操作**；**零删除**（R4）。
- **上一环**：`docs\relay\stage-1-inventory.md`（stage 1 = 导航占位回归修复，已 done）

> 裁决顺序（`docs\RELAY-ADAPTATION.md` §1）：用户当轮指令 > `AGENTS.md` 硬规则 > `docs\relay.json` 状态机 > `docs\AGENT-RELAY.md` 通用协议 > 会话口头推断。

---

## 0. 背景与目标（**完整内容，不依赖外部转述**）

**批次背景**：B32 =「学习管理页」大改（W1 core_db v5 schema + W2 core_data + W3 l10n 41 键 + W4 UI + B31 小修批次）。W4 把左导航第 06 项（学习管理，快捷键 `Ctrl+6`）的占位组件换成真页面 `LearningPage`，导致两处既有测试期望失效（全量红 2 例）。

**上一环（stage 1）已完成**：修掉该回归 —— 5 处死 key 断言（`b17_nav_seven_test.dart` ×2、`nav_shortcut_test.dart` ×3）改断言真页面 `LearningPage` / key `learning-page-root`；改动由 worker 子会话执行（控制器零手写 `apps\**`）；控制器亲跑定向 `+10` 全绿、b16 `+7` 全绿、analyze 逐字 `No issues found!`，死 key 命中 = 0。证据：`reports\b32-stage-1-report.md`、`reports\b32-stage-1\{targeted,b16,analyze}.txt`。

**本环目标**：由控制器亲跑全量权威门禁，坐实 B31+B32 合并树的四项硬基线（desktop 用例数、core_data / core_db / core_domain 数、四包 analyze 逐字、越界与写集与 ASCII 三条计数判据），为下一环的台账补登提供权威数字。

**本环写集**：`reports\**`（含 `reports\task51-gate.ps1` 的白名单登记与 `reports\task51-gate\*` 产物、`reports\b32-gate-*.log`、`reports\b32-gate-report.md`）、`docs\relay\**`（链自身台账）。

**验收判据**：`reports\task51-gate\summary.txt` 显示 `GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `DESKTOP_TESTS=1245` = `DESKTOP_EXPECTED=1245` / `CORE_DATA_TESTS=230` / `CORE_DB_TESTS=111` / `CORE_DOMAIN_TESTS=91` / 四包 analyze 逐字 `No issues found!` / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0`。

---

## 1. 执行方式

- 门禁命令（两次，参数一致）：
  `pwsh -NoProfile -ExecutionPolicy Bypass -File reports\task51-gate.ps1 -ExpectDesktopTests 1245 -ExcludePaths preview.png`
- **R2 前置**：门禁脚本自带 `Move-Item` 缓存挪走（第 1 轮 `build_moved_20261129-183114`、第 2 轮 `build_moved_20261129-184818`，均**改名不删**）；`flutter test --concurrency 4` 由脚本第 92 行硬编码。
- **并发前置检查**：开跑前 `tasklist` 确认无 dart / flutter 进程（上一会话遗留的 17:11 那次全量跑已自行退出）⇒ 无并发污染。
- **`preview.png`**：工作树中为删除态，按 operator note 11 以 `-ExcludePaths preview.png` 排除；**未恢复、未删除**。
- 镜像 `PUB_HOSTED_URL` / `FLUTTER_STORAGE_BASE_URL` 由门禁脚本进程内设置（第 28–29 行）。

---

## 2. 第 1 轮：唯一红灯 `OUT_OF_SET=3` —— 根因坐实

结论字段归档于 `reports\task51-gate\summary.run1-b32-outofset3.txt`（原始 stdout `reports\b32-gate-run1-outofset3.log`）：

```
GATE_VERDICT=FAIL   GATE_FAILURES=1   FAIL_ITEM=OUT_OF_SET=3
DESKTOP_TESTS=1245  DESKTOP_EXPECTED=1245
CORE_DATA_TESTS=230  CORE_DB_TESTS=111  CORE_DOMAIN_TESTS=91
DESKTOP/CORE_DATA/CORE_DB/CORE_DOMAIN_ANALYZE 全 VERBATIM
VIOLATIONS=0  OUT_OF_SET=3  PS1_ASCII_VIOLATIONS=0
STATUS_LINES=78  HEAD=3f3ae2d  AHEAD=0  GATE_EXCLUDED=8  RUN_AT=2026-11-29 18:47:07
```

**八道测试 / analyze 判据全绿**（逐项 `EXIT=0`、`FAILS=0`；desktop 尾行逐字 `+1245: All tests passed!`；analyze 逐字 `No issues found! (ran in 10.3s)`；core_data `+230`、core_db `+111`、core_domain `+91` 各自 `All tests passed!`）。

**根因（读盘核对）**：3 条路径在 `docs\b32-plan.md` §2 的 W1 写集 / 写集追认行里，**且已被门禁 `$pkgAllowed` 放行**（脚本第 569–571 行）⇒ `VIOLATIONS=0`；但同一脚本的路径白名单 `$patterns` 未登记 ⇒ 同一批文件在「packages 越界判据」里合法、在「路径白名单判据」里被判越界 ⇒ `OUT_OF_SET=3`。
**性质 = 白名单名录遗漏，不是判据失败。**

---

## 3. 白名单登记（**未放宽任何判据**）

在 `reports\task51-gate.ps1` 的 `$patterns` 内、B31/B32 登记块之后，补入且**仅**补入：

```powershell
  'packages/core_db/lib/core_db.dart',
  'packages/core_db/lib/src/learning_seed.dart',
  'packages/core_db/test/learning_v4_migration_test.dart',
```

- 依据：`docs\b32-plan.md` §2（W1 写集 + 写集追认行），与 `$pkgAllowed` 既有条目逐条对齐。
- **未动**：`$expect`（用例数等值判据）、`$baseline`、analyze 逐字判据、`VIOLATIONS` / `OUT_OF_SET` / `PS1_ASCII_VIOLATIONS` 计数判据、失败判定逻辑。
- **同型先例**：AGENTS.md §3 记有 B18 / B19 逐字同款（首跑 `FAIL / OUT_OF_SET=1` ⇒ 登记后复跑 PASS，**未放宽任何判据**）。
- **编码回读（盘上字节）**：登记后 `reports\task51-gate.ps1` = **689 CRLF / 0 裸 LF / 0 非 ASCII 字节 / 33,810 B**（登记前 680 / 0 / 0 / 33,192）⇒ 纯 ASCII + CRLF + 无 BOM 仍成立。

---

## 4. 第 2 轮：权威结论

权威文件 `reports\task51-gate\summary.txt`（归档副本 `reports\task51-gate\summary.run2-b32-pass.txt`；原始 stdout `reports\b32-gate-full.log`，归档副本 `reports\b32-gate-run2-pass.log`）：

```
GATE_VERDICT=PASS   GATE_FAILURES=0
DESKTOP_TESTS=1245  DESKTOP_EXPECTED=1245
CORE_DATA_TESTS=230  CORE_DB_TESTS=111  CORE_DOMAIN_TESTS=91
四包 analyze 全 VERBATIM
VIOLATIONS=0  OUT_OF_SET=0  PS1_ASCII_VIOLATIONS=0
STATUS_LINES=80  HEAD=3f3ae2d  AHEAD=0  GIT_EXIT=0  PS1_SCAN_EXIT=0
PS1_SCANNED=612  PS1_NEW_NON_ASCII=0
RUN_AT=2026-11-29 19:06:10
```

- 首跑唯一红灯 `OUT_OF_SET=3` 已归零；其余判据两轮逐字一致。
- 两轮受判路径集 `STATUS_PATHS`（各 40 条）完全一致；`STATUS_LINES` 78 → 80 的增量全部落在 `GATE_EXCLUDED=8` 排除域（`docs/relay/*` 等本链台账文件），不参与 `OUT_OF_SET` 判定。
- **口径提醒**：脚本里的 `DESKTOP_BASELINE=596` / `DESKTOP_DELTA=649` 是历史常量；本批 desktop 增量口径 = 1236 → 1245（+9）。

---

## 5. 三档结论

- **已验证**：B31+B32 合并树的全量门禁在**本轮实测**下转绿（desktop 1245 全通过、四包 analyze 逐字 `No issues found!`、core 230/111/91 全命中、`VIOLATIONS=0`、`OUT_OF_SET=0`、`PS1_ASCII_VIOLATIONS=0`）；desktop 基线 1236 → **1245（本批真实 +9）**；白名单登记只补名录不动判据，编码回读合规；两轮原始日志与结论文件均已分轮归档（不删）。
- **推断**：本批 9 个新增 desktop 用例即 B32 学习管理页相关用例（新增文件 `b19_learning_page_test.dart` + `b19_learning_plan_dialog_test.dart` 为主，B31 侧多为既有文件改期望）。**逐条用例归属未核对**（只核对总数差 9）。
- **未验证（诚实边界）**：
  1. **B32 未打包、未装机、未做真机界面验收**；`release\` 顶层**仍只有 B30 的 `actlog-Setup-1.0.1.exe`**；AGENTS.md §3 的 **R3 分发真源行本环未动、仍为真源**（本环零 `AGENTS.md` 改动）。
  2. **界面观感未由人肉眼确认**（本会话不能读图）；门禁只证明契约与回归，不证明观感。
  3. **B31/B32 的 commit / push 未经授权**，本环零 git 写操作。

---

## 6. 下一环（stage 3 = ledger-and-agents-writeback）

- 写集：`AGENTS.md`（§2 R2 阶梯末步 + R2 core 基线行 + §7 当前状态快照；**R3 分发真源行禁动**）、`docs\handoff-ledger-b9-w4.md`（追加 §11.46，条目内自带完整背景/目标/进度/计划/裁决）、`docs\b32-plan.md`（§5 复选框等长替换；§6 禁触）。
- 要写入的权威数字：desktop **1245**（阶梯末步 1236 → 1245，+9）、core_data **230**、core_db **111**、core_domain **91**、四包 analyze 逐字 `No issues found!`、三条计数判据全 0。
- 诚实边界必须写进 §7 快照与台账条目：B32 未打包未装机未肉眼验收，当前可分发包仍是 B30 的 `actlog-Setup-1.0.1.exe`。
- 产物：`docs\relay\b32-stage-3-report.md`；随后台账回写 + `session_create` 开 stage 4（commit-brief-and-stop）+ `relay-lock.ps1 -Action adopt`。

---

## 7. 本轮工具坑（写给后续环）

1. **门禁首跑红灯先分清「判据红」与「名录红」**：把红灯文件逐条对 `docs\b32-plan.md` §2 写集表 + 门禁 `$pkgAllowed` 交叉；两处都认 ⇒ 名录遗漏（登记即可，**不得改 `$expect` / 阈值 / 判定逻辑**）。
2. **`reports\` 被 `.gitignore` 第 46 行整目录忽略** ⇒ 门禁输出永远不会进 `STATUS_PATHS`，更不会触发 `OUT_OF_SET`；排查时不必去猜 `reports\`。
3. **`.ps1` 编辑后必须回读字节**（CRLF 数 / 裸 LF 数 / 非 ASCII 字节数）才算数。
4. **本地硬安全策略**：`cd` 之后接写/删目标会被拦 ⇒ bash 层用绝对路径、不 `cd`。
5. **本机 shell 是 PowerShell**（`ls` = `Get-ChildList`… 实为 `Get-ChildItem`，`2>/dev/null` 被当重定向），Git 自带 `head` / `grep` 可用。
6. **`Tee-Object` 可同时拿屏幕输出与盘上 raw log**，但同路径再跑会覆盖 ⇒ 每轮开工前先把上一轮产物复制成带轮次的归档名（R4：不删）。
7. **PowerShell 函数不要 `return $code` 同时 `Write-Output` 报告行**（stage 1 踩过）：报告行进返回值 ⇒ 调用方拿数组与 `0` 比较必不等 ⇒ 绿色跑打印假 FAIL。

---

## 8. 台账写回记录（本环）

| 项 | 值 |
|---|---|
| 提交前 sha256 | `5D8FB4349D663F5447930D2234B80C3AC2478FBCEDFAFB2A657F7C998A943FCB` |
| patch A（`append_stage` id=2） | `docs\relay\b32-stage-2-patch-append.json` → `LEDGER_DRYRUN verified=true` → `LEDGER_COMMITED stages=1->2` |
| 提交后 sha256 | `C15DC29D4A2E16C19B32F48C3F8A3813AA6BE5D6E91668B0508FF0307CEAC375` |
| patch B（`stage_done=2` + `stage_fields.acceptance` + notes + ledger_docs + `current_stage` 2→3） | `docs\relay\b32-stage-2-patch-done.json` → `LEDGER_DRYRUN verified=true` → `LEDGER_COMMITED stages=2->2 sessions=1->2 notes=3->4 current_stage=2->3` |
| patch B 后 sha256 | `5C35DD00E65B993A41C4A22839EEEC31BCF7A14D4C0A3E6CF2308E251EF7875F` |
| patch C（`next_session_id` + 交棒说明） | `docs\relay\b32-stage-2-patch-handoff.json` → `LEDGER_DRYRUN verified=true` → `LEDGER_COMMITED notes=4->5 current_stage=3->3` |
| 交棒后 sha256 | `C70E8CF24EB78ABCE777166803E105059E1A1EA17D08BDCCCF55C4B34C4E275D` |
| 链锁过户 | `LOCK_ADOPTED holder=mvs_545bf303007345a3ae10f86568f8d4b9 prev_holder=mvs_d14a3762abee43abb3bee74d74d11af6` |
| 台账末态 | `status=running current_stage=3 max_stages=4 stages=1:done,2:done sessions=2 notes=5` |
