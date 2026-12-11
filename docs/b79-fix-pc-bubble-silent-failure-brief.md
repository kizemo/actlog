# 派工书 · B79 修复「PC 气泡静默失败」缺陷

> 本文件是**唯一实现契约**（AGENTS.md §2 R8）。worker 拿到后不得自行扩大范围。
> 控制器（root session）不得直接改 `apps\` / `packages\`（R1），实现必须经本派工执行。

## 0. 派工登记

| 项 | 值 |
|---|---|
| 派工批次 | B79-后续-修缺陷 |
| 模型 | `custom_provider:provider-aa5659/deepseek-v4.1-flash-1017` |
| effort 档位 | `high` |
| worker task id | `bg_611ae553-4e4b-4f2e-be59-449e8eccd8e8` |
| worker session id | `mvs_74999c3d62c04900a69bcf47cc666aca` |
| 派出时刻 | 2026-12-10 |
| 实现落盘 | 2026-12-10 13:54–14:02（三个写集文件均已被 worker 写入磁盘） |
| 契约核对 | **C1–C4 全部满足**（控制器只读核对：原生成功返回字面 `"OK"`、失败走 `result->Error`、Dart 只认 `"OK"` 才 `markFired`、失败写 `b79.reminder.pc.failed=`、4 条鉴别性测试齐备） |
| 门禁数字 | **worker 已产出，A1–A5 全绿**：A1 四包 analyze 逐字 `No issues found!`；A2 desktop 全量 **`+1664: All tests passed!`**（基线 1661 + 新增 3）；A3 `flutter build windows --debug` ⇒ `√ Built build\windows\x64\runner\Debug\fluxlog.exe`（EXIT=0，exe 时间戳 14:28:18）；A4 两个 Dart 文件 `BOM=False CRLF=0 print(=0`；A5 `git status --porcelain -uall` 仍 **67 行**、无新增路径 |
| 鉴别力验证 | worker 自做**坏样本反向对照**：把判定短路过 `if (false)` ⇒ 两条失败用例变红（`+8 -2`）；再叠加「catch 不 continue」⇒ 三条失败用例全红（`+7 -3`）；**两处已逐字恢复并复核** `reminder_scheduler.dart:140` 为 `if (reply != 'OK') {`、L138 为 `continue;` |
| 控制器复跑 | **已完成并 PASS（2026-12-10 14:54:31）**：`reports\task51-gate.ps1 -ExpectDesktopTests 1664` ⇒ `GATE_VERDICT=PASS` / `GATE_FAILURES=0`；`DESKTOP_TESTS=1664`（= 期望 1664，基线 1401，delta +263）、`DESKTOP_TEST_ATTEMPTS=1` / `RETRY=NONE`；core_data 372 / core_db 212 / core_domain 94 / core_sync 38；**五路 analyze 全 `VERBATIM`**；`VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0`；`STATUS_LINES=67` / `HEAD=3227d33` / `AHEAD=0`；`SITE_VERSION_CHECK=PASS`。首次复跑 FAIL 6 项的根因是**装置/环境**（desktop 段死在 `pub get`：本机进程环境变量自带未运行的死代理 `127.0.0.1:49183` ⇒ errno 1225；`$patterns` 漏登记 `docs/handoff-b79-*`）⇒ 只改装置（desktop 段加 `--no-pub` + 补登记 patterns），**期望值与判据一个字未松**。产物：`reports\task51-gate\summary.txt`、`reports\b79-gate-rerun2.txt` |
| 派工日期 | 2026-12-10 |
| 仓库根 | `F:\soft\00selfmade\fluxlog`（旧根 `practilog` 已作废，路径无效） |

## 1. 背景（已坐实的缺陷）

B79 PC 气泡取证轮坐实：**提醒确实触发了**（探针库 `reminder.last_fired_at` 由 `None` → `1796878449814`），但**横幅画面从未出现**。归因到一处「静默失败」缺陷：

- `apps\desktop\lib\src\reminders\reminder_scheduler.dart` L104–145：
  `await pcChannel.invokeMethod<String>(kPcNotifyBubbleMethod, {...})` 的**返回值被直接丢弃**，
  随后无条件 `_fired.add(reminder.id)` + `await repos.reminder.markFired(reminder.id, now)`。
- `apps\desktop\windows\runner\flutter_window.cpp` L302–353 `ShowBubble()` 失败时返回
  `"ERR:bad_utf8"` / `"ERR:create_window"` / `"ERR:shell_notify_icon"` / `"ERR:set_timer"`
  **字符串**（不抛异常）；L156 `result->Success(flutter::EncodableValue(ShowBubble(title, body)));`
  把这些失败**当成成功**回给 Dart。

两侧叠加 ⇒ 原生失败被 Dart 记为「已触发」并写库，**失败与成功无法区分**，既不重试也不留痕。
（旁证：C++ L151–152 注释写的是「Dart only marks a reminder as fired on a literal "OK"」，
但 Dart 侧**从来没有**做这个 "OK" 判定 —— 注释描述的是从未实现的行为。）

## 2. 目标

修掉这个静默失败，使「原生投递失败」在 Dart 侧**可观测**且**不写 `last_fired_at`**。

不做的事（不在本派工范围）：改走 WinRT Toast、横幅策略/专注助手抑制的归因、
抬版本号、出包、装机验收、提交发布。这些属于控制器/用户裁决面。

## 3. 写集（worker 独占，控制器不碰）

1. `apps\desktop\lib\src\reminders\reminder_scheduler.dart`
2. `apps\desktop\windows\runner\flutter_window.cpp`
3. `apps\desktop\test\reminders\reminder_scheduler_test.dart`

`flutter_window.h` **不需要改**：`ShowBubble` 的签名与内部结构保持不变。

## 4. 契约条款

### C1 原生侧：失败必须走 `result->Error`

在 `flutter_window.cpp` 的 method handler 里（原 L156 处）：

- `ShowBubble()` 返回 `"OK"` ⇒ `result->Success(flutter::EncodableValue("OK"))`。
- 返回 `"ERR:<code>"` ⇒ 切出 `<code>`（如 `shell_notify_icon`），调用
  `result->Error(<code>, <英文 ASCII 消息>)`，**不得**再用 `result->Success` 回一个错误字符串。
- `ShowBubble()` 内部的返回值形态（`"OK"` / `"ERR:xxx"`）**保持不变**，只改**边界处**怎么报。

### C2 Dart 侧：只有字面 `"OK"` 才算送达

在 `reminder_scheduler.dart` 的 `tick()` 里：

- 捕获 `invokeMethod<String>` 的返回值 `reply`。
- **只有 `reply == "OK"`**（精确比较）才允许 `_fired.add(reminder.id)` 与
  `await repos.reminder.markFired(reminder.id, now)`。
- `reply == null`、或任何非 `"OK"` 字符串（含 `"ERR:..."`）⇒ 判为**失败**：
  - `debugPrint` 一行，前缀固定 `b79.reminder.pc.failed=`（后面带上 id 与 reply）；
  - `continue`：**不** `_fired.add`、**不** `markFired`（⇒ 不写 `last_fired_at`）。
- `invokeMethod` 抛 `PlatformException`（原生走 `result->Error` 后在 Dart 侧表现为
  `PlatformException`）⇒ 现有 `on Object catch` 分支已经 `continue`（不会 markFired），
  保留该行为即可；可在该分支的 `debugPrint` 里把原因写清。
- `MissingPluginException` 分支行为**保持不变**（置 `_pcUnavailable = true`，本进程内不再重试）。
- 失败后**不**加入 `_fired`，所以下一 tick 会自然重试 —— 这是期望语义
  （「没送达就该再提醒」），**不需要**额外退避机制。

### C3 可观测性

- 每类 PC 投递失败都必须留下一行 `debugPrint`，前缀 `b79.reminder.pc.` 开头
  （现有前缀 `b79.reminder.pc.unavailable=` / `b79.reminder.pc.error=` 保留可用）。
- 失败路径**绝不**写 `last_fired_at`。

### C4 测试（必须有鉴别力）

在 `apps\desktop\test\reminders\reminder_scheduler_test.dart` 覆盖下列 4 条，
每条都要**先跑一次坏样本再跑好样本**，确认判据真的有鉴别力：

1. `reply == "OK"` ⇒ `markFired` 被调用（`last_fired_at` 被更新）。
2. `reply == "ERR:shell_notify_icon"` ⇒ **不** `markFired`。
3. `reply == null` ⇒ **不** `markFired`。
4. `invokeMethod` 抛 `PlatformException` ⇒ **不** `markFired`。

打桩方式优先用
`TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(...)`
之类**标准 Flutter 打桩**，避免为测试而改生产构造签名。
若现有 `ReminderScheduler` 的构造确实无法在测试里驱动 `pcChannel`，
才允许在写集内加**最小**注入 seam（例如可选的 `MethodChannel` 参数或回调），
并在回报里写明理由。

已有等价用例可以改写，**不得删掉**既有覆盖。

## 5. 验收判据（worker 自跑，回报实测输出）

| # | 判据 | 期望 |
|---|---|---|
| A1 | `flutter analyze`（四包，镜像进程内设置 `PUB_HOSTED_URL` / `FLUTTER_STORAGE_BASE_URL`） | 逐字 `No issues found!` |
| A2 | `flutter test --reporter compact` | 全绿；**并在回报里给出新的总用例数**（改前基线 desktop = 1661） |
| A3 | C++ 改动可编译：`flutter build windows --debug` | 成功；不可编译则明确写「未验证」+ 原因 |
| A4 | 改动文件编码 | Dart 源 LF、无 BOM、`print(` 计数 0；不得新增 `print(` |
| A5 | `git status --porcelain -uall` | 改动**只**落在写集 3 个文件 + 你新建的测试文件（若新建） |

**注意 A5**：控制器工作树当前有 **66 行**未提交改动（44 M + 22 ??），
其中大量是控制器自己的文档/证据改动。你**不得**动它们，也**不得**用 `git add -A` / `git commit`。

## 6. 禁止（违反即作废）

- 禁止改 `apps\` / `packages\` 下**写集以外**的任何文件；
- 禁止改 `docs\` / `reports\` / `AGENTS.md`（控制器写集）；
- 禁止 `git commit` / `git tag` / `git push` / 抬版本号 / 出包 / 发布（AGENTS.md R3 未获授权）；
- 禁止删除任何文件（R4）；
- 禁止读取 `maintenance\task-state\LATEST.md`（属别的项目，R7）；
- 禁止在仓库根之外写任何文件（用户目录 / 桌面 / 临时目录）；
- 禁止自行扩大范围到 WinRT Toast、UI、装机验收。

## 7. 复跑命令（已实测可用）

```powershell
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
& 'F:\soft\flutter\flutter\bin\flutter.bat' analyze
& 'F:\soft\flutter\flutter\bin\flutter.bat' test --reporter compact
```

跑全量测试前**先**把 `apps\desktop\build\test_cache\build` **改名挪走**
（`Move-Item`，不删），否则会撞 `OS Error 183` 挂死。

## 8. 本机工具坑（已在 AGENTS.md §5 记录，摘要）

- `flutter` 不在 PATH，用全路径 `F:\soft\flutter\flutter\bin\flutter.bat`。
- `flutter.bat` **必须**在**同一进程内**设置 `PUB_HOSTED_URL` / `FLUTTER_STORAGE_BASE_URL`，
  否则拉包失败。
- `pwsh` 7 与 Windows PowerShell 5.1 路径不同：`C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe`
  才是 5.1；不存在 `C:\Program Files\PowerShell\7\pwsh.exe`。
- 本仓库 `reports\` 被 `.gitignore` 忽略 ⇒ `git status` 看不到它，别据此判断「文件没写盘」。

## 9. 回报格式（worker 最终答复必须包含）

1. 改了哪些文件、每处改动的**关键行号**与**改前/改后语义**。
2. A1–A5 五条判据的**实测输出摘要**（逐字粘贴关键行）。
3. 新的 desktop 测试总用例数。
4. **未做 / 未验证**清单（不得把未验证的写成已验证）。
5. 是否新增了测试注入 seam，以及理由。
