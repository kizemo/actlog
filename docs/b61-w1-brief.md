# B61 派工书 · W1 · 移动端功能增量三件

> 本文件是 **B61 W1 的唯一实现契约**，比 `docs\b61-plan.md` 正文优先。
> 批次：B61 / 棒次 T1–T5 / 前置 B60（desktop 基线 1498）
> 规范真源：`F:\soft\00selfmade\practilog\AGENTS.md`（§2 铁律 R1–R9、§5 坑速查）

---

## §1 目标（一句话）

在**移动端**落地三件功能增量，并让每一条判据都**先红后绿**（R5 鉴别力）：

1. **习惯管理（新增 / 编辑）** —— 今日页习惯区从「只能勾选」变成「能新增、能编辑、能归档」。
2. **记录页自定义区间** —— 记录页从「写死近 30 天」变成「默认近 30 天 + 可切自定义起止区间」。
3. **详情弹层复用为「新增」入口** —— 条目详情弹层增加「新增」模式，保存即**新建**一行。

三件都**不需要改 `packages\**`、不改 DB schema、不新增依赖**（`listRange` / `create` / `createHabit` / `updateHabit` 都已存在）。

---

## §2 写集与禁止项（R1 / R8）

| 可写 | 路径 |
|---|---|
| 产品代码 | `apps\desktop\lib\src\mobile\**` |
| 测试 | `apps\desktop\test\b61_*.dart` |
| 自己的证据 | `reports\b61-w1\**` |

**禁止**（写了就是越界，门禁会红）：

- 任何 `packages\**` 文件（core_data / core_db / core_domain 一律不动）。
- `apps\desktop\lib\main.dart`、`lib\src\app.dart`、`lib\src\mobile_shell.dart`、`lib\src\l10n\**`、
  `apps\desktop\pubspec.yaml`、`apps\desktop\analysis_options.yaml`。
- `docs\**`、根 `AGENTS.md`、`reports\task51-gate.ps1`（台账是控制器的事）。
- **任何 git 写操作**：`commit` / `push` / `stash` / `checkout` / `tag` / `reset` 一律禁止。
- 不新增任何依赖（**尤其不得引入 `flutter_localizations`**）。
- `mobile\**` 不得 import `window_manager` / `tray_manager` / `desktop_shell.dart`（B58 纪律）。

---

## §3 动手前必读（不要凭想象改）

- `apps\desktop\lib\src\mobile\mobile_data.dart`（119 行）—— 记录页数据源、固定 30 天窗口、纯函数 `filterMobileRecords`。
- `apps\desktop\lib\src\mobile\mobile_records_tab.dart`（241 行）—— 记录页；`_RecordsRow` 行模型（`ListView.builder`）。
- `apps\desktop\lib\src\mobile\mobile_today_tab.dart`（210 行）—— 今日页；`_HabitRow` 勾选行。
- `apps\desktop\lib\src\mobile\mobile_entry_detail_sheet.dart`（270 行）—— 详情弹层；`entry` 是**必填**构造参数。
- `apps\desktop\lib\src\mobile\mobile_capture_tab.dart`（166 行）—— 现有「记一条」写法（`create` → 按日期读回 → 展示）。
- `apps\desktop\lib\src\mobile\mobile_strings.dart`（238 行）—— 移动端文案集中地（**只追加 getter**，既有 getter 字面量一字不动）。
- `apps\desktop\test\b59_mobile_records_test.dart`（16 例）、`b60_mobile_records_test.dart`（13 例）—— **测试夹具写法照抄这两份**。
- `packages\core_data\lib\src\repositories.dart`：`PlanItemRepository.create`（:355）、`listRange`（:323，**含两端**）、
  `HabitRepository.createHabit`（:1826）、`updateHabit`（:1881）、`archive`（:1859）、`softDeleteHabit`、`listActive`（:1486）、
  `listScheduledFor`（:1496）。

---

## §4 实现契约（三件，逐条）

### 4.1 T1 习惯管理（新增 / 编辑）

- **入口**：今日页习惯区（`mobile_today_tab.dart`）加一个按钮「**管理习惯**」（key `mobile-habit-manage`），
  点击打开**习惯管理弹层**（`showModalBottomSheet`，`isScrollControlled: true`）。
- **列表口径**：管理列表用 `habit.listActive()`（**全部未归档习惯**）—— **不是** `listScheduledFor(today)`
  （那个只含今日排程的习惯，今天没排程的习惯就列不出来，这是本棒最容易踩的坑）。
  ⇒ 需要在 `mobile_data.dart` 加一个 provider（如 `mobileActiveHabitsProvider`）。
