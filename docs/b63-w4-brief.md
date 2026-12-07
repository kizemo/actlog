# B63 · W4 派工书 —— 学习页交互版（开始学习 / 回填 / 下载 / 收藏 / 阅读器）

> 真源：`AGENTS.md`（§2 铁律 R1–R9、§3 装置地图、§5 工具坑）＋
> `docs\b63-plan.md`（§4 分期、§6 用户裁决、§6.1 真机裁决、§7 执行日志）。
> 派工书与计划冲突时以 `AGENTS.md` 为准；两者都让位于用户当轮明示决定。
> 本书由控制器写（控制器＝不改 `apps\` / `packages\` 实现代码的那一方）。

## 0. 上一棒（W3）留下的现状（控制器盘上回读，2026-12-07 09:2x）

- **W3 判据⑥（用户真机确认）已通过**（2026-12-07 用户回报四项）：
  ① 底栏五项顺序＝今日/习惯/学习/待办/更多 ✔；② 习惯页新建＋打卡、**退出重开 app 后
  打卡数仍在** ✔；③ 学习页**能点开学习内容的目录** ✔（W3 只读边界内）；
  ④ 系统字体调到最大时底栏不截断 ✔。
  用户同轮指出「点目录**看不到真实材料正文**」——该诉求超出 W3 只读边界，已折进本棒
  **A5 阅读器**（见 §1 修订说明）。
- 底栏形态已定稿并实现：**今日 / 习惯 / 学习 / 待办 / 更多**。记录页与「记一条」
  退出底栏与 `IndexedStack`，文件与 `export` 行按 R4 保留。
- 学习页 v1（**只读概览**）已交付：`apps\desktop\lib\src\mobile\mobile_learning_tab.dart`
  12,037 B／sha16 `1A94FE2A8DC07B11`。
  - 计划列表＝`learningActivePlansProvider`；计划卡进度＝`learningPlanProgressProvider`；
    分节明细＝`learningSectionProgressProvider((planId, materialId))`。
  - 周日程＝`mobileLearningWeekSessionsProvider`（在 `mobile_data.dart`）。
  - **整页无任何写入口**：计划卡点了只弹只读分节清单；页面上**没有新建资料/计划的入口**
    ⇒ 手机上除非已有数据，否则永远是空态（用户真机已遇到这一情形）。
- 习惯页已交付：`mobile_habits_tab.dart` 7,998 B（今日清单＋打卡＋管理入口，复用
  `mobile_habit_sheet.dart`）。
- **移动端习惯打卡少一步**（用户真机提出）：`mobile_habits_tab.dart` 的
  `_toggleHabitCheckin` 只调 `habit.upsertCheckin(...)`（只写打卡行），**没有**调
  `packages\core_data\lib\src\repositories.dart:2345` 的
  `incrementCheckinAndBackfill({habitId, date, checkinMinute})`（打卡＋**同事务**回填
  `plan_item`：`source_type='habit'`、`is_habit_ref=1`、时段
  `[打卡分钟 − kHabitBackfillSpanMinutes(15), 打卡分钟]`、幂等）⇒ 移动端打卡后今日计划里
  **没有**回填行。该缺口归下一棒 **W4b**，本棒不得碰相关文件。
- 门禁终值：desktop **1564**（基线 1401）／core_data 363／core_db 177／core_domain 94；
  四包 analyze 逐字 `No issues found!`；`VIOLATIONS=0`；`OUT_OF_SET=0`。
- W3 arm64 取证包（可作 W4 的**负控**基线）：`app-arm64-v8a-release-b63w3-20261207_000520.apk`
  40,803,709 B／sha16 `7CEDAF7D7BB0D122`（只读学习页、无任何交互 ⇒ 结构性红）。
  冻结副本在 `reports\b63-android\b63w3-arm64-release-20261207_000520.apk`（哈希一致）。

## 1. 本棒目标（W4 ＝ §6.1 拆出的「学习页交互版」）

把学习页从**只读概览**升级为**可操作**：**A 段六项全做**（原四项＋用户真机反馈新增
两项），**已无软要求段**。

### A 段（硬要求，六项全做）

| # | 能力 | 口径（与桌面 `learning_page.dart` 同一域规则） |
|---|------|------------------------------------------|
| A1 | **开始学习** | 在学习页选材料/分节 → 开始 → 停止 ⇒ **时长真实写库**，学习页与今日页都能看到这次学习 |
| A2 | **回填** | 为指定日期/分节**补记**时长 ⇒ 落库同一处，学习页可读回，不是界面假数字 |
| A3 | **收藏** | 收藏 / 取消收藏 ⇒ 落库，收藏态在重启后仍在，列表可见 |
| A4 | **下载落盘** | 下载材料到本地 ⇒ 真文件落盘、**`.part` 临时文件不残留**、已下载列表可见、重启后仍在 |
| A5 | **阅读器**（原 B1 升为硬要求） | 点目录项能打开**该分节对应的材料正文**：移动端**自绘**正文视图（**不 import** 桌面 widgets）。正文来源＝已下载到手机的**文本类文件**（markdown / txt）；该资料无正文来源时显示 `summary` ＋ 来源链接，**不许空白页、不许假内容** |
| A6 | **手机端自产学习数据**（A5 的依赖项） | 手机上能新建「资料（标题＋来源 URL）＋分节＋计划」⇒ 手机上才有材料可下载/可读。用 `LearningRepository` 既有公开方法（`upsertCategory` / `upsertMaterial` / `replaceSections` / `createPlan`），**不新增数据模型、不自造 SQL** |

> **修订（2026-12-07，用户真机反馈驱动）**
>
> - 原 B1 阅读器**升为 A5 硬要求**。用户原话：「学习页可以点开学习内容的目录，但点击
>   目录无法看到真实材料」。
> - 新增 **A6**：控制器盘上回读源码坐实「手机上**没有任何途径产生学习数据**」——W3 学习页
>   整页无写入口、无新建资料/计划入口，而 PC⇄手机同步（B64）尚未开工 ⇒ 只做阅读器，
>   真机上仍然无材料可读。
> - **不在本棒**：习惯页 + 按钮、习惯打卡自动回填、今日页新建选习惯 ⇒ 归下一棒
>   **W4b**；相关文件本棒一律不得动（见 §3 末）。

## 2. 硬约束（违反即判不合格）

- **R1**：你不是控制器，可以改 `apps\` / `packages\`；但**不得**改 `AGENTS.md`、
  `docs\b63-plan.md`（复选框与状态由控制器打）、`release\**`。
- **R2 门禁**：跑全量前必须把 `apps\desktop\build\test_cache\build` **改名挪走**
  （`Rename-Item` 绝对路径，**不删**），否则 OS Error 183 挂死。
  `reports\task51-gate.ps1 -ExpectDesktopTests <数>` 是**精确等值**：先用全量实测拿到
  本棒新总数再填，不要拿上一棒的 1564 猜。
- **R3 分发禁令**：唯一可分发包＝`release\actlog-Setup-1.2.15_20261204-124550.exe`。
  本棒 arm64 取证包**不进 `release\`、不上传、不抬版本**。
- **R4 不删文件**：要归档就改名。
- **R6**：复选框你**一律不打**（台账归控制器）。
- **R8 串行**：本棒**只有你一个写者**，不要另起并行 worker。
- **R9**：文件名不得带中文。
- **移动端三纪律**：
  1. **不 import 桌面插件**（`window_manager` / `tray_manager` / `desktop_shell.dart`）；
  2. **数据全真**：禁假数据、禁占位页（占位＝判不合格）；
  3. **不写死高度**：200% 字号不得 overflow，widget 层 `tester.takeException()` 必须为 `null`。
- **数据层复用口径**：只复用 `apps\desktop\lib\src\data\learning_store.dart` 中**不依赖桌面
  UI** 的仓储与写路径（`learningRepositoryProvider`、`learningBackfillWriterProvider`、
  `learningStudyTimerProvider` 等），**逐条确认 import 链里没有桌面页/主题组件**。
  `learningPageControllerProvider`（`selectTab` / `studyNow` / `openSection`，依赖桌面
  `LearningPageTab`）**不得**在移动端复用。
  - 学习数据源在 `apps\desktop\lib\src\data\learning_store.dart`（12,557 B），
    **不在**桌面插件链上，移动端可复用；桌面 `lib\src\widgets\learning\**` 里那些
    渲染件（含 `learning_study_view.dart` 25,208 B、`learning_study_body*.dart`
    18,299 B / 19,911 B）依赖桌面主题 ⇒ **只读逻辑、自己写渲染**。
  - **不自造 SQL**、**不新增数据模型**；写路径必须走 `core_data` 的既有仓储方法。
- **源码风格**：Dart 源 LF／无 BOM／**无 `print(`**；`.ps1` 纯 ASCII／CRLF／无 BOM；
  `docs\*.md` 实测 LF（`CR=0`）；Python 脚本纯 ASCII（中文一律 `\uXXXX` 转义）、
  打印中文需 `PYTHONIOENCODING=utf-8`。

## 3. 允许写集（唯一，其它一律不碰）

1. `apps\desktop\lib\src\mobile\mobile_learning_tab.dart`（改）
2. `apps\desktop\lib\src\mobile\mobile_learning_session_sheet.dart`（**新建**：
   开始学习 / 回填 / 收藏的交互弹层）
3. `apps\desktop\lib\src\mobile\mobile_learning_download_service.dart`（**新建**：
   移动端下载落盘；HTTP 与写盘自己做，**不 import 桌面 widgets**）
4. `apps\desktop\lib\src\mobile\mobile_learning_reader.dart`（**新建**，**A5 必做**）
5. `apps\desktop\lib\src\mobile\mobile_strings.dart`（**只追加**文案；既有 getter
   一字不改义）
6. `apps\desktop\lib\src\mobile\mobile_data.dart`（**仅当**需要新 provider）
7. `apps\desktop\test\b63_mobile_learning_interactive_test.dart`（**新建**）
8. `apps\desktop\test\b63_mobile_learning_test.dart`（**仅当**旧用例因形态变化需同步；
   断言不得变弱：用例数不得下降）
9. `reports\b63-android\b63_device_accept_w4.py`（**新建**；不改 `b63_device_accept_w2.py`
   与 `b63_device_accept_w3.py`）
10. `reports\task51-gate.ps1`——**只允许**往允许集 `$patterns` / `$pkgAllowed` 补新文件
    模式，其它任何行不许动；改完报告字节数与 sha16。
11. `docs\b63-w4-report.md`（**新建**，见 §6）
12. `apps\desktop\lib\src\mobile\mobile_learning_material_sheet.dart`（**新建**：
    A6 的新建资料／分节／计划表单，含「来源 URL」输入；复用既有仓储方法）
13. `apps\desktop\android\app\src\main\AndroidManifest.xml`（**仅当**缺
    `android.permission.INTERNET` 时，才允许追加**一行**
    `<uses-permission android:name="android.permission.INTERNET"/>`；先在报告 §4 写明
    现状与是否改动。**其它 manifest 一律不动**）

**本棒不得动的文件**（留给下一棒 **W4b＝习惯与今日交互**，本棒一律不碰）：
`apps\desktop\lib\src\mobile\mobile_habits_tab.dart`、
`apps\desktop\lib\src\mobile\mobile_habit_sheet.dart`、
`apps\desktop\lib\src\mobile\mobile_today_tab.dart`、
`apps\desktop\lib\src\mobile\mobile_capture_tab.dart`、
`apps\desktop\lib\src\mobile\mobile_entry_detail_sheet.dart`
⇒ 对应用户三条诉求：习惯页悬浮 **+ 按钮**、习惯打卡**自动回填**、今日页新建**选习惯**。
（今日页不需本棒改动：A1/A2 落库写的是 `plan_item`，今日页按真库自动显示。）

**不得动**：`apps\desktop\lib\src\pages\learning_page.dart`、
`apps\desktop\lib\src\widgets\learning\**`、`apps\desktop\lib\src\l10n\parts\learning.dart`、
`packages\**`、`release\**`、`AGENTS.md`、`docs\b63-plan.md`、
`apps\desktop\lib\src\mobile\mobile_records_tab.dart`、`mobile_capture_tab.dart`、
`mobile_habit_sheet.dart`、`mobile_today_tab.dart`、`mobile_habits_tab.dart`、
`mobile_todo_tab.dart`、`mobile_recurring_tab.dart`、`mobile_more_tab.dart`、
`mobile_home.dart`（底栏形态已定稿）。
若确实需要动上面任一禁改文件 ⇒ **先报告再定**，不要自行动手。

## 4. 验收判据（每条都要有鉴别力）

### 4.1 静态门禁（控制器复核，磁盘 `reports\task51-gate\summary.txt`）

- 四包 analyze 逐字 `No issues found!`（desktop / core_data / core_db / core_domain）。
- 门禁 `GATE_VERDICT=PASS`、`GATE_FAILURES=0`、`VIOLATIONS=0`、`OUT_OF_SET=0`、
  `PS1_ASCII_VIOLATIONS=0`、`SITE_PKG_COUNT=1`。
- `DESKTOP_TESTS` = 你实测的新总数（`ATTEMPTS=1` 为佳）；core 三包 363 / 177 / 94 不得退。

### 4.2 设备装置（新建 `b63_device_accept_w4.py`，模拟器 `emulator-5554`）

- **正控（用你本棒的包）≥6/6 PASS**，每条判据都要打到**运行时产物**，不能只看控件存在：
  1. 学习页可达且显示真实计划/分节数据；
  2. **开始学习 ⇒ 时长写库** ⇒ 界面与库回读一致；
  3. **回填**指定日期 ⇒ 落库且可读回；
  4. **收藏/取消收藏** ⇒ 落库，**重启后仍在**；
  5. **下载落盘** ⇒ 真文件存在、**`.part` 不残留**、已下载列表可见；
  6. **200% 字号** ⇒ 五标签顺序不变、习惯/学习两页可达、无截断（`bands≥1`，
     空标签判红）；换回 `font_scale=1.0` 并复原。
- **负控（同一装置、只换 APK）必须结构性红**：用 W3 包
  `app-arm64-v8a-release-b63w3-20261207_000520.apk`（**40,803,709 B**／sha16
  `7CEDAF7D7BB0D122`）——它只有只读学习页 ⇒ 交互类判据应当判红、退出码非 0。
  若负控也绿 ⇒ **你的判据没有鉴别力**，等于没测。
- 装置必须纯 ASCII；`py_compile` 通过；日志用 `Start-Process -RedirectStandard*` 落盘，
  **不要**用 `2>&1 | Out-File`（会丢行）。

### 4.3 写集外零改动自证

报告里给出：`git status --porcelain -uall` 全量行 + 逐条说明哪些是本棒、哪些是
W1/W2/W3 遗留；每个禁改文件的 mtime（须早于你本棒编辑时刻）。
`packages\**` 与 `release\**` 必须零改动。

## 5. 已知工具坑（本机实测，勿重踩）

1. **uiautomator dump 会「解析成功但空树」**（应用刚前台时树上只有 1 个节点）⇒ 判据脚本
   要按**节点数下限**重试，不能把「解析成功」当「dump 可用」。
2. **`input keyevent 111`（ESC）会直接关掉 modal bottom sheet**；本机 IME
   `mInputShown=false`（软键盘根本不显示）⇒ 只在 `mInputShown=true` 时发 `keyevent 4`，
   否则一个按键都别发。
3. **底部弹层的标题不在「页面标题带」内** ⇒ 判「弹层已关」不能按 y≤1920 过滤，
   要按**全树里没有该标题**判（W3 踩过，误判导致弹层未关却判已关）。
4. **Flutter 会把行文本并进 `CheckBox` 的语义节点、节点覆盖整行** ⇒ 语义框**中心**落在
   不可点的文字列；点**行首图标区**（`x1+24`）才响应（W3 手动点 (540,672) 无反应、
   点 (66,672) 立刻生效）。**任何点击坐标先手工验证一次再写进装置。**
5. **表单不自动聚焦时 `input text` 是静默空操作**（不报错、也不写入）⇒ 先点中输入框
   再打字，并**回读字段值**确认。
6. `adb install` 硬性要求 `.apk` 后缀（改名归档的包要 `adb push` 到
   `/data/local/tmp/*.apk` ＋ `pm install -r`）。
7. **Gradle 卡在 `storage.googleapis.com` 拉引擎 jar**（下载临时文件停在 ~44 KB 不增长、
   daemon 零写入）⇒ 换国内镜像重跑，别反复等（W3 卡过一次，重跑即成）。
8. `Move-Item -LiteralPath <workspace 内目录>` 会被安全策略拒 ⇒ 用 `Rename-Item` 绝对路径。
9. `Set-Location` 后用相对路径写日志会被安全策略拒 ⇒ 一律绝对路径。
10. Python 打印中文要 `PYTHONIOENCODING=utf-8`，否则 cp936 报错。
11. 模拟器 `emulator-5554`：1080×2400／density 420／`navigation_mode=2`／SDK 36；
    arm64 包靠 `libndk_translation.so` 桥可装可跑。正控前先 `pm clear` 取干净基线。

## 6. 交付物

1. **实现**（写集内文件，附每个文件的字节数与 sha16）。
2. **测试**：`b63_mobile_learning_interactive_test.dart`（≥8 例，覆盖 A 段四项 +
   B 段若做 + 空态 + 200% 字号无 overflow），旧 `b63_mobile_learning_test.dart` 用例数不得下降。
3. **门禁**：跑通并把 `summary.txt` 关键行贴进报告（控制器会盘上回读复核）。
4. **arm64 取证包**：`app-arm64-v8a-release-b63w4-<时间戳>.apk`（不进 `release\`、
   不上传、不抬版本），给出字节数 + sha16 + mtime。
5. **装置**：`reports\b63-android\b63_device_accept_w4.py`（纯 ASCII、`py_compile` 通过）
   ＋ 正控/负控日志与产物目录。
6. **报告** `docs\b63-w4-report.md`，章节固定为：
   §1 结论（逐条对应本棒目标）｜§2 写集内逐文件改动（字节＋sha16）｜§3 判据数值
   （3.1 门禁／3.2 测试与 analyze／3.3 设备正控逐字／3.4 设备负控红证据）｜
   §4 未做/未验证（**B1 若未做在此声明**）｜§5 约束自证（写集外零改动 + 禁改 mtime +
   `packages\`/`release\` 零改动）｜§6 踩坑｜§7 arm64 取证包指纹与合规。
7. **不要**改 `AGENTS.md` 与 `docs\b63-plan.md`；台账与复选框由控制器写。

## 7. 明确不做

- 不做**复盘（G4）**——那是 W5（§6.1 已把原 P3 顺延到 W3 之后）。
- 不做 **B64 手机⇄PC 同步**（另批，形态已定：不引第三方同步程序本体）。
- 不改桌面学习页与 `lib\src\widgets\learning\**`；不引桌面插件到移动端。
- 不新增数据模型、不自造 SQL、不新增第三方依赖（除已在 pub 缓存且纯 Dart 的必要件，
  并需先报告）。
- 不出 Windows 安装包、不抬版本、不上传、不做 Release/tag、不做任何 git 写操作。
- 不动底栏形态（今日/习惯/学习/待办/更多 已定稿）。
- 不做「假数据演示页」——禁占位、禁硬编码样例。

## 8. 附录：控制器已坐实的接口事实（不必重新摸接口）

> 本节由控制器**盘上回读**源码得出，worker 可直接采信，但**签名仍以源码为准**；
> 若实现时发现与本节不符，以源码为准并在报告 §6 记一笔。

### 8.1 写侧 provider 入口（可复用，不在桌面插件链上）

`apps\desktop\lib\src\data\learning_store.dart`（12,557 B）的 imports 只有
`core_data`／`core_db`／`flutter/foundation`／`flutter_riverpod`／`../providers.dart`
⇒ **移动端可直接复用**。

- `learningRepositoryProvider` = `ref.watch(repositoriesProvider).learning`（写侧只有仓储方法，界面不拼 SQL）。
- `learningStudyTimerProvider` → `LearningStudyTimer.start({planId, materialId, sectionId, at})`／`startOf(...)`／`forget(...)`。
- `LearningBackfillWriter.write({required startedAt, required at, required materialId, required sectionId, required title, int? sectionMinutes})` → `Future<String?>`；
  落库走 `repositoriesProvider.planItem.createLearningBackfill(date: todayProvider, materialId, sectionId, title, plannedStart, plannedEnd)`。
  **下限口径**：`learningStudyBackfillThresholdSeconds=60`、`learningBackfillDefaultMinutes=15`——
  15 分钟是**下限不是固定值**，实际投入更久要保留真实分钟数；`sectionMinutes` 为 null 退回默认下限。

### 8.2 学习仓储确切签名（`packages\core_data\lib\src\learning.dart`）

| 方法 | 语义与坑 |
|---|---|
| `Future<List<LearningMaterialData>> listFavorites()` | 单次 SELECT、**只读不写库**（`updated_at` 不被碰）；排序 `sort_order`→`title`→`id` |
| `Future<List<LearningMaterialData>> listDownloaded()` | 同上口径；命中行真的记过本地路径 |
| `Future<LearningMaterialData> setFavorite(String materialId, {required bool value})` | 写完**立即读回该行**返回；资料不存在抛 `ArgumentError`（不返回空壳行） |
| `Future<LearningMaterialData> markDownloaded(String materialId, {required String localPath, int? downloadedAt})` | **只写库、不碰本地文件**；`localPath` 空白串抛 `ArgumentError`；`downloadedAt` 为 Unix 毫秒，不传取当前 |
| `Future<void> clearDownload(String materialId)` | **幂等**、**不删本地文件**（删文件是下载服务的事） |
| `Future<List<LearningSectionProgress>> listSectionProgress(...)` | 「已学」＝ 该 `(plan_id, section_id)` 下存在 `status='done'` 的 `learning_session` 行（**沿用既有真源，不新增表/列**） |
| `markSectionDone({...})` / `unmarkSectionDone(...)` / `setSessionStatus(...)` | 行号见源码 :1045 / :912 / :860 |

### 8.3 数据类字段（drift 生成，源 `packages\core_db\lib\src\connection.g.dart`）

- `LearningMaterialData`：`id`／`categoryId`／`title`／`source`／`summary`／`totalMinutes`／`archived`／`sortOrder`／`createdAt`／`updatedAt`／**`favorite`（int 0/1，不是 bool）**／`sourceUrl`／**`downloadedPath`（String?）**／**`downloadedAt`（int? Unix 毫秒）**
- `LearningSectionData`：`id`／`materialId`／`title`／`minutes`／`sortOrder`／`createdAt`／`updatedAt`
- `LearningPlanData`：`id`／`materialId`／`weekdayMask`／`dailyMinutes`／`startDay`／`status`／`createdAt`／`updatedAt`
- `LearningSectionProgress`（`packages\core_data\lib\src\learning.dart` :168）：`sectionId`／`title`／`minutes`／`sortOrder`／`done`（bool）
- ⚠️ **material 不内嵌 sections**：章节走 `LearningSectionData`／`listSectionProgress`，别在 material 上找 `sections` 字段。

### 8.4 移动端下载落盘必须自写

桌面 `apps\desktop\lib\src\widgets\learning\learning_download_service.dart`（6,977 B）的 imports 含
`../../app_paths.dart`（桌面路径解析）＋ `dart:io` ＋ `path`
⇒ **移动端不能直接 import**。W4 新建 `mobile_learning_download_service.dart`：
落盘走移动端可写目录；下载成功后调 `markDownloaded` 记库；删除时**先删文件再 `clearDownload`**（库侧不清文件）。

### 8.5 学习页 W3 现状（有据，可直接在此上加写入口）

`apps\desktop\lib\src\mobile\mobile_learning_tab.dart` 现有类仅：
`MobileLearningTab`／`_LearningStat`／`_LearningPlanCard`／`_LearningSectionsSheet`／`_openSections`
⇒ **统计条＋计划卡＋只读章节弹层，没有任何写操作入口**。W4 在此基础上加写入口，不重写骨架。

### 8.6 门禁脚本改动的举证口径

`reports\` 已被 `.gitignore:46` 忽略 ⇒ `reports\task51-gate.ps1` **不在 git HEAD 内**，
`git diff` 对它恒为空。改它**只能**用「内容判据＋功能判据」证明，不许拿 git diff 当证据。
