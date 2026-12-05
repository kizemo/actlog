# B58 · W1+W2 派工书（唯一实现契约 · 2026-12-05）

> 本文件是 worker 的**唯一**实现契约，优先于 `docs\b58-plan.md` 正文。worker 不得自行扩大范围。
> 批次：B58（Android 端「从能跑变成能用」+ 设备门禁接入）。计划：`docs\b58-plan.md`。
> 裁决前提：Q1 = A（移动壳继续留在 `apps\desktop`，不拆 `packages\ui` / `apps\mobile`）、Q2 = 手机版底部导航 + 单列、Q3 = 暂只有模拟器（无真机验收）。

## 0. 环境（已核实，照抄用）

| 项 | 值 |
|---|---|
| Flutter | `F:\soft\flutter\flutter\bin\flutter.bat`（3.47.9 / Dart 3.13.7） |
| 镜像（进程内设置） | `$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'`；`$env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'` |
| Android SDK | `C:\Tools\android`（platform-tools 37.0.3；NDK `28.2.13676358` 在 `C:\Tools\android\ndk`） |
| 模拟器 | **已在跑**：`emulator-5554`（x86_64 / API 36 / `sys.boot_completed=1`）。**不要启动或关闭模拟器，不要 `adb uninstall`，不要 `adb install`**（装机验收由控制器做） |
| 数据目录 | Android 走 `resolveDataDirectory(androidSupportDir:)`（B57 既有逻辑，**不得改**语义） |
| 桌面测试前置 | 跑 `flutter test` 前先 `Move-Item` 改名挪走 `apps\desktop\build\test_cache\build`（**改名不删**，R4） |

## 1. 写集（只允许动这些）