- **新增**：管理弹层里的「**新增习惯**」按钮（key `mobile-habit-new`）打开编辑表单（可复用同一表单组件）：
  - 名称（key `mobile-habit-name`，**必填**）、
  - 描述（key `mobile-habit-description`，可选）、
  - 频率（**可选、成对**）：单位 `每天 / 每周 / 每月`（`HabitFrequencyUnit.day / week / month`）+ 次数
    （上限按单位 24 / 7 / 31，见 `HabitFrequencyUnit.maxTimes`）。
  - 保存 ⇒ `habit.createHabit(name:, description:, frequencyUnit:, frequencyTimes:)`；
    **留空频率就是不传频率字段**（默认每天排程）。
- **编辑**：每条习惯一个「**编辑**」按钮（key `mobile-habit-edit-<habitId>`）⇒ 同一表单预填现有值 ⇒ 保存 ⇒
  `habit.updateHabit(id:, name:, description:, frequencyUnit:, frequencyTimes:)`。
  - 频率**清空**用 `clearFrequency: true`（此时不得再传频率值）。
- **归档**：编辑表单里一个「**归档**」按钮 ⇒ `habit.archive(id:)`（不删历史打卡）。
- **错误处理**：`name` 空白、只给频率单位不给次数 ⇒ 仓储层会抛 `ArgumentError`
  ⇒ **界面必须先挡**并给可见的内联提示（沿用 `mobile_capture_tab.dart` / `mobile_entry_detail_sheet.dart`
  的 `_error` 内联提示写法），**不许让异常冒到框架**。
- **刷新**：新增 / 编辑 / 归档成功后要 `ref.invalidate` 相关 provider（`mobileHabitsProvider` /
  `mobileActiveHabitsProvider` / `mobileCheckinsProvider`），否则界面不更新。
- **打卡不受影响**：今日页现有的勾选行为一字不变（既有 b58 / b59 / b60 断言不得变红）。

### 4.2 T2 记录页自定义区间

- **默认不变**：默认区间 = `today-29`..`today`（**逐字沿用** `mobile_data.dart:40-42` 的算法），
  既有 b59 / b60 断言在默认态下必须继续绿。
- **入口**：记录页加一个「**区间**」按钮（key `mobile-records-range`）⇒ 打开区间选择（`showDateRangePicker`
  或自建面板，见下方「日期选择器」约束）⇒ 选完写回区间状态。
- **取数**：`mobileHistoryEntriesProvider` 改为**按区间取数**（仍走 `PlanItemRepository.listRange(start, end)`）。
  区间状态建议放 `mobile_data.dart` 里一个可 `invalidate` 的 provider / 状态持有者，
  **区间一变必须让列表重新取数**（否则「改了区间列表不动」会伪装成「区间没生效」）。
- **含两端**：`listRange` 用 `isBetweenValues` ⇒ **区间两端的条目都要出现**，别写成不含端点。
- **非法区间**：起点 > 终点 ⇒ **不崩、不写库**，给可见提示（并保持上一次有效区间或回落到默认，二选一，
  但要在报告里写明选了哪种）。
- **日期选择器约束（重要）**：本项目**不引入 `flutter_localizations`**、`MaterialApp.locale` 未设
  ⇒ Material 内建日期选择器走**英文** `DefaultMaterialLocalizations`。桌面端已有同款先例
  （`apps\desktop\lib\src\pages\projects_page.dart:339-341` 的注释已登记这一限制）⇒ **照抄该先例**：
  Material 面板是英文没关系，**中文标签由我们自己的文案给出**。
  **不要**改 `MaterialApp.locale`（那会动全应用 Material 文案）。
- 区间选中后，**副标题**要能反映当前区间（现有 `mobileRecordsSubtitle` 是「近 30 天」类文案）。

### 4.3 T3 详情弹层复用为「新增」入口

- **同一弹层两种模式**：把 `MobileEntryDetailSheet` 的 `entry` 从**必填**改为可选，
  并增加一个模式开关（推荐：`MobileEntryDetailSheet.newEntry()` 命名构造，或 `entry == null` 表示新增模式）。
  - **编辑模式**（既有调用点 `mobile_records_tab.dart:52-59`）行为**一字不变**：
    保存 ⇒ `setTitle` + `setDetail`；「标记完成 / 已取消 / 删除」按钮**照旧存在**。
  - **新增模式**：标题 / 备注为空；保存 ⇒ `PlanItemRepository.create(date: today, title:, detail:)`
    （日期口径 = `todayProvider`，与 `mobile_capture_tab.dart:56` 一致）⇒ **新建**一行。
