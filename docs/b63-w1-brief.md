# B63 W1 派工契约 · 移动端核心图形化（P1）

- 派工方：控制器会话 `mvs_3b70feef7fb44c41aeb29d6f6cc3b28e`（root）
- 派工日期：2026-12-06（GMT+0800）
- 基线 HEAD：`d1c3e09e9df615c0228a0ff46d3508deb79b8064`（短 `d1c3e09`；父 `53256e938e2363b27e2beb172e31a1f7cd4bd246` = B61 收口提交）
- 仓库根：`F:\soft\00selfmade\practilog`（win32 / pwsh 7；一律绝对路径；git 用 `git -C <root>`；不 Set-Location 后写删文件）
- worker 模型：`custom_provider:provider-aa5659/deepseek-v4.1-flash-1017` · effort=max（R8 派工契约）
- 本文件纯 LF 中文；完成报告 `docs\b63-w1-report.md` 同样纯 LF 中文、自包含。

## 0. 必读序与开工检查

动手前按序完整读完：
1. `F:\soft\00selfmade\practilog\AGENTS.md` 全文（重点 §2 铁律 R1–R9、§5 本机工具坑、§7 台账、§8 维护规则）；
2. 本派工契约 `docs\b63-w1-brief.md`；
3. `docs\b63-plan.md`（B63 计划，§6/§7 已回写用户 D1/D2 裁决）；
4. `docs\handoff-b62-20261206.md`（上一批收口，自包含）。

开工检查：`git -C F:\soft\00selfmade\practilog rev-parse HEAD` 必须等于基线 `d1c3e09e9df615c0228a0ff46d3508deb79b8064`；`git -C … status --porcelain --untracked-files=all` 记录现场（控制器新增 docs 未跟踪属正常）。HEAD 不符 ⇒ 停止并报告，不得自行 rebase/checkout。

## 1. 背景与本批目标

用户真机反馈：移动端日志主页没有图形化的记录与回填界面（与 PC 端的核心差距），且缺待办、学习、循环任务、复盘等模块。用户裁决 D2=(a)：B63 四批串行 **P1 核心图形化（本派工）→ P2 待办池+循环任务 → P3 复盘 → P4 学习 → P5 收口**，每批出 arm64 分包由用户真机确认后再下一批。

本批只做 P1：
- 移动「今天」tab 具备与桌面 today_page 同口径的**图形化时间轴**（真实数据渲染），支持点按记录、回填；
- 交互移动原生（点按/长按/弹层），不复刻鼠标拖拽/hover/右键；
- 域规则与桌面同口径（见 §3）；
- 产出**底栏导航演进提案**（写进报告，本批不新增空 tab、不做占位页）。

不得越界做 P2–P4 的模块（待办池/循环/复盘/学习页面本批不实现）。

## 2. 复用优先与平台纯净性核验（第一步）

- 实读桌面时间轴实现：`today_page.dart`（1582 行；:123-124 未来日只可预排 §H-1、:148 DayGrid、:149 _TodayHabitMarks、:151 UnscheduledStrip、:160 _AddPlanItemBar、:166-180 today-add-habit/today-add-todo 复用 showHabitQuickDialog/showQuickTodoDialog）及 timeline 相关件（day_grid / slot_state / slot_* / timeline_store / unscheduled_strip / todo_rail_panel；实际路径自行定位）。
- **核验 timeline_store / slot_state 等逻辑层的平台纯净性**：是否 import 桌面平台件（窗口/托盘/desktop_shell/桌面插件/桌面数据目录路径）。逐文件结论（纯净/不纯净 + 证据行号）写进报告。
- 纯净 ⇒ 直接 import 复用逻辑层，**不修改 packages**；不纯净 ⇒ 不改 packages，用移动本地等价实现并在报告记录理由。
- **packages\** 本派工默认只读**。任何需要修改 packages 的情形：停该路径、在报告登记待控制器裁决，改用移动本地实现兜底，不得先斩后奏。
- 渲染/交互层移动原生重写；桌面 `desktop_shell.dart`（509 行，窗口/托盘壳）及其它桌面平台件**禁止 import 进移动壳**。

