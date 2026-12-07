# B63 · W5 派工书：移动端复盘（晨定计划 + 晚复盘，G4）

> 真源：`AGENTS.md`（§2 铁律 R1–R9 / §3 验证装置地图 / §5 工具坑）。
> 棒次顺序：**W4 → W4b → W5（复盘 G4，原 P3 顺延）→ P5 收口**，必须串行
> （R8：门禁是全局门禁且用**精确等值**计数，两棒并行会互相破坏计数）。
> 派工对象：worker。控制器（root）只做核验与收口，**不改** `apps\`／`packages\`（R1）。
> 上一棒：W4b（习惯页 + 按钮 / 打卡自动回填 / 今日页新建选习惯）。

---

## 0. 背景：本棒要补齐的第四块

用户 2026-12-06 真机原话：「也缺少待办、学习、循环任务、**复盘**等等模块或页面。」
前四块已分别在 W2（待办池 + 循环任务）、W3/W4（学习页）落地，本棒补 **G4 复盘**。

桌面端复盘由两段构成，本棒**两段都做**：

| 段 | 桌面承载 | 性质 |
|---|---|---|
| **晨定计划（站会）** | `apps\desktop\lib\src\widgets\standup_section.dart` | **只读**：昨日亮点 / 今日优先 / 阻塞项，三段由 `core_data` 的 `StandupBuilder` 自动生成 |
| **晚复盘** | `apps\desktop\lib\src\widgets\review_section.dart` | **可写**：学到了什么 / 做得好 / 待改进，三段各自可独立留白，落库到当日 `day_log` |

**为什么不是第三块**：桌面还有 `widgets\goal_month_review.dart`（月度目标复盘），
依赖目标/蓝图数据，而目标模块属 **G6（用户未点名、裁决为不纳入本批）** ⇒ 本棒不做。

---

## 1. 现状（本棒开工前必须知道的盘上事实，均为控制器实读源码所得）

### 1.1 晚复盘：桌面是怎么存的（口径必须逐字对齐）

- 控件：`apps\desktop\lib\src\widgets\review_section.dart`（366 行）。
- **三段字段**（`review_section.dart:50-66`，文案 key）：
  `l10n.todayReviewFieldLearn`（学到了什么）／`l10n.todayReviewFieldGood`（做得好）／
  `l10n.todayReviewFieldImprove`（待改进），每段各有 hint（`*_Hint`）。
- **落库通道**：`DayLogRepository.saveReview(logId, ReviewDraft)`，
  `Draft` 字段＝`learning` / `good` / `improve` / `controllable` / `uncontrollable`。
  - **三段各自可独立留白**：任一段为空不影响其余段落落库（`review_section.dart:24-27` 注释）。
  - **⚠ 必须原样带回 `controllable` / `uncontrollable`**：这两列 UI 已删但库里可能有历史值，
    `saveReview` 仍然写它们（`packages\core_data\lib\src\repositories.dart:164` 附近）。
    传空串会把用户的历史内容**静默清空** ⇒ **删 UI 不等于删数据**（`review_section.dart:68-78` 注释）。
  - `next_action` **不属于本段**：由心态侧 `saveMood` 的可选参数所有（`repositories.dart:187` 附近）。
- **读写接口**（`packages\core_data\lib\src\repositories.dart:76` `DayLogRepository`）：
  - `Future<DayLogData?> findByDate(String date)` —— 读，不存在返回 null；
  - `ensureByDate(date)` —— **幂等**补建当日行（不写库也不写 oplog）；
  - `watchByDate(date)` —— Stream，读到桌面端写入的变化；
  - `saveReview(logId, draft)` —— 写。
- **桌面 provider**（`apps\desktop\lib\src\providers.dart:46`）：
  `dayLogProvider` = StreamProvider，先 `ensureByDate(date)` 再 `watchByDate(date)`，
  日期口径是 `selectedDateProvider`。
  ⇒ **移动端不要复用它**（它挂在桌面的“选中日期”上），见 §2.2。

### 1.2 晨定计划：生成逻辑在 `core_data`，两端共用

- 生成器：`packages\core_data\lib\src\standup.dart`
  - `StandupBuilder.build({required StandupInput input, StandupConfig config = const StandupConfig()})`
    → `StandupBrief(date, yesterdayHighlights, todayPriorities, blockers)`（`:114-130`）。
  - `StandupInput({required String date, List<StandupPlanRow> todayItems, yesterdayItems,
    String yesterdayGoodText, List<...> projectBlockers})`（`:57-79`）。
  - `StandupPlanRow`：`id / title / date / status / quadrant / priorityAbc / resultNote / carriedOverDays`。
  - `StandupEntry`：`title / note / quadrant / priorityAbc`。
  - 三段的取舍与排序全在 `StandupBuilder` 里，**已被 core_data 单测覆盖** ⇒
    **移动端不要复刻任何“哪条算亮点/优先/阻塞”的判断**，只喂数据、只渲染。
- 桌面 provider：`apps\desktop\lib\src\providers_p1.dart:31` `standupBriefProvider`：
  - 今日条目＝`planItemsProvider`（桌面口径，**移动端不许 import `providers_p1.dart`**）；
  - 昨日条目＝`planItem.listByDate(昨天)`；
  - 昨日亮点兜底文本＝`dayLog.findByDate(昨天)?.good ?? ''`；
  - `PlanItemData → StandupPlanRow` 的映射在 `providers_p1.dart:54-63`
    （`carriedOverDays` 恒为 0：P1 的排期模型没有原始计划日，顺延天数无从计算）。
- 桌面渲染：`standup_section.dart` 三段 + 每段条数标题
  （`l10n.todayStandupSectionCount(label, count)`）+ 空态提示（`*_Empty`）+ 行尾象限/ABC 小标签。

### 1.3 移动端现状

- 底栏五项＝**今日 / 习惯 / 学习 / 待办 / 更多**（`mobile_data.dart:31-37` `kMobileTabIds`），
  `IndexedStack` 在 `mobile_home.dart`。
- **「更多」tab**＝`apps\desktop\lib\src\mobile\mobile_more_tab.dart`（41 行）：
  现在只渲染 `MobileRecurringSection`（循环任务真数据列表 + 新建入口），
  注释明写「后续模块（目标/项目/心情/日历/设置/关于）未在裁决范围内，这里不预留假入口」
  ⇒ **本棒加真入口，不许加占位入口**。
- 移动端二级界面**惯例是底部弹层**（`mobile_todo_sheet.dart` / `mobile_recurring_sheet.dart` /
  `mobile_learning_material_sheet.dart` 都是 sheet）⇒ 本棒复盘**沿用 sheet**，不新造路由体系。
- 移动端 provider 都在 `mobile_data.dart`（`mobileTodayEntriesProvider` / `mobileHabitsProvider` /
  `mobileCheckinsProvider` / `mobileTodosProvider` / `mobileRecurringRulesProvider` /
  `mobileLearningWeekSessionsProvider` …），数据源一律 `repositoriesProvider`（与桌面同库同口径）。
- 移动端文案在 `apps\desktop\lib\src\mobile\mobile_strings.dart`（扩展 `AppLocalizations`，
  页面里用 `L10nScope.of(context)` 取）。**桌面 `AppLocalizations` 里已有的 key 优先直接复用**
  （本棒三段复盘标题、站会三段标题/空态提示都已存在 ⇒ 多数情况**不需要**新增文案）。

---

## 2. 本棒范围（三项）与明确不做项

### 2.1 A · 复盘弹层（新建 `mobile_review_sheet.dart`）

一个底部弹层承载两段，**入口在「更多」tab**：

- **入口**：`mobile_more_tab.dart` 里加一个真入口（列表项/按钮均可），点击 `showModalBottomSheet`
  打开复盘弹层；`isScrollControlled: true`，内容可滚动（200% 字号下不 overflow、不截断）。
- **A1 晨定计划段（只读）**：
  - 三段：昨日亮点 / 今日优先 / 阻塞项，标题与空态提示复用桌面 l10n key
    （`todayStandupTitle` / `todayStandupYesterday` / `todayStandupToday` / `todayStandupBlockers`
    / 对应 `*_Empty` / `todayStandupSectionCount`）；
  - 每条显示 `title`（+ 非空 `note`），行尾象限/ABC 标签**可做可不做**（做就复用
    `QuadrantStyle` / `AbcStyle` 的既有取值与 `quadrantQ1ShortLabel` 等 key）；
  - **不新增任何判断逻辑**：段内条目从哪来、为什么算亮点，一律由 `StandupBuilder` 决定。
- **A2 晚复盘段（可写）**：三个输入框（学到了什么 / 做得好 / 待改进），标题与 hint 复用
  `todayReviewFieldLearn|Good|Improve` + 对应 `*_Hint`；
  - 三段**各自可独立留白**，空段不阻断其它段落落库；
  - 落库走 `dayLog.saveReview(logId, ReviewDraft(...))`，**必须原样带回**当日行已有的
    `controllable` / `uncontrollable`（§1.1）；
  - 保存策略对齐桌面：**输入防抖 700ms 自动存** ＋ **关闭弹层时再冲一次**（防止「打完字关掉全丢」）；
  - 打开弹层时先 `ensureByDate(today)` 幂等补建当日行，再读当日值回填三个输入框
    （**不是空框**：已有的复盘内容要显示出来）。
- **A3 域规则**：只写**今天**（日期口径＝`todayProvider`）。
  未来日不可写（spec §H-1）在“只写今天”这一形态下天然成立，但**不许**引入任何可切日期的入口。

### 2.2 B · 移动端 provider（在 `mobile_data.dart` 新增）

- `mobileDayLogProvider`：StreamProvider —— `ensureByDate(today)` 后 `watchByDate(today)`，
  返回当日 `DayLogData`（供晚复盘段回填与保存）。
- `mobileYesterdayProvider`：`Provider<String>` —— `todayProvider` 前一天（ISO `YYYY-MM-DD`）。
- `mobileStandupBriefProvider`：FutureProvider —— 用 `StandupBuilder.build` 生成三段：
  - 今日条目＝`mobileTodayEntriesProvider` 的数据（`planItem.listByDate(today)`）；
  - 昨日条目＝`planItem.listByDate(yesterday)`；
  - 昨日亮点兜底文本＝`dayLog.findByDate(yesterday)?.good ?? ''`；
  - `PlanItemData → StandupPlanRow` 的映射在 `mobile_data.dart` 写一份
    （与 `providers_p1.dart:54-63` **逐字同义**，含 `carriedOverDays: 0`），
    并在注释里注明桌面出处 —— **这是纯数据搬运，不是业务口径**；业务口径在 `core_data` 的
    `StandupBuilder`，两端共用同一实现，口径不会分叉。
- **不许 import `apps\desktop\lib\src\providers_p1.dart`**（W2 起就有的纪律）。
- 不许把桌面 `dayLogProvider`（挂在桌面“选中日期”上）搬进移动端。

### 2.3 C · 文案

- **优先复用**桌面 `AppLocalizations` 已有 key（§1.1 / §1.2 已列全）。
- 确需新增（如「复盘」入口标题若 `domainReviewLabel` 不合适）才加到 `mobile_strings.dart`，
  **zh/en 同步**，不硬编码中文。

### 2.4 明确不做（写了就是扩范围）

- **不做**「记到项目」增量按钮（desktop `review_section.dart` 的 `_toProject`）：依赖
  `ProjectStore` 与项目数据，项目模块属 **G6**，本批不纳入。
- **不做**月度目标复盘（`goal_month_review.dart`）：同上，属 G6。
- **不做**心态（mood）、目标（goals）、项目（projects）、日历、设置、关于的移动端页面：属 G6。
- **不做**移动端可切换日期的复盘历史浏览：只做今天；历史复盘属后续棒。
- **不做**任何 `packages\**` 改动（含把映射下沉到 `core_data`）：映射留在移动端数据层。

---

## 3. 写集（只有这 7 个文件；不在表内的一律不许改）

| # | 文件 | 改什么 |
|---|---|---|
| 1 | `apps\desktop\lib\src\mobile\mobile_review_sheet.dart` | **新建**：复盘弹层（晨定计划段 + 晚复盘段） |
| 2 | `apps\desktop\lib\src\mobile\mobile_more_tab.dart` | 「更多」tab 加复盘真入口（打开 §1 的弹层） |
| 3 | `apps\desktop\lib\src\mobile\mobile_data.dart` | 新增 `mobileDayLogProvider` / `mobileYesterdayProvider` / `mobileStandupBriefProvider` + `PlanItemData→StandupPlanRow` 映射 |
| 4 | `apps\desktop\lib\src\mobile\mobile_strings.dart` | 仅在 §2.3 判定必须新增时改（zh/en 同步） |
| 5 | `apps\desktop\test\b63_mobile_review_test.dart` | **新建**：widget 测试（判据有鉴别力：好样本绿 / 坏样本红） |
| 6 | `reports\b63-android\b63_device_accept_w5.py` | **新建**：设备验收装置（新文件，**不改** b60/b61/b63 冻结装置） |
| 7 | `docs\b63-w5-report.md` | **新建**：交付报告（改了哪些文件带行号、门禁终值、设备原始数值、未做/未验证清单、坑） |

- **禁改**：`packages\**`、`AGENTS.md`、`docs\b63-plan.md`（台账与复选框由控制器写，R6）、
  `apps\desktop\lib\src\providers.dart`、`apps\desktop\lib\src\providers_p1.dart`、
  `apps\desktop\lib\src\widgets\review_section.dart`、`apps\desktop\lib\src\widgets\standup_section.dart`
  （桌面实现是**口径参照物**，不许改）。
- **禁改（W4b 域，本棒不得回改）**：`mobile_habits_tab.dart` / `mobile_today_tab.dart` /
  `mobile_timeline.dart` / `mobile_habit_sheet.dart` / `mobile_home.dart`。
- **禁改（W4 域）**：`mobile_learning_tab.dart` / `mobile_learning_material_sheet.dart` /
  W4 新增的 reader 文件 / `AndroidManifest.xml`。
- 如确实需要写集外的文件，先在报告里写明理由与替代方案，**不要**擅自扩大写集。
  门禁白名单已覆盖 `apps/desktop/test/*`、`apps/desktop/lib/src/mobile/*`、`reports/b63-*`、
  `docs/b63-*` ⇒ **本棒无需修改 `reports\task51-gate.ps1`**。

---

## 4. 硬约束

- **移动壳三纪律**：
  1. 不 import 桌面插件（`window_manager`／`tray_manager`／`desktop_shell.dart`）；
  2. 数据全真（禁假数据／占位页／假按钮）；
  3. 不写死高度（系统字体 200% 时不 overflow，widget 测试里 `tester.takeException()` 为 null）。
- **Dart 源**：LF 换行、无 BOM、无 `print(`。
- **脚本**：`.ps1` 纯 ASCII、CRLF、无 BOM；本棒不需要新增 `.ps1`。
- **命名**：新增文件／目录名不得含中文（R9）。
- **不做 git 写操作**：commit / push 由控制器在用户当轮授权后统一做。
- **B64 未开工**：手机与 PC 不同步，本棒所有数据都来自本机真库。
- **不许另起一套数据口径**：复盘落库只能走 `DayLogRepository.saveReview`；
  站会三段只能走 `StandupBuilder.build`；**禁止**在 UI 层直接 INSERT `day_log`。

---

## 5. 已知坑（沿用前几棒沉淀，逐条适用）

1. 底部弹层标题**不在**「页面标题带」内 ⇒ 判「弹层已关」要按**全树无该标题**判。
2. Flutter 会把行文本并进 `CheckBox` 等语义节点、节点覆盖整行 ⇒ 语义框**中心**落在不可点的
   文字列，点**行首图标区 `x1+24`** 才响应。
3. 表单不自动聚焦时 `input text` 是静默空操作 ⇒ 先点中输入框再打字，并回读字段值。
4. Gradle 卡在 `storage.googleapis.com` 拉引擎 jar（临时文件停在 ~44 KB 不增长）⇒ 换国内镜像重跑。
5. `adb install` 要求 `.apk` 后缀；正控前先 `pm clear`。
6. 正确包名 `com.practilog.actlog`（`com.actlog.actlog` 是错的）。
7. release 包不可 `run-as` ⇒ 设备判据以 **UI 证据**为主（模拟器可 `adb root` 直读库，
   真机不可；**模拟器结论不外推真机**）。
8. 外壳/弹层与底栏标签可能重叠；200% 字号下标签由 `FittedBox(scaleDown)` 缩放，
   **设备侧的换行判据无鉴别力**，overflow 结论只能来自 widget 测试。
9. 本棒新增：`saveReview` 会写 `controllable` / `uncontrollable` 两列 ⇒ 移动端回填/保存时
   **必须原样带回当日已有值**，否则历史内容被静默清空（这是本棒最容易踩的静默数据损坏点）。
10. 本棒新增：`StandupBuilder` 的输入是 `StandupPlanRow`（不是 `PlanItemData`）⇒
    映射漏字段会让「象限/ABC 小标签」静默变空，判据要能发现这种情况。
11. 本棒新增：弹层里同时有**只读段**（站会）与**可写段**（复盘）⇒ 关闭弹层的防抖冲刷
    只对复盘段生效，别把站会段也当成可写。

---

## 6. 交付物（七件）

1. **代码**：§3 写集 1–4。
2. **门禁全绿**：`reports\task51-gate.ps1`
   - 跑前必须把 `apps\desktop\build\test_cache\build` 用 `Rename-Item` **绝对路径改名挪走**
     （不删），否则 OS Error 183 挂死；
   - 只认 `reports\task51-gate\summary.txt`（`VIOLATIONS=0`、`OUT_OF_SET=0`），不认退出码；
   - **desktop 测试数是精确等值**：报告里写明最终数字，控制器收口时用
     `-ExpectDesktopTests <数>` 复核。
3. **`flutter analyze` 四包**逐字 `No issues found!`。
4. **设备正控**（模拟器 `emulator-5554`，报告里写**原始数值**）：
   - 从「更多」tab 能打开复盘弹层；
   - 晚复盘三段填入内容后**退出重开 app 仍在**（真库持久化），且模拟器直读库能看到
     `day_log` 三列被写入；
   - 晨定计划三段有内容（造一条昨天已完成条目 ⇒ 昨日亮点出现；今日有条目 ⇒ 今日优先出现）；
   - 200% 字号下弹层不 overflow、不截断。
5. **设备负控**：装 **W4b 冻结包**（本批上一棒产出的 arm64 取证包）⇒ 「更多」tab 上**没有**
   复盘入口，判据必须**结构性红**（证明判据有鉴别力）。
6. **arm64 取证包**：落在 `reports\b63-android\`，**不进 `release\`、不上传、不抬版本**（R3）。
   唯一可分发包仍是 `release\actlog-Setup-1.2.15_20261204-124550.exe`（23,077,075 B／
   sha16 `7A953D5D1194CDC1`）。
7. **报告** `docs\b63-w5-report.md`：改了哪几个文件（带行号）、门禁终值数字、设备判据原始数值、
   **未做 / 未验证**清单、本棒踩到的坑。报告里**禁止 `___xxx___` 占位符**，所有数字用实跑值。

---

## 7. 验收判据（控制器收口时逐条核，判据要有鉴别力）

**源码判据**

- ① `mobile_data.dart` 中 `StandupBuilder.build` **≥1 命中**；`mobile_data.dart` **0 命中**
  `import '../providers_p1.dart'`。
- ② `mobile_review_sheet.dart` 中 `saveReview` **≥1 命中**，且构造 `ReviewDraft` 时
  **`controllable` / `uncontrollable` 取自当日行原值**（不是常量空串）。
- ③ `mobile_more_tab.dart` 中有复盘入口（打开弹层），且**不是**占位/Toast。
- ④ 晚复盘三段标题走 l10n（复用 `todayReviewFieldLearn|Good|Improve`），**0 处硬编码中文**。
- ⑤ 移动端**0 处**直接 INSERT `day_log`（只能走仓储）。

**门禁判据**

- ⑥ `reports\task51-gate\summary.txt`：`VIOLATIONS=0`、`OUT_OF_SET=0`；desktop 测试数精确等值；
  四包 analyze 逐字 `No issues found!`。

**设备判据**

- ⑦ 正控：复盘弹层可开、三段复盘写入后重启仍在（库可读时给出 `day_log` 原文）、
  晨定计划三段有内容。
- ⑧ 负控：W4b 冻结包装上后「更多」tab **没有**复盘入口（坏样本红）。
- ⑨ 鉴别力：好样本绿 **且** 坏样本红；0 命中 ≠ 生效。

**台账判据**

- ⑩ `docs\b63-plan.md` §4 的 W5 复选框由**控制器**打勾（R6）；worker 不碰复选框。
- ⑪ 本棒**不**做 commit / push（R3 + 待用户当轮授权）。

---

## 8. 附录：可直接抄进代码的 API 事实

```text
packages\core_data\lib\src\repositories.dart
  :59     kHabitBackfillSpanMinutes = 15
  :76     final class DayLogRepository
            Future<DayLogData?> findByDate(String date)
            Future<void> ensureByDate(String date)          // 幂等补建当日行
            Stream<DayLogData?> watchByDate(String date)
            Future<void> saveReview(String logId, ReviewDraft draft)
  ReviewDraft(learning:, good:, improve:, controllable:, uncontrollable:)

packages\core_data\lib\src\standup.dart
  :57     StandupInput(date:, todayItems:, yesterdayItems:, yesterdayGoodText:, projectBlockers:)
  :114    StandupBuilder.build({required StandupInput input, StandupConfig config})
  → StandupBrief(date:, yesterdayHighlights:, todayPriorities:, blockers:)
  StandupPlanRow(id:, title:, date:, status:, quadrant:, priorityAbc:, resultNote:, carriedOverDays:)
  StandupEntry(title:, note:, quadrant:, priorityAbc:)

apps\desktop\lib\src\providers.dart:46        dayLogProvider（桌面口径，移动端不复用）
apps\desktop\lib\src\providers_p1.dart:31     standupBriefProvider（桌面口径，移动端不复用）
apps\desktop\lib\src\providers_p1.dart:54     PlanItemData → StandupPlanRow 映射（移动端同义复刻）
apps\desktop\lib\src\widgets\review_section.dart:50-78   三段字段 + controllable/uncontrollable 保全
apps\desktop\lib\src\widgets\standup_section.dart:26-75 三段渲染 + 条数标题 + 空态提示

apps\desktop\lib\src\mobile\mobile_data.dart:31-37  kMobileTabIds（today/habits/learning/todo/more）
apps\desktop\lib\src\mobile\mobile_more_tab.dart     「更多」tab（现只有 MobileRecurringSection）
apps\desktop\lib\src\mobile\mobile_strings.dart       移动端文案（扩展 AppLocalizations）
```