- **新增模式下不出现**「标记完成 / 已取消 / 删除」三个按钮（新建的行没有 id 可标记 / 删除）。
  判据要能区分这两种模式 ⇒ 用 `find.byKey` 的**存在与否**断言。
- **空标题**：新增模式下标题为空 ⇒ 沿用现有「`mobileCaptureEmptyTitle`」内联提示，**不写库**。
- **写完要读回**：沿用 `mobile_capture_tab.dart:62-72` 的口径 —— 写完按同一日期读回，
  **读不回来直接抛 `StateError`**（不吞异常）。
- **入口**：记录页（或今日页）加一个「**新增记录**」按钮（key `mobile-entry-new`）⇒ 打开新增模式的弹层。
  建议放记录页顶部（与「区间」按钮同一行）。

### 4.4 文案

- 全部新文案**只追加**到 `apps\desktop\lib\src\mobile\mobile_strings.dart`，按既有写法给
  **中英两份**（`extension MobileStrings on AppLocalizations` + `_en` 判断），**既有 getter 字面量一字不动**。
- 建议中文标签（设备侧验收脚本按这些字面量定位，**改文案要同步改脚本**）：
  「管理习惯」「习惯管理」「新增习惯」「编辑」「归档」「习惯名称」「习惯说明」「频率」「次数」
  「每天」「每周」「每月」「保存」「区间」「开始日期」「结束日期」「近 7 天」「近 30 天」「近 90 天」
  「应用」「新增记录」「区间的开始日期不能晚于结束日期」。

---

## §5 判据（硬，必须全绿）

### 5.1 通用