## 3. 域规则同口径（不得另造）

- 回填窗口：B44 口径 `kHabitBackfillSpanMinutes`，`spanOf(m)=max(1,min(kHabitBackfillSpanMinutes,m))`（见 packages\core_* 与 `packages\core_data\test\b44_habit_backfill_time_test.dart`）。
- 未来日只可预排（§H-1，today_page.dart:123-124）。
- 状态码 `PlanStatus.code` 同源；文案 l10n zh/en 同源（mobile_strings / L10nScope 机制），不得硬编码单语字符串。
- 数据读写走现有 mobile_data / 仓储通道。移动壳三纪律不变（见 `apps\desktop\lib\src\mobile_shell.dart` 现状与 AGENTS §7 B57 行）：Android 冷启动不碰桌面插件/桌面数据目录；平台 API（如 androidSupportDirectoryPath/path_provider）只在 Android 调；无 ProviderScope 时优雅降级 MobileShellOffline。
- **保留启动探针与日志标记**：`kMobileStartupLogName='actlog_startup.log'`、首帧探针 `b58.mobile.ready=…`、`database.selfcheck=OK`（b57 门禁 J5 依赖）。不得改名/移除。
- 证据纪律 R5：textScale 环境变量 `ACTLOG_TEXT_SCALE`（旧名 PRACTILOG_TEXT_SCALE 兼容）≠ 显示缩放；结论打运行时产物，0 命中≠已消失。

## 4. 写集（仅限以下）

- `apps\desktop\lib\src\mobile\**`（现恰 9 文件：mobile_today_tab / mobile_strings / mobile_records_tab / mobile_records_range_sheet / mobile_home / mobile_habit_sheet / mobile_entry_detail_sheet / mobile_data / mobile_capture_tab；可新增文件）
- `apps\desktop\lib\src\mobile_shell.dart`（仅必要时最小改）
- `apps\desktop\test\**`（新增 b63_* 测试；对既有测试只允许外科手术式修改并在报告说明理由，沿 b60 先例）
- `docs\b63-w1-report.md`（完成报告）
- `packages\**` 只读（§2）

禁改：`apps\desktop\lib\src\pages\**` 与其它桌面页面/平台件；`reports\**` 验证装置（b57-android-gate.ps1、b60/b61_device_accept.py）与门禁阈值/白名单；`release\**`；`AGENTS.md`；活体 progress.md；其它批 docs（b62-*、handoff-*、b63-plan）；`.superpowers\**`。

## 5. 交互与导航

- 今天 tab 图形化时间轴：时段网格 + 真实数据渲染；点按空时段 → 新建记录弹层；点按既有条目 → 详情/编辑（复用 mobile_entry_detail_sheet）；长按 → 回填/移动等移动原生操作（具体手势自行设计，报告说明取舍）。
- 回填遵循 B44 窗口；习惯打卡行等 mobile_today_tab 既有功能不得退化；统计 chips、最近记录等既有能力保留。
- 底栏导航：现有 3 tab（今天/记录/速记）保持全功能真数据；`mobile_home.dart`（384 行，:125-131 IndexedStack、:239-253 底栏 key=`mobile-tab-<id>`）如需改动保持既有 key 名不变。
- **既有稳定 key 不得改名**（mobile-tab-*、mobile-records-search、mobile-records-range、mobile-entry-new、mobile-habit-manage 等）——b60/b61 设备判据依赖它们。新交互控件加稳定 ValueKey，命名 `mobile-<feature>-<action>`（如 mobile-timeline-slot），供后续 b63 设备判据。
- 若你的 UI 改动可能影响 b60/b61 既有设备判据的期望（XML 文本/控件断言），**不得改设备脚本**，在报告列影响分析，由控制器跑装置后裁决。
- 底栏演进提案写进报告：P2–P4 的待办/循环/复盘/学习如何进入底栏、tab 顺序与 key 命名建议；原则＝每个可见 tab 全功能真数据、无占位页。
- 不得破坏桌面左导航序位硬契约（AGENTS B16④：01日志/02待办/03习惯/04蓝图/05目标/06项目/07学习/08日历）——本批不动桌面页面。

