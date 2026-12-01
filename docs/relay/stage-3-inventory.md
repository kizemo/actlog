# Relay Stage 3 · B39 出包 1.2.4（build + installer + 归档 1.2.3）

> 本文件在跑门禁**之前**先落盘，用于登记写集扩展（R1 要求「先显式追加一行并留档，不许默默改」）。
> 跑完后本文件补齐实测数字；所有数字当场盘上回读，不从摘要抄。

| 项 | 值 |
|---|---|
| 环次 | stage 3 / `max_stages = 6`（`current_stage=3`） |
| 本环会话 | `mvs_4ea6c24e1569476c936491c23e3313b4` |
| 锁 | `docs\relay\.relay.lock` holder = 本会话（stage 3），`prev_holder = mvs_04f0d48c192e4b5d95b6001f059176bf` |
| 目标 | 出 1.2.4 Windows 安装包；1.2.3 改名归档（R4 不删）；`release\` 顶层仅 1 个 exe |
| 判据 | plan §5 第 3 行 + C14 + AGENTS.md R3（分发禁令）/ R4（不删） |
| 上一链同号文件 | `docs\relay\stage-3-inventory.md`（B32 链所写，9,110 B）→ `Move-Item` 到 `docs\relay\stage-3-inventory.prev-chain-b32-20261201.md`（**未删除**，R4） |

---

## 0. 写集表（含**显式扩展行**，R1）

| # | 路径 | 性质 | 说明 |
|---|---|---|---|
| 1 | `release\actlog-Setup-1.2.4_*.exe` | 本环主产出 | 新包；`release\` 顶层最终仅此 1 个 exe |
| 2 | `release\actlog-Setup-1.2.3_20261130-205847.exe` → `reports\_release_archive_b39\` | 改名归档 | `Move-Item`，**不删**（R4） |
| 3 | `reports\b39-pkg-build.ps1` | 控制器装置 | 由 `reports\b38-pkg-build.ps1` 派生，只改版本 / 归档目录 / 包名过滤器 |
| 4 | `reports\b39-pkg-*.txt`（打包日志） | 控制器证据 | 打包过程 stdout 回执 |
| 5 | `reports\b39-fingerprint.txt` | 控制器证据 | 包指纹 + 构建树指纹 + 归档件回读 |
| 6 | `docs\relay\stage-3-inventory.md`（本文件） | 控制器台账 | 阶段结论 |
| 7 | `docs\relay\stage-3-patch-*.json` | 台账 CAS 补丁 | 经 `relay-ledger.ps1` 通道 |
| 8 | `docs\relay\next-relay-prompt.txt` | 控制器 | 已改写为 stage 4 版 |
| 9 | `docs\relay.json` | **仅经 `relay-ledger.ps1`** | 禁手改 |
| **10（扩展行）** | **`reports\task51-gate\summary.txt` + `reports\task51-gate\*.txt`（8 个 analyze/test 日志）** | **写集扩展 · 跑前登记** | **stage 2 的名义范围**：stage 2 的门禁测的是**抬版前**的树，对 1.2.4 已过期 ⇒ 本环必须复跑全量门禁。复跑必然重写这些产物，故按 R1 显式追加本扩展行，**未放宽任何阈值/白名单**（`reports\task51-gate.ps1` 本环零改动） |
| 11 | `apps\desktop\pubspec.yaml` / `apps\desktop\lib\src\app_version.dart` / `apps\desktop\test\task46_font_version_test.dart` | **worker 写集（R1）** | 版本抬升 `1.2.3+4 → 1.2.4+5`，由 worker 子会话 `mvs_589745a3ad6f4cc5b74fbc4c513166fa` 完成；**控制器零手写**（三路径均在门禁白名单内：`task51-gate.ps1` 第 303 / 582 / 583 行） |
| **12（扩展行）** | **`apps\desktop\test\b37_learning_display_test.dart` / `apps\desktop\test\b38_learning_alignment_test.dart`** | **写集扩展 · worker 写集（R1）** | **worker 1 实测发现**：两文件硬编码旧版本 `1.2.3+4`（`expect(kAppVersion,'1.2.3')` / `expect(kAppBuildNumber,'4')` / `expect(kAppVersionFull,'1.2.3+4')` / 正则 `^version:\s*1\.2\.3\+4\s*$`），抬版后**各红 1 例**（实测 `+11 -1` / `+8 -1`，`Expected: '1.2.3' Actual: '1.2.4'`）⇒ 不修则全量门禁必红 2 例，且属版本口径滞后而非功能回归。故按 R1 **显式扩写集**，交 worker 2（`mvs_ff5d601a598544e0abd190d6e53e72c3`）做**纯字面量同步**（`test(`/`expect(` 计数不变、断言强度不变）。两路径均在门禁白名单内（`task51-gate.ps1` 第 572 行 `'apps/desktop/test/*learning*'`；b37 另有第 614 行 `'apps/desktop/test/b37_*'`）⇒ **门禁白名单零改动** |

**控制器本环在 `apps\**` / `packages\**` 的手写行数 = 0。**

---

## 1. 跑前基线（盘上回读，2026-12-01 01:29）

| 项 | 值 | 来源 |
|---|---|---|
| `release\actlog-Setup-1.2.3_20261130-205847.exe` | 23,007,426 B | `Get-ChildItem release`（台账 AGENTS.md R3 记录的 B38 包） |
| `release\` 顶层 exe 数 | 1 | 同上（出包前状态） |
| 构建树 `data\app.so`（**抬版前、B38 遗留树**） | **9,814,920 B / sha16 `B4147B515BD33EEB`** / mtime 2026-11-30 20:58:34 | `apps\desktop\build\windows\x64\runner\Release\data\app.so` |
| `actlog.exe` 进程数 | 1 | 出包脚本会先停实例 |

**重编判据口径（监控修正，已坐实）**：`data\app.so` 的**字节数在本项目不是鉴别信号** —— AGENTS.md:63（B38）= 9,814,920 B / sha16 `B4147B515BD33EEB`；AGENTS.md:64（B37）= 9,814,920 B / sha16 `6AF80AD047609A25`；AGENTS.md:707（B37 收口）= 9,814,920 B / `6AF80AD047609A25` ⇒ **B37→B38 版本抬升时字节数完全相同，只有 sha16 变了**。
⇒ 本环判「确为重编」**只用 sha16**：B39 树 `data\app.so` 的 sha16 必须 ≠ `B4147B515BD33EEB`；字节数与 9,814,920 B 相等**不作否定依据**，须如实并列记录。启动器 `actlog.exe` 恒定，**不得作判据**（坑 110）。

---

## 2. 门禁复跑（**抬版后的树**，盘上回读 `reports\task51-gate\summary.txt`）

stage 2 的门禁测的是抬版前的树，对 1.2.4 已过期 ⇒ 本环复跑全量门禁：
`pwsh -NoProfile -ExecutionPolicy Bypass -File F:\soft\00selfmade\practilog\reports\task51-gate.ps1 -ExpectDesktopTests 1313`

```
GATE_VERDICT=PASS
GATE_FAILURES=0
DESKTOP_TESTS=1313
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
PS1_ASCII_VIOLATIONS=0
STATUS_LINES=60
HEAD=ac2baa4
AHEAD=4
RUN_AT=2026-12-01 01:38:26
```

| 判据 | 期望 | 实测（盘上） | 判定 |
|---|---|---|---|
| `GATE_VERDICT` | `PASS` | `PASS` | ✅ |
| `GATE_FAILURES` | `0` | `0` | ✅ |
| `DESKTOP_TESTS` | `1313` | `1313` = `DESKTOP_EXPECTED` | ✅ |
| `CORE_DATA_TESTS` | `266` | `266` | ✅ |
| `CORE_DB_TESTS` | `144` | `144` | ✅ |
| `CORE_DOMAIN_TESTS` | `91` | `91` | ✅ |
| 四包 analyze | 逐字 `No issues found!` | `VERBATIM` ×4 | ✅ |
| `VIOLATIONS` | `0` | `0` | ✅ |
| `OUT_OF_SET` | `0` | `0` | ✅ |
| `PS1_ASCII_VIOLATIONS` | `0` | `0` | ✅ |

- **缓存前置**：脚本自挪 `apps\desktop\build\test_cache\build` → `build_moved_20261201-013403`（`CACHE_MOVED=` 回执，**改名不删**，R2）。
- **门禁脚本零改动**：本环未改 `reports\task51-gate.ps1` 一行（阈值 / 白名单 / 规则全未动）⇒ §0 第 10 行只是「复跑必然重写产物」的**写集登记**，非判据放宽。
- **`STATUS_LINES=60`（stage 2 为 45）**：增量 = 本环 3 个 worker 改动的版本文件 + 2 个学习页测试文件 + `docs\b39-plan.md` 等既有未跟踪项；**`OUT_OF_SET=0` ⇒ 无一条越界**（b37/b38 两个测试文件命中白名单第 572 行 `'apps/desktop/test/*learning*'`）。
- **抬版未改用例数**：`DESKTOP_TESTS=1313` 与抬版前一致 ⇒ 版本字面量同步**未增删任何用例**（worker 侧 `test(`/`expect(` 计数亦逐文件守恒）。

---

## 3. 版本抬升（worker，R1）

| worker | 会话 | 写集 | 结果 |
|---|---|---|---|
| worker 1 | `mvs_589745a3ad6f4cc5b74fbc4c513166fa` | `pubspec.yaml` / `app_version.dart` / `task46_font_version_test.dart` | `1.2.3+4 → 1.2.4+5`；task46 `00:07 +6: All tests passed!`；task39（pubspec↔常量一致性）`+6` 绿；analyze `No issues found! (ran in 14.3s)`；三文件字节数不变（等长替换）、LF / 无 BOM / `print(`=0 |
| worker 2 | `mvs_ff5d601a598544e0abd190d6e53e72c3` | `b37_learning_display_test.dart` / `b38_learning_alignment_test.dart`（§0 第 12 行扩展） | 纯字面量同步 `1.2.3+4 → 1.2.4+5`；两文件 `00:22 +21: All tests passed!`（0 失败）；analyze `No issues found! (ran in 9.1s)`；`test(`/`expect(` 计数逐文件守恒（b37 1/76、b38 2/56）；b37 的 `4+4` 断言与「lib 下无 1.2.2 残留」检查**逐字未动** |

**worker 1 的发现（已由 worker 2 修复）**：两个学习页测试硬编码旧版本，抬版后实测各红 1 例（`Expected: '1.2.3' Actual: '1.2.4'`）⇒ 属版本口径滞后，非功能回归。

---

## 4. 出包（严格两步）

- 步骤 1：`flutter build windows --release`（在 `apps\desktop` 内）
- 步骤 2：`tools\build\make_installer.ps1 -Version 1.2.4`（**显式传参**，该脚本 `:16` 默认值仍是 `1.0.0`）
- 驱动：`reports\b39-pkg-build.ps1`（由 `reports\b38-pkg-build.ps1` 派生，**只改**版本 / 归档目录 `b38→b39` / 包名过滤器；实测 3,741 B / `NON_ASCII=0` / `BOM=False` / `CRLF=65` / 裸 LF=0）

**实测回执**（`reports\b39-pkg-build.txt`）：`BUILD_EXIT=0`（65.1s）→ `APP_SO_BYTES=9814920` → `APP_SO_SHA16=C2E93BD1A4DAD046` → `INSTALLER_EXIT=0`（makensis exit 0，NSIS-3 Unicode / Solid lzma / MZ / Nullsoft 0x66A7C，7z 复核通过）→ payload 36 文件 61,097,742 B、排除 6 个 userdata 隐私件 1,643,626 B → `PACKAGE_DONE=2026-12-01 01:40:19`。

---

## 5. 出包实测（**盘上回读**，2026-12-01 01:42 复核）

> 下列数字为**盘上独立回读**（`Get-FileHash` + `Get-Item`），不采信打包脚本自述；回读脚本输出与 `reports\b39-fingerprint.txt`（2,198 B / sha256 `6DA6C114E817E020AE94B15DD7937663D767CDC8E10371EC3903876F458489A1`）一致。

| 项 | 值 |
|---|---|
| `data\app.so`（B39 构建树） | **9,814,920 B** / sha256 `C2E93BD1A4DAD04699CA0B3395378A40507F07964741F5D9723EB8E0ADE4498E` / sha16 `C2E93BD1A4DAD046` / mtime 2026-12-01 01:39:36 |
| 与 B38 树 sha16 `B4147B515BD33EEB` 比对 | **≠ ⇒ 确为重编** ✅（**只用 sha16 判重编**，见 §1 口径） |
| 新包文件名 | `release\actlog-Setup-1.2.4_20261201-013949.exe` |
| 新包字节数 | **23,006,194 B** |
| 新包完整 sha256 | `CE438B55F13A15753F1DA678A8BD08B5E9F00C0702408937EEDB01BCEBC6F244` |
| 新包 sha16 | `CE438B55F13A1575`（mtime 2026-12-01 01:40:19） |
| 归档件（1.2.3） | `reports\_release_archive_b39\actlog-Setup-1.2.3_20261130-205847.exe` = **23,007,426 B** / sha256 `E6D8C745859541EF4C8B3B282500BAD6A47B53201175A6F8CDCE2A0BA4375F18` / sha16 `E6D8C745859541EF` ⇒ 与 B38 源包**逐字节同源**，改名移动未损坏 ✅ |
| `release\` 顶层 exe 计数 | **1**（顶层仅 `actlog-Setup-1.2.4_20261201-013949.exe`；硬判据「顶层恰好 1 个 exe」满足） |
| 出包装置指纹 | `reports\b39-pkg-build.ps1` = 3,741 B / sha256 `CA37DCA29681A090DD4A7820FD953B2DE8B8BAC932F729E08860869E51677AD7` |

**必须并列记录的事实（字节数无鉴别力）**：B39 构建树 `data\app.so` = **9,814,920 B**，与 B38 树（B38 遗留树，同为 9,814,920 B）**字节数完全相同**，但 sha16 由 `B4147B515BD33EEB` 变为 `C2E93BD1A4DAD046` ⇒ 本项目字节数跨版本恒定，**只有 sha16 具备鉴别力**；据此判「确为重编」成立。
同理，新安装包 23,006,194 B 与 1.2.3 包 23,007,426 B 相差 1,232 B（NSIS 压缩流与内嵌文件差异），**字节数不作「是否新编」的判据**。

**归档（不删，R4）**：`release\actlog-Setup-1.2.3_20261130-205847.exe` 经 `Move-Item` 改名归档到 `reports\_release_archive_b39\`（`ARCHIVE_EXE_COUNT=1`，源文件已不在 `release\` 顶层）；`release\` 下 8 个历史 `payload_*` staging 目录**保留不删**（R4，硬判据只管顶层 exe 计数）。

---

## 6. 诚实边界（本环不做 / 未验证）

- **不装机**：装机 + 真机取证属 stage 4（`reports\b39-install\*`、`reports\b39-frames\*.png`）。
- **不发布**：站内替换 / GitHub Release / git commit / push / tag 全属人工验收点，本环一律不做（C15）。
- **不改台账真源行**：`AGENTS.md` R3 分发禁令行 / §7 状态快照 / R2 基线属 stage 5 写集，本环不碰。
- **不勾 `docs\b39-plan.md` §5.1 的复选框**：该文件归 stage 5 写集（plan §5 第 5 行），避免双写者竞态（stage 2 同此口径）。

---

## 7. 收口交接（stage 4 已起）

| 项 | 值 |
|---|---|
| 本环最终判定 | **PASS** —— 抬版后全量门禁 PASS + 1.2.4 包已生成并盘上回读 + 1.2.3 已改名归档 + `release\` 顶层恰好 1 个 exe |
| 台账最终 sha256 | `7E61749190457E022BAABB2D69001CCCC4E938363BC913DD33B4732AAA12D4D7`（`docs\relay.json`：`status=running` / `current_stage=4` / `stages=3` / `sessions=3` / `notes=1` / `next_session_id=mvs_12f64afc35d441e0b7a4b36ad840ab9a`） |
| 台账提交序列 | `append_stage(3)` → `stage_done(3)` → `next_session_id`，**三次独立 CAS commit**，每次先 `-DryRun` 再正式提交（append 与 done 不得同 patch）⇒ 全程 `reports\b39-ledger-commit.txt` 留痕 |
| 下一环会话 | `mvs_12f64afc35d441e0b7a4b36ad840ab9a`（stage 4 = 装机 1.2.4 + 真机取证，`model=minimax/MiniMax-M3`，workspace = 本仓库） |
| 锁 | `docs\relay\.relay.lock` holder = 上一环会话、`stage=4`、`title=relay-4-b39-install`、LIVE（ttl 1800s） |
| 下一环读什么 | `docs\relay\next-relay-prompt.txt`（stage 4 版全文，全路径） |
| 本环证据文件 | `reports\b39-fingerprint.txt`（2,198 B）、`reports\b39-pkg-build.txt`、`reports\b39-gate-run.txt`、`reports\b39-ledger-commit.txt`、`reports\task51-gate\summary.txt`、`reports\_release_archive_b39\actlog-Setup-1.2.3_20261130-205847.exe` |

**已知瑕疵（如实登记）**：锁文件里 `prev_holder` 因二次 `adopt`（补 `-Stage 4`）指向自身，而不再是上一环会话 id —— 原因见下：首次 `adopt` 漏传 `-Stage`，锁内 `stage` 仍为 3，与新属主实际阶段不符，用第二次 `adopt -Stage 4` 修正；`adopt` 无归属前置校验（脚本 `:144` 起），两次 adopt 都会把 `prev_holder` 覆盖为当时的 holder。**完整会话链以 `docs\relay.json` 的 `sessions[]`（stage1/2/3）+ `next_session_id` 为准**，锁的 `prev_holder` 仅作便利字段。
**另**：本环全程 **0 次 git 写操作**、**0 次对外发布**、**0 次删除文件**（1.2.3 与上一链同名台账均为 `Move-Item` 改名）。
