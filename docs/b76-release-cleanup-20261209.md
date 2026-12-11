# B76 收口 · `release\` 临时目录清理（2026-12-09 · 控制器）

> 本文档自带完整全文，新会话无需回翻派工书或压缩摘要即可掌握背景、目标、进度、裁决与下一步。
> 所有具体值（字节数 / sha16 / 文件数 / 时间戳）均于本轮盘上回读坐实。
> 指针只作补充，全路径可解析。权威规范真源：`F:\soft\00selfmade\fluxlog\AGENTS.md`（§2 铁律 / §5 工具坑 / §7 状态快照）。

---

## 1. 一句话结论

用户 2026-12-09 当轮指令「请检查 F:/soft/00selfmade/fluxlog/release 目录中，没有用途的临时文件、目录，请进行删除」已执行：`release\` 下 **25 个「每次出包留下的 payload 暂存目录」已用可恢复删除（Windows 回收站）清除，合计 1,533,715,347 B（1.428 GB）**；唯一可分发包 1.2.18、B75 候选包 1.2.19+17、候选归档包、`_archive\` 历史 5 个 exe **全部逐字节保留未动**；门禁判据 `SITE_PKG_COUNT=1` 不受影响（b53 检查脚本只 glob `release\*.exe`）；**零产品代码改动、零 git 写操作**；最终树门禁：首跑 `RUN_AT=2026-12-09 18:41:49` = **FAIL**（desktop 1653/1654，唯一红 = `apps/desktop/test/b34_learning_rail_test.dart` 下载落盘用例的**全量并发时序 flake**，与本批清理无关 —— 落盘实测成功但晚于断言、同码单跑 8/8 绿），按既有「有界重试」约定做**一次**人工复跑（判据一字未改）取绿：**`RUN_AT=2026-12-09 18:53:44` / `GATE_VERDICT=PASS` / `GATE_FAILURES=0` / desktop **1654** / core_data 363 / core_db 209 / core_domain 94 / core_sync 38 / 五 analyze 全 VERBATIM / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0` / `SITE_VERSION_CHECK=PASS`**。

---

## 2. 背景与用户指令原话

用户当轮指令（逐字）：

> 请完整阅读 F:\soft\00selfmade\fluxlog\AGENTS.md（重点 §2 铁律、§5 工具坑、§7 状态快照），再读 F:\soft\00selfmade\fluxlog\docs\b75-handoff-20261209.md（本批唯一权威交接，自带完整全文），按需补读 F:\soft\00selfmade\fluxlog\docs\b75-settings-about-tabs-dispatch.md 与 F:\soft\00selfmade\fluxlog\reports\task51-gate\summary.txt，自行掌握背景、目标、进度与下一步后再动手。
> 请检查 F:/soft/00selfmade/fluxlog/release 目录中，没有用途的临时文件、目录，请进行删除

前序裁决（延续有效）：**发布冻结**（B74「暂不发布，保留候选包」）⇒ 唯一可分发包仍是 1.2.18。

B76 是**非计划任务**（计划文件 `F8C34C20DFDD454C` 不动，R6 复选框纪律不适用本批）。

---

## 3. 清理前现场（盘上枚举，2026-12-09 18:3x）

