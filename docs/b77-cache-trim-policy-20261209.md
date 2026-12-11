# B77 · 门禁缓存止积策略（2026-12-09）

> 本文件自带完整全文：新会话只读本文件 + `AGENTS.md` 即可掌握背景、目标、进度、计划与裁决，无需回翻派工书或摘要。

## 1. 一句话结论

门禁脚本 `reports\task51-gate.ps1` 原「把活缓存改名挪走、**永不删除**」的策略已改为「**保留最近 N 份（默认 2），其余经运行时受信任 launcher 送 Windows 回收站（可恢复、非永久删除）**」；判据（用例数、analyze、VIOLATIONS/OUT_OF_SET、ASCII、站点校验）**一字未改**，止积失败**不会**让门禁变红。

## 2. 背景（B76 留下的病根）

B76 清掉 `apps\desktop\build\` 下 787 个陈旧缓存目录（76,876,709,714 B / 71.60 GiB）后，**清理后复跑门禁**又在 `apps\desktop\build\test_cache\` 长出一个 96,056,600 B 的陈旧副本 `build_moved_20261209-191922` —— 这是「只清不治」的现场再证据：**每跑一次门禁就多堆约 96 MB**。

病根在 `reports\task51-gate.ps1` 的开头段（改动前）：

```powershell
# R2: move stale flutter test cache (never delete)
$tc = Join-Path $root 'apps\desktop\build\test_cache'
$stale = Join-Path $tc 'build'
if (Test-Path -LiteralPath $stale) {
  $moved = Join-Path $tc ('build_moved_' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
  Move-Item -LiteralPath $stale -Destination $moved
```

挪走是**必须保留**的：`AGENTS.md` 记载「跑全量前先把 `apps\desktop\build\test_cache\build` 改名挪走，否则 OS Error 183 挂死」。但「挪走后永不删」让副本无限累积。

## 3. 目标与裁决

| 项 | 裁决 |
|---|---|
| 止积方式 | 保留最近 N=2 份陈旧副本，其余删除 |
| 删除通道 | 运行时受信任 launcher（`mavis-trash-2a07a0324868.cmd`）→ `Microsoft.VisualBasic.FileIO.FileSystem::DeleteDirectory(..., SendToRecycleBin)` = **进回收站、可恢复** |
| 永久删除 | **不使用**（本机硬安全策略禁止 `Remove-Item -Recurse -Force`） |
| 门禁判据 | **一字未改**：期望用例数、analyze 逐字校验、VIOLATIONS/OUT_OF_SET/PS1_ASCII/SITE_VERSION 全部原样 |
| 失败降级 | 止积是**证据性副产物**，失败只记 `CACHE_TRIM_RESULT=WARN_*` 并写日志，**绝不进入 `$failures`** |
| 保留份数 | 参数 `-KeepTestCacheCopies`，默认 2 |

## 4. 实现

### 4.1 新增 `reports\task51-gate-cache-trim.ps1`（纯 ASCII、CRLF、无 BOM、解析 0 错）

- 入参：`-TargetDir`（必填）、`-Keep`（默认 2）、`-TrashLauncher`、`-LogPath`。
- 选取：在目标目录下匹配 `build_moved_*` / `build_stale_*` 的**目录**（活缓存 `build` 不匹配），按**名称降序**（时间戳定长零填充 ⇒ 字典序即新到旧）排序，保留前 N 份，其余删除。
- 删除：`Start-Process -FilePath <launcher> -ArgumentList @('--', $abs) -WorkingDirectory $env:TEMP -Wait -PassThru -NoNewWindow`，判据 = 退出码 0 **且** 目标已不存在。
- **关键坑**：launcher 会拒绝「位于自身当前工作目录之内」的目标（`mavis-trash: refused to trash ... current working directory`），所以必须把 launcher 的工作目录设到 `%TEMP%`（项目外），否则项目内的删除会被静默拒绝。
- launcher 定位顺序：`-TrashLauncher` 显式参数 → `MAVIS_TRASH_LAUNCHER` 环境变量 → `%USERPROFILE%\.minimax\.minimax\bin` → `E:\Users\Duanyi\.minimax\.minimax\bin` → `Get-Command mavis-trash.cmd`；每个目录优先取 `mavis-trash-*.cmd`（受信任哈希版），再退回 `mavis-trash.cmd`。
- 脚本**不抛异常**：所有异常吞掉并转成 `CACHE_TRIM_*` 状态行。

### 4.2 `reports\task51-gate.ps1` 的挂钩（改动 4 处，全部为登记性改动）

1. `param` 增加 `[int]$KeepTestCacheCopies = 2`。
2. 挪走活缓存之后调用止积脚本，输出前缀 `CACHE_TRIM_LOG: `，异常路径写 `CACHE_TRIM_WARN=`。
3. 摘要 `summary.txt` 追加 `CACHE_TRIM_*` 行（仅追加证据行，**不进 `$failures`**）。
4. 写集白名单追加 `docs/b77-*`、`reports/b77-*`（登记性，避免本批台账触发 `OUT_OF_SET`）。

### 4.3 判别性测试（自造夹具）

「回收站通道可用」不能只靠一次成功推断。测试分两层：

- **沙箱层**：`reports\b77-trim-probe\test_cache\` 下造 4 个假副本 → 跑止积脚本 `-Keep 2` → 实测**最旧 2 个进回收站、最新 2 个保留**（`CACHE_TRIM_TRASHED=2` / `FAILED=0` / `RESULT=OK`），随后沙箱整体回收。
- **真实门禁层**：在真实 `test_cache\` 里播 2 个**自造夹具** `build_moved_20200101-000001` / `-000002`（各含一个几字节标记文件）→ 跑真门禁 → 实测止积在真实跑批中触发、夹具被回收 ⇒「机制走不通 ≠ 功能不可行」的反面：**机制真的在跑批里生效**。

## 5. 已验证 / 推断 / 未验证

### 5.1 已验证（盘上实测）

- 沙箱探测：`CACHE_TRIM_TOTAL=4 / KEEP=2 / TRASHED=2 / FAILED=0 / RESULT=OK`，回收站回执 `mavis-trash: moved to trash:` 逐条出现，残留仅最新 2 份。
- 真实门禁跑批 A 的止积段：`CACHE_MOVED=…build_moved_20261209-195517`；`CACHE_TRIM_TOTAL=3 / KEEP=2 / ITEM=build_moved_20200101-000001 RESULT=TRASHED EXIT=0 / TRASHED=1 / FAILED=0 / RESULT=OK`。
- 门禁脚本改动后的装置健康：ASCII 扫描 `PS1_SCANNED=775 / PS1_NEW_NON_ASCII=0 / PS1_ASCII_VIOLATIONS=0`（基线 774 + 新增 1 个纯 ASCII `.ps1`，不构成违规）；`task51-gate.ps1` 与 `task51-gate-cache-trim.ps1` 均 **无 BOM / 0 个非 ASCII 字节 / 全 CRLF / `Parser::ParseFile` 0 错**。
- 真实门禁跑批 B 的止积段：`CACHE_TRIM_TOTAL=3 / KEEP=2 / ITEM=build_moved_20200101-000002 RESULT=TRASHED EXIT=0 / TRASHED=1 / FAILED=0 / RESULT=OK`；两个自造夹具**双双被回收**（回收后 `Test-Path` = False），`test_cache\` 里只剩 **2 份**陈旧副本 = 上限 N=2。
- **止积稳态已实测（连续两跑，非推断）**：跑批 A 后 `test_cache\` = `build`（活）+ 2 份副本；跑批 B 再新增 1 份后止积把总数压回 2 ⇒ 连续跑批**不再增长**，每跑一次门禁的净增从「+约 96 MB 永久堆积」变成「0」。
- 两跑批的终值均为 `GATE_VERDICT=PASS / GATE_FAILURES=0 / DESKTOP_TESTS=1654`（期望 1654）/ 五 analyze 全 VERBATIM / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0` / `SITE_VERSION_CHECK=PASS` / `STATUS_LINES=21` / `HEAD=3227d33` / `ANDROID_GATE=SKIP`；`STATUS_LINES` 由 20 变 21 是因为本批台账 `docs/b77-cache-trim-policy-20261209.md` 变成未跟踪文件，已由白名单 `docs/b77-*` 覆盖（`-like` 命中实测）⇒ `OUT_OF_SET` 仍为 0。

### 5.2 跑批终值（已回填，盘上实测）

- 跑批 A 终值：`RUN_AT=2026-12-09 20:03:00 / GATE_VERDICT=PASS / GATE_FAILURES=0 / DESKTOP_TESTS=1654 / DESKTOP_EXPECTED=1654 / DESKTOP_TEST_ATTEMPTS=1 / VIOLATIONS=0 / OUT_OF_SET=0 / PS1_SCANNED=775 / PS1_NEW_NON_ASCII=0 / PS1_ASCII_VIOLATIONS=0 / SITE_VERSION_CHECK=PASS / CACHE_TRIM_TOTAL=3 / CACHE_TRIM_KEEP=2 / CACHE_TRIM_TRASHED=1 / CACHE_TRIM_FAILED=0 / CACHE_TRIM_RESULT=OK / STATUS_LINES=21 / HEAD=3227d33 / ANDROID_GATE=SKIP`
- 跑批 B 终值（证止积稳态）：`RUN_AT=2026-12-09 20:11:27 / GATE_VERDICT=PASS / GATE_FAILURES=0 / DESKTOP_TESTS=1654 / DESKTOP_EXPECTED=1654 / DESKTOP_TEST_ATTEMPTS=1 / VIOLATIONS=0 / OUT_OF_SET=0 / PS1_SCANNED=775 / PS1_NEW_NON_ASCII=0 / PS1_ASCII_VIOLATIONS=0 / SITE_VERSION_CHECK=PASS / CACHE_TRIM_TOTAL=3 / CACHE_TRIM_KEEP=2 / CACHE_TRIM_TRASHED=1 / CACHE_TRIM_FAILED=0 / CACHE_TRIM_RESULT=OK / STATUS_LINES=21 / HEAD=3227d33 / ANDROID_GATE=SKIP`
- 止积后 `test_cache\` 终态：`test_cache\ = build(96,056,600 B) + build_moved_20261209-195517(96,056,600 B) + build_moved_20261209-200519(96,056,600 B)`

### 5.3 明确未做 / 未验证

- **未验证**：跑批 B 之后 `test_cache\` 的长期稳态占用只由本批两次跑批 + 沙箱推演，**未做跨会话长期观测**。
- **未做**：永久删除、清空回收站（属不可逆操作，由用户自行执行）。
- **未做**：R4 措辞澄清（「历史安装包 payload 一律不删」与「暂存目录可清理」的张力）——属改写铁律，仍是开放项。
- **未改**：任何 `apps\**` / `packages\**` 源码与测试文件；任何判据数字。

## 6. 台账与证据（全路径）

| 文件 | 内容 |
|---|---|
| `F:\soft\00selfmade\fluxlog\docs\b77-cache-trim-policy-20261209.md` | 本台账（自带全文） |
| `F:\soft\00selfmade\fluxlog\reports\task51-gate-cache-trim.ps1` | 止积脚本（新增） |
| `F:\soft\00selfmade\fluxlog\reports\task51-gate.ps1` | 门禁挂钩改动（4 处登记性改动） |
| `F:\soft\00selfmade\fluxlog\reports\b77-patch-gate.py` | 门禁补丁器（唯一锚点 + count==1 断言） |
| `F:\soft\00selfmade\fluxlog\reports\b77-update-ledgers.py` | 台账 + AGENTS §7 回写器 |
| `F:\soft\00selfmade\fluxlog\reports\b77-gate-runA-summary.txt` | 跑批 A 的 `summary.txt` 副本 |
| `F:\soft\00selfmade\fluxlog\reports\b77-gate-runA-cache-trash.txt` | 跑批 A 的止积日志 |
| `F:\soft\00selfmade\fluxlog\reports\b77-gate-runB-summary.txt` | 跑批 B 的 `summary.txt` 副本 |
| `F:\soft\00selfmade\fluxlog\reports\task51-gate\summary.txt` | 门禁摘要真源（跑批覆盖） |

## 7. 本轮工具坑（勿重试）

- launcher 拒绝「目标在其 cwd 之内」的路径 ⇒ 脚本内调用必须 `Start-Process -WorkingDirectory %TEMP%`（项目外），否则项目内删除被静默拒绝。
- 门禁跑批会覆盖 `reports\task51-gate\summary.txt` 与 `desktop.test.txt` ⇒ 每次跑批后必须先拷贝保全副本。
- 门禁跑批会在 `test_cache\` 留下新的 `build_moved_<ts>`（这是被测行为本身）⇒ 核对残留时要把「本次跑批新产生的副本」与「真正堆积的旧副本」分开算。
- 本机硬安全策略禁止 `Remove-Item -Recurse -Force`，且禁止用脚本/封装/.NET API 绕过 ⇒ 一切删除走 launcher；`.ps1` 内不要出现 `Remove-Item`。
- 回收站与目标同卷 ⇒ 删除后 F: 可用空间**不升反微降**，别误判成「没删掉」。

## 8. 下一会话指引

1. 先读本文件与 `F:\soft\00selfmade\fluxlog\AGENTS.md`（§2 铁律、§5 工具坑、§7 快照）。
2. 止积策略已落地并实测生效，**不要重复改**；若要调保留份数，改 `-KeepTestCacheCopies`（默认 2）即可，判据不动。
3. 剩余开放项见 §5.3（永久删除/清空回收站属用户操作；R4 措辞待裁决）。
4. 门禁真源命令：`& 'F:\soft\00selfmade\fluxlog\reports\task51-gate.ps1' -ExpectDesktopTests 1654`（复跑必须带当轮期望值，精确等值比较）。
