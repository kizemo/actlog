# B57 计划 · Android 打包 + 模拟器测试环境（2026-12-04 立项）

> 工程批（首批「可行性棒」）：控制器持台账与门禁，`apps\**` / `packages\**` 的任何改动一律派 worker（R1）。
> 本棒只求**能在模拟器上装起来、跑起来、被脚本判绿**，不做对外分发。

## 1. 现状实测（本轮盘上回读，2026-12-04 夜）

| 项 | 实测值 | 取法 |
|---|---|---|
| git | `HEAD=30e412d`，工作树 `DIRTY_LINES=0`，`origin/main...HEAD = 0 0` | `git log -1` / `git status --porcelain` / `rev-list --left-right --count` |
| 唯一分发包 | `release\actlog-Setup-1.2.15_20261204-124550.exe`，23,077,075 B（顶层 exe=1） | `Get-ChildItem release -Filter *.exe` |
| 版本号 | `apps\desktop\pubspec.yaml` → `version: 1.2.15+12` | `Select-String '^version:'` |
| 平台目录 | `apps\desktop` 下只有 `windows\`（`.dart_tool` `.idea` `assets` `build` `lib` `test` `windows`）⇒ **无 `android\`** | `Get-ChildItem -Directory` |
| Android SDK | `C:\Tools\android` 下**只有** `platform-tools\` + `platform-tools.zip` ⇒ `cmdline-tools` / `platforms` / `build-tools` / `emulator` / `system-images` / `licenses` 全缺 | `Get-ChildItem C:\Tools\android` |
| adb | 可用：`C:\Tools\android\platform-tools\adb.exe`（1.0.41 / 37.0.1） | `adb version` |
| 环境变量 | `ANDROID_HOME=[]`、`ANDROID_SDK_ROOT=[]` 均空；`JAVA_HOME=C:\Program Files\Microsoft\jdk-21.0.13.21-hotspot\`（OpenJDK 21.0.13 LTS） | 进程内取值 |
| Flutter | 3.47.9 stable / Dart 3.13.7，**不在 PATH**，须全路径 `F:\soft\flutter\flutter\bin\flutter.bat` | `flutter --version` |
| `flutter doctor` | Android toolchain `[X] cmdline-tools component is missing` | `flutter doctor` |
| 虚拟化 | `Win32_OptionalFeature Name='HypervisorPlatform' InstallState=1`（**WHPX 已启用**）；`HyperVisorPresent=True` | `Get-CimInstance Win32_OptionalFeature` |
| 模拟器 | `emulator.exe` MISSING；`%USERPROFILE%\.android\avd` 不存在 ⇒ 零 AVD | `Test-Path` |
| 代码风险 A | `apps\desktop\lib\src\desktop_shell.dart` 直接 `import 'package:window_manager/legacy.dart'` 与 `tray_manager/legacy.dart`，并调用 `windowManager.*` / `trayManager.*` ⇒ Android 上必 `MissingPluginException` | 源码 |
| 代码风险 B | `packages\core_db\lib\src\connection.dart` 用 `NativeDatabase(...)` / `NativeDatabase.memory(...)`，依赖 `sqlite3 ^3.9.0`；`core_db` 是**纯 Dart 包** ⇒ 不能把 Flutter 插件塞进它 | 源码 + pubspec |
| 代码风险 C | 依赖含 `flutter_local_notifications` ⇒ Android 侧需 core-library desugaring + `POST_NOTIFICATIONS`（13+） | `pubspec.yaml` |
| 历史规划 | `docs\开发计划.md` P6-2「Android 打包（签名 + apk/aab），验收=真机安装启动正常」、G6 双端一致、第 5 章「Android 真机安装 apk 验收（不只靠模拟器）」 | 计划原文 |

**结论**：本机是「只有 adb、没有 SDK」的空地。硬件加速前提（WHPX）已经具备，缺的全是可下载的组件。

## 2. 目标与非目标

**目标（本轮 4 条）**

1. 补齐 Android 构建工具链，`flutter doctor` 的 Android toolchain 由 `[X]` 变 `[√]`。
2. `apps\desktop` 长出 `android\` 平台工程，产出**可安装的测试 APK**（`1.2.15+12`，与 Windows 同版本号）。
3. 建一个**可重复启停的模拟器**（x86_64 + WHPX），并用脚本完成「装包 → 启动 → 取帧 → 判无崩溃」闭环。
4. 全程不碰 Windows 出货口径：门禁 desktop **1445** / core_data 363 / core_db 177 / core_domain 94 不回退，`release\` 顶层 exe 仍为 1。

**非目标（明确不做，避免范围失控）**

- 不做正式签名 / keystore / AAB / 上架；release APK 沿用 debug 签名，标注**仅测试**。
- 不新建 `apps\mobile`、不抽 `packages\ui`（架构棒另立，见 C1）。
- 不做双端同步（G6）、不做 Android 通知/提醒的功能验收，只验「不崩、能进主界面」。
- 不抬版本、不重出 Windows 包、不做 tag / GitHub Release / 站内替换（R3 / R8）。
- 不把任何 Android 产物写进 `release\` 顶层（放 `release\android\`，并写 `DO-NOT-SHIP.txt`）。

## 3. 关键裁决

- **C1 壳路线 = A（在 `apps\desktop` 增加 `android\` + 移动壳隔离）**。理由：① 现有 UI 全在 `apps\desktop\lib`，B 路线（`packages\ui` + `apps\mobile`）要先做一次大规模搬迁，首棒风险与工时都翻倍；② A 路线能在一棒内拿到「装得上、跑得起来」的真证据，B 路线的前提（Android 能跑）反而由 A 先证；③ 目录命名瑕疵可接受，`docs\开发计划.md` 的 `apps\mobile` 设想留到架构棒再落地，届时 `apps\desktop\android` 可直接迁出。
- **C2 版本口径**：沿用 `version: 1.2.15+12`，`versionName=1.2.15` / `versionCode=12`，不额外抬号 —— 本棒产物是测试件，不是新版本。
- **C3 数据库**：`sqlite3_flutter_libs` 只加在**应用层**（`apps\desktop`），不加进 `packages\core_db`（纯 Dart 包引 Flutter 插件会污染 core_db 的测试面）。加之前先查清 Windows 包内 `sqlite3.dll` 的现有来源，避免 Android 修复把 Windows 打包搞出双份 dll。
- **C4 桌面插件隔离**：`window_manager` / `tray_manager` 必须收敛到 Windows 分支（运行时判定 + 条件导入），保证 Android 的编译单元与冷启动路径**零引用**。
- **C5 取帧姿势**：模拟器不用窗口抓屏（避开锁屏 / 前台 / DWM 一整套坑），一律 `adb exec-out screencap -p`；模拟器窗口可以最小化甚至 `-no-window`，证据链不受影响。
- **C6 边界**：SDK 与 AVD 属**系统工具状态**，留在 `C:\Tools\android` 与 `%USERPROFILE%\.android`（不入仓、不算项目文件，R7 的项目产物边界不含工具链）；**证据与产物**一律落项目内 `reports\b57-android\`、`release\android\`。
- **C7 分流**：Android 首批只做「模拟器可行性」，`docs\开发计划.md` 写的「真机安装验收」不在本棒，另行立项。

## 4. 棒次与写集

| 棒 | 内容 | 执行者 | 写集 | 通过判据 |
|---|---|---|---|---|
| **E1** | 装 cmdline-tools + platforms + build-tools + emulator + system-image；设 `ANDROID_HOME`；`sdkmanager --licenses` | 控制器（环境操作，不碰 `apps\**`） | `C:\Tools\android\**`（系统路径）、`reports\b57-android\*` | `flutter doctor` Android toolchain `[√]`；`sdkmanager --list_installed` 四件齐；`emulator -accel-check` 明确 WHPX 可用 |
| **W1** | Android 目标接入：`flutter create --platforms=android .` + Gradle/Manifest 配置（compileSdk、minSdk、desugaring、`POST_NOTIFICATIONS`、applicationId） | worker | `apps\desktop\android\**`、`apps\desktop\.metadata`、必要时 `apps\desktop\pubspec.yaml`、**`reports\b57-android\w1\*`（证据行，R1 显式追加）** | `flutter build apk --debug` → `BUILD_EXIT=0` 且 apk 存在；非 `android\` 的既有文件零改动（逐文件 diff 自证） |
| **W2** | 启动隔离：`main.dart` 按平台选壳；新增移动壳；`desktop_shell.dart` 只在 Windows 生效 | worker | `apps\desktop\lib\src\main.dart`、新增 `lib\src\mobile_shell.dart`（名字以 worker 读码后定）、`lib\src\desktop_shell.dart` | Android 冷启动无 `MissingPluginException`；`flutter analyze` 逐字 `No issues found!`；desktop 测试 **≥1445** 且不降 |
| **W3** | 数据库落地：应用层加原生 sqlite3 库、数据目录走 `path_provider`、首次建库冒烟 | worker | `apps\desktop\pubspec.yaml`、`packages\core_db\lib\src\connection.dart`（仅当必须）、`apps\desktop\lib\**` | 模拟器上建库/写读成功（`adb logcat` 有自证日志）；Windows `flutter build windows --release` 后 payload 内 `sqlite3.dll` 仍为 1 份 |
| **V1** | 建 AVD + 启停脚本 + 装包启动取帧 | 控制器 | `reports\b57-android\*`、`reports\task51-gate.ps1`（仅白名单登记） | `BOOT_COMPLETED=1`；`INSTALL_EXIT=0`；`pidof <pkg>` 有 PID；帧非空白；`FATAL EXCEPTION` 0 条 |
| **G1** | 新门禁 `reports\b57-android-gate.ps1` + 负控自证 | 控制器 | `reports\b57-android-gate.ps1` | 正样本 PASS；**故意造坏（错包名 / 错 AVD）必须判红** |
| **D1** | 全量 Windows 门禁回归 + 台账 + handoff | 控制器 | `docs\b57-plan.md`、`docs\handoff-b57-*.md`、`AGENTS.md` §7、`reports\b57-android\*` | `GATE_VERDICT=PASS`、1445/363/177/94、`OUT_OF_SET=0` |

**顺序**：E1 → W1 → （W2 → W3 串行，避免 `main.dart` 写集重叠）→ V1 → G1 → D1。E1 与 W1 不可并行（W1 的构建必须等 SDK 就位）。

## 5. 派工契约（worker 必读，逐条硬约束）

1. **只改声明写集**；写集外的文件即便「顺手能改好」也不许动，发现必须改就停手回报。
2. **`flutter create` 污染护栏**：执行前后各取一次 `git status --porcelain`；除 `android\`（新增）与 `.metadata` 外，任何被改写的文件必须 `git checkout --` 还原并写进报告。特别是 `README.md`、`.gitignore`、`pubspec.yaml`。
3. **禁 git 写操作**（不 commit / 不 push / 不 tag），禁删文件（R4），禁装系统组件（E1 归控制器）。
4. **必须自跑**：`flutter analyze`（逐字 `No issues found!`）、`flutter test --reporter compact --concurrency 4`（desktop 基线 **1445**，只许 ≥ 不许 <）、`packages\core_*` 各自 `dart test`（363 / 177 / 94）。跑前先把 `apps\desktop\build\test_cache\build` 改名挪走（`Move-Item` 字面量绝对路径，禁删）。
5. **镜像变量同进程设**：`$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'`。
6. **报告格式**：改了什么（逐文件）→ 每道门禁的原始退出码与逐字结论 → 没验证的部分（诚实边界）→ 需要控制器裁决的点。

