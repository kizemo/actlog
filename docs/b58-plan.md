# B58 计划 · Android 端「从能跑变成能用」+ 设备门禁接入（2026-12-05 立项）

> 工程批（第二批）：控制器持台账与门禁，`apps\**` / `packages\**` 的任何改动一律派 worker（R1）。
> B57 已把「Android 能装、能跑、能被脚本判绿」变成事实；B58 把「能跑」推进到「有真实界面、能收通知、门禁常驻」。

## 1. 现状实测（2026-12-05 盘上回读）

| 项 | 实测值 | 取法 |
|---|---|---|
| 仓库 HEAD | `30e412d`（B56 收口 commit），`origin/main...HEAD = 0 0` | `git log -1` / `rev-list --left-right --count` |
| 工作树 | **28 行未提交**（B57 全部产物：android 脚手架 19 文件 + `main.dart` + `app_paths.dart` + `mobile_shell.dart` + `b57_mobile_startup_test.dart` + `docs/b57-*` + `AGENTS.md`） | `git status --porcelain -uall` |
| 接力链 | `docs\relay.json` → `status=done / current_stage=6 / max_stages=6` ⇒ **无并行链在跑，无写集冲突** | `ConvertFrom-Json` |
| 唯一可分发包 | `release\actlog-Setup-1.2.15_20261204-124550.exe`（23,077,075 B / sha16 `7A953D5D1194CDC1`），顶层 exe = 1 | 盘上回读（B57 未动） |
| 版本 | `apps\desktop\pubspec.yaml` → `1.2.15+12` | `Select-String '^version:'` |
| Android 工具链 | 五件齐（platforms 36 / build-tools 36.0.0 / platform-tools 37.0.3 / emulator 37.3.10 / system-image android-36 google_apis x86_64 7.0.0） | B57 §12 |
| 设备门禁 | `reports\b57-android-gate.ps1`（11,962 B / 纯 ASCII），J1–J6 全绿才 PASS，好样本 PASS(exit 0) / 坏样本 FAIL(exit 1) | B57 §3.6 |
| 主门禁 | `reports\task51-gate.ps1`（57,334 B / CRLF / 非 ASCII 0），判据 desktop 1445、core_data 363、core_db 177、core_domain 94 | B57 §3.7 |
| 磁盘 | F 盘空闲 **17.7 GB**；C 盘空闲 **87.3 GB**（AVD 在 C 盘 userprofile） | `Get-PSDrive` |

**结论**：B57 的产物**已可用但未入库**（28 行全在工作树里）；设备门禁与主门禁目前是**两个互不相连的脚本**，「设备绿」还不是常规门禁的一部分。

## 2. 目标与非目标

**目标（4 条）**

1. **移动端首屏换成真实界面**：不再只有「应用名 + 数据目录路径」，而是能在手机上真正看 / 记的 ActLog 界面。
2. **通知能力在 Android 上可用**：`POST_NOTIFICATIONS` 运行时申请 + 本地通知初始化（Android 13+ 必须运行时申请，否则通知被系统静默丢弃）。
3. **设备门禁接入主门禁**：主门禁加 `-WithAndroid` 开关（**默认关**），开了以后「设备绿 / 设备红」直接进 `GATE_VERDICT`，不再靠人记得手工跑第二个脚本。
4. **arm64 出包**：当前只验过 x86_64 模拟器；本批至少要**出** arm64 包（真机验收取决于 §3 待裁决 Q3）。

**非目标（明确不做）**

- 不做 Windows 分发包、不抬版本、不做 tag / GitHub Release / 站内替换（R3）。
- 不做双端同步（G6）、不做账号体系。
- 不动 `packages\**`（schema FROZEN；域模型与库契约本批零改动）。
- **不删文件**（R4）：Gradle 缓存坏件、AVD 残留、临时 zip 一律改名归档。
- 桌面端**行为零改动**：现有 1445 条 desktop 测试必须逐条不回退。

## 3. 裁决（问卷已发 · 控制器按默认口径先行裁决，用户可覆盖）