1. `flutter analyze`（desktop）**逐字** `No issues found!`（不许用「数 info 关键词」代替）。
2. desktop **全量** `flutter test --reporter compact` = `1498 + 本轮新增例数`，0 fail。
3. 三包 `dart test`：core_data **363** / core_db **177** / core_domain **94** —— **一字不变**（不许改 `packages\`）。
4. 既有 **42 例**（b58 13 + b59 16 + b60 13）全绿，且**断言未被删改**。
5. `git status --porcelain -uall` 只含 §2 写集内路径；`git diff --stat` 只含写集内文件。
6. `mobile\**` 下每个文件 ≤ 500 行（含新增文件）；Dart 源 LF、无 BOM、`print(` 计数 **0**。
7. 新增 `.ps1`（如果你写了的话）必须**纯 ASCII**（中文用 `[char]0x....` 码点拼）+ CRLF + 无 BOM。

### 5.2 三件功能各自的判据（写进 `apps\desktop\test\b61_mobile_features_test.dart`，≥ 16 例）

**T1 习惯管理**

- 新增习惯 ⇒ `habit.listActive()` **恰多一行**，`name` 与输入一致。
- 编辑习惯 ⇒ `name` 变成新值，**行数不变**。
- 空名 ⇒ **一行都不写**（`listActive()` 长度不变）+ 界面有可见错误提示。
- 只给频率单位不给次数 ⇒ 不写库 + 有可见提示。
- 频率成对（每周 3 次）⇒ 落库 `frequency_unit='week'`、`frequency_times=3`。

**T2 自定义区间**

- 默认态：区间 = 近 30 天（与改前逐字一致）。
- 自定义区间：区间内条目可见、**区间外条目不可见**。
- 区间**两端当天的条目都可见**（含两端）。
- 非法区间（起点 > 终点）⇒ 不崩、不写库、有可见提示。

**T3 详情弹层复用为「新增」**

- 新增模式保存 ⇒ 库中**恰多一行**（`date` = 今日、`title` 一致）。
- 编辑模式保存 ⇒ 行数**不变**、`title` 被改写。
- 新增模式下「标记完成 / 已取消 / 删除」三个按钮**不存在**；编辑模式下**存在**。

### 5.3 鉴别力（R5，**红样本必须留证**）

每件功能**先写判据测试、在实现落地前跑一次**，把**红**的输出落盘：

- `reports\b61-w1\control-red-t1.log`
- `reports\b61-w1\control-red-t2.log`
- `reports\b61-w1\control-red-t3.log`

三份日志里要能看出「断言失败在哪个用例、失败信息是什么」。**没有红样本 = 判据没牙**，
控制器会打回重做。（R5：拿不到证据就如实登记「未做 + 遗留」，不许拿替代手段充数。）

---

## §6 自验命令（worker 自己跑，落日志）

```powershell
$ErrorActionPreference='Stop'
$root='F:\soft\00selfmade\practilog'
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'
$env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'

# R2 前置：先把 test_cache\build 改名挪走，否则 OS Error 183 挂死
$tc=Join-Path $root 'apps\desktop\build\test_cache\build'
if(Test-Path -LiteralPath $tc){
  Rename-Item -Path $tc -NewName ('build.b61w1_' + (Get-Date -Format 'yyyyMMdd_HHmmss'))
}

# analyze（desktop + 三包）
& 'F:\soft\flutter\flutter\bin\flutter.bat' analyze 2>&1 | Out-File -Encoding utf8 (Join-Path $root 'reports\b61-w1\analyze-desktop.log')
& 'F:\soft\flutter\flutter\bin\dart.bat' analyze (Join-Path $root 'packages\core_data') 2>&1 | Out-File -Encoding utf8 (Join-Path $root 'reports\b61-w1\analyze-core_data.log')
& 'F:\soft\flutter\flutter\bin\dart.bat' analyze (Join-Path $root 'packages\core_db') 2>&1 | Out-File -Encoding utf8 (Join-Path $root 'reports\b61-w1\analyze-core_db.log')
& 'F:\soft\flutter\flutter\bin\dart.bat' analyze (Join-Path $root 'packages\core_domain') 2>&1 | Out-File -Encoding utf8 (Join-Path $root 'reports\b61-w1\analyze-core_domain.log')

# 全量测试（桌面 + 三包）
& 'F:\soft\flutter\flutter\bin\flutter.bat' test --reporter compact 2>&1 | Out-File -Encoding utf8 (Join-Path $root 'reports\b61-w1\test-desktop.log')
& 'F:\soft\flutter\flutter\bin\dart.bat' test (Join-Path $root 'packages\core_data') 2>&1 | Out-File -Encoding utf8 (Join-Path $root 'reports\b61-w1\test-core_data.log')
& 'F:\soft\flutter\flutter\bin\dart.bat' test (Join-Path $root 'packages\core_db') 2>&1 | Out-File -Encoding utf8 (Join-Path $root 'reports\b61-w1\test-core_db.log')
& 'F:\soft\flutter\flutter\bin\dart.bat' test (Join-Path $root 'packages\core_domain') 2>&1 | Out-File -Encoding utf8 (Join-Path $root 'reports\b61-w1\test-core_domain.log')

# 写集自检
git -C $root status --porcelain -uall
```

⚠️ `flutter test` 的 compact 报告器用 `\r` 覆盖进度行 ⇒ **统计用例数以输出末尾的汇总行**
（`All tests passed!` / `+N -M`）为准，别数屏幕片段（AGENTS.md §5 坑 50 / 坑 66）。

⚠️ 跑全量前**必须**先改名挪走 `apps\desktop\build\test_cache\build`（F 盘余量约 15 GB）。

⚠️ 若门禁红灯且失败点**不在你的文件里** ⇒ 先查并发写入（mtime 稳定 ≥30 s + sha16 未变），再怀疑自己。

---

## §7 交付物

1. `reports\b61-w1\w1-report.md` —— 实现说明 + **每个判据的落点**（哪个用例证明哪条）+ 红样本三份日志的指针 +
   偏离本派工书之处（若有任何） + **未验证 / 遗留**如实登记。
2. `reports\b61-w1\*.log` —— analyze / 测试 / 写集自检原始日志。
3. `reports\b61-w1\control-red-t{1,2,3}.log` —— 红样本（§5.3）。
4. `apps\desktop\test\b61_mobile_features_test.dart` —— 新增测试（≥ 16 例）。

## §8 收尾自查（worker 交回前逐条确认）

- [ ] `apps\**` 之外**零改动**（`git status --porcelain -uall` 自证）。
- [ ] `packages\**` **零改动**（三包测试数 363 / 177 / 94 未变）。
- [ ] 既有 42 例全绿、断言未被删改。
- [ ] 三份红样本日志已落盘且**内容是红的**。
- [ ] analyze 逐字 `No issues found!`。
- [ ] 全量测试 0 fail，末尾汇总行已抄进报告。
- [ ] **零 git 写操作**（`git log -1` 的 HEAD 与开工时一致）。
- [ ] 报告里写明了「哪些做完了、哪些没做完、哪些没验证」。