## 6. 测试与自验（worker 自跑，报告实际数字）

环境（进程内设置，不改全局）：

```powershell
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
# flutter = F:\soft\flutter\flutter\bin\flutter.bat
```

- 跑桌面全量 test 前先把 `apps\desktop\build\test_cache\build` **改名挪走**（Move-Item 全字面路径，不删），否则 OS Error 183 挂死。
- 四包 analyze（apps\desktop、packages\core_domain、packages\core_db、packages\core_data）：期望逐字 `No issues found!`。flutter.bat 镜像横幅打 stderr ~456 B 属正常噪声，不是失败。
- 桌面全量 `test --reporter compact`：基线 **1523**；本批新增测试必须显式抬基线，报告实际总数。compact 报告器 \r 覆盖 ⇒ 用例数取末尾最大 +N。桌面「加载前断连」间歇 flake 有界重试 ≤2 并记录。
- 三包测试：core_data **363** / core_db **177** / core_domain **94** 基线（packages 只读 ⇒ 应不变；若变化必须解释）。
- 新增 b63 widget 测试必须**好/坏样本有鉴别力**（坏样本能把判据打红），沿 `b62_mobile_records_label_test.dart` 先例；覆盖图形化时间轴渲染、点按/长按交互、回填窗口边界、未来日预排限制。
- **不构建 apk、不跑 b57/b60/b61 设备装置**（控制器负责，避免抢 gradle/adb）。

## 7. 出口判据（6 条；①–④ worker 自验，⑤⑥ 控制器执行）

1. 四包 analyze 逐字 `No issues found!`；
2. 桌面全量测试绿且显式新基线（报告实际数；控制器随后跑官方桌面门禁复核，`-ExpectDesktopTests` 显式传当轮实测，只认 summary 的 GATE_VERDICT/GATE_FAILURES/FAIL_ITEM，不认退出码）；
3. 三包测试绿（363/177/94 或有解释的抬升）；
4. 新 widget 测试好/坏样本有鉴别力；
5. b57 模拟器门禁 GATE_VERDICT=PASS（控制器在 arm64 分包构建后跑）；
6. arm64 分包用户真机装机确认 + 控制器打勾（R6：复选框只控制器打）。

## 8. 禁止与纪律

- 禁 git 写操作（add/commit/push/tag/branch/rebase 等）；禁删文件（改名归档一律 Move-Item 全字面路径）；禁出包/抬版本/动 `release\`。
- 禁改验证装置与门禁阈值/白名单；禁改 AGENTS.md / progress.md / 其它批 docs。
- reports\ 新增 .ps1 必须纯 ASCII+CRLF+无 BOM（本批 worker 默认不写 reports\）。
- 状态外置：长输出/完整代码/大段日志写文件，对话只留指针+结论。
- 完成报告 `docs\b63-w1-report.md` 自包含：改动清单（文件+行数）、纯净性核验结论（逐文件+行号证据）、域口径对照、测试实际数字（桌面/三包/新增 b63 用例数）、analyze 输出、底栏导航演进提案、b60/b61 设备判据影响分析、已知局限与未验证项、本轮工具坑。
- 给控制器的回复：改动摘要 + analyze 结果 + 桌面/三包测试数字 + 报告路径。不复述长输出。

## 9. 指针

- 计划：`docs\b63-plan.md`（§6/§7 已回写 D1/D2 裁决）
- 上一批收口：`docs\handoff-b62-20261206.md`
- B62 设备证据（本地，reports/ 被 .gitignore:46 排除不进提交）：`reports\b62-android\`、`reports\b62-w2\`、`reports\b62-w2b\`
- 台账：`AGENTS.md` §7；活体进度：`.superpowers\sdd\2026-11-07-b1-flutter-implementation\progress.md`（末条㉕为本批派工记录）
- 设备现场：模拟器 actlogB57（emulator-5554，x86_64 + ARM native bridge）；用户手机 adb 不可见（手机侧问题），真机确认走用户手动装机口述/目视。