| # | 问题 | 选项 | 影响面 | 本批裁决（2026-12-05） |
|---|---|---|---|---|
| Q1 | 壳路线 | A = 继续留在 `apps\desktop`（推荐） / B = 拆 `packages\ui` + `apps\mobile` | B 会让 B57 的隔离写法整体重写 | **A**（问卷未回，按默认口径执行） |
| Q2 | 手机端首版形态 | 手机版布局（底部导航 + 单列）/ 直接复用桌面整套 / 先做只读速览页 | 决定 W1 的写集与工时 | **手机版底部导航 + 单列** |
| Q3 | 真机 | 能接物理手机 / 暂只有模拟器 | 决定本批是否含真机验收 | **暂只有模拟器**（`adb devices` 仅 `emulator-5554`）⇒ 本批不含真机验收；arm64 包仍产出留证 |
| Q4 | git 写操作 | 收口后 commit + push（推荐）/ 只 commit / 先不提交 | 决定 D1 的收口动作 | **待 D1 前单独确认**（对外 push 属授权项，不自行执行） |

**裁决理由（Q1 = A）**：① A 增量、零桌面风险、可回退；② 计划 §2 非目标已写明「不动 `packages\**`」，B 路线需先改计划非目标 ⇒ A 与本批边界自洽；③ B57 的移动/桌面壳互斥分派（`main.dart` 的 `shellKindFor` / `dispatchShellStartup`）已在 `apps\desktop` 落成并通过设备门禁，A 不推翻既有事实。

> **可覆盖性**：以上为控制器按「明显判断直接执行、不可逆才问」口径的默认裁决，用户回问卷后可直接推翻；推翻 Q1/Q2 只需改本节 + §6 写集表，不影响已落地的 E1（门禁接入）与既有证据。
> **Q1 = A / Q2 = 手机版**下 W1 / W2 写集不重叠于 `main.dart` 的部分全部归入 `apps\desktop\lib\src\mobile\*`（见 §6）。

## 4. 棒次与写集

| 棒 | 内容 | 执行者 | 写集 | 通过判据 |
|---|---|---|---|---|
| **E1** | 设备门禁接入主门禁：主门禁加 `-WithAndroid` 开关 + B58 白名单登记；负控（开关开 / 关两态） | 控制器 | `reports\task51-gate.ps1`、`reports\b58-android\*` | 改后仍 `NONASCII=0` / `LFONLY=0` / 解析 0 错；关态 `ANDROID_GATE=SKIP` 且主门禁照常 PASS；开态设备红 ⇒ `ANDROID_GATE=FAIL` 且 `GATE_VERDICT=FAIL` |
| **W1** | 移动端真实界面（依 Q1 / Q2 定形态） | worker | 依 Q1 / Q2（见 §6 写集表） | Android 冷启动无异常；界面判据命中；desktop 测试 **≥ 1456** 且不回退 |
| **W2** | `POST_NOTIFICATIONS` 运行时申请 + 本地通知初始化 | worker | `apps\desktop\lib\main.dart` + 新增通知初始化文件 + `apps\desktop\test\b58_*.dart` | 13+ 模拟器上权限对话框可观测；通知初始化有正向日志标记；desktop 测试不回退 |
| **V1** | 设备端验收：装包 → 冷启动 → 取帧 → logcat；中文缺字核对 | 控制器 | `reports\b58-android\*` | J1–J6 全绿；帧内中文正常（非方框）；界面判据命中 |
| **G1** | 判据负控自证（好样本 PASS / 坏样本必红） | 控制器 | `reports\b58-android\*` | 好样本 `GATE_VERDICT=PASS` exit 0；坏样本 exit 1 且 ≥2 条判据同时判红 |
| **D1** | Windows 全量门禁回归 + 台账 + handoff + git 收口 | 控制器 | `docs\b58-plan.md`、`docs\handoff-b58-*.md`、`AGENTS.md` §7、`reports\b58-android\*` | `GATE_VERDICT=PASS`、desktop ≥1456 / 363 / 177 / 94、`OUT_OF_SET=0` / `VIOLATIONS=0` |

