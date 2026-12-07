# B63 · W4b 派工书：习惯页 + 按钮 / 习惯打卡自动回填 / 今日页新建选习惯

> 真源：`AGENTS.md`（§2 铁律 R1–R9 / §3 验证装置地图 / §5 工具坑）。
> 棒次顺序：**W4 → W4b → W5（复盘 G4）→ P5 收口**，必须串行（R8：门禁是全局门禁且用精确等值计数，两棒并行会互相破坏计数）。
> 派工对象：worker。控制器（root）只做核验与收口，**不改** `apps\`／`packages\`（R1）。
> 上一棒：W3（已收口，2026-12-07 用户真机确认）。

---

## 0. 背景：本棒要解决的三条真机诉求

用户 2026-12-07 真机回报（原文见 `docs\b63-plan.md` §7 执行日志）：

1. 「直接在习惯页，底部栏的上面，添加一个 + 按钮，而不用进入子菜单添加习惯」
2. 「习惯打卡后，应该和 PC 端一样，自动在计划中回填」
3. 「在『今日』页面，点击时间新建，同样可以选择已经建立的习惯」

同轮用户已确认通过的两项（底栏五项顺序、系统字体最大时底栏不截断）不在本棒范围。

**为什么拆成 W4b 而不是并进 W4**：W4 是学习域（六项硬要求，写集＝`apps\desktop\lib\src\mobile\mobile_learning_tab.dart` 等 13 项），与本棒写集零重叠；且两棒并行会让门禁的精确等值计数互相破坏。W4 落地并收口后再开本棒。

---

## 1. 现状（本棒开工前必须知道的盘上事实，均为控制器回读源码所得）

### 1.1 习惯页与底栏的归属

- 全 `apps\desktop\lib\src\mobile\` 目录**只有一处** `bottomNavigationBar`：在 `mobile_home.dart:147`（外壳 Scaffold），tab 本体是 `IndexedStack` 的一个 body。
- 全 mobile 目录**没有任何** `floatingActionButton`。
- ⇒ 习惯页的 + 按钮必须**新加**，落点见 §2.1。

### 1.2 手机端打卡现状（诉求 2 的根因）

- `apps\desktop\lib\src\mobile\mobile_habits_tab.dart` 的 `_toggleHabitCheckin` 与
  `apps\desktop\lib\src\mobile\mobile_today_tab.dart:225` 的 `_toggleHabitCheckin`
  都**只**调 `habit.upsertCheckin(habitId:, date:, status: done | skip)`，
  **没有任何回填** ⇒ 手机上打完卡，在今天页／计划里看不到痕迹。
- 取消打卡用的是 `status: skip`（今日页注释：「`skip` 的语义是『今天不做、不断连击』，与『取消勾选』最接近」）。

### 1.3 PC 侧的参照实现（本棒必须对齐的口径）

| 动作 | PC 入口 | 调用的仓储方法 |
|---|---|---|
| 打卡 | `apps\desktop\lib\src\pages\habit_manager_page.dart:507` | `HabitRepository.incrementCheckinAndBackfill(habitId:, date:)` |
| 打卡 | `apps\desktop\lib\src\pages\today_page.dart:1017` | 同上 |
| 打卡 | `apps\desktop\lib\src\widgets\habit_checkin_strip.dart:133` | 同上 |
| **取消** | `apps\desktop\lib\src\pages\habit_manager_page.dart:505` | `HabitRepository.decrementCheckinAndBackfill(habitId:, date:)` |
| **取消** | `apps\desktop\lib\src\pages\today_page.dart:1012` | 同上 |

- 实现位置：`packages\core_data\lib\src\repositories.dart:2345` `incrementCheckinAndBackfill`（对偶方法 `decrementCheckinAndBackfill` 在同一 `HabitRepository`）。
- 回填行落库口径（同文件 `_backfillHabitPlanItem`，:2236 起）：
  - `source_type = 'habit'`、`source_id = <习惯 id>`、`is_habit_ref = 1`、`status = 'done'`；
  - 时段 `planned_start / planned_end` = `[打卡分钟 − 15, 打卡分钟]`
    （`kHabitBackfillSpanMinutes = 15`，`packages\core_data\lib\src\repositories.dart:59`；开始时刻下限钳到 0，`end <= start` 时顺延 1 分钟）；
  - 幂等：同一天重复打卡只刷新同一行，不长第二行。
  - 今日已有该习惯的条目 ⇒ **更新**它（重锚时段 + 置 done），**不新建**。
- 文案证据（PC 侧同行为说明）：`apps\desktop\lib\src\l10n\parts\habit.dart:727`。

### 1.4 「点时间新建」的手机端与 PC 端路径

- 手机端：`apps\desktop\lib\src\mobile\mobile_timeline.dart:374` `MobileTimelineSection`（今天 tab 的时间轴区块）
  → 点空位开 `MobileTimelineCreateSheet`（:662）
  → 弹层只有「标题 / 备注 + 保存」，保存走 `TimelineStore.createManual`（:726-734）
  → 保存后有回读校验（:736-740：新建 id 必须在 `planItem.listByDate(date)` 命中）
  ⇒ **没有任何习惯入口**，这就是诉求 3 的根因。
- PC 端（已有完整实现，本棒照抄口径）：
  - `apps\desktop\lib\src\widgets\timeline\day_grid.dart:2314` 点空位 → `SlotContextMenu.show(context, startMinute:, todos:, habits:, slottedTodoIds:)`；
  - 菜单三路（`apps\desktop\lib\src\widgets\timeline\slot_context_menu.dart:14-40`）：
    `SlotMenuManual`（手填）／`SlotMenuTodo`（待办入格）／`SlotMenuHabit`（**习惯入格**）；
  - 选习惯 ⇒ `day_grid.dart:2359-2366` 调 `TimelineStore.createFromHabit(date:, habit:, startMinute:, endMinute:)`，
    该处注释明写：**「习惯入格恒为 `done`（打卡即已做），没有『回填才打勾』这条分叉，所以这里不传时钟两参数」**。

---

## 2. 本棒三项范围与口径

### 2.1 B1 · 习惯页底栏上方的 + 按钮（新建习惯）

- **落点**：`apps\desktop\lib\src\mobile\mobile_home.dart` 的外壳 Scaffold 加 `floatingActionButton:`，**只在当前 tab 是习惯页时显示**（其余 tab 必须隐藏）。
  - 选 tab 内自带 Scaffold 的做法也可接受，但要在报告里说明；优先外壳方案，理由：底栏只此一处，外壳层放 FAB 位置天然在底栏之上，且不会给 tab 再套一层背景/内边距。
- **点击行为**：直接打开**新建习惯**表单，**不再**经过「管理列表」这一层（用户原话：「不用进入子菜单添加习惯」）。
- **复用既有能力**：`apps\desktop\lib\src\mobile\mobile_habit_sheet.dart` 里 `_HabitForm`（:204-208，`habit == null` 即新增）已经具备新建表单逻辑。
  - 若 `MobileHabitManagerSheet` 已暴露可用的「新建」方法 ⇒ 直接调它；
  - 若新建入口被封在私有实现里 ⇒ 在 `mobile_habit_sheet.dart` 暴露一个**公开**入口（如 `showMobileHabitCreateSheet`），FAB 调它。
  - **禁止**：复制第二份表单逻辑；禁止假按钮（点了弹 toast 或空白页）。
- **既有「管理」入口保留**：今日页／习惯页原有的「管理」按钮不能消失；新增入口是**并列的第二入口**。
- **版面纪律**：FAB 不得遮挡底栏标签与列表内容；系统字体 200% 时不 overflow（见 §4）。

### 2.2 B2 · 习惯打卡自动回填（与 PC 同事务）

- **两个入口都要改**（缺一就是半拉子，用户会立刻发现）：
  1. `apps\desktop\lib\src\mobile\mobile_habits_tab.dart` 的 `_toggleHabitCheckin`
  2. `apps\desktop\lib\src\mobile\mobile_today_tab.dart:225` 的 `_toggleHabitCheckin`
- **口径**：
  - 勾选 ⇒ `habit.incrementCheckinAndBackfill(habitId: habit.id, date: date)`；
  - 取消 ⇒ `habit.decrementCheckinAndBackfill(habitId: habit.id, date: date)`；
  - **不再**用 `upsertCheckin(status: skip)` 充当「取消」——PC 的取消就是 decrement，skip 是「今天不做」的另一回事，口径不能混。
  - 取消后那条回填行**由 `decrementCheckinAndBackfill` 自己处理**；本棒**不得**自己再写一遍删行/改行逻辑（两处一起做会双重撤销）。
- **刷新**：打卡/取消后要失效今天页与习惯页的数据 provider
  （今天页已知有 `mobileTodayEntriesProvider` / `mobileHabitsProvider` / `mobileCheckinsProvider`，见 `mobile_today_tab.dart:31-36`），
  否则打卡数与回填行不会即时刷新（PC 侧用 `invalidateHabitCheckinProviders`，手机端按本地 provider 清单失效即可）。
- **禁止**：在 UI 层直接 INSERT `plan_item`；回填必须走仓储既有事务通道。

### 2.3 B3 · 今日页点时间新建时可选已建立的习惯

- **位置**：`MobileTimelineCreateSheet`（`apps\desktop\lib\src\mobile\mobile_timeline.dart:662`）里加**习惯选择**控件
  （下拉或可点选列表，数据取今天页已有的 `mobileHabitsProvider`；**只列未归档习惯**；一个习惯都没有时该控件不出现，不留空白区）。
- **保存口径**：
  - 选了习惯 ⇒ 走 `TimelineStore.createFromHabit(date:, habit:, startMinute:, endMinute:)`，
    **不传** `todayIso` / `nowMinute`（对齐 PC 的「习惯入格恒为 done」）；
  - 没选 ⇒ 维持现有 `TimelineStore.createManual`（:726-734）路径不变。
  - 标题默认取习惯名、允许用户改（PC 侧习惯入格标题＝习惯名）。
  - **禁止**另起一条 `plan_item` INSERT：必须走 `TimelineStore`（桌面同一写入通道）。落库字段由 `createFromHabit` 自己决定，先读源码确认它写什么，不要在 UI 层复刻。
- **回读校验**（鉴别力判据，不是装饰）：
  - 保留现有回读（:736-740，新建 id 必须在 `planItem.listByDate(date)` 命中）；
  - **习惯分支额外回读**：该行的 `source_type` / `source_id` 必须命中选中的习惯 id。

---

## 3. 写集（只有这 5 个文件；不在表内的一律不许改）

| # | 文件 | 改什么 |
|---|---|---|
| 1 | `apps\desktop\lib\src\mobile\mobile_habits_tab.dart` | B2 打卡回填 |
| 2 | `apps\desktop\lib\src\mobile\mobile_today_tab.dart` | B2 打卡回填 |
| 3 | `apps\desktop\lib\src\mobile\mobile_timeline.dart` | B3 新建弹层加习惯选择 |
| 4 | `apps\desktop\lib\src\mobile\mobile_habit_sheet.dart` | 条件：暴露公开的「新建习惯」入口（§2.1） |
| 5 | `apps\desktop\lib\src\mobile\mobile_home.dart` | B1 外壳 FAB（只在习惯页显示） |
| 6 | `apps\desktop\test\b63_mobile_habits_backfill_test.dart` | **控制器补登**：新增 widget 测试（B1/B2/B3 覆盖，好样本与坏样本各一，判据有鉴别力） |
| 7 | `reports\b63-android\b63_device_accept_w4b.py` | **控制器补登**：新建设备验收装置（新文件，**不改** b60/b61/b63 冻结装置） |
| 8 | `docs\b63-w4b-report.md` | **控制器补登**：交付报告（改了哪些文件带行号、门禁终值数字、设备判据原始数值、未做/未验证清单、本棒踩到的坑） |
| 9 | `apps\desktop\test\b63_mobile_habits_test.dart` | **控制器补登（2026-12-07 20:48）**：W3 遗留用例的断言与本棒「取消打卡＝decrement」口径冲突 ⇒ 改用例名 + 2 条断言（`status == CheckinStatus.done.code`、`value == 0`） |

> **控制器写集追加（第 9 行 · 2026-12-07 20:48 · R1 先例 Task 21「收口补」行）**：worker 实跑中发现
> `apps\desktop\test\b63_mobile_habits_test.dart`（W3 遗留文件）的断言与本棒「取消打卡＝`decrementCheckinAndBackfill`」
> 口径直接冲突：不改则该文件必然红，且改用例数会让门禁精确等值口径漂移。按 R1「若某文件确实必须改而计划表没写，
> **先由控制器在写集表里显式追加一行并留档**」补登第 9 行。
> 本次追加**只登记范围与事实，不改动任何判据阈值**：门禁白名单已覆盖 `apps/desktop/test/*` ⇒
> **无需修改 `reports\task51-gate.ps1`**；desktop 用例数期望值仍以 `-ExpectDesktopTests 1579` 为准
> （1573 + W4b 新增 6 例，W3 遗留文件的用例数**不变**，只改断言与用例名）。

> **控制器写集追加（R1 先例：Task 21「收口补」行）**：2026-12-07 控制器派工前补登第 6–8 行。
> 理由：① 第 6 行是台账「每批共同出口判据 3（新增 widget 测试、判据有鉴别力）」的必需产物，
> 原表未列测试文件；② 第 7 行是 brief §6 交付物 4/5 的载体（原表未列装置文件）；
> ③ 第 8 行是 brief §6 交付物 7 的载体（原表未列报告文件）。
> 门禁白名单已覆盖 `apps/desktop/test/*`、`apps/desktop/lib/src/mobile/*`、`reports/b63-*`、
> `docs/b63-*` ⇒ **本棒无需修改 `reports\task51-gate.ps1`**。表内其余内容不变。

- **禁改**：`apps\desktop\lib\src\mobile\mobile_capture_tab.dart`、`apps\desktop\lib\src\mobile\mobile_entry_detail_sheet.dart`。
- **禁改（属 W4 域）**：`mobile_learning_tab.dart`、`mobile_learning_material_sheet.dart`、W4 新增的 reader 文件、`apps\desktop\android\app\src\main\AndroidManifest.xml`。
- **禁改**：`packages\**`、`AGENTS.md`、`docs\b63-plan.md`（台账与复选框由控制器写，R6）。
- 如确实需要写集外的文件，先在报告里写明理由与替代方案，**不要**擅自扩大写集。

---

## 4. 硬约束

- **移动壳三纪律**：
  1. 不 import 桌面插件（`window_manager`／`tray_manager`／`desktop_shell.dart`）；
  2. 数据全真（禁假数据／占位页／假按钮）；
  3. 不写死高度（系统字体 200% 时不 overflow，widget 测试里 `tester.takeException()` 为 null）。
- **Dart 源**：LF 换行、无 BOM、无 `print(`。
- **脚本**：`.ps1` 纯 ASCII、CRLF、无 BOM；本棒大概率不需要新增 `.ps1`。
- **命名**：新增文件／目录名不得含中文（R9）。
- **不做 git 写操作**：commit / push 由控制器在用户当轮授权后统一做。
- **B64 未开工**：手机与 PC 不同步，本棒所有数据都来自本机真库。

---

## 5. 已知坑（W3 期间实跑沉淀，逐条适用）

1. 底部弹层标题**不在**「页面标题带」内 ⇒ 判「弹层已关」要按**全树无该标题**判。
2. Flutter 把行文本并进 `CheckBox` 语义节点、节点覆盖整行 ⇒ 语义框**中心**落在不可点的文字列，点**行首图标区 `x1+24`** 才响应（手点 (540,672) 无反应、(66,672) 立即生效）。
3. 表单不自动聚焦时 `input text` 是静默空操作 ⇒ 先点中输入框再打字，并回读字段值。
4. Gradle 卡在 `storage.googleapis.com` 拉引擎 jar（临时文件停在 ~44 KB 不增长、daemon 零写入）⇒ 换国内镜像重跑，别反复等。
5. `adb install` 要求 `.apk` 后缀；正控前先 `pm clear`。
6. `adb shell pidof com.actlog.actlog` → 空；正确包名 `com.practilog.actlog`。
7. release 包不可 `run-as` ⇒ 设备判据以 **UI 证据**为主，别把「能直查 DB」当前提。
8. **本棒新增**：外壳 FAB 与底栏标签可能重叠；200% 字号下标签由 `FittedBox(scaleDown)` 缩放，设备侧换行判据无鉴别力，overflow 结论只能来自 widget 测试。
9. **本棒新增**：打卡语义从 `upsertCheckin(skip)` 改成 `decrement*` 后，**取消打卡**的观感从「计数保留但不算数」变成「计数减一」——这是 PC 的口径（PC 取消即 decrement），按 PC 走，不要自己发明第三种语义。

---

## 6. 交付物（七件）

1. **代码**：§3 写集内的改动。
2. **门禁全绿**：`reports\task51-gate.ps1`
   - 跑前必须把 `apps\desktop\build\test_cache\build` 用 `Rename-Item` 绝对路径**改名挪走**（不删），否则 OS Error 183 挂死；
   - 只认 `reports\task51-gate\summary.txt`（`VIOLATIONS=0`、`OUT_OF_SET=0`），不认退出码；
   - **desktop 测试数是精确等值**：在报告里写明最终数字，控制器收口时用 `-ExpectDesktopTests <数>` 复核。
3. **`flutter analyze` 四包**逐字 `No issues found!`。
4. **设备正控**（模拟器，报告里写**原始数值**）：
   - 打卡后今日页出现该习惯的回填行（时段＝打卡分钟 ±15 口径、状态＝已完成）；
   - 习惯页 + 按钮能打开新建表单且能存成真习惯；
   - 今日页点空位新建时能选习惯，存出来的条目关联到选中的习惯。
5. **设备负控**：装 W3 冻结包 `reports\b63-android\b63w3-arm64-release-20261207_000520.apk`
   （40,803,709 B／sha16 `7CEDAF7D7BB0D122`）⇒ **上面三个新入口在 UI 上都不存在**，负控判据为 PASS。
   （负控包是 W4 的负控对象，本棒沿用同一冻结副本，源包保留不删。）
6. **arm64 取证包**：落在 `reports\b63-android\` 下，
   **不进 `release\`、不上传、不抬版本**（R3）。唯一可分发包仍是
   `release\actlog-Setup-1.2.15_20261204-124550.exe`（23,077,075 B／sha16 `7A953D5D1194CDC1`）。
7. **报告** `docs\b63-w4b-report.md`：改了哪几个文件（带行号）、门禁终值数字、
   设备判据原始数值、**未做 / 未验证**清单、本棒踩到的坑。

---

## 7. 验收判据（控制器收口时逐条核，判据要有鉴别力）

**源码判据**

- ① `mobile_habits_tab.dart` 与 `mobile_today_tab.dart` 中 `upsertCheckin` 调用 **0 命中**；
  `incrementCheckinAndBackfill` 与 `decrementCheckinAndBackfill` **各 ≥1 命中**（两个文件都要有）。
- ② `mobile_home.dart` 中 `floatingActionButton` **≥1 命中**，且只在习惯 tab 显示的判据可在源码里指出。
- ③ `mobile_habit_sheet.dart` 存在**公开**的新建入口（供 FAB 调用）。
- ④ `mobile_timeline.dart` 中 `createFromHabit` **≥1 命中**，且 `MobileTimelineCreateSheet` 内有习惯选择控件。
- ⑤ `mobile_timeline.dart` 中 `createManual` 路径**仍在**（不选习惯时行为不变）。

**门禁判据**

- ⑥ `reports\task51-gate\summary.txt`：`VIOLATIONS=0`、`OUT_OF_SET=0`；desktop 测试数精确等值；四包 analyze 逐字 `No issues found!`。

**设备判据**

- ⑦ 正控：打卡后今日页出现回填行（`source_type='habit'`、`is_habit_ref=1`、`status='done'`）；FAB 能开真表单；点时间新建能选习惯并写成关联行。
- ⑧ 负控：W3 冻结包装上后 ②③④ 的新入口在 UI 上**不存在**（否则说明装错包／没换包）。
- ⑨ 鉴别力：好样本绿 **且** 坏样本红；0 命中 ≠ 生效。

**台账判据**

- ⑩ `docs\b63-plan.md` §4 的 W4b 行由**控制器**打勾（R6）；worker 不碰复选框。
- ⑪ 本棒**不**做 commit / push（R3 + 待用户当轮授权）。

---

## 8. 附录：可直接抄进代码的 API 事实

```text
packages\core_data\lib\src\repositories.dart
  :59    kHabitBackfillSpanMinutes = 15
  :2345  Future<double> incrementCheckinAndBackfill({required String habitId, required String date, int? checkinMinute})
  HabitRepository.decrementCheckinAndBackfill({required String habitId, required String date})   // PC 取消打卡用的对偶方法
  _backfillHabitPlanItem(...)  // 写回填行：source_type='habit' / source_id / is_habit_ref=1 / status='done'
                                // 时段 [打卡分钟-15, 打卡分钟]，幂等

apps\desktop\lib\src\widgets\timeline\timeline_store.dart
  createManual({date, title, startMinute, endMinute, detail, todayIso, nowMinute})
      → source_type='manual'；落进已过去的时段默认 done（回填判定用 isBackfill）
  createFromHabit({date, habit, startMinute, endMinute, ...})
      → 习惯入格恒为 done，不传时钟两参数（见 day_grid.dart:2360 注释）

apps\desktop\lib\src\widgets\timeline\slot_context_menu.dart
  sealed class SlotMenuChoice { SlotMenuManual / SlotMenuTodo / SlotMenuHabit }
  SlotContextMenu.show(context, {startMinute, todos, habits, slottedTodoIds})

apps\desktop\lib\src\mobile\mobile_timeline.dart
  :374  MobileTimelineSection   （今天 tab 的时间轴区块）
  :470  showModalBottomSheet → MobileTimelineCreateSheet
  :662  MobileTimelineCreateSheet（date, todayIso, nowMinute, startMinute, intent）
  :712  _save() → TimelineStore.createManual(...) → 回读 planItem.listByDate(date) 校验
```
