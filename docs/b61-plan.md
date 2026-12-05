# B61 计划 · 移动端功能增量三件（习惯管理 / 记录页自定义区间 / 详情弹层复用为「新增」）

> 批次：B61
> 立项日期：2026-12-05
> 前置：B60（移动端记录页拆分与可用性修补，desktop 测试基线 1498）
> 规范真源：`AGENTS.md`（§2 铁律 R1–R9、§5 坑速查、§7 状态快照）
> 本文件是 B61 的进度台账；复选框只有控制器（root session）可以打勾。

## §0 控制器判断（为什么是这三件）

B60 交接 §9「下阶段（B61）建议方向」列了三件功能增量 + 两件待裁决项。控制器逐条核对源码后裁决：

| 候选 | 裁决 | 理由（盘上实测） |
|---|---|---|
| 习惯管理新增 / 编辑 | **做**（T1） | `mobile_today_tab.dart:97-115` 的习惯区**只有勾选**，没有任何新增 / 编辑入口；桌面端已有 `pages\habit_manager_page.dart` 可作口径参照，移动端是真缺口 |
| 记录页自定义区间 | **做**（T2） | `mobile_data.dart:36-44` 的 `mobileHistoryEntriesProvider` 是**写死的近 30 天**（`today-29`..`today`），记录页 `mobile_records_tab.dart` 无任何区间入口；`PlanItemRepository.listRange(start, end)` 已存在（`core_data\repositories.dart:323`）⇒ **零 packages 改动** |
| 详情弹层复用为「新增」入口 | **做**（T3） | `mobile_entry_detail_sheet.dart:23` 的 `entry` 是**必填构造参数**，弹层只能改已存在的行；`PlanItemRepository.create(date:, title:, detail:)` 已存在 ⇒ 复用弹层即可，不需要新弹层 |
| T2 视觉观感项（改 `labelText`） | **不做** | 属用户肉眼裁决项，本批保持「搜索框视觉零变化」，继续挂账 |
| T3 性能基准 | **不做** | 需要可复现的耗时基准装置，超出本批「功能增量」性质，单独排批 |

三件都做，且**三件都不需要改 `packages\**`、不改 DB schema、不新增依赖** ⇒ 本批回归面收敛在
`apps\desktop\lib\src\mobile\**` 一个目录 + 一个新增测试文件。

## §1 背景（盘上实测事实，非转述）