**顺序**：E1 →（Q1 / Q2 裁决）→ W1 → W2 → V1 → G1 → D1。W1 与 W2 写集重叠在 `main.dart` ⇒ **串行**。

## 5. 判据矩阵

| KEY | 取法 | 期望 |
|---|---|---|
| `GATE_VERDICT` | `reports\task51-gate\summary.txt` | `PASS` |
| `DESKTOP_TESTS` | 同上 | **≥ 1456**（B57 基线 1456，不回退） |
| `CORE_DATA_TESTS` / `CORE_DB_TESTS` / `CORE_DOMAIN_TESTS` | 同上 | 363 / 177 / 94 |
| `ANDROID_GATE` | 同上 | 关态 `SKIP`；开态 `PASS` |
| `ANDROID_GATE_EXIT` | 同上 | 开态 = 设备门禁脚本退出码（0 = PASS） |
| `OUT_OF_SET` / `VIOLATIONS` | 同上 | 0 / 0 |
| `PS1_ASCII_VIOLATIONS` / `PS1_NEW_NON_ASCII` | 同上 | 0 / 0 |
| `J1`–`J6` | `reports\b57-android\gate\gate-<label>.txt` | 全 PASS |
| `FRAME_DISTINCT_COLORS` | 同上 | ≥ 8（只挡「取帧损坏 + 纯色空屏」，**不声称**证明界面） |
| `NOTIFY_MARKER` | logcat（新增正向标记） | 命中 |

## 6. W1 / W2 写集表（已按 Q1 = A / Q2 = 手机版底部导航回填）

> 白名单登记在 `reports\task51-gate.ps1`（`docs/b58-*` / `reports/b58-*` 已登记）；`apps\desktop\**` 既有登记在册。**登记只改白名单，不改判据**。

| 文件 | 动作 | 棒 | 判据 |
|---|---|---|---|
| `apps\desktop\lib\src\mobile_shell.dart` | 首屏从「应用名 + 数据目录」换成真实界面框架（底部导航 + 单列） | W1 | Android 冷启动无异常；`mobile.ui.ready=OK` 日志标记命中 |
| `apps\desktop\lib\src\mobile\*.dart`（新目录） | 移动端各页（概览 / 记录列表 / 快速记一条 等）与移动端只读数据访问 | W1 | 只读复用 `packages\core_domain` / `core_data`，不改 `packages\**` |
| `apps\desktop\lib\src\notification_init.dart`（新文件） | 通知初始化 + `POST_NOTIFICATIONS` 运行时申请（Android 13+） | W2 | `notify.init=OK permission=granted\|denied` 标记命中；桌面端零行为变化 |
| `apps\desktop\lib\main.dart` | **仅**接线：Android 分支调用通知初始化 | W2 | 桌面 `startDesktop` 分支逐字未改 |
| `apps\desktop\test\b58_*.dart`（新文件） | 界面 / 通知单元测试 | W1+W2 | desktop 全量 ≥ **1456** 且不回退；四包 analyze 逐字 `No issues found!` |
| `apps\desktop\android\**`（若走原生实现） | `MainActivity.kt` 加 MethodChannel：申请权限 + 发一条本地通知 | W2 | 模拟器上权限对话框可观测；无通知则记为权限被拒并留证 |

**串行约束**：`apps\desktop` 的 `flutter test` / `flutter analyze` 共用同一构建目录 ⇒ **W1 与 W2 不并行**；合并为一次派工（W1+W2 同一 worker、同一写集、一次自跑门禁）以避免构建目录互撞。

**明确禁止**：worker 不得改 `packages\**`、不得改 `apps\desktop\lib\src\desktop_shell.dart`、不得改 `reports\task51-gate.ps1`、不得做任何 git 写操作、不得改 `apps\desktop\pubspec.yaml` 的 `version:`。

## 7. 复选框（只有控制器能打勾，等长替换 `- [ ] ` → `- [x] `）

