# B74 · 1.2.19 出包与装机验收记录

- 批次：B74
- 日期：2026-12-09
- 用户指令原话：「出1.2.19装机验收」
- 授权范围：抬版本 → 构建 Windows Release → 打 NSIS 安装包 → 本机静默装机验收
- **未授权项（本轮一律未做）**：`git tag`、GitHub Release、站内 aiecfun 替换、Android APK、任何分发动作

---

## 1. 版本抬升（1.2.18+15 → 1.2.19+16）

派工：worker W1，task `bg_6b5cc41e-1931-4bbf-94f6-c7eafe7661be` /
session `mvs_68baa54e7ee348b483e1328da285dca8`，
`model=custom_provider:provider-aa5659/deepseek-v4.1-flash-1017` / `effort=max`。
派工书：`docs/b74-dispatch-w1-version-1.2.19.md`。

### 1.1 六落点逐字现值（盘上回读）

| 文件 | 行 | 现值 |
|---|---|---|
| `apps/desktop/pubspec.yaml` | 11 | `version: 1.2.19+16` |
| `apps/desktop/lib/src/app_version.dart` | 9 | `const String kAppVersion = '1.2.19';` |
| `apps/desktop/lib/src/app_version.dart` | 12 | `const String kAppBuildNumber = '16';` |
| `apps/desktop/test/b37_learning_display_test.dart` | 633 / 635 / 642 | `expect(kAppVersion, '1.2.19')` / `expect(kAppVersionFull, '1.2.19+16')` / `version: 1.2.19+16` |
| `apps/desktop/test/b38_learning_alignment_test.dart` | 580 / 582 / 589 | 同口径三项 |
| `apps/desktop/test/b43_learning_seed_test.dart` | 128 / 129 | `version: 1.2.19+16` / `kAppVersion = '1.2.19'` |
| `apps/desktop/test/task46_font_version_test.dart` | 35 / 39 / 41 / 45 | `version: 1.2.19+16` / `1.2.19` / `1.2.19` / `1.2.19+16` |

`kAppVersionFull` 仍由 `'$kAppVersion+$kAppBuildNumber'` 推导，无新增硬编码。

### 1.2 改动的形状

```
 apps/desktop/lib/src/app_version.dart              |  4 ++--
 apps/desktop/pubspec.yaml                          |  2 +-
 apps/desktop/test/b37_learning_display_test.dart   | 16 ++++++++--------
 apps/desktop/test/b38_learning_alignment_test.dart | 14 +++++++-------
 apps/desktop/test/b43_learning_seed_test.dart      |  8 ++++----
 apps/desktop/test/task46_font_version_test.dart    | 18 +++++++++---------
 6 files changed, 31 insertions(+), 31 deletions(-)
```

增删对称 31/31，全部为版本字面量，无其它行被动。六文件 CR 字节数均为 0（LF 保持、无 BOM）。

### 1.3 W1 自验

```
00:19 +39: All tests passed!
EXITCODE=0
```

`test\*.dart` 下 `1.2.18` 命中数 **0**（`Select-String` 与 grep 双工具复核）。
写集外零字节改动：`pubspec.lock` 未变、`HEAD` 未变（`3227d330e709b4bba44c5ce1b8dad88b62a01f9a`）、未做任何 git 写操作。

### 1.4 W1 上报的口径冲突与裁决（控制器认可）