- 移动端代码目录 `apps\desktop\lib\src\mobile\` = 7 个文件 / 1,626 行
  （`mobile_home.dart` 382、`mobile_entry_detail_sheet.dart` 270、`mobile_records_tab.dart` 241、
  `mobile_strings.dart` 238、`mobile_today_tab.dart` 210、`mobile_capture_tab.dart` 166、`mobile_data.dart` 119）。
- 记录页数据源：`mobile_data.dart:36-44` `mobileHistoryEntriesProvider` = `listRange(today-29, today)`
  ⇒ **固定 30 天窗口**；`mobile_records_tab.dart` 全文无区间控件（只有搜索框 + 4 个状态 chip + 下拉刷新）。
- 今日页习惯区：`mobile_today_tab.dart:97-115` 只渲染 `mobileHabitsProvider`（= `listScheduledFor(today)`，
  **仅今日排程的习惯**）的勾选行；无新增 / 编辑 / 删除任何入口。
- 习惯仓储（`core_data\repositories.dart`）：`createHabit(name:, description:, scheduleType:, weeklyN:,
  weekdays:, frequencyUnit:, frequencyTimes:, domain:, startDate:)`（:1826）、`updateHabit(id:, name:,
  description:, frequencyUnit:, frequencyTimes:, clearFrequency:)`（:1881）、`archive(id:)`（:1859）、
  `softDeleteHabit(id:)`、`listActive()`（:1486）、`listScheduledFor(date)`（:1496）。
  ⇒ **管理列表必须用 `listActive()`**，否则今天没排程的习惯在移动端根本列不出来。
- 频率是**成对字段**（单位 + 次数）：`HabitFrequencyUnit` = `day` / `week` / `month`
  （`core_domain\lib\src\enums.dart:260-268`），上限按单位 24 / 7 / 31；只给单位不给次数 →
  `ArgumentError`；`name` 传空白串 → `ArgumentError`。
- 条目仓储：`PlanItemRepository.create(date:, title:, detail:)`（:355）、`listRange(startDate, endDate)`（:323，
  `isBetweenValues` ⇒ **含两端**）。
- 文案落点：移动端新增文案集中在 `mobile_strings.dart`（B58 写集不含 `l10n\`，`mobile_strings.dart` 头部注释
  已登记这一约定）；B60 只**追加** getter，既有 getter 字面量一字未动 ⇒ 本批同样**只追加**。
- 日期选择器先例：`apps\desktop\lib\src\pages\projects_page.dart:339-341` 已有注释登记 —— 本项目**不引入**
  `flutter_localizations`（硬约束：不新增依赖），`MaterialApp.locale` 未设 ⇒ Material 内建日历走**英文**
  `DefaultMaterialLocalizations`，桌面月历的日期范围选择就是这么做的。移动端**照抄该先例**，不引入依赖。
- 设备：`emulator-5554` 在跑（AVD `actlogB57`）；`reports\b60-android\b60_device_accept.py`（23,024 B）可复用为
  B61 设备验收脚本的底本。
- 遗留物：`reports\b60-android\b60-new.apk` = **198,460,160 B** 重复件 —— **B61 T8 已按 R4 改名归档**至 `reports\b61-android\_archive_b61\b60-new.apk.superseded-20261205`（2026-12-05 实测：源位已空、目标字节数 198,460,160 不变、未删除），原路径不再存在。

## §2 目标

1. **习惯可管理**：移动端能新增习惯、能改名 / 改描述 / 改频率、能归档；新增 / 编辑都要**真写库**并能读回。
2. **区间可选**：记录页默认仍是**近 30 天**（逐字不变），用户可切到自定义起止区间，列表按区间取数。
3. **弹层可复用**：条目详情弹层增加「新增」模式 —— 空标题 / 空备注 + 保存 ⇒ **新建**一行；编辑模式行为一字不变。
4. **零破坏**：既有 42 例（b58 13 + b59 16 + b60 13）全绿且**断言未被删改**；`packages\**` 三包测试数一字不变。

## §3 非目标（本批明确不做）

- 不改 `packages\**` 任何文件（含 core_data / core_db / core_domain）；三包测试数必须一字不变（363 / 177 / 94）。
- 不改数据库 schema、不新增迁移。
- 不新增第三方依赖（`pubspec.yaml` 的 dependencies 零变更；**不得**引入 `flutter_localizations`）。
- 不动 `lib\main.dart`、`lib\src\app.dart`、`lib\src\mobile_shell.dart`（桌面端与移动壳行为零改动）。
- 不做「搜索框改 `labelText`」的视觉项（待用户肉眼裁决，继续挂账）。
- 不做性能基准装置。
- 不做 git 写操作（commit / push / tag 一律留给控制器在用户授权后执行）。
- 不出 Windows 分发包、不抬版本、不做站内替换 / GitHub Release（R3）。

## §4 写集

| 角色 | 可写范围 |
|---|---|
| worker（W1） | `apps\desktop\lib\src\mobile\**`、`apps\desktop\test\b61_*.dart`、`reports\b61-w1\**`（自己的日志与报告） |
| 控制器 | `docs\**`、`reports\**`（除 `reports\b61-w1\**`）、根 `AGENTS.md`（台账行）、`reports\task51-gate.ps1`（**只加白名单行**） |

三件功能的写集**互相重叠**（`mobile_data.dart` / `mobile_strings.dart` 都被 T1 与 T2 / T3 触及）
⇒ 按 R8「重叠则串行」，**只派 1 个 worker**，棒次在 worker 内部顺序推进。

派工契约（R8）：worker 必须显式指定模型
`custom_provider:provider-aa5659/deepseek-v4.1-flash-1017` 与 `effort=max`。
派工书 `docs\b61-w1-brief.md` 是唯一实现契约，比本文件正文优先。

## §5 棒次

- [x] T1 习惯管理（新增 / 编辑）：（worker 交付：新增 `mobile_habit_sheet.dart` 440 行 + 7 例；管理列表口径 `listActive()`，非 `listScheduledFor`）移动端能新建习惯（名称必填 + 描述 + 可选频率）、能编辑已有习惯
      （改名 / 改描述 / 改频率）、能归档；管理列表用 `listActive()` 口径，**不含**打卡动作改动。
- [x] T2 记录页自定义区间：（worker 交付：新增 `mobile_records_range_sheet.dart` 180 行 + 5 例；默认近 30 天口径逐字不变，区间切换走 provider 重新取数）记录页可切起止区间，列表按区间取数（`listRange`，含两端）；
      **默认近 30 天逐字不变**；非法区间（起点 > 终点）不崩、不写库、给可见提示。
- [x] T3 详情弹层复用为「新增」入口：（worker 交付：同一弹层双模式 + 5 例；新增态屏蔽标记完成 / 已取消 / 删除，编辑态行为一字未改）同一弹层支持「新增」模式（保存 ⇒ 新建一行）与「编辑」模式
      （保存 ⇒ 改原行），编辑模式**行为一字不变**；新增模式下不出现「标记完成 / 已取消 / 删除」。
- [x] T4 测试：（worker 交付：`b61_mobile_features_test.dart` 558 行 / 17 例全绿；既有 b58 13 + b59 16 + b60 13 = 42 例未删改）新增 `apps\desktop\test\b61_mobile_features_test.dart`，≥ 16 例；
      既有 `b58_mobile_shell_test.dart` 13 例 + `b59_mobile_records_test.dart` 16 例 +
      `b60_mobile_records_test.dart` 13 例必须保持全绿（**不得删改既有断言**）。
- [x] T5 worker 自验门禁：（worker 自验：analyze 逐字 `No issues found!`；desktop 全量 **1515** = 1498 + 17；三包 363 / 177 / 94；HEAD `d175652` 未变、零 git 写操作）`flutter analyze` 逐字 `No issues found!`；desktop 全量
      `1498 + 新增例数` 全绿；`packages\` 三包测试数不变（363 / 177 / 94）；
      `git status --porcelain -uall` 只含声明写集内路径；**零 git 写操作**。
- [x] T6 控制器复核 + 设备验收：（控制器实测：门禁 **PASS** `RUN_AT=2026-12-05 21:10:28` / desktop **1515** / 三包 363 / 177 / 94 / 四 analyze 逐字 `No issues found!` / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0` / `ANDROID_GATE=PASS`；设备侧新 APK **13/13** 判据 PASS + 旧 APK **2/6**（4 条判红）+ 离线 selftest **3/3 vs 0/3**）控制器独立复跑 analyze / 全量 / `reports\task51-gate.ps1`
      （带 `-WithAndroid` 开态）；模拟器上逐项验三件功能（新增习惯 / 自定义区间 / 新增弹层写库）。