## 6. 判据矩阵（`reports\b57-android-gate.ps1` 要产出的键）

| KEY | 取法 | 期望 |
|---|---|---|
| `SDK_ROOT_OK` | 四个子目录存在性 | 1 |
| `SDKMANAGER_OK` | `sdkmanager --version` 退出码 | 0 |
| `DOCTOR_ANDROID` | `flutter doctor` 输出含 Android toolchain `[√]` | OK |
| `BUILD_EXIT` | `flutter build apk --debug` 退出码 | 0 |
| `APK_BYTES` | apk 文件长度 | > 0（记录实际值） |
| `APK_PKG` / `APK_VERSIONNAME` / `APK_VERSIONCODE` | `aapt2 dump badging <apk>` | 与 applicationId 一致 / `1.2.15` / `12` |
| `ACCEL` | `emulator -accel-check` | 含 WHPX 可用字样 |
| `BOOT_COMPLETED` | `adb shell getprop sys.boot_completed` | 1 |
| `INSTALL_EXIT` | `adb install -r <apk>` | 0 |
| `LAUNCH_PID` | `adb shell pidof <pkg>` | 非空 |
| `FATAL_COUNT` | `adb logcat -d` 匹配 `FATAL EXCEPTION` | 0 |
| `FRAME_BYTES` / `FRAME_COLORS` | `adb exec-out screencap -p` → PNG，`System.Drawing` 数色 | > 阈值且 ≥ 8 色（空白帧判红） |
| `WIN_GATE` | `reports\task51-gate\summary.txt` | PASS，1445/363/177/94 |
| `OUT_OF_SET` | 门禁输出 | 0 |