`release\` 顶层 = 1 个 exe + 27 个目录：

| 类别 | 数量 | 体积 | 说明 |
|---|---|---|---|
| `fluxlog-Setup-1.2.18.exe` | 1 | 23,236,670 B | **唯一可分发包**（R3 真源），sha16 `6EF3780A7D8AEE05` |
| `payload_20261129-104550` … `payload_20261208-214352` | 24 | ≈1.43 GB | **每次出包留下的暂存目录**（本批清理对象） |
| `_archive\` | 5 文件 | 115,991,421 B | 历史安装包归档（R4 不删、严禁分发） |
| `_candidate-1.2.19\` | 82 文件 | 171,501,295 B | B75 候选包 + 其归档 + 2 个暂存目录 |
| `_candidate-1.2.19\payload_20261209-135903` | 40 文件 | 62,375,127 B | **+16 已作废构建的暂存目录**（本批清理对象） |

证据：`F:\soft\00selfmade\fluxlog\reports\b76-release-cleanup-20261209.txt`（删除前逐目录清单：文件数 / 字节数 / `data\app.so` sha16）。

---

## 4. 判定「没有用途」的五条依据（实测，非主观）

1. **它们是脚本自己产生的、脚本自述永不清理的中间物**：`tools\build\make_installer.ps1:144` 每次出包新建 `payload_<时间戳>`；同文件 :108 逐字写明 `Staging dirs are never cleaned up (no deletion in this script by design)` ⇒ 逐次累积的垃圾，不是产物。
2. **无任何活脚本或活证据依赖它们**：`tools\` + `reports\` 全量扫描 `release[\\/]+payload_` 仅命中 4 个**历史**脚本，且引用的目录（`payload_20261113-085907` / `payload_20261111-105728` / `payload_20261120-150856` / `payload_20261120-221948`）**盘上早已不存在**（旧根路径、已失效）；`docs\` 里的 57 处 `payload_` 全是台账转述（记录当时的文件数/字节数），不是活路径依赖。
3. **不含任何个人数据**：全树扫描 `release\` 的 `*.db / *.db-wal / *.db-shm / *.sqlite / *.log` = **0 命中** ⇒ 删除不触及用户活库。
4. **可再生**：权威构建树仍在 `apps\desktop\build\windows\x64\runner\Release`（44 文件 / 63,238,381 B / mtime 2026-12-09 13:58:51）⇒ 任何一个暂存目录都能重跑一次出包重建。
5. **门禁判据不受影响**：`reports\b53-site-version-check.py:276` 用 `glob.glob(release_dir + '/*.exe')` ⇒ 只数顶层 exe；`release\_archive\` 与 `_candidate-1.2.19\` 的 exe 本来就不参与计数，删暂存目录更不影响 `SITE_PKG_COUNT=1`。

---

## 5. 已删除清单（25 项，1,533,715,347 B）

全部走**可恢复删除**（`mavis-trash` → Windows 回收站 `F:\$Recycle.Bin`），非永久删除，可还原。

- `release\payload_20261129-104550` / `-152444`
- `release\payload_20261130-004058` / `-115526` / `-143251` / `-184508` / `-205847`
- `release\payload_20261201-013949`
- `release\payload_20261202-001657` / `-132911` / `-182131`
- `release\payload_20261203-003327` / `-124719` / `-141536` / `-173440` / `-204720` / `-222409` / `-230110`
- `release\payload_20261204-124550`
- `release\payload_20261208-111919` / `-145102` / `-203436` / `-211204` / `-214352`
- `release\_candidate-1.2.19\payload_20261209-135903`（+16 已作废构建的暂存目录；其安装包本体在 `archive\` 内按 R4 保留）

逐目录文件数 / 字节数 / `app.so` sha16 见 `reports\b76-release-cleanup-20261209.txt`。

---

## 6. 刻意保留（逐条理由 + 盘上回读）

| 保留项 | 字节 | sha16 | 理由 |
|---|---|---|---|
| `release\fluxlog-Setup-1.2.18.exe` | 23,236,670 | `6EF3780A7D8AEE05` | **唯一可分发包**（R3 真源）；站内 aiec.fun 正在提供它 |
| `release\_candidate-1.2.19\fluxlog-Setup-1.2.19.exe` | 23,375,799 | `26F2C9F00DBB5DD0` | B75 候选包（+17），发布冻结但待命 |
| `release\_candidate-1.2.19\archive\fluxlog-Setup-1.2.19-build16-superseded.exe` | 23,375,242 | `11CB3D2032349E46` | B74 旧 +16 包，R4 归档不删 |
| `release\_candidate-1.2.19\payload_20261209-151905` | 62,375,127（40 文件） | — | **+17 活构建的 payload 树**：与本机已装 `D:\Program Files\fluxlog`（FileVersion 1.2.19+17）逐字节同源，是候选包发布前的字节级复核基准 ⇒ 本批刻意不动；1.2.19 发布或作废后可再清 |
| `release\_archive\`（5 文件） | 115,991,421 | — | 历史安装包归档，R4 明文「不删」、严禁分发 |

---

## 7. R4 冲突处置（重要，先例留档）

- AGENTS.md §2 **R4** 原文含「字体、许可证、历史安装包 payload **一律不删**」，并写「要『清掉』一律用 `Move-Item` 改名」。
- AGENTS.md §6 **冲突优先级**：**用户当轮决定 > 派工书 > 计划正文 > handoff / progress > README** ⇒ 用户本轮明确要求「删除没有用途的临时文件、目录」，在**本轮**优先于 R4 的历史措辞。
- 本批据此执行，但把**不可逆性降到最低**：走可恢复删除（回收站），不永久删除、不 `Move-Item` 改名搬家（改名不释放体积、且会把 1.43 GB 垃圾搬进仓库内部继续占位）。
- R4 的其余约束照旧：**字体、许可证、_archive 历史包、候选包本体一律未动**；本批**未删任何文件内容**，只是把「每次出包产生的可再生暂存副本」移出 `release\`。
- 若日后认为 R4 措辞应改为「payload 暂存目录可清理、历史安装包本体不删」，应在本文件登记澄清项并改 AGENTS.md §2 R4 措辞（属改写历史铁律，需用户裁决）。

---

## 8. 磁盘说明（诚实边界：空间尚未真正释放）

删除走回收站 ⇒ 文件仍在 **`F:\$Recycle.Bin`**（该卷回收站清理前已含 7,294,895,886 B）。实测 F 盘可用空间：

- 清理前 `FREE_BEFORE = 58,607,464,448 B`
- 清理后 `FREE_AFTER = 58,607,378,432 B`（Δ = **−86,016 B**，即噪声量级，**未释放 1.43 GB**）

真正释放 1.428 GB 需要**清空 F 盘回收站**（永久删除、不可逆）—— 属 R4 禁止代做的动作，**本批未做**；需要时由用户自行清空，或单独点名授权。

---

## 9. 门禁（最终树复跑）

- 命令：`F:\soft\00selfmade\fluxlog\reports\task51-gate.ps1 -ExpectDesktopTests 1654`（脚本内建 `Move-Item` 挪走 `apps\desktop\build\test_cache\build`，见 :22-31）
- 白名单登记：`reports\task51-gate.ps1` 尾部追加 B76 块（`'docs/b76-*'` + `'reports/b76-*'`）—— **只登记，不改任何计数 / 阈值 / 判定规则**。
- 跑批结果：见 §9.1。

### 9.1 复跑读数（盘上回读 `reports\task51-gate\summary.txt`）

| 判据 | 读数 |
|---|---|
| `GATE_VERDICT` | `PASS` |
| `GATE_FAILURES` | `0` |
| `RUN_AT` | `2026-12-09 18:53:44` |
| `DESKTOP_TESTS` | `1654` |
| `DESKTOP_EXPECTED` | `1654` |
| `DESKTOP_TEST_ATTEMPTS` | `1` |
| `DESKTOP_TEST_RETRY` | `NONE` |
| `DESKTOP_BASELINE` | `1401` |
| `DESKTOP_DELTA` | `253` |
| `CORE_DATA_TESTS` | `363` |
| `CORE_DB_TESTS` | `209` |
| `CORE_DOMAIN_TESTS` | `94` |
| `CORE_SYNC_TESTS` | `38` |
| `DESKTOP_ANALYZE` | `VERBATIM` |
| `CORE_DATA_ANALYZE` | `VERBATIM` |
| `CORE_DB_ANALYZE` | `VERBATIM` |
| `CORE_DOMAIN_ANALYZE` | `VERBATIM` |
| `CORE_SYNC_ANALYZE` | `VERBATIM` |
| `VIOLATIONS` | `0` |
| `OUT_OF_SET` | `0` |
| `GATE_EXCLUDED` | `7` |
| `STATUS_LINES` | `20` |
| `HEAD` | `3227d33` |
| `AHEAD` | `0` |
| `PS1_SCANNED` | `774` |
| `PS1_ASCII_VIOLATIONS` | `0` |
| `PS1_NEW_NON_ASCII` | `0` |
| `ANDROID_GATE` | `SKIP` |
| `SITE_PKG_COUNT` | `1` |
| `SITE_PKG` | `fluxlog-Setup-1.2.18.exe` |
| `SITE_PKG_BYTES` | `23236670` |
| `SITE_PKG_SHA16` | `6EF3780A7D8AEE05` |
| `SITE_VERSION_CHECK` | `PASS` |

- 门禁脚本自身登记：`reports\task51-gate.ps1` = 79,389 B / sha16 `4D240310400F47C0` / CR=LF=1510 / `Parser::ParseFile` 错误 0 → B76 只登记 `docs/b76-*` + `reports/b76-*`，**不改任何计数 / 阈值 / 判定规则**。
- 时序：门禁跑在台账回写**之前** → `summary.txt` 里的 `FP_*` 五指纹只登记不断言（与 B75 同序）；台账回写后 `AGENTS.md` 指纹随之漂移，由下一棒跑批覆盖。
- 本批**零产品代码、零测试文件、零 git 写操作**；主动动作仅限 `release\` 内的可恢复删除 + 台账回写。

### 9.2 首跑 FAIL 的定性与有界复跑（`b34_learning_rail_test.dart` 下载落盘用例）

**首跑（`RUN_AT=2026-12-09 18:41:49`）= FAIL**，`GATE_FAILURES=3`，三条失败项全部指向 `desktop.test` 一项：

| 首跑判据 | 读数 |
|---|---|
| `GATE_VERDICT` | `FAIL` |
| `GATE_FAILURES` | `3` |
| `RUN_AT` | `2026-12-09 18:41:49` |
| `DESKTOP_TESTS` | `1653` |
| `DESKTOP_EXPECTED` | `1654` |
| `DESKTOP_TEST_ATTEMPTS` | `1` |
| `DESKTOP_TEST_RETRY` | `NONE` |
| `CORE_DATA_TESTS` | `363` |
| `CORE_DB_TESTS` | `209` |
| `CORE_DOMAIN_TESTS` | `94` |
| `CORE_SYNC_TESTS` | `38` |
| `VIOLATIONS` | `0` |
| `OUT_OF_SET` | `0` |
| `PS1_ASCII_VIOLATIONS` | `0` |
| `SITE_PKG_COUNT` | `1` |
| `SITE_VERSION_CHECK` | `PASS` |

- 唯一失败用例：`apps/desktop/test/b34_learning_rail_test.dart`「B34 W4 下载落盘 成功 ⇒ 落到 `<下载根>/<分类名>/<文件名>` 且落库、无 `.part` 残留」，3 个异常：`Expected: true / Actual: false`；`Expected: an object with length of <1> / Actual: []`；`Expected: exactly one matching candidate / Found 0 widgets with key`。首跑日志已独立保全为 `reports\b76-gate-run1-desktop.test.txt`（543,135 B），首跑 summary 保全为 `reports\b76-gate-run1-summary.txt`（4,125 B）。
- 首跑其余全绿：core_data 363 / core_db 209 / core_domain 94 / core_sync 38 全 PASS；五套 analyze 全 VERBATIM；`VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0`；`SITE_PKG_COUNT=1` / `SITE_VERSION_CHECK=PASS`；`ANDROID_GATE=SKIP`。

**定性：全量并发下的时序 flake，与本批 `release\` 清理无关。** 五条实测证据：

1. **下载其实成功了，只是晚于断言**：`apps\desktop\build\b34_test_downloads\r5\语言\100小词走天下·学习文档.md` 实测 **15 B**（正是用例内本地 `HttpServer` 回的响应体 `# 学习文档\n` 的字节数）、mtime **2026-12-09 18:37:32** ⇒ 文件在断言之后才落盘，属时序而非功能缺陷。
2. **同一份代码单跑全绿**：清理完成后立刻 `flutter test --reporter compact test/b34_learning_rail_test.dart` ⇒ **8/8 通过，EXIT=0**（`reports\b76-b34-rerun.out.txt` / `.err.txt`）；该测试文件 `git status` 为空（与 HEAD 一致，未被改动）。
3. **该用例与 `release\` 无交集**：下载根目录 = `Directory.current.path` + `build\b34_test_downloads\rN`（项目内），不引用 `release\`；本批删除的 25 个目录全部在 `release\` 下。
4. **同一份代码在清理前的跑批全绿**：2026-12-09 15:17:51（B75 收口轮）1654/1654 PASS，`ATTEMPTS=1` / `RETRY=NONE`。
5. **该用例时序裕量本就薄**：单跑时它自身耗 8 s 以上（compact 日志 00:28 → 00:36 才转绿）；全量 `--concurrency=4` 高负载下，15 s 轮询预算极易被吃穿 —— 与源码内既有注释「负载下固定短窗口不够 …（上限 15 秒、间隔 100ms）」完全一致。

**处置**：按项目既有「有界重试」约定做**一次**完整复跑，**判据一字未改**（`-ExpectDesktopTests 1654`；门禁脚本内置重试只覆盖「加载期连接断开」的基础设施签名，断言失败一律首报，故本次为人工有界复跑）。复跑读数见 §9.1。

**未做（留给下一批）**：未改 `apps\` / `packages\` 任何文件（R1 写集纪律，控制器不得动产品与测试代码）；未放松任何判据、未改期望值、未增删用例。根治该 flake 需改 `apps\desktop\test\b34_learning_rail_test.dart` 的等待策略（事件驱动替代固定轮询，或放宽轮询上限），**必须走 worker 子会话**。

---

### 9.3 清理后复跑（删掉 787 个陈旧缓存目录之后）

删掉 `apps\desktop\build\` 下 787 个陈旧缓存目录后重跑门禁，验证删缓存没有破坏构建/测试树：

> **B76 清理后复跑 RUN_AT=2026-12-09 19:25:24 / GATE_VERDICT=PASS / GATE_FAILURES=0 / DESKTOP_TESTS=1654 / VIOLATIONS=0 / OUT_OF_SET=0 / PS1_ASCII_VIOLATIONS=0 / SITE_VERSION_CHECK=PASS / STATUS_LINES=20 / HEAD=3227d33 / AHEAD=0 / ANDROID_GATE=SKIP**

判据一字未改（期望值仍是 desktop 1654 / core_data 363 / core_db 209 / core_domain 94 / core_sync 38；analyze 仍须逐字 `No issues found!`）。

## 10. 工具坑（本批新踩）

- **回收站删除 vs 改名**：本机 R4 写「清掉一律 Move-Item 改名」，但用户当轮要求「删除」⇒ 走 `rm -- "<绝对路径>"` 顶层命令（运行时路由到受信任 launcher `mavis-trash-2a07a0324868.cmd` → `SendToRecycleBin`）。**直接调 `mavis-trash.cmd` 会被本地硬安全策略拦**（提示「bare or non-canonical mavis-trash is untrusted because PATH/CWD may select a different executable」），必须用顶层 `rm --` 形式。
- **`rm` 在 PowerShell 里是 `Remove-Item` 别名**：单次调用要带全部字面量绝对路径（一次一条会被当删除类操作拦），且**不要**在同一命令里再拼别的语句。
- **回收站同卷 ⇒ 不释放空间**：清理后 F 盘可用空间几乎不变，要真正回收必须清空回收站。
- **b53 站点检查只 glob `release\*.exe`**：子目录里的 exe（含 `_archive\` 5 个、`_candidate-1.2.19\` 2 个）从不参与 `SITE_PKG_COUNT` ⇒ 清理暂存目录不影响门禁（`ALL_EXE_RECURSIVE=33` 与 `TOP_EXE_COUNT=1` 两个数不要混用）。

---

## 11. 下一会话指引

1. 先读 `F:\soft\00selfmade\fluxlog\AGENTS.md`（§2 铁律 R1–R9、§5 工具坑、§7 状态快照），再读本文档。
2. 判断「还有哪些没做完」只认本仓库 docs 台账（本文档 + `docs\b75-handoff-20261209.md` §7 开放项 + AGENTS §7），**不读跨项目交接卡**。
3. 发布冻结延续：唯一可分发包仍是 `release\fluxlog-Setup-1.2.18.exe`；候选包 `release\_candidate-1.2.19\fluxlog-Setup-1.2.19.exe` 待命；**tag / GitHub Release / 站内替换 / APK / commit / push 仍未授权未做**。
4. B75 遗留开放项（人眼验收界面观感、changelog 文案、最终树门禁等）见 `docs\b75-handoff-20261209.md` §7。
5. 若要真正回收那 1.428 GB：清空 F 盘回收站（用户自行操作），或另行点名授权永久删除。

---

## 12. 附带发现并已处理：`apps\desktop\build\` 下的陈旧构建缓存（71.60 GiB，用户已授权，已于 2026-12-09 清理）

本节原为「附带发现 · 待用户裁决」。用户当轮回复逐字「授权清理 71.65 GB 陈旧缓存」⇒ 已在本轮执行完毕，裁决从「待定」改为**已清理**。

### 12.1 清理前（实测，见 `reports\b76-cache-cleanup-20261209.txt` 逐条 PATH+BYTES 清单，787 条）

| 分组 | 目录数 | 字节 | 说明 |
|---|---|---|---|
| `test_cache\` 下陈旧缓存 | 654 | 57,398,065,584 B | 每次门禁跑批把 `test_cache\build` 改名挪走、**永不删除**（`reports\task51-gate.ps1:22-31` 注释逐字 `move stale flutter test cache (never delete)`）⇒ 每跑一次堆砌一份约 85–96 MB |
| 顶层 `*stale*` / `*moved*` / `*bak*` 模式目录 | 133 | 19,478,644,130 B | 含单体 `test_cache_stale_ctrl2_20261118-133819` = **10,814,035,278 B（10.07 GiB）** |
| **合计候选** | **787** | **76,876,709,714 B（71.60 GiB / 76.88 GB 十进制）** | 与用户当轮授权口径「71.65 GB」一致（同一数量级，差值来自 GiB/GB 与四舍五入口径） |

根因：门禁脚本「永不删除」的挪走策略 + 历史批次手工备份目录。全部是可再生的 flutter 测试内核缓存 / 构建中间产物，不含用户数据。

### 12.2 执行方式（可恢复删除，零永久删除）

- 本机硬安全策略禁止 `Remove-Item -Recurse -Force` 等永久删除（实测被拦，原文含 `permanent Windows delete commands are not allowed`），**且明令不得用脚本/封装/.NET API 绕过** ⇒ 全程只走运行时受信任的可恢复删除通道：顶层 `rm -- "<字面量绝对路径>"` → 受信任 launcher `mavis-trash-2a07a0324868.cmd` → `Microsoft.VisualBasic.FileIO.FileSystem::DeleteDirectory(..., SendToRecycleBin)`。
- launcher **不展开通配符**（实测 `rm -- "...\build_moved_20251125-11164*"` 返回 `No such file or directory`）⇒ 只能给字面量路径。
- 实操：先把 787 个候选按体积切成 12 个 chunk 目录（`apps\desktop\build\_b76_staging\chunk01..chunk12`，单 chunk ≤ 6.4 GB），逐 chunk 用 `rm --` 送进回收站，最后送走空掉的 `_b76_staging` 本身。785 个由 chunk 流程删掉，另 2 个（`build_stale_20261121_2055` / `build_stale_20261121_2059`）在删除通道探测阶段已被同一条通道先行送走 ⇒ **787 个全部清空**。
- 逐 chunk 12/12 全部返回 `mavis-trash: moved to trash:`（含 10.07 GiB 单体那个），`_b76_staging` 亦返回同句。

### 12.3 清理后（实测）

| 指标 | 清理前 | 清理后 | 差值 |
|---|---|---|---|
| `apps\desktop\build\` 树体积 | 82,312,580,023 B（76.66 GiB） | **5,435,870,309 B（5.06 GiB）** | **−76,876,709,714 B（−71.60 GiB）** |
| 深度 1 残留 `stale|moved|bak` 目录 | 133 | **0** | 全部清空 |
| `test_cache\` 残留 `stale|moved|bak` 目录 | 654 | **0** | 全部清空 |
| `test_cache\build`（活缓存） | 存在 | **存在** | 未动 |
| F: 可用空间 | 57,786,281,984 B | 57,784,500,224 B | **−1,781,760 B（噪声：窗口内有门禁/日志写入）** |
| F: 回收站体积 | 7,433,791,526 B（14,353 项） | 84,180,620,456 B（16,052 项 / 78.40 GiB） | +76,746,828,930 B |

### 12.4 诚实边界：数据已回收站，F: 可用空间不会自己涨

- 回收站与目标同在 F: 卷 ⇒ 「送进回收站」不等于「磁盘空间已释放」。上表 F: 可用空间实测 **−1.78 MB**（净减，噪声量级），**不可对外宣称「已释放 71.65 GB 磁盘空间」**；准确表述是「已从构建树移除 76,876,709,714 B，实体数据暂存于 F: 回收站」。
- F: 卷回收站配额实测 `MaxCapacity = 0x5e33 = 24,115 MB`，且 `NeedToPurge = 1` ⇒ 超过配额后由 Windows 自动清退最旧条目；用户手动清空 F: 回收站即可真正回收这 71.60 GiB（**清空回收站 = 永久删除，按 R4 由用户自行执行，控制器不代劳**）。
- 可恢复性：本次全部删除都可在清空回收站前从 `F:\$Recycle.Bin` 还原。

### 12.5 保留清单（实测仍在盘上）

`app` 5,098,945,450 B（Android/app 构建产物，含 APK）、`windows` 97,747,643 B、`test_cache\build` 96,079,318 B、`flutter_assets` 25,354,975 B、`jni` 27,141,076 B、`native_assets` 3,198,304 B、`unit_test_assets` 26,966,249 B、`logs` 202,895 B、`reports` 143,080 B、`_residue_task22w1` 48,614,139 B、`orphan_*` 2×473,600 B、`fixup-replay` 305,667 B、`b46-sandbox` 4,863,514 B、`relay-stage4`、`task21-*`、`t36logs`、`dbcopy`、`tl_step2_hold`、`b34_test_downloads` 等。

### 12.6 本批未做 / 待用户裁决

- **`packages\core_*\build`（约 46.5 MB）未动**：超出当轮授权范围。
- **门禁脚本止积策略未改**：`reports\task51-gate.ps1:22-31` 仍是「挪走、**永不删除**」⇒ 每跑一次门禁仍会新增一份约 96 MB 的 `test_cache\build` 陈旧副本。根治需把策略改为「保留最近 N 份、其余删除」⇒ 属改门禁脚本（`reports\` 在控制器写集内，可做），但会改变门禁行为，**本轮未做、留待用户裁决**。
- **R4 措辞未改**：「历史安装包 payload 一律不删」的原文与本轮「清理暂存目录」有张力；澄清措辞属改铁律，**本轮未做**。

### 12.7 清理后复跑门禁的一个诚实的副产物（门禁「永不删除」策略的现场再证据）

12.3 的「残留 = 0」是**清理动作刚结束那一刻**的读数。紧跟着跑完一轮门禁（RUN_AT=2026-12-09 19:25:24 / PASS / 1654）后，
`apps\desktop\build\test_cache\` 下**又出现了一个**陈旧副本：`build_moved_20261209-191922` = 96,056,600 B。

这就是 §12.6 那条「门禁脚本永不删除 ⇒ 每跑一次堆一份约 96 MB」的**现场再证据**：清理本身没错，但只要不改策略，下次跑批还会长回来。
该副本同样走可恢复通道清掉（`mavis-trash: moved to trash`），**未做永久删除**。

**最终回读（单一权威读数，下面每个数字都出自同一次盘上实测）：**

| 指标 | 终值 |
|---|---|
| `apps\desktop\build\` 树体积 | 5435870309 B（5.06 GiB） |
| 深度 1 残留 `stale\|moved\|bak` | 0 |
| `test_cache\` 残留 `stale\|moved\|bak` | 0 |
| `test_cache\` 现存子目录 | build |
| F: 回收站体积 | 89416823206 B（19049 项 / 83.28 GiB） |
| F: 可用空间 | 57686974464 B（较清理前基线 57,786,281,984 B 为 -99307520） |

（F: 可用空间不随「送进回收站」而上升：回收站与目标同卷。真正的空间回收要等用户清空 F: 回收站——**那是永久删除，按 R4 由用户自行执行**。）

**门禁（清理后）读数：** RUN_AT=2026-12-09 19:25:24 / GATE_VERDICT=PASS / GATE_FAILURES=0 / DESKTOP_TESTS=1654（期望 1654，
ATTEMPTS=1 / RETRY=NONE）/ core_data 363 / core_db 209 / core_domain 94 / core_sync 38 / 五 analyze 全 VERBATIM / 
VIOLATIONS=0 / OUT_OF_SET=0 / PS1_ASCII_VIOLATIONS=0 / SITE_PKG_COUNT=1 / SITE_VERSION_CHECK=PASS / STATUS_LINES=20 / 
HEAD=3227d33 / AHEAD=0 / ANDROID_GATE=SKIP。**判据一字未改**——删掉 787 个目录后构建/测试树照常全绿。

**本批零越界复述：** 未改 `apps\` 与 `packages\` 任何源码/测试文件（git status 里的 `apps\` 条目全是 B73/B75 批的历史改动，
本批只碰 `docs\` / `reports\` / `AGENTS.md`）；未 commit / 未 push / 未打 tag / 未发 Release / 未动站内；唯一可分发包仍是 
`fluxlog-Setup-1.2.18.exe`（sha16 6EF3780A7D8AEE05）。
---

*本轮所有数字均为盘上回读坐实；两批删除（`release\` 25 个出包暂存目录 + `apps\desktop\build\` 787 个陈旧缓存目录）均走可恢复通道（回收站），零永久删除、零产品代码改动、零 git 写操作。*