| 路径 | 动作 |
|---|---|
| `apps\desktop\lib\src\mobile_shell.dart` | 改：首屏换成真实界面框架 |
| `apps\desktop\lib\src\mobile\*.dart` | 新建：移动端各页与移动端数据访问 |
| `apps\desktop\lib\src\notification_init.dart` | 新建：通知初始化 + 权限申请 |
| `apps\desktop\lib\main.dart` | **仅** Android 分支接线通知初始化；桌面 `startDesktop` 分支**逐字不动** |
| `apps\desktop\android\app\src\main\kotlin\com\practilog\actlog\MainActivity.kt` | 新增 MethodChannel 实现（若走原生通知） |
| `apps\desktop\android\app\src\main\AndroidManifest.xml` | 仅当需补权限声明（`POST_NOTIFICATIONS` **已存在**，不要重复加） |
| `apps\desktop\test\b58_*.dart` | 新建：单元测试 |
| `reports\b58-android\w12\` | 新建：证据落盘目录（允许写） |

## 2. 硬禁止（违反即判负）

1. **不得改** `packages\**`（任何文件）、`apps\desktop\lib\src\desktop_shell.dart`、`apps\desktop\pubspec.yaml`（含 `version: 1.2.15+12`）、`reports\task51-gate.ps1`、`AGENTS.md`、`docs\**`。
2. **不得新增 pub 依赖**（不改 `pubspec.yaml` 的 `dependencies:` 段）。通知走原生 MethodChannel，不引插件。
3. **不得做任何 git 写操作**：`git add / commit / checkout / stash / reset / restore` 一律禁止（只读 `git status` / `git diff` 自查）。
4. 移动端代码路径**不得 import** `window_manager` / `tray_manager` / `desktop_shell.dart`（Android 上无实现，调用即 `MissingPluginException`）。注意 `providers.dart` / `theme` / `l10n` 可以 import，但**新写的 `mobile\` 目录文件**不得直接 import 上述三者。
5. 桌面端**行为零改动**：桌面路由、窗口、托盘、启动链路一字不动；现有 desktop 测试（1456 条）必须逐条不回退。
6. 不得 `rm`/删除任何文件；要清理只许 `Move-Item` / `Rename-Item` 改名归档（R4）。

## 3. 需求 W1：移动端真实界面（替换「应用名 + 数据目录」占位首屏）

1. 首屏必须是**真实可操作界面**：**底部导航（≥3 个 tab）+ 单列内容**，适配 411 dp 宽，**不得出现 `RenderFlex overflowed`**。
2. 至少 3 个 tab：
   - **今日概览**：今日条目数、最近条目、习惯打卡计数/入口；
   - **记录**：真实条目流（来自数据库，支持下拉刷新）；
   - **快速记一条**：输入标题/内容 → 写入数据库 → 回读显示（证明「能记」）。
3. **数据必须来自真实数据库**，经 `apps\desktop\lib\src\providers.dart` 与 `packages\core_data` 既有仓储/Provider 读取；**禁止硬编码假数据**（判红点：数据列表与 DB 不一致）。
4. 复用桌面那套视觉与文案体系：`AppTheme` + `L10nScope` + `AppLocalizations`（`apps\desktop\lib\src\l10n\`）。优先复用**已有** l10n key；若必须新增 key，则同时改 `zh` / `en` 两份 arb 并跑 `flutter gen-l10n` 重新生成，且生成产物要一并纳入写集。若本机 `gen-l10n` 不可用，允许在 `mobile\` 内用字面中文常量，但**必须在报告里写明这一偏离及原因**。
5. **必须输出正向日志标记**（一行，logcat 可见，参考 B57 的 `database.selfcheck=OK` 写法，用 `dart:developer log` 或 `print`）：
   ```
   b58.mobile.ready=OK screens=<tab数> tabs=<逗号分隔的 tab 名> db=<ok|err>
   ```
   在首屏真正构建完成后打印一次。控制器的设备门禁靠这一行判定「应用真跑起来并干了活」。
6. `mobile_shell.dart` 顶部注释里「首屏只要求可见、不崩；页面本体属后续棒次」这句已过期，**同步改掉**（别留误导性注释）。

## 4. 需求 W2：通知（`POST_NOTIFICATIONS` 运行时申请 + 本地通知）

1. Android 13+（本机模拟器 API 36）**必须运行时申请** `POST_NOTIFICATIONS`，否则通知被系统静默丢弃。AndroidManifest 里该权限**已存在**，不要重复添加。
2. **实现路径（强制首选）**：Dart 侧 `MethodChannel` + `MainActivity.kt` 原生实现 —— ① 检查/申请权限（`requestPermissions`）；② 建 `NotificationChannel`；③ 发一条本地通知。非 Android 平台**直接返回、不做任何事**。
3. **禁止**引入 `flutter_local_notifications` 等新 pub 依赖（会带进 Windows 平台代码，威胁「桌面零改动」与后续 Windows 出包）。
4. **必须输出正向日志标记**（Android 分支，桌面端不执行、不打印）：
   ```
   b58.notify.init=OK permission=granted|denied
   ```
5. 通知内容用中文（例如「知行日志 · 今日已记录 N 条」或固定文案），能看出是本应用。

## 5. 自跑门禁（原始日志落 `reports\b58-android\w12\`，UTF-8，文件名纯 ASCII）

| # | 判据 | 期望 |
|---|---|---|
| G1 | 四包 `flutter analyze`（`apps\desktop` + `packages\core_data` + `core_db` + `core_domain`） | 逐字 `No issues found!` |
| G2 | `apps\desktop` 全量 `flutter test` | ≥ **1456**（B57 基线 1456）且 0 失败 |
| G3 | `core_data` / `core_db` / `core_domain` 全量测试 | 363 / 177 / 94 全绿 |
| G4 | `flutter build apk --debug` | `APK_BUILD_EXIT=0`；产物 `apps\desktop\build\app\outputs\flutter-apk\app-debug.apk`，记 **字节数 + SHA256** |
| G5 | `flutter build apk --debug --target-platform android-arm64` | 产出 arm64 APK，记 字节数 + SHA256；**若失败**，记失败原文，并改跑 `--target-platform android-arm` 作为备选（NDK `28.2.13676358` 已在 `C:\Tools\android\ndk`） |
| G6 | 写集自查 | `git status --porcelain -uall` 只出现 §1 写集路径 + B57 既有未提交产物；`packages\**` 零改动；`git diff --stat` 逐条核对 |

> 注意：`flutter build apk` 会写 `apps\desktop\build\**`（构建产物，非源码）；**不得**因此改 `pubspec.yaml` 或任何工程配置文件。

## 6. 交付（最终回复必须给出，逐项写清）

1. 逐文件一句：改了什么 / 新增了什么（列全文件路径）。
2. 每个门禁（G1–G6）的**实测数字** + 原始日志**完整路径**。
3. 两个 APK（x86_64 模拟器用 / arm64）的路径、字节数、SHA256。
4. 已知偏离与限制（例如：l10n 字面中文常量；某 tab 只读未实现写入）。
5. **未能验证的项**（例如：真机未接、通知在模拟器上被系统策略拦截等）。
6. 不要 commit，不要改台账。

## 7. 自证要求（判据要有鉴别力）

- 每条「已完成」都要有原始输出支撑；不要只写「已完成」。
- 若某条门禁没过，**原样贴失败输出**，不要改判据、不要降级表述。