**判据自证（R5）**：脚本交付前必须有一轮**负控**——传入错误包名（或指向不存在的 AVD）时脚本必须判红并打印失败键；正负两轮都留证进 `reports\b57-android\`。

## 7. 复选框（只有控制器能打勾，等长替换 `- [ ] ` → `- [x] `）

- [x] T1 E1-1 下载并解压 cmdline-tools 到 `C:\Tools\android\cmdline-tools\latest`，`sdkmanager --version` 可用
- [x] T2 E1-2 安装 `platform-tools` / `platforms/android-36` / `build-tools/36.0.0` / `emulator` / `system-images/android-36/google_apis/x86_64`（本机包 ID 为斜杠格式；实装版本 37.0.3 / 2.0.0 / 36.0.0 / 37.3.10 / 7.0.0）
- [x] T3 E1-3 设 `ANDROID_HOME`、`ANDROID_SDK_ROOT`（用户级持久化）与 `flutter config --android-sdk`；许可**无需手动接受**（工具链 24.0.0 的 `--licenses` 已废弃，安装自动生成 `licenses\`，doctor 报 `All Android licenses accepted`）
- [x] T4 E1-4 `flutter doctor` Android toolchain `[√]` + `emulator -accel-check` 判 WHPX（原始输出留证）
- [x] T5 W1-1 `flutter create --platforms=android .` 后逐文件 diff，非 `android\` 改动全部还原
- [x] T6 W1-2 Gradle/Manifest 配置落地：applicationId / compileSdk / minSdk / desugaring / `POST_NOTIFICATIONS`，取值逐条记入报告
- [x] T7 W1-3 `flutter build apk --debug` → `BUILD_EXIT=0`，apk 路径与字节数留证
- [x] T8 W2-1 启动隔离落地，Android 冷启动无 `MissingPluginException`（logcat 原文留证）
- [x] T9 W2-2 Windows 侧四包测试不回退（1445/363/177/94）
- [x] T10 W3-1 数据库落地，模拟器上建库/写读自证日志命中
- [x] T11 W3-2 Windows `--release` 构建后 payload 内 `sqlite3.dll` 仍为 1 份（不重复、不缺失）
- [x] T12 V1-1 AVD 创建 + 启停脚本，`BOOT_COMPLETED=1` 可重复两次
- [x] T13 V1-2 装包 / 启动 / 取帧 / logcat 四判据全绿
- [x] T14 G1-1 新门禁脚本 + 负控自证（正样本 PASS、坏样本必红）
- [x] T15 D1-1 全量 Windows 门禁回归 PASS，`OUT_OF_SET=0`
- [x] T16 D1-2 台账：`AGENTS.md` §7 立项行 + `docs\handoff-b57-*.md`

## 8. 风险与回退

| 风险 | 触发信号 | 处置 |
|---|---|---|
| `dl.google.com` 下载慢/断 | `sdkmanager` 卡 0% 或超时 | 重试 → 换官方镜像源 → 最后手动下载 zip 解压校验（不臆造镜像地址，先用实测能通的） |
| WHPX 虽 Enabled 但模拟器仍报不可用 | `emulator` 报 `WHPX is not installed/usable` | 查 Hyper-V 与 WHPX 共存；退 `-accel off`（极慢，仅验装机），并把「真机」列为后续棒 |
| `flutter create` 覆盖既有文件 | `git status` 出现 `README.md` / `.gitignore` / `pubspec.yaml` 被改 | 护栏还原 + 报告；不许把生成物当成功 |
| Gradle 首次构建拉不到依赖 | `build apk` 卡 `Downloading` / 报 `Could not resolve` | 重试 + 保留缓存；仍失败则记录具体 artifact，再决定是否配镜像（不在计划里预置猜测） |
| 桌面插件在 Android 编译期就报错 | `build apk` 报 `window_manager` 相关符号/插件缺失 | W2 用条件导入把 Android 编译单元与桌面插件彻底隔开 |
| `sqlite3` 在 Android 无 `.so` | 运行期 `Failed to load dynamic library` | W3 加 `sqlite3_flutter_libs`；同时按 T11 验 Windows 不重复 dll |
| 中文在模拟器渲成方框 | 帧里 CJK 缺字 | 记录为已知限制；必要时随包字体（另立棒，不在本棒） |
| 竖屏 1080×2400 布局溢出 | logcat `RenderFlex overflowed` | 记录清单交产品棒，本棒只要求「主界面可见、不崩」 |
| 磁盘/时长超预算 | 下载 > 2 GB、AVD > 8 GB、单棒 > 3 h | 先只装单 API 级别镜像；把多 API 覆盖留后续 |

## 9. 体量与工期估算

- 下载：cmdline-tools ~150 MB + platforms ~60 MB + build-tools ~60 MB + emulator ~400 MB + system-image ~800 MB–1.2 GB ⇒ **约 1.5–2 GB**。
- 首次 Gradle 构建：10–20 min（依赖冷缓存）。
- 模拟器冷启动：1–3 min（WHPX）。
- 合计：**约 1 个工作日**（E1 半天含下载，W1–W3 各 1–2 h，V1/G1/D1 合计 2–3 h）。

## 10. 待裁决（交用户）

1. **是否批准 E1**：安装上述 SDK 组件（约 1.5–2 GB 下载 + 写 `C:\Tools\android`）—— 属系统级工具安装，须当轮明确同意。
2. **壳路线**：计划推荐 A（`apps\desktop\android` + 移动壳隔离），B（`packages\ui` + `apps\mobile`）留架构棒。若用户要求直接走 B，本计划的 W1–W3 需整体重写。

## 11. 证据索引（本轮已落 / 待落）

- **E1**：见 §1 与 §12；证据 `reports\b57-android\sdkmanager-list.txt`（667 行）/ `doctor-before.txt` / `doctor-after.txt` / `e1-install-summary.txt` / `e1-probe.txt`。
- **W1**：APK 指纹 `reports\b57-android\w3\c2-apk.txt`（232,317,383 B / SHA256 `A69F7DC3FEE2F25D1BAA1E4A5EB9407660E06737775EB008CDA6DFD4BB0FB275`）；构建日志 `w3\c1-build-apk.log`（`√ Built build\app\outputs\flutter-apk\app-debug.apk`）；控制器侧环境与写集护栏记录 `reports\b57-android\controller-b57-w1-env.md` / `controller-b57-w1-closeout.md`；W1 证据目录 `reports\b57-android\w1\`。
- **W2**：移动壳 `apps\desktop\lib\src\mobile_shell.dart`（5,716 B）/ `lib\src\app_paths.dart`（15,401 B）/ `lib\main.dart`；设备侧冷启动 logcat 与收口校验 `reports\b57-android\w2\` / `w2-closeout-verify.txt` / `w2-monitor.log`。
- **W3**：数据库自证 `reports\b57-android\w3\c5-selfcheck-logcat.txt`（`database.selfcheck=OK engine=sqlite/3.54.1 tables=23 … written=1 readback=1796409700325413 match=true`，二次启动 `readback=1796410327115744` 仍 `match=true`）；Windows `--release` payload 内 `sqlite3.dll` 恰好 1 份 `w3\c10-sqlite3-dll.txt`（1,731,072 B / SHA256 `35D811B31C933EE046DD05DA831B8F13FE66ED011FCB072D8F8BBE0EC2BB3F03`）；四包回归 `w3\c8-desktop-test.log`(+1456) / `w3\c9-core_data.log`(+363) / `w3\c9-core_db.log`(+177) / `w3\c9-core_domain.log`(+94) / `w3\c7-analyze.log`（逐字 `No issues found!`）；写集越界 `w3\c11-git-status.txt`（`VIOLATIONS=0` / `STASH_COUNT=0`）；报告 `w3\w3-report.md`。
- **V1**：开机可重复两次 `reports\b57-android\v1-boot-repeat.txt`（首次 105 s 见 `v1-boot-wait.txt`，`adb reboot` 后 31 s，`REPEATABLE_TWICE=True`）；AVD `actlogB57`（pixel_6 / 1080×2400 / 420dpi / x86_64 / android-36 google_apis 7.0.0），创建记录 `v1-avd-create.txt` / `v1-emulator.log` / 预检 `v1-preverify.md`。
- **G1**：设备门禁脚本 `reports\b57-android-gate.ps1`（11,962 B，纯 ASCII，J1–J6 全绿才 PASS，退出码 0=PASS / 1=FAIL）；好/坏样本对照 `reports\b57-android\gate\gate-good.txt` 与 `gate\gate-bad.txt`（好 PASS exit 0 / 坏 FAIL exit 1）；判据承重分析与三条「看似够用」判据被证伪的结论 `reports\b57-android\g1-negative-control.md`；帧 `gate\frame-good.png`（19 色）/ `gate\frame-bad.png`（13 色）/ 夹具 `gate\fixture-flat-white.png` / `gate\fixture-broken-header.png`；负控驱动 `negctl-run.ps1` / `negctl-console.txt`。
- **D1**：全量 Windows 门禁 `reports\task51-gate\summary.txt`（`RUN_AT=2026-12-05 03:08:18` / `GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `DESKTOP_TESTS=1456` / `CORE_DATA_TESTS=363` / `CORE_DB_TESTS=177` / `CORE_DOMAIN_TESTS=94` / 四包 analyze 逐字 `No issues found!` / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0`）；控制台 `reports\b57-android\d1-gate-console2.txt`（首跑 `d1-gate-console.txt` 为 PS1 ASCII 违规那次 FAIL）。
- **本批交接**：`docs\handoff-b57-20261205.md`（自包含全文：背景 / 目标 / 逐棒明细 / 已验证·推断·未验证 / 证据路径 / 工具坑 / 下一阶段建议）。

## 12. E1 执行记录（控制器 · 2026-12-05 凌晨 · **已完成**）

**本机工具链版本事实**（决定后续所有命令写法）

- `sdkmanager` 版本 **24.0.0**，启动即警告「已弃用，改用 `android` CLI」（`android.exe` 已在 `bin\` 下；`sdkmanager.bat` 仍可用）。
- **包 ID 分隔符已从分号改成斜杠**。本机 `--list` 与 `install` 一律用 `/`：`platforms/android-36`、`build-tools/36.0.0`、`platform-tools`、`emulator`、`system-images/android-36/google_apis/x86_64`。按老写法 `platforms;android-36` 取清单 **0 命中**（这不是包不存在，是格式变了）。
- 清单实测（`reports\b57-android\sdkmanager-list.txt`，667 行）：`platforms/android-36` = 2.0.0；`build-tools/36.0.0` = 36.0.0（另有 36.1.0 / 37.0.0）；`emulator` = 37.3.10；`system-images/android-36/google_apis/x86_64` = 7.0.0。镜像变体还有 `google_apis_playstore` / `aosp_atd` / `google_atd` / `default`，选 `google_apis`（可 root、不受 Play 签名限制）。

**镜像通道结论**

- `SDK_TEST_BASE_URL` 指向不可达地址时 `sdkmanager --list` 仍 exit 0 ⇒ 该变量在本版工具链上**不被采信**，无法把 sdkmanager 导到腾讯镜像。组件只能走 `dl.google.com`（实测 675 KB/s）。
- 腾讯镜像（3.4 MB/s）仅用于**直接下载 zip** 的组件：cmdline-tools 已走通并校验 sha1 = `967ec3b35648fec8bb5720e2745b04073767a1ce`，与官方 `repository2-3.xml` 记录的 `<checksum type="sha1">` 逐字一致。

**环境前置实测**

- `JAVA_HOME=C:\Program Files\Microsoft\jdk-21.0.13.21-hotspot\`（OpenJDK 21.0.13 LTS，`java -version` 可执行）。
- `C:\` 空闲 **97.3 GB**（Used 324.8 GB）。
- `ANDROID_HOME` / `ANDROID_SDK_ROOT` 初测为空，现已写入**用户级持久化**（`[Environment]::SetEnvironmentVariable(...,'User')` 回读 = `C:\Tools\android`），并 `flutter config --android-sdk C:\Tools\android`（CFG_EXIT=0）。

**安装结果（终态，INSTALL_EXIT=0）**

| 包 | 版本 | 落点 | 体积证据 |
|---|---|---|---|
| `platforms/android-36` | 2.0.0 | `C:\Tools\android\platforms\android-36` | `android.jar` 27,768,026 B |
| `build-tools/36.0.0` | 36.0.0 | `C:\Tools\android\build-tools\36.0.0` | `aapt2.exe` 5,423,200 B |
| `platform-tools` | 37.0.3 | `C:\Tools\android\platform-tools` | `adb.exe` 8,659,608 B |
| `emulator` | 37.3.10 | `C:\Tools\android\emulator` | `emulator.exe` 23,463,064 B |
| `system-images/android-36/google_apis/x86_64` | 7.0.0 | `C:\Tools\android\system-images\android-36\google_apis\x86_64` | `system.img` 4,415,553,536 B |

- 五件均带自己的 `package.xml` 元数据（逐条回读命中），`licenses\` 目录自动生成 1 份。
- `C:\` 空闲由 97.3 GB → **91.7 GB**（解压后 `.sdk` 下载缓存被清空，只余 9 个文件）。

**唯一失败点与修复**

- 首轮 `INSTALL_EXIT=1`，报 `Failed to extract package archive for platform-tools: ...\adb.exe`。根因不是下载链路，是 **`adb.exe` 被运行中的 adb 服务（PID 148096）独占**。`adb kill-server`（KILL_EXIT=0）释放后原样重跑即成功。
- 重跑**没有重新下载**：五件归档仍在 `C:\Tools\android\.sdk` 按 sha1 命名的对象里（系统镜像对象 1,895,447,397 B 等），第二轮直接进入 `Unzipping`，从启动到 `EXIT_CODE=0` 约 100 秒。
- 副产物：`sdkmanager` 进度条按 `\r` 刷屏，两轮日志原始体积 284,161,317 B。已按 R4 **不删除**、整体挪入 `reports\b57-android\raw\`，另生成去进度条的精简证据 `e1-install-summary.txt`（102,923 B / 138 行）。

**判据实测（四个 KEY 全绿）**

- `flutter doctor -v`：`[√] Android toolchain - develop for Android devices (Android SDK version 36.0.0)`，附 `Platform android-36, build-tools 36.0.0` / `ANDROID_HOME = C:\Tools\android` / `ANDROID_SDK_ROOT = C:\Tools\android` / `Java binary at ...jdk-21.0.13...` / `All Android licenses accepted.`（DOCTOR_EXIT=0）
- `emulator -accel-check`：`WHPX(10.0.26300) is installed and usable.`，ACCEL_EXIT=0
- 可选功能回读：`HypervisorPlatform=1` / `Microsoft-Hyper-V-All=1` / `VirtualMachinePlatform=1`（1 = 已启用）
- 对比基线 `doctor-before.txt`：同一台机同一命令，安装前 `[!]` + `X Unable to locate Android SDK.` ⇒ 判据有鉴别力。

**证据已落**

| 文件 | 内容 |
|---|---|
| `reports\b57-android\doctor-before.txt` | 安装前 `flutter doctor -v` 原文：`[!] Android toolchain` + `X Unable to locate Android SDK.` + `Android SDK at C:\Tools\android`（DOCTOR_EXIT=0） |
| `reports\b57-android\doctor-after.txt` | 安装后 `flutter doctor -v` 原文（`[√] Android toolchain`，3,001 B，DOCTOR_EXIT=0） |
| `reports\b57-android\e1-probe.txt` | Java / 磁盘 / 用户环境变量 / 包名探针 |
| `reports\b57-android\e1-install-summary.txt` | 两轮安装的去进度条精简日志（102,923 B） |
| `reports\b57-android\raw\e1-install.log`、`raw\e1-install2.log` | 两轮安装原始日志（共 284 MB，仅留证，勿读全文） |
| `reports\b57-android\sdkmanager-list.txt` | 全量可用包清单 |
| `reports\b57-android\repository2-3.xml`、`sys-img-google_apis.xml` | 官方仓库清单（校验 checksum / 镜像变体用） |

**进度**：T1–T4 **全部转绿**，E1 棒收口。下一步按 §4 棒次表进 **W1**（`flutter create --platforms=android .` + Gradle/Manifest 配置 + `flutter build apk --debug`），属 `apps\desktop\**` 写集，须派 worker、控制器不直接改。

**W1 开工前必须先做的两件事（本棒实测得出）**

1. `flutter build apk` 首次会下载 Gradle distribution 与 Maven 依赖，`pub.flutter-io.cn` 镜像只管 Dart 包，Gradle 侧需另配（或接受从 `services.gradle.org` 直连的耗时）；建议开工先跑一次空 `flutter build apk --debug` 探路，把耗时与失败点记下来再改配置。
2. `platform-tools\adb.exe` 会再次被锁：任何后续 `sdkmanager` 操作前仍须先 `adb kill-server`。