派工书要求「历史抬版注释链保留、末尾追加 `；B74 出包前抬版 1.2.19+16`」，但链尾当时是
`……B66 出包前抬版 1.2.16+13；本轮出包前抬版 1.2.18+15；`。按字面追加会让 `1.2.18` 残留在三个
测试文件里，与「`test\` 下 0 命中」硬判据冲突。

W1 裁决：以硬判据为准，把链尾占位段替换为带批次名的 `B74 出包前抬版 1.2.19+16`，
`B43`/`Task 46`/`B49`/`B50`/`B52`/`B66` 各段历史逐字未动。
**代价**：`1.2.18+15` 这条历史记录不再出现在测试注释链里（它由 B68 抬升，证据
`docs/handoff-b68-20261208.md:38`、`:42`）。控制器接受该代价：0 命中是门禁判据，注释链是叙述。

---

## 2. 门禁白名单登记

脚本：`reports/b74-apply-gate-registration.py`（幂等，第二跑打印 `SKIP=ALREADY_REGISTERED`）。

```
BEFORE_BYTES=77716   BEFORE_SHA16=26A4D06C4C0974D9   BEFORE_CRLF=1480  BEFORE_LF=1480  BEFORE_NON_ASCII=0
AFTER_BYTES=78403    AFTER_SHA16=282795C4143DFEEF    AFTER_CRLF=1492   AFTER_LF=1492   AFTER_NON_ASCII=0
DELTA_BYTES=687
STATUS=WRITTEN
PY_EXIT=0
```

只新增两条模式（`docs/b74-*`、`reports/b74-*`）。六个版本文件无需新增：
`apps/desktop/pubspec.yaml`（:309）与 `apps/desktop/lib/src/app_version.dart`（:310）已在列表内，
四个测试文件由既有通配覆盖（`b37_*` :672、`b38_*` :813、`b43_*` :759、`task46_*` :367）。
判据、阈值、比较规则一律未动。

### 2.1 附带查明：`reports/` 不进版本库

`.gitignore:57` = `reports/`，实测：

```
git check-ignore -v reports/task51-gate.ps1        -> .gitignore:57:reports/
git check-ignore -v reports/b74-apply-gate-registration.py -> .gitignore:57:reports/
git ls-files --error-unmatch reports/task51-gate.ps1 -> error: did not match any file(s) known to git
```

含义：门禁脚本与登记脚本都**不在 git 索引里**，因此门禁的 `OUT_OF_SET` 判定看不到它们；
本轮 `git status --porcelain -uall` 只有六个版本文件（`M`）与 `docs/b74-dispatch-w1-version-1.2.19.md`（`??`）。

---

## 3. 构建

```
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'
$env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
cd apps\desktop; flutter build windows --release
```

```
Building Windows application...                                   139.4s
√ Built build\windows\x64\runner\Release\fluxlog.exe
BUILD_EXIT=0
```

`Got dependencies!` 由构建隐式触发；`pubspec.lock` 与工作树均无新增改动。

---

## 4. 打包

```
tools\build\make_installer.ps1 -Version '1.2.19' -OutDir 'release\_candidate-1.2.19'
```

```
generated           = 2026-12-09 13:59:33
version             = 1.2.19
makensis            = C:\Program Files (x86)\NSIS\makensis.exe
makensis_exit       = 0
payload_source_dir  = apps\desktop\build\windows\x64\runner\Release
payload_source_files= 44
payload_source_bytes= 63238381
payload_staging_dir = release\_candidate-1.2.19\payload_20261209-135903
payload_files       = 40
payload_bytes       = 62375127
excluded_count      = 4
excluded_bytes      = 863254
excluded_paths      = userdata\fluxlog_startup.log; userdata\fluxlog.db; userdata\fluxlog.db-shm; userdata\fluxlog.db-wal
out_file            = release\_candidate-1.2.19\fluxlog-Setup-1.2.19.exe
out_bytes           = 23375242
compression         = SOLID lzma
pe_mz_magic         = MZ
nullsoft_signature  = found at offset 0x648FC
sevenzip_details    = Type = Nsis; Method = LZMA:23; Solid = +; SubType = NSIS-3 Unicode
PACK_EXIT=0
```

隐私白名单生效：`userdata` 下的库文件与日志共 4 个（863,254 B）被排除，未进 payload。

### 4.1 包读数

| 项 | 值 |
|---|---|
| 路径 | `release\_candidate-1.2.19\fluxlog-Setup-1.2.19.exe` |
| 字节 | 23,375,242 |
| SHA256 | `11CB3D2032349E466EC0F117107C5A1CEE94745302F64B0BECA9FC41004FA44A` |
| sha16 | `11CB3D2032349E46` |

### 4.2 为什么落 `_candidate-1.2.19` 而不落 `release\` 顶层

`reports/b53-site-version-check.py` 要求 `release\` 顶层 `*.exe` 恰好 1 个，
且该包必须与站内暂存 + 公网两份 `version.json` 的 version/bytes/sha256/url 四项全部一致。
本轮站内仍是 1.2.18、且用户未授权站内替换，若把 1.2.19 放进顶层会立刻造成
`SITE_PKG_COUNT=2` 或四项失配 ⇒ `SITE_VERSION_CHECK=FAIL`。

该脚本自带的 remedy 原文即：「publish the release package to the site,
or move it out of release\ until it is published」。本轮照此执行：
候选包留在 `release\_candidate-1.2.19\`，`release\` 顶层继续只有 1.2.18 单包，门禁保持 PASS。

---

## 5. 装机验收

```
BEFORE_FILEVERSION=1.2.18+15
BEFORE_PRODUCTVERSION=1.2.18+15
BEFORE_BYTES=475648
RUNNING_BEFORE=1
PKG_BYTES=23375242
PKG_SHA256=11CB3D2032349E466EC0F117107C5A1CEE94745302F64B0BECA9FC41004FA44A
SETUP_EXIT=0
SETUP_SECONDS=6.8
AFTER_FILEVERSION=1.2.19+16
AFTER_PRODUCTVERSION=1.2.19+16
AFTER_BYTES=475648
AFTER_WRITTEN=2026-12-09 13:58:50
RUNNING_AFTER=0
```

- 安装器以 `/S` 静默执行，`ExitCode=0`，耗时 6.8 s，落点 `D:\Program Files\fluxlog\fluxlog.exe`。
- `FileVersion` / `ProductVersion` 双双从 `1.2.18+15` 变为 **`1.2.19+16`**。
- 字节数 475,648 与 1.2.18 相同，属预期：该 exe 是 Dart AOT 的 Windows stub，
  业务代码在 `data\app.so`，stub 尺寸不随版本变化。
- `AFTER_WRITTEN=2026-12-09 13:58:50` 早于安装时刻，属预期：NSIS 保留 payload 的原始写入时间戳，
  该值即构建产出时刻。
- `RUNNING_AFTER=0`：安装器先终止了运行中的旧实例（`RUNNING_BEFORE=1`），装完不自动拉起。

### 5.1 启动验证

```
PROC_COUNT=1
PID=59268
WORKING_SET_MB=183.1
STARTED=2026-12-09 14:00:10
```

新版本可正常启动并保持存活。

### 5.2 界面确认边界

本模型不能可靠读取像素，界面观感（版本号显示、布局、主题）由用户人眼确认。
判定"装机成功"的依据仅为上表的文件版本、字节数、退出码与进程存活四项运行时读数。

---

## 6. 门禁（最终树）

**主门禁装置**：`reports\task51-gate.ps1 -ExpectDesktopTests 1651`（控制器亲跑；脚本自挪 `apps\desktop\build\test_cache\build`）。

**§6.1 回填前跑批（四处台账写入之前的树）**：`RUN_AT=2026-12-09 14:06:13`，真源 `reports\task51-gate\summary.txt`（105 行）—— `GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `DESKTOP_TESTS=1651`（= `DESKTOP_EXPECTED=1651`，`DESKTOP_TEST_ATTEMPTS=1`，`DESKTOP_TEST_RETRY=NONE`，`DESKTOP_BASELINE=1401`，`DESKTOP_DELTA=250`）/ `CORE_DATA_TESTS=363` / `CORE_DB_TESTS=209` / `CORE_DOMAIN_TESTS=94` / `CORE_SYNC_TESTS=38`，五 analyze 全 `VERBATIM`（逐字 `No issues found!`），`VIOLATIONS=0` / `OUT_OF_SET=0` / `GATE_EXCLUDED=7`，`PS1_MODE=Check` / `PS1_SCANNED=773` / `PS1_NEW_NON_ASCII=0` / `PS1_RESOLVED=0` / `PS1_ASCII_VIOLATIONS=0`，`SITE_PKG_COUNT=1` / `SITE_PKG=fluxlog-Setup-1.2.18.exe` / `SITE_PKG_BYTES=23236670` / `SITE_PKG_SHA16=6EF3780A7D8AEE05` / `SITE_VERSION_CHECK=PASS`（站内 LOCAL＋PUBLIC 双腿四项 MATCH 全 1；两个 `download.php` 均 302 + `X-Latest-Version: 1.2.18`），`STATUS_LINES=8` / `HEAD=3227d33` / `AHEAD=0` / `GIT_EXIT=0`，`ANDROID_GATE=SKIP`。工作树 8 条全部落在白名单内：6 个版本文件（`M`）+ `docs/b74-dispatch-w1-version-1.2.19.md` + 本文件。

