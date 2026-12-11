# B78 · 1.2.20+18 双端出包与局域网同步真机实测（2026-12-09）

## 0. 本轮触发

用户指令（2026-12-09 当轮）：读 `AGENTS.md` §2/§5/§7 与 `docs\b77-cache-trim-policy-20261209.md`、`docs\b76-release-cleanup-20261209.md`，掌握背景后按写集纪律接手下一批；并用非技术语言说明进度，**尤其说清「安卓版是否已完成」「PC ⇄ 安卓局域网同步是否已完成」；若已完成则升级版本号、分别打包发布 PC 与手机端安装包并实测**。

## 1. 动手前盘上回读（2026-12-09 本轮实测，非摘要转抄）

| 项 | 盘上读数 | 证据来源 |
|---|---|---|
| HEAD | `3227d33`（`feat(db): close out B71+B72 - snapshot list API and desktop snapshot settings`） | `git rev-parse --short HEAD` |
| 源码版本（改前） | `1.2.19+17` | `apps\desktop\pubspec.yaml:11` / `app_version.dart:9,12` |
| `release\` 顶层（改前） | 仅 `fluxlog-Setup-1.2.18.exe`（23,236,670 B）+ `_archive\` + `_candidate-1.2.19\` ⇒ `SITE_PKG_COUNT=1` | `Get-ChildItem release` |
| 手机已装包（改前） | `com.fluxlog.app`，`versionName=1.2.18` / `versionCode=15` | `adb shell dumpsys package com.fluxlog.app` |
| 手机网络 | `wlan0` = **192.168.1.166/24** | `adb shell ip -f inet addr show wlan0` |
| PC 网络 | **192.168.1.8/24**（接口「以太网」，Profile `kizemo`，`Private`） | `Get-NetIPAddress` / `Get-NetConnectionProfile` |
| 同步端口 | UDP **41337**（发现）+ TCP **41338**（HTTP 同步） | `packages\core_sync\lib\src\protocol.dart:19,22` |

## 2. 用户两问的事实判定

### 2.1 安卓版是否已完成？

**功能开发已完成**（B58/B61/B68 收口）。但改前手机上装的是 1.2.18+15，不含 2026-12-09 才实现的移动端第 6 个「同步」页签 ⇒ 必须重出 APK 装机才能实测。**本轮已出 1.2.20+18 并装机，手机上首次具备同步页**。

### 2.2 PC ⇄ 安卓局域网同步是否已完成？

改前状态：代码与单测完成（`core_sync` 38 例），**真实双机端到端未做**（`docs\b69-lan-sync-plan.md` 遗留第 ① 条原文「移动端 ⇄ PC 端真机联调未做」）。

**本轮已补上真机端到端，三关全通过**（详见 §5.5）。

## 3. 本轮裁决

1. **版本号**：`1.2.19+17` → **`1.2.20+18`**。1.2.19 系内部候选（B74 已裁决「暂不发布，保留候选包」），同号发布会与已装机的 `+17` 混淆；按 R4 候选包保留不删。
2. **写集**：版本号改动由 worker 子会话执行（R1，任务 `bg_32b335b8`），控制器只做构建、装机、实测、台账。
3. **APK 改单架构**：全架构 `flutter build apk --release` 三轮死锁在 `hooks_runner\cnativeapi\114f937d62`（NDK clang 0 CPU），改 `--target-platform android-arm64` 后 **2 分 36 秒一次通过**，定为后续出包口径。
4. **双机联调走探针路线**：PC 端 Flutter Windows 构建**不建 UIA 语义树**（`WM_GETOBJECT` + `SPI_SETSCREENREADER=1` 双路径实测均只有 1 个 `Pane`），无法脚本点「启动服务」⇒ 用 `reports\b78-sync-probe\probe.dart` 在进程内装配**生产代码**的 `SyncServer` + `DiscoveryResponder`；手机端用真实 App。探针落在 `reports\`（gitignore），不碰 `apps\`/`packages\`，守 R1。
5. **防火墙**：新增最小范围入站放行（仅 `192.168.1.0/24`，仅 UDP 41337 + TCP 41338），规则名 `fluxlog LAN sync (B78)` / `fluxlog LAN sync HTTP (B78)`；系统级可逆变更，不属项目写集。

## 4. 执行进度

- [x] 盘上回读现状（§1 表）
- [x] 防火墙放行（`RULES_CREATED=2`）
- [x] 版本号落笔 `1.2.20+18`（worker 改 6 文件，`flutter analyze` 逐字 `No issues found!`，版本测试 `+49` 全绿）
- [x] 构建 APK（arm64）+ Windows release
- [x] PC 出包 `make_installer.ps1 -Version '1.2.20'` + 本机静默装机
- [x] 手机装机（华为路径：`pm disable-user com.huawei.appmarket` ⇒ 装 ⇒ 两处人工确认 ⇒ **`pm enable` 已恢复**）
- [x] 双机端到端实测（发现 / 配对 / 数据同步 三关）
- [x] 站内发布 1.2.20（PC 包，见 §5.7）
- [x] 最终树门禁 `-ExpectDesktopTests 1654`（三跑，见 §5.6）
- [x] 台账回填

## 5. 实测结果

### 5.1 版本号（源）

`apps\desktop\pubspec.yaml:11` = `version: 1.2.20+18`；`apps\desktop\lib\src\app_version.dart:9,12` 同步。`b37:648` 的 `contains('1.2.2')` 已改 `RegExp(r'1\.2\.2(?!\d)')`，避免 1.2.20 误命中。

### 5.2 手机包

| 项 | 读数 |
|---|---|
| 产物 | `apps\desktop\build\app\outputs\flutter-apk\app-release.apk` → `release\fluxlog-android-1.2.20-arm64.apk`（字节一致） |
| 大小 | **41,689,828 B** |
| SHA256 / sha16 | `9A82865A1C8C1F5AD794DF4FD932B88667888ECFD589DB3D3EB118139E3D5EC0` / `9A82865A1C8C1F5A` |
| aapt2 | `versionCode='18' versionName='1.2.20'`，minSdk 24 / targetSdk 36 |
| 构建耗时 | 2 m 36 s（单架构 arm64） |
| 已知副作用 | 覆盖了 12-08 的 90,846,794 B 全架构包（未先留档）；`reports\b58-android\apk\*`、`reports\b62-w2\apk-*\*.apk` 仍有历史副本 |

### 5.3 PC 包

| 项 | 读数 |
|---|---|
| Windows 构建 | `build\windows\x64\runner\Release\fluxlog.exe` 475,648 B，`FileVersion=1.2.20+18`，`EXIT=0`（21:10:13→21:13:25） |
| 安装包 | `release\fluxlog-Setup-1.2.20.exe` **23,374,856 B** @ 21:14:55（NSIS-3 Unicode / LZMA solid；payload 40 文件 62,375,127 B） |
| SHA256 / sha16 | `DB0618C577BF05C91B3D1880F62B660B86CAACB0C54AA929AE3F47A5383FC40D` / `DB0618C577BF05C9` |

### 5.4 装机实测（两端均 PASS）

| 端 | 读数 |
|---|---|
| PC | `/S` 静默安装 `SETUP_EXIT=0` ⇒ `D:\Program Files\fluxlog\fluxlog.exe` 475,648 B / `FileVersion=1.2.20+18` |
| 手机 | `com.fluxlog.app` versionName=**1.2.20** / versionCode=**18** / lastUpdateTime=**2026-12-09 21:13:35** / primaryCpuAbi=**arm64-v8a** |

### 5.5 双机局域网同步端到端（三关）

探针（真实生产代码）：`DEVICE_ID=dev-hox4yab47n`、`MACHINE_CODE=RTEN-NUS3-6VU7-3JRN`、监听 TCP 41338 / UDP 41337，进程 705996（DB 为全新文件 `reports\b78-sync-probe\probe-20261209-212451.db`，未碰生产库）。

1. **发现 PASS**：手机同步页点「扫描」⇒ 列出 `FluxLog-PC / RTEN-NUS3-6VU7-3JRN · 192.168.1.8:41338`（UDP 41337 广播应答真实生效）。
2. **配对 PASS**：点设备行自动回填机器码 ⇒ 输入口令 ⇒ 点「配对」⇒「已配对的电脑」出现该设备（`还没有同步过`）。
3. **数据同步 PASS**：点「立即同步」⇒ 探针日志实测：
   - `SYNC_REQ ops=3 caller=dev-hovukt7vzd`
   - `SYNC_RES ok=true applied=3 conflicts=0 outgoing=0`
   手机端提示「本次应用 0 条」。

⇒ 手机 → PC 方向：**3 条变更全部落库成功、零冲突**。PC → 手机方向本轮 `outgoing=0`（探针用全新库，无 backlog 可下行）。

### 5.6 最终树门禁（`reports\task51-gate.ps1 -ExpectDesktopTests 1654`）

**第 1 跑**（`RUN_AT=2026-12-09 21:26:25`，日志 `reports\task78-gate-20261209-211959.log`）：

- 测试与静态检查**全绿**：desktop **1654** / core_data **363** / core_db **209** / core_domain **94** / core_sync **38**，五套 `analyze` 全 `VERBATIM`，`VIOLATIONS=0`。
- `GATE_VERDICT=FAIL`，`GATE_FAILURES=2`，两条都属**台账/打包层，不是代码**：
  1. `OUT_OF_SET=1` ⇒ `docs/b78-release-1.2.20-20261209.md`（本批新台账未登记白名单）；
  2. `SITE_VERSION_CHECK=FAIL` / `SITE_PKG_COUNT=2`（`release\` 顶层同时存在 1.2.18 与 1.2.20 两个 exe；b53 只 glob `release\*.exe`）。
- 修正（沿用 B75/B76 既有归档约定，零删除）：① 在 `reports\task51-gate.ps1` 白名单插入 `'docs/b78-*'` 并登记注释（`PS1_PARSE_ERRORS=0`、`BOM=False`、`LF=1545 CRLF=1545`、纯 ASCII）；② `Copy-Item` 1.2.18 到 `release\_archive\fluxlog-Setup-1.2.18.exe`（23,236,670 B 逐字节保留）+ 顶层原文件 `Rename-Item` 为 `fluxlog-Setup-1.2.18.exe.published-kept` ⇒ 顶层 exe 计数 = **1**。

**第 2 跑**（`RUN_AT=2026-12-09 21:33 起`，日志 `reports\task78-gate-r2-20261209-2133.log`）：

- `GATE2_EXIT=1`，`GATE_FAILURES=1`，唯一红项 = `SITE_VERSION_CHECK=FAIL`，`SITE_CHECK_REASON=the site version.json does not match the release package`（站点还停在 1.2.18，本地已是 1.2.20）。
- 其余全绿：`OUT_OF_SET=0`、`VIOLATIONS=0`、`PS1_ASCII_VIOLATIONS=0`、`SITE_PKG_COUNT=1`，desktop **1654** / **363** / **209** / **94** / **38**，五套 `ANALYZE=VERBATIM`。
- 该红项属**发布时序**：站内发布尚未执行；执行后由第 3 跑复判。

**第 3 跑**：`RUN_AT=2026-12-09 21:35 起`（日志 `reports\task78-gate-r3-20261209-2135.log`）——终值见 §7。

### 5.7 站内发布（PC 包，2026-12-09 21:34）

| 项 | 读数 |
|---|---|
| 发布说明 | `tools\publish\release-notes-1.2.20.txt`（538 B） |
| 命令 | `python tools\publish\publish_site_delta.py --release-exe release\fluxlog-Setup-1.2.20.exe --version 1.2.20 --notes tools\publish\release-notes-1.2.20.txt` |
| 日志 | `reports\b78-publish-1.2.20.log` ⇒ `[DONE] 1.2.20 published` |
| 发布前站点 | `site was at version 1.2.18` |
| 上传内容 | `version.json` 8,426 B（`study/software/version.json` 同字节 True）+ `fluxlog-Setup_1.2.20_x64-setup.exe` 23,374,856 B |
| 旧包归档 | 服务端改名 `fluxlog-Setup_1.2.18_x64-setup.exe.superseded-20261209-213411`（不删） |
| 回读校验（脚本内） | 两处 `version.json` md5 `111d3357e8d94136b88c1e5a56fa3593`；exe md5 `28c696a8f84f5c34080a0be565bfce6a` |
| 独立回读（本轮另跑） | `https://www.aiec.fun/fluxlog/version.json?_=1796823319` 与 `.../study/software/version.json?_=1796823319` 均 **HTTP 200 / 8,426 B / VERSION=1.2.20** |
| 访问口径 | `PUBLIC_BASE=https://www.aiec.fun/fluxlog`；服务端 `REMOTE_BASE=/var/www/wordpress/fluxlog` |