- [x] T7 收口：（已落 `docs\handoff-b61-20261205.md`、本文件 T1–T8 全打勾、`AGENTS.md` §7 插入 B61 行）`docs\handoff-b61-20261205.md`、本文件复选框全打勾、`AGENTS.md` §7 插入 B61 行。
- [x] T8 遗留处置：`reports\b60-android\b60-new.apk`（198,460,160 B 重复件）按 R4 **改名归档**（不删），已落 `reports\b61-android\_archive_b61\b60-new.apk.superseded-20261205`（2026-12-05 实测：源位已空、目标字节数 198,460,160 不变），
      并在交接文档登记归档路径与新路径。

## §6 验收判据（硬）

1. `flutter analyze`（desktop）逐字 `No issues found!`，不许用关键词计数代替。
2. desktop 全量测试 = `1498 + 本轮新增例数`，0 fail（实测数字以当轮为准，收口时盘上回读）。
3. `packages\core_data` 363 / `core_db` 177 / `core_domain` 94 三包测试数一字不变。
4. 越界比对：worker 交付路径全部落在 `apps\desktop\lib\src\mobile\**` 或 `apps\desktop\test\b61_*.dart`
   内；`VIOLATIONS=0`、`OUT_OF_SET=0`。
5. 新增/修改的 `.ps1`（如有）纯 ASCII + CRLF + 无 BOM；Dart 源 LF、无 BOM、`print(` 计数 0。
6. 行数判据：`mobile\**` 下每个文件 ≤ 500 行（含本批新增文件）。
7. 零行为变化：既有 42 例（b58 13 + b59 16 + b60 13）全绿且**断言未被删改**。
8. **三件功能的鉴别力判据（R5：每条新判据必须先证明它本来能看见坏样本）**：
   - T1：改前样本（只有勾选、没有新增入口）在同一判据下**判红**（找不到新增习惯入口 / 习惯列表无法写入）。
   - T2：改前样本（固定 30 天窗口）在同一判据下**判红**（选更宽区间时，窗口外的条目不可见）。
   - T3：改前样本（弹层 `entry` 必填、只能改已有行）在同一判据下**判红**（无法以「新增」方式落库）。
   - T1 正向：新增习惯 → `listActive()` 恰多一行且 `name` 一致；编辑 → `name` 变化且行数不变；
     空名 → **一行都不写**；频率成对校验（只给单位不给次数 ⇒ 不写库且有可见提示）。
   - T2 正向：选自定义区间 → 区间内条目可见、**区间外条目不可见**；区间两端当天的条目**都**可见（含两端）。
   - T3 正向：新增模式保存 → 库中**恰多一行**（`date` = 今日、`title` 一致）；编辑模式保存 → 行数不变。