**§6.2 最终树复跑（四处台账 + 交接件回填之后 · 控制器亲跑）**：`RUN_AT=2026-12-09 14:19:27`（真源 `reports\task51-gate\summary.txt`）—— `GATE_VERDICT=PASS` / `GATE_FAILURES=0`；desktop **1651**（= `DESKTOP_EXPECTED=1651`，`ATTEMPTS=1`，`RETRY=NONE`，`BASELINE=1401`，`DELTA=250`）；core_data 363 / core_db 209 / core_domain 94 / core_sync 38；五 analyze 全 `VERBATIM`；`VIOLATIONS=0` / `OUT_OF_SET=0` / `GATE_EXCLUDED=7`；`PS1_SCANNED=773` / `PS1_NEW_NON_ASCII=0` / `PS1_ASCII_VIOLATIONS=0`；`SITE_VERSION_CHECK=PASS`（`SITE_PKG_COUNT=1`，`fluxlog-Setup-1.2.18.exe`，23,236,670 B，sha16 `6EF3780A7D8AEE05`）；`STATUS_LINES=11` / `HEAD=3227d33` / `AHEAD=0`；`ANDROID_GATE=SKIP`

**§6.3 判据自证**：`reports\` 被 `.gitignore:57` 整目录忽略（`git ls-files reports` 仅 1 条），故门禁脚本与白名单登记脚本都不在 git 索引内，`OUT_OF_SET` 看不到它们；summary 末段五行 `FP_*`（`AGENTS.md` 408,205 B / sha16 `C9FAF824F335A54E`、`handoff.md`、`progress.md`、计划、`task50-w2-report.md`）由 `Get-Fp` 实时计算、**只登记不断言**（`task51-gate.ps1:1483-1487`）⇒ 本轮改台账不会造成红灯。desktop 用例数不因抬版本而变化（1651 前后一致）；`release\` 顶层仍单包 1.2.18 ⇒ `SITE_VERSION_CHECK` 双绿。

---

**§6.3 pass-2 后交付树终跑（7 处占位符已归零）**：`RUN_AT=2026-12-09 14:25:44`（真源 `reports\task51-gate\summary.txt`，108 行，3,605 B）—— `GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `DESKTOP_TESTS=1651`（= `DESKTOP_EXPECTED=1651`，`ATTEMPTS=1`，`RETRY=NONE`，`BASELINE=1401`，`DELTA=250`）/ core_data 363 / core_db 209 / core_domain 94 / core_sync 38 / 五 analyze 全 `VERBATIM` / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0` / `SITE_VERSION_CHECK=PASS`（`SITE_PKG_COUNT=1`，`fluxlog-Setup-1.2.18.exe`）/ `STATUS_LINES=11` / `HEAD=3227d33` / `AHEAD=0`。`FP_AGENTS_MD=AGENTS.md|410291|7555CDA7DA406944`（= pass-2 后盘上真实字节）。**§6.2 与 §6.3 判据全同；差异只在四份 `.md` 的指纹**。`FP_*` 行由门禁自行登记、不参与断言，任何后续 `.md` 写入都会使其漂移，属正常。

## 7. 本轮明确未做

| 项 | 状态 | 原因 |
|---|---|---|
| `git commit` / `push` | 未做 | 未获点名 |
| `git tag v1.2.19` | 未做 | 未获点名 |
| GitHub Release | 未做 | 未获点名 |
| 站内 aiecfun 替换到 1.2.19 | 未做 | 未获点名 |
| Android APK 出包与装机 | 未做 | 未获点名；1.2.18 时移动端为终态 |
| 1.2.18 包归档 | 未做 | 顶层保持单包；候选包已隔离在 `_candidate-1.2.19\`，未产生第二个顶层包 |

`release\_archive\` 内 4 个历史 exe 仍未分发、未被触碰。