**APK 未上站**：`publish_site_delta.py` 只有 `--release-exe` 一个产物入口，无 APK 通道 ⇒ 手机包仅留在本地 `release\fluxlog-android-1.2.20-arm64.apk`，站内无下载口径（本条为代码限制，非本轮遗漏）。

## 6. 遗留与未验证（诚实边界）

1. **PC → 手机方向未现场取证**：探针库为全新文件，无下行 backlog ⇒ `outgoing=0`。该方向证据仍为 `core_sync` 38 例单测；要现场取证需在探针库预置数据后重跑一次。
2. **PC 端「启动同步服务」按钮未被点击**：Flutter Windows 构建无 UIA 语义树（`DESCENDANTS=1`，`WM_GETOBJECT` 与 `SPI_SETSCREENREADER=1` 两路径均失败）；服务由探针进程**装配生产代码**启动，因此「桌面同步页按钮 → 服务启动」这一段 UI 路径未验证。
3. **手造本地数据未成功**：今日页「点空时段 → 新建条目」面板反复报「标题不能为空」，标题填入后点「保存」仍未落库 ⇒ 上述 3 条 op 是手机 App 自身的待上行队列，**未逐条核验实体内容**。
4. **APK 仅 arm64**：x86 模拟器与 32 位真机未覆盖（全架构构建死锁）。
5. **APK 无站内发布通道**：仅 PC 包上站；手机包未提供下载链接（§5.7 末段）。
6. **git**：commit / push / tag / GitHub Release 未点名 ⇒ 未做（HEAD 仍 `3227d33`，工作树 18+ 项未提交）。
7. 手机端「立即同步」按钮在配对后被推到首屏外，需先上滑再点（坐标须现读现算）。