9. 设备验收：模拟器上三件功能逐项操作 + 落证据（uiautomator dump / 截图 / 库回读），
   每项都要有「跑前不可见、跑后可见」的对照，不接受只记 PASS。
10. `release\` 顶层 exe 计数保持 1，唯一可分发包不发生替换（R3）。

## §7 风险与已知坑

- **默认区间必须逐字不变**：T2 改的是数据源的「区间来源」，默认仍是 `today-29`..`today`（`mobile_data.dart:40-42`）
  ⇒ 既有 b59 / b60 断言（近 30 天窗口）在默认态下必须继续绿。
- **`listRange` 含两端**（`isBetweenValues`）：区间判据里的边界日条目**必须**出现，别写成不含端点。
- **区间状态变化要能刷新**：新增的区间 provider / 状态必须在切换区间时让列表重新取数
  （`ref.invalidate` 或直接换 provider 参数），否则「改了区间列表不动」会伪装成「区间没生效」。
- **`listActive()` vs `listScheduledFor()`**：管理列表要用 `listActive()`（全部未归档习惯），
  否则今天没排程的习惯在移动端列不出来 —— 这是 T1 最容易踩的坑。
- **空白名 / 半截频率要在界面挡**：`create` / `updateHabit` 对空名、只给频率单位分别抛 `ArgumentError`
  ⇒ 界面必须先挡并给可见提示，不许让异常冒到框架（移动端没有桌面那套全局错误兜底）。
- **不引入 `flutter_localizations`**：Material 内建日期选择器走英文（先例见 `projects_page.dart:339-341`）。
  界面上的中文标签由我们自己的文案给出，**不要**去改 `MaterialApp.locale`（那会让全应用 Material 文案变英文/异常）。
- **移动端纪律**：`mobile\**` 不得 import `window_manager` / `tray_manager` / `desktop_shell.dart`（B58 纪律）。
- **R4 不删文件**：B60 重复 APK 只能 `Move-Item` 改名归档。
- **门禁用例数是精确等值比较**：复跑必须带当轮实测值（脚本内建 `$baseline=596` 输出的 `DESKTOP_DELTA` 不是本轮增量）。
- **磁盘**：F 盘余量约 15.1 GB，跑全量前必须先把 `apps\desktop\build\test_cache\build` 用 `Rename-Item` 改名挪走，
  否则 OS Error 183 挂死。
- **设备是单资源**：worker 的设备动作与控制器的设备验收必须**串行**，不能并行。
- **`.ps1` 中文**：内嵌中文会触发 `PS1_ASCII_VIOLATIONS=1`，中文一律 `[char]0x....` 拼。
- **git**：worker 不做任何 git 写操作（commit / push / stash / checkout / tag 一律禁止）。

## §8 收口动作（控制器）

1. 独立复跑 analyze + 桌面 / 三包全量 + `reports\task51-gate.ps1 -ExpectDesktopTests <N> -WithAndroid`。
2. 开态设备验收：装新 APK，逐项操作三件功能 + 落证据。
3. 写 `docs\handoff-b61-20261205.md`（完整全文，含盘上回读数字）。
4. 本文件 T1–T8 全打勾（等长替换 `- [ ] ` → `- [x] `）。
5. `AGENTS.md` §7 插入 B61 收口行（带当轮实测数字）。
6. T8 遗留处置：改名归档 `reports\b60-android\b60-new.apk`（已落 `reports\b61-android\_archive_b61\b60-new.apk.superseded-20261205`）。
7. git 写操作仅当用户当轮明确授权。