- [x] T1 E1-1 主门禁加 `-WithAndroid` 开关（默认关）+ B58 白名单登记，改后 `NONASCII=0` / `LFONLY=0` / 解析 0 错
- [x] T2 E1-2 关态回归：主门禁照常 PASS，`ANDROID_GATE=SKIP`（实测 `RUN_AT=2026-12-05 11:56:58` / `ANDROID_GATE=SKIP` / `GATE_VERDICT=PASS` / `GATE_FAILURES=0` / desktop 1469，快照 `reports\b58-android\gate-e12b-summary.txt`）
- [x] T3 E1-3 开态负控：故意喂坏样本 ⇒ `ANDROID_GATE=FAIL` 且 `GATE_VERDICT=FAIL`
- [x] T4 W1-1 移动端真实界面落地（依 Q1 / Q2），Android 冷启动无异常
- [x] T5 W1-2 desktop 测试不回退（≥ 1456），四包 analyze 逐字 `No issues found!`
- [x] T6 W2-1 `POST_NOTIFICATIONS` 运行时申请 + 本地通知初始化，正向日志标记命中
- [x] T7 W2-2 desktop 测试不回退，通知初始化不破桌面链路
- [x] T8 V1-1 设备端 J1–J6 全绿 + 界面取帧 + 中文缺字核对
- [x] T9 V1-2 arm64 包产出（`--target-platform android-arm64`），指纹留证
- [x] T10 G1-1 负控自证：好样本 PASS(exit 0) / 坏样本 FAIL(exit 1) —— 实测 `DEVICE_b58devgood_EXIT=0` / `DEVICE_b58devbad_EXIT=1` / `E1_DEVNEG_VERDICT=PASS`（`reports\b58-android\devneg-*-console.txt` 盘上留证；D1 将用最终 APK 再刷一遍同判据）
- [x] T11 D1-1 全量门禁 PASS，`OUT_OF_SET=0` / `VIOLATIONS=0` / `PS1_ASCII_VIOLATIONS=0`（实测 `RUN_AT=2026-12-05 11:50:52` / `GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `ANDROID_GATE=PASS`，快照 `reports\b58-android\gate-d1-summary.txt`）
- [x] T12 D1-2 台账：`AGENTS.md` §7 + `docs\handoff-b58-*.md`（+ 按 Q4 决定 git 收口）—— 台账行已插入（`PATCH_VERDICT=PASS`）+ 交接 §7 已回填；**git 写操作待 Q4 当轮裁决，本轮未执行**（HEAD 仍 `30e412d`）

## 8. 风险与回退

| 风险 | 触发信号 | 处置 |
|---|---|---|
| 路由/界面裁决迟迟未定 | 问卷无回 | 只推进 E1 与只读取证，**不猜**写集方向（宁可少做，不可做错方向） |
| 复用桌面 UI 在 411dp 宽上溢出 | logcat `RenderFlex overflowed` | 记录清单交 Q2 裁决；本批只要求「不崩 + 主界面可见」 |
| 中文在模拟器渲成方框 | 帧内 CJK 缺字 | 记为已知限制并留证；必要时随包字体（另立棒） |
| Gradle 缓存坏件复发 | 16 个 `.pom`/`.module` 被改写 | **文件级就地改名** `*.b57corrupt-<ts>`（不删、不改火绒配置） |
| 门禁误报（PS1 ASCII / OUT_OF_SET） | D1 门禁 FAIL | 先查白名单与新增 `.ps1` 纯 ASCII，再查是否新文件未登记 |
| 桌面端被 Android 改动牵连 | desktop 测试数下跌 / analyze 非逐字 | 立即回退该改动；桌面链路**零行为变化**是硬约束 |
| 磁盘吃紧 | F 盘 < 10 GB | `apps\desktop\build` 是 62 GB 大头；R4 下只能改名不删，跨盘挪走需用户决策 |

## 9. 证据索引（本批已落 / 待落）

- **E1（已落）**：`reports\b58-android\b58-gate-patch.ps1`（补丁脚本，纯 ASCII）；主门禁改后 59,822 B / CRLF 1155 / LFONLY 0 / NONASCII 0 / 解析 0 错（补丁脚本自检输出）。
- **设备门禁通道（B58 已落）**：`reports\b58-android\b58-device-negctl.ps1`（设备级好/坏对照，纯 ASCII 3,563 B）。**好样本** `reports\b58-android\gate\gate-b58devgood.txt`：`INSTALL_EXIT=0` / `FATAL_COUNT=0` / `MISSINGPLUGIN_COUNT=0` / `DART_EXCEPTION_COUNT=0` / `DATA_DIR_ERROR_COUNT=0` / `J1`–`J6` 全 PASS / `GATE_VERDICT=PASS` / 帧 48,695 B、1080×2400、`FRAME_DISTINCT_COLORS=18` / `actlog.db` 在位。**坏样本** `gate-b58devbad.txt`：`J2_NO_STARTUP_EXCEPTION=FAIL` + `J5_POSITIVE_MARKER=FAIL` + `J6_DB_FILE_PRESENT=FAIL` ⇒ **3 条判红**（要求 ≥2），根因 `Bad state: no writable data directory`。⇒ `E1_DEVNEG_VERDICT=PASS`（好/坏各跑一次，判据有鉴别力）。
- **白名单登记（B58 已落）**：`reports\b58-android\b58-gate-whitelist.ps1`（纯 ASCII）⇒ 主门禁 59,822 → **60,137 B**，CRLF 1160 / LFONLY 0 / NONASCII 0 / 解析 0 错 / `PATCH_VERDICT=PASS`；新增登记 `apps/desktop/lib/src/mobile/*`、`apps/desktop/lib/src/notification_init.dart`（**只加白名单，未改任何判据**）。
- **台账插入脚本返工（B58 已落）**：首跑 `PS1_ASCII_VIOLATIONS=1` 的根因是脚本内嵌中文台账正文。已改为：中文锚点与正文移入 UTF-8 数据文件 `reports\b58-android\b58-ledger-row.txt`（1,731 B）；`b58-ledger-insert.ps1` 改纯 ASCII（2,127 B / 非 ASCII 0 / CRLF 35 / LFONLY 0 / 解析 0 错），幂等标记用 `'**B58 ' + [char]0x7ACB + [char]0x9879` 拼「立项」二字；原文改名归档 `b58-ledger-insert.orig.txt`（不删，R4）；幂等跑正确返回 `PATCH_ABORT=ALREADY_PRESENT`。
- **V1 验收脚本（B58 已加固，待用）**：`reports\b58-android\b58-v1-accept.ps1`（纯 ASCII **8,445 B** / CRLF 159 / LFONLY 0 / 解析 0 错）：装包 → 冷启动 → **权限对话框双探针**（`uiautomator dump` 文本 + `dumpsys window` 焦点命中 `permissioncontroller`；`uiautomator` 对活 Flutter 界面可能抽不到，故不单点信它）→ `pm grant POST_NOTIFICATIONS` → 前后 `dumpsys package` 权限状态对照 → 重启 → 取帧（`cmd /c` 重定向，坑）→ 查 `b58.mobile.ready=OK` / `b58.notify.init=OK` / `database.selfcheck=OK` → **`dumpsys notification` 独立取证通知真发出**（自有渠道 `actlog_default`）→ `run-as … ls -l files` 查 `actlog.db`（与 B57 设备门禁 J6 同源）→ 二次 UI dump 取中文文案。
- **设备负控脚本修 bug（B58 已落）**：`b58-device-negctl.ps1` 原用 `Write-Output` 返回退出码污染了返回值（曾把退出码变成 `@('DEVICE_…_EXIT=0',0)`），已改 `Write-Host` + 退出码落盘；本次修掉退出码落盘行 `WriteAllText` 编码参数为 null 的异常（缺 `$utf8NoBom` 定义），现 3,621 B / 非 ASCII 0 / CRLF 66 / LFONLY 0 / 解析 0 错。
- **坏样本保全（B58 已落）**：E1-3 负控唯一靶子 `app-debug-w1-backup.apk`（198,420,782 B / SHA256 `8C57213F21EFFF333ED23511C3319C6EAF28075D62D49B2D3D050FFD9FB72E96`）已从 `apps\desktop\build\` 拷贝到 `reports\b58-android\apk\`（`reports\` 整体在 `.gitignore` 内 ⇒ 不入库）；否则 worker 重建 APK 时可能被清掉，负控将失去靶子。
- **worker 自跑门禁（B58 部分已落）**：`reports\b58-android\w12\analyze-*.log` 四包**逐字** `No issues found!`（desktop 8.8 s / core_data 1.1 s / core_db 2.1 s / core_domain 0.7 s）⇒ G1 由 worker 自证；`test-desktop-full.log` 全量 desktop 测试在跑，**计数待 D1 控制器复核**（T5 不因此打勾）。首跑测试日志 `w12\test-b58-first-run.log` 留有 worker 自修的一处编译错（`DebugPrintCallback` 未导入）。
- **APK 指纹（B58 已落）**：全 ABI（G4）`apps\desktop\build\app\outputs\flutter-apk\app-debug-allabi-20261205-112434.apk` = **198,460,702 B** / SHA256 `0DE75C9A7F52C042AB1294AC5797ADAFDF361FBDCD071275769A775E1CC0D180`（`lib/*` 13 条：arm64-v8a 5 / armeabi-v7a 4 / **x86_64 4** ⇒ 模拟器可装）；arm64 单 ABI（G5）= **198,460,261 B** / SHA256 `270C9AA29D504972796961E07E7048BCBB7259D868BB28EDA9F769BAE69755D5`（`lib/*` 仅 7 条，arm64-v8a 全套 ⇒ **本机无 arm64 设备，只能留指纹、不能装机**）。两包磁盘体积几乎相同是增量打包死区（≈81 MB）所致，非假绿：以中央目录为准，arm64 包内不含其它 ABI 的引擎库。**注意**：G5 的 arm64 构建覆盖了同路径 `app-debug.apk` ⇒ 设备段必须显式传全 ABI 包路径。
- **V1 设备验收（B58 已落，exit 0）**：`reports\b58-android\v1\b58v1-summary.txt` —— `INSTALL_EXIT=0`；**权限运行时申请被双探针抓到**：授权前 `POST_NOTIFICATIONS: granted=false`，冷启动后焦点窗口 = `com.google.android.permissioncontroller/…GrantPermissionsActivity`（`PERMISSION_DIALOG_WINDOW_FOCUS=PASS`）+ UI dump（`PERMISSION_DIALOG_UI_DUMP=PASS`）⇒ `PERMISSION_DIALOG_OBSERVED=PASS`；`pm grant` 退出 0 ⇒ 授权后 `granted=true`（`PERMISSION_GRANTED=PASS`）；取帧 102,085 B、PNG 头合法（`FRAME_PNG_VALID=PASS`）；`UI_MARKER_HIT` / `NOTIFY_MARKER_HIT` / `DB_SELF_PROOF_MARKER` 全 PASS；`APP_ERROR_COUNT=0`（`APP_ERRORS_NONE=PASS`）；**通知真发出**（`dumpsys notification` 命中自有渠道 `actlog_default`，`NOTIFICATION_RECORD_COUNT=2`）；`actlog.db` 在位 ⇒ `V1_VERDICT=PASS`。
- **中文缺字核对（B58 已落）**：`reports\b58-android\v1\b58v1-frame.png`（1080×2400）目视复核：标题「知行日志」、「今日概览」、三张统计卡（今日条目 / 已完成 / 习惯打卡）、「最近条目」「今日习惯」、底部三 tab「今日 / 记录 / 记一条」**全部正常渲染，无方框（无缺字）**。`UI_TEXT_SAMPLE` 为空属预期（Flutter 画布不出 uiautomator 语义文本）⇒ 中文核对以取帧目视为准。
- **待落**：`reports\b58-android\gate\*.txt`（设备门禁摘要）、`reports\b58-android\w12\*`（worker 证据）、`reports\b58-android\v1\*`（设备端验收）、`reports\task51-gate\summary.txt`（D1 全量门禁）。
- **交接**：`docs\handoff-b58-20261205.md`（收口时落盘，自包含全文）。

## 10. E1 关态回归首跑记录（`RUN_AT=2026-12-05 10:59:49`）

首跑 **FAIL（`GATE_FAILURES=4`）**，两条根因已分离，**都不是门禁补丁缺陷**：

| 失败项 | 根因 | 处置 |
|---|---|---|
| `PS1_ASCII_VIOLATIONS=1`（`PS1_VIOLATION_NEW_NON_ASCII=reports/b58-android/b58-ledger-insert.ps1`） | 控制器自造的台账插入脚本把**中文台账正文写进了 `.ps1`**（996 个非 ASCII 字节）⇒ 撞 AGENTS.md §5「`.ps1` 必须纯 ASCII + CRLF + 无 BOM」 | **已修**：原文改名归档为 `b58-ledger-insert.orig.txt`（不删，R4）；中文锚点/正文外移到 UTF-8 数据文件 `b58-ledger-row.txt`；脚本改纯 ASCII，幂等标记用 `'**B58 ' + [char]0x7ACB + [char]0x9879` 拼「立项」二字 |
| `desktop.test:EXIT=1` / `RESULT=FAIL` / `COUNT=1449 EXPECT=1456` | `00:43` 处 `b16_goal_input_drag_test.dart` 报 `Failed to load ... Connection closed before test suite loaded`（测试 VM 早夭）⇒ **运行瞬态**，非代码回归（B57 基线 1456 全绿；同机同时段另有**别项目**（ecclaw）接力链在跑） | 待 D1 全量重跑复核；若复现则按系统化排查（编译缓存 / 内存 / 并发）定位，不降级表述 |

**其余判据全绿**：`VIOLATIONS=0` / `OUT_OF_SET=0` / `CORE_DATA_TESTS=363` / `CORE_DB_TESTS=177` / `CORE_DOMAIN_TESTS=94` / `ANDROID_GATE=SKIP`（关态按设计跳过设备门禁 ⇒ **`-WithAndroid` 补丁生效**）/ `SITE_LOCAL_VERDICT=PASS` / `SITE_PUBLIC_VERDICT=PASS`。

> T2（关态 PASS）**暂不打勾**，以 D1 重跑的实测为准。

## 11. W1+W2 派工与 worker 现状（2026-12-05 11:14）

- 派工书：`docs\b58-w12-brief.md`（8,059 B，§1 写集 / §2 红线 / §3 W1 / §4 W2 / §5 G1–G6 / §6 交付 / §7 自证）。
- 子会话 `mvs_964689302eb04abfbf986306b59deb2a`，模型 `custom_provider:provider-aa5659/deepseek-v4.1-flash-1017`，`effort=max`（R8）。
- 已落盘实现（均在 worker 写集内）：`apps\desktop\lib\src\mobile\mobile_strings.dart` / `mobile_data.dart` / `mobile_home.dart`、`apps\desktop\lib\src\mobile_shell.dart`（改）、`apps\desktop\lib\src\notification_init.dart`、`apps\desktop\android\app\src\main\kotlin\com\practilog\actlog\MainActivity.kt`（MethodChannel `com.practilog.actlog/notify`：`init` → 申请 `POST_NOTIFICATIONS` → 建渠道 `actlog_default` → 发欢迎通知）。
- 标记契约（worker 自证口径）：`b58.mobile.ready=OK screens=… tabs=…` / `b58.notify.init=OK permission=granted|denied` ⇒ 与 V1 脚本判据逐字对齐（子串匹配，非整行相等）。
- **串行约束**：worker 的 `flutter analyze` / `flutter test` / `flutter build apk` 与控制器门禁共用 `apps\desktop` 构建目录 ⇒ E1-2 关态、E1-3 开态负控、D1 开态三轮全量门禁**必须等 worker 结束后再跑**，不得并行。
- **D1 期望值待定**：worker 将新增 `apps\desktop\test\b58_*.dart` ⇒ desktop 测试数会 > 1456；D1 必须按**实测数**传 `-ExpectDesktopTests`（脚本默认 1401，是硬判据，不接受近似）。