## 7. 最终读数

**门禁第 3 跑**（`RUN_AT=2026-12-09 21:40:39`，日志 `reports\task78-gate-r3-20261209-2135.log`，`GATE3_EXIT=0`）——发布后复跑，**全绿 PASS**：

- `GATE_VERDICT=PASS`，`GATE_FAILURES=0`
- `DESKTOP_TESTS=1654`（`DESKTOP_EXPECTED=1654`、`DESKTOP_TEST_ATTEMPTS=1`、`DESKTOP_TEST_RETRY=NONE`）/ `CORE_DATA_TESTS=363` / `CORE_DB_TESTS=209` / `CORE_DOMAIN_TESTS=94` / `CORE_SYNC_TESTS=38`
- 五套 `ANALYZE=VERBATIM`
- `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0`（`PS1_SCANNED=778`、`PS1_NEW_NON_ASCII=0`、`PS1_MISSING_FROM_BASELINE=0`）
- `SITE_VERSION_CHECK=PASS`；`SITE_PKG_COUNT=1`；`SITE_PKG=fluxlog-Setup-1.2.20.exe` 23,374,856 B / sha16 `DB0618C577BF05C9`，与本地构建、本地暂存、公网三方 SHA256 全一致
- `SITE_LOCAL_VERDICT=PASS` / `SITE_PUBLIC_VERDICT=PASS`；两个 `download.php` 均 `302` 且 `XLV=1.2.20`
- `HEAD=3227d33` / `AHEAD=0`；`ANDROID_GATE=SKIP`（未加 `-WithAndroid`，按默认关）

⇒ 第 1 跑的两条红（白名单、双 exe）与第 2 跑的一条红（站点版本滞后）**均已消除**，终态无例外项。

**本轮交付清单**：`release\fluxlog-Setup-1.2.20.exe`（已上站）、`release\fluxlog-android-1.2.20-arm64.apk`（本地，站内无通道）、本台账。