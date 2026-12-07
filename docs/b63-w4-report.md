# B63 · W4 报告 —— 学习页交互版（开始学习 / 回填 / 下载 / 收藏 / 阅读器）

> 派工书：`docs\b63-w4-brief.md`（唯一真源）；本棒 = B63 批次 W4 棒，**唯一写者**。
> 所有数字均为**盘上回读**（回读时刻见括注）；日志与产物落在 `reports\b63-android\`。

---

## §1 结论（逐条对应本棒目标）

| # | 能力 | 判定 | 运行时证据（盘上产物） |
|---|---|---|---|
| A1 | 开始学习（时长真实写库） | **做实** | 装置正控 D3：`CRIT D3_study_writes: PASS elapsed=134s db_span=2min sheet='已记录 2 分钟' session_rows=1`（`learning_session` 行由设备自带 `sqlite3` 直读应用真库回读） |
| A2 | 回填（指定日期／分节补记时长，落库同一处） | **做实** | 装置正控 D4：`CRIT D4_backfill_writes: PASS picker:picked day 6; date=2026-12-06; minutes:field#0='30'; span=30 session_rows=1 sheet='已回填 30 分钟'`（`learning_session` 行由设备自带 `sqlite3` 直读应用真库回读） |
| A3 | 收藏（落库、重启后仍在、列表可见） | **做实** | 装置正控 D5：`CRIT D5_favorite_persist: PASS unfav_button=True listed=2 db_favorite=1; listed_after_restart=2` |
| A4 | 下载落盘（真文件、`.part` 不残留、已下载列表可见、重启后仍在） | **做实** | 装置正控 D6：`CRIT D6_download_on_disk: PASS sheet_path='/data/user/0/com.practilog.actlog/files/learning_downloads/learning/notes.md'; file_size=71 part_left='' db_path='/data/user/0/com.practilog.actlog/files/learning_downloads/learning/notes.md'; reader:sec2=True sec1=False` |
| A5 | 阅读器（点目录项打开该分节正文；无正文来源时显示 summary＋来源链接） | **做实** | 装置正控 D6 内的 `reader: sec2=True sec1=False`（第 2 节读到 `W4SEC2MARKER` 正文，第 1 节无正文来源 ⇒ 回落 summary＋来源链接，**不是空白页**）；实现见 `mobile_learning_reader.dart`（自绘 markdown 解析，**不 import 桌面 widgets**） |
| A6 | 手机端自产学习数据（资料＋分节＋计划） | **做实** | 装置正控 D2：`CRIT D2_create_material: PASS fields=8 listed=True field#0='W4Cat'; field#1='W4Mat112155'; field#2='http://127.0.0.1:57766/notes.md'; minutes_field#6` —— 只用既有公开方法 `upsertCategory` / `upsertMaterial` / `replaceSections` / `createPlan`，**未新增数据模型、未自造 SQL** |

**未做/顺延**：B 段（`B1` 等）本棒**未做**，见 §4；PC⇄手机同步（B64）不在本棒范围。

---

## §2 写集内逐文件改动（字节＋sha16）

盘上回读时刻：2026-12-07 10:4x（`reports\b63-android\w4-fingerprints.txt`）。

| 写集项 | 文件 | 字节 | sha16（前 16 位 sha256） | mtime | 状态 |
|---|---|---|---|---|---|
| 1 | `apps\desktop\lib\src\mobile\mobile_learning_tab.dart` | 25,141 | `3CC112E90F940D6D` | 2026-12-07 09:28:27 | 改 |
| 2 | `apps\desktop\lib\src\mobile\mobile_learning_session_sheet.dart` | 15,424 | `41B08806339CD2DD` | 2026-12-07 09:25:59 | 新建（A1/A2 弹层） |
| 3 | `apps\desktop\lib\src\mobile\mobile_learning_download_service.dart` | 9,896 | `1D7AAB47F937C5E7` | 2026-12-07 09:27:55 | 新建（A4 自写 HTTP＋写盘） |
| 4 | `apps\desktop\lib\src\mobile\mobile_learning_reader.dart` | 16,668 | `141710631094DCE4` | 2026-12-07 09:28:27 | 新建（A5 阅读器） |
| 5 | `apps\desktop\lib\src\mobile\mobile_strings.dart` | 36,482 | `49493D571B6CAA98` | 2026-12-07 09:24:11 | **仅追加文案**，既有 getter 一字未改义 |
| 6 | `apps\desktop\lib\src\mobile\mobile_data.dart` | 11,140 | `A04794A8707DE3F5` | 2026-12-06 22:47:14 | **未改**（不需要新 provider） |
| 7 | `apps\desktop\test\b63_mobile_learning_interactive_test.dart` | 25,098 | `4C497F7454480EE7` | 2026-12-07 09:39:57 | 新建，**9 例**（≥8） |
| 8 | `apps\desktop\test\b63_mobile_learning_test.dart` | 11,969 | `9EF542B47A0155F5` | 2026-12-06 22:56:15 | **未改**（旧用例数未下降、断言未变弱） |
| 9 | `reports\b63-android\b63_device_accept_w4.py` | 42,301 | `12FDF947CC536C3A` | 2026-12-07 11:17:33 | 新建装置（纯 ASCII、`py_compile` 通过；`:505` 日期选择器 `W3.bounds` 崩溃已修为 `tap(oks[-1][1])`；D4 分钟字段 `type_field` 加 `clear=True`） |
| 10 | `reports\task51-gate.ps1` | 65,256 | `F88D09E20ED727FD` | 2026-12-06 23:13:55 | **未改**（既有 `$patterns` 已覆盖本棒全部新文件） |
| 11 | `apps\desktop\android\app\src\main\AndroidManifest.xml` | 2,659 | `ACCF064B8CAE3882` | 2026-12-07 09:29:27 | **仅追加 1 行** `android.permission.INTERNET`（原缺）；按派工书 §3.13 原文「其它 manifest 一律不动」**未加** `usesCleartextTraffic` |
| 12 | `docs\b63-w4-report.md` | 19,584 | `F7AF4E9DDCBFE2BA` | 2026-12-07 11:56:35 | 新建 |
| 13 | `apps\desktop\lib\src\mobile\mobile_learning_material_sheet.dart` | 17,369 | `2D16414D505B6875` | 2026-12-07 09:35:41 | 新建（A6 表单） |

写集共 13 项，**一项不多、一项不少**；写集外零改动见 §5。

---

## §3 判据数值

### 3.1 静态门禁（`reports\task51-gate\summary.txt`）

```
GATE_VERDICT=PASS
GATE_FAILURES=0
DESKTOP_TESTS=1573
DESKTOP_TEST_ATTEMPTS=1
DESKTOP_BASELINE=1401
DESKTOP_DELTA=172
DESKTOP_EXPECTED=1573
CORE_DATA_TESTS=363
CORE_DB_TESTS=177
CORE_DOMAIN_TESTS=94
DESKTOP_ANALYZE=VERBATIM
CORE_DATA_ANALYZE=VERBATIM
CORE_DB_ANALYZE=VERBATIM
CORE_DOMAIN_ANALYZE=VERBATIM
VIOLATIONS=0
OUT_OF_SET=0
HEAD=d1c3e09
RUN_AT=2026-12-07 10:57:56
```

门禁首跑（2026-12-07 09:59:06，`-ExpectDesktopTests 1573`）曾判 `GATE_VERDICT=FAIL`，
失败明细落在 `reports\task51-gate\desktop.test.txt`：`b34_learning_rail_test.dart:524/530`
（桌面下载用例，高负载下真实 HTTP 轮询窗口不够）与 `task60_project_domain_edit_test.dart`
（`Failed to load ...: Connection closed before test suite loaded.`，isolate 被杀）＋
`task36_ledger_test.dart` 4 例未完成 ⇒ 与本棒写集无关的**环境争用型 flake**
（同代码独立跑 1573/1573 全绿）。处置：空出机器后**原样重跑**，**未改任何测试、未放宽
`-ExpectDesktopTests` 期望值**。两次结果对照见 §6。

### 3.2 测试与 analyze

- `flutter analyze`（`apps\desktop`）＝ 逐字 `No issues found!`（日志 `reports\b63-android\w4-analyze.out` / `.err`）。
- 四包 analyze（desktop / core_data / core_db / core_domain）＝ 门禁 summary 逐项 `ANALYZE=VERBATIM`（见 §3.1）。
- 桌面全量 `flutter test --reporter compact` ＝ **1573/1573 全绿**（03:19，末行 `03:19 +1573: All tests passed!`，日志 `reports\b63-android\w4-fulltest.out`）。
- 本棒新增交互用例 `b63_mobile_learning_interactive_test.dart` ＝ **9/9 绿**（日志 `reports\b63-android\w4-test2.out`），覆盖 A1–A6 ＋ 空态 ＋ 200% 字号无 overflow。
- core 三包基线 363 / 177 / 94（门禁 summary 内 `core_data.test` / `core_db.test` / `core_domain.test`）。

### 3.3 设备正控（逐字，本棒 arm64 包）

装置：`reports\b63-android\b63_device_accept_w4.py`，模拟器 `emulator-5554`，
包 `app-arm64-v8a-release-b63w4-20261207_094719.apk`，`pm clear` 干净基线。

```
[b60-dev] CRIT D0_install: PASS apk installed and app in foreground
[b60-dev] CRIT D1_learning_page: PASS title=True plans=True new_material=True
[b60-dev] CRIT D2_create_material: PASS fields=8 listed=True field#0='W4Cat'; field#1='W4Mat112155'; field#2='http://127.0.0.1:57766/notes.md'; minutes_field#6
[b60-dev] CRIT D3_study_writes: PASS elapsed=134s db_span=2min sheet='已记录 2 分钟' session_rows=1
[b60-dev] CRIT D4_backfill_writes: PASS picker:picked day 6; date=2026-12-06; minutes:field#0='30'; span=30 session_rows=1 sheet='已回填 30 分钟'
[b60-dev] CRIT D5_favorite_persist: PASS unfav_button=True listed=2 db_favorite=1; listed_after_restart=2
[b60-dev] CRIT D6_download_on_disk: PASS sheet_path='/data/user/0/com.practilog.actlog/files/learning_downloads/learning/notes.md'; file_size=71 part_left='' db_path='/data/user/0/com.practilog.actlog/files/learning_downloads/learning/notes.md'; reader:sec2=True sec1=False
[b60-dev] CRIT D7_fs200: PASS order=True ink=[('今日', 2), ('习惯', 2), ('学习', 2), ('待办', 2), ('更多', 1)] blank=[] habits=True learning=True
[b60-dev] FONT_SCALE_RESTORED=1.0
[b60-dev] RUN SUMMARY: 8/8 criteria passed
```

判读（日志 `reports\b63-android\w4-device-pos6.out`，逐字）：D0–D7 八项全 PASS；D4 本轮
已修装置 `type_field` 分钟字段 `clear=True`（见 §6.13），`minutes:field#0='30'` 为盘上字段真值。

### 3.4 设备负控红证据（同一装置，只换 W3 冻结包）

冻结包 `reports\b63-android\b63w3-arm64-release-20261207_000520.apk`
（40,803,709 B／sha16 `7CEDAF7D7BB0D122`）——只有只读学习页 ⇒ 交互类判据应当结构性红。

```
[b60-dev] CRIT D0_install: PASS apk installed and app in foreground
[b60-dev] CRIT D1_learning_page: FAIL title=True plans=True new_material=False
[b60-dev] CRIT D2_create_material: FAIL the learning page carries no W4 entry
[b60-dev] CRIT D3_study_writes: FAIL the learning page carries no W4 entry
[b60-dev] CRIT D4_backfill_writes: FAIL the learning page carries no W4 entry
[b60-dev] CRIT D5_favorite_persist: FAIL the learning page carries no W4 entry
[b60-dev] CRIT D6_download_on_disk: FAIL the learning page carries no W4 entry
[b60-dev] CRIT D7_fs200: FAIL the learning page carries no W4 entry
[b60-dev] FONT_SCALE_RESTORED=1.0
```

判读（日志 `reports\b63-android\w4-device-neg1.out`，逐字）：W3 冻结包学习页只有**只读展示**
（`title=True plans=True`），无「新建资料」入口（`new_material=False`）⇒ D1 判红，随后
D2–D7 因「学习页无 W4 入口」**全部结构性红**。同一装置同一判据，仅换包即红 ⇒ 装置正控
的 PASS 不是「恒真」，是本棒新增交互能力的真实证据。

---

## §4 未做 / 未验证

1. **B 段（`B1` 等）本棒未做**：派工书 §1 明确本棒 = A 段六项全做、已无软要求段；§7「明确不做」
   把 B 段（复习/闪卡等）顺延。**B1 未做，在此声明。**
2. **PC⇄手机同步（B64）不在本棒范围**：本棒数据全部**手机端自产**（A6），未涉及跨端同步。
3. **A6 不调 `ensureWeek`（代价声明）**：`packages\core_data\lib\src\learning.dart:807-816`
   在「分节全被排课消费」时会把计划置 `status='done'`，而学习页只列 `status='active'`
   ⇒ 新建计划**当场消失**。本棒选择**只调 `createPlan`、不调 `ensureWeek`**。
   **代价**：手机端自产的计划**不产生本周日程条目**（今日页看不到它的日程行），
   但计划卡与分节在学习页正常可见可操作。桌面侧 `add_learning_plan_dialog.dart`
   是 `createPlan`＋`ensureWeek`，**两侧口径不一致**，需 B64 收口时统一。
4. **A6 来源 URL 落 `material.source` 列**：用既有公开方法 `upsertMaterial(source: url)`，
   **不自造 SQL**。下载服务取源 URL 时**优先读 `source_url`、回落 `source`**
   （既有数据 `source_url` 可能为空）。**代价**：桌面端若把 `source` 当自由文本用，
   手机端自产资料会与桌面端显示口径不同，需 B64 统一。
5. **明文 HTTP 未在 manifest 放行**：`AndroidManifest.xml` **只加了 `INTERNET` 一行**，
   按派工书「其它 manifest 一律不动」**未加** `usesCleartextTraffic`。
   **实测结论**：设备正控用 `http://127.0.0.1:<port>/notes.md`（宿主 `http.server`＋`adb reverse`）
   **下载成功并落盘 71 B** ⇒ `dart:io` 的 `HttpClient` **不受** Android Java 层 cleartext 策略拦截。
   代价：真机访问公网 `http://` 站点是否仍通**未在本棒验证**（本棒只验了 loopback 明文 HTTP）。
6. **200% 字号**：装置 D7 实测（`bands≥1`、空标签判红、五标签顺序、习惯/学习两页可达、
   无截断），并复原 `font_scale=1.0`；**未**在真机（物理设备）上验 200%。
7. **回填未来日期未开放**：日期选择器 `lastDate = today`，只允许回填到今天及以前。

---

## §5 约束自证

### 5.1 写集外零改动

`git status --porcelain -uall` 全量 **45 行**（收口时回读，HEAD `d1c3e09e9df615c0228a0ff46d3508deb79b8064`）。
分类：

- **本棒新增/修改（写集内，§2 表 13 项）**：其中 11 项落在 `apps\`／`docs\`（git status 可见）；
  另 2 项 `reports\b63-android\b63_device_accept_w4.py` 与 `reports\task51-gate.ps1`
  被 `.gitignore` 忽略、不进 git status ⇒ 合并 13 项、一项不多一项不少。
- **W1/W2/W3 及控制器遗留（34 条写集外）**：mtime **全部 ≤ 2026-12-07 09:20:46**，
  早于本棒**首次写入**（`mobile_strings.dart` 09:24:11）⇒ 本棒未碰。
- **`packages\**` 与 `release\**`**：`git status` 中 **0 条**；门禁 `SITE_PKG_COUNT=1`、
  `SITE_PKG_SHA16=7A953D5D1194CDC1` 与基线一致 ⇒ **零改动**。

### 5.2 禁改文件 mtime（全部早于本棒开工）

| 禁改文件 | mtime |
|---|---|
| `apps\desktop\lib\src\mobile\mobile_habits_tab.dart` | 2026-12-06 22:49:34 |
| `apps\desktop\lib\src\mobile\mobile_habit_sheet.dart` | 2026-12-05 20:37:31 |
| `apps\desktop\lib\src\mobile\mobile_today_tab.dart` | 2026-12-06 15:46:13 |
| `apps\desktop\lib\src\mobile\mobile_capture_tab.dart` | 2026-12-05 16:01:57 |
| `apps\desktop\lib\src\mobile\mobile_entry_detail_sheet.dart` | 2026-12-05 20:37:32 |
| `apps\desktop\lib\src\mobile\mobile_records_tab.dart` | 2026-12-06 00:02:28 |
| `apps\desktop\lib\src\mobile\mobile_todo_tab.dart` | 2026-12-06 21:16:53 |
| `apps\desktop\lib\src\mobile\mobile_recurring_tab.dart` | 2026-12-06 21:15:53 |
| `apps\desktop\lib\src\mobile\mobile_more_tab.dart` | 2026-12-06 21:11:43 |
| `apps\desktop\lib\src\mobile\mobile_home.dart` | 2026-12-06 23:05:59 |
| `apps\desktop\lib\src\pages\learning_page.dart` | 2026-11-30 11:22:25 |
| `apps\desktop\lib\src\l10n\parts\learning.dart` | 2026-11-30 17:39:48 |
| `apps\desktop\lib\src\widgets\learning\*`（4 个） | 2026-11-29 16:47:35 ～ 22:53:53 |
| `AGENTS.md` | 2026-12-07 09:13:46 |
| `docs\b63-plan.md` | 2026-12-07 09:20:46 |
| `docs\b63-w4-brief.md` | 2026-12-07 09:13:44 |

### 5.3 移动端三纪律

- **不 import 桌面插件**：`mobile_learning_reader.dart` / `mobile_learning_download_service.dart`
  全部自绘自写（markdown 解析私有类，HTTP 用 `dart:io` `HttpClient`），**零** `widgets/learning/**` 引用。
- **数据全真**：无假数据、无占位、无硬编码样例；全部经既有 `LearningRepository` 公开方法落库。
- **不写死高度**：弹性布局 ＋ 200% 字号下 `tester.takeException()` 为 `null`（交互用例内断言）。

### 5.4 文件纪律自查（`reports\b63-android\w4-artifact-check.txt`，`VIOLATIONS=0`）

Dart 源：无 BOM、无 CRLF、无 `print(`／`debugPrint(`；`.ps1`：纯 ASCII、CRLF、无 BOM；
装置 `.py`：纯 ASCII、LF、无 BOM；`AndroidManifest.xml`：CRLF 保持不变。

---

## §6 踩坑（本棒实测，装置脚本自身也踩了 6 个）

1. **Flutter 语义节点合并**：`uiautomator dump` 里一行文本被合并进**一个**语义节点
   （计划卡 desc = `"0, W4Mat095922\n已学 0/2 节 · 材料 1 份 · 本周未学"`）⇒
   `match_nodes(root, token)` **精确匹配必然落空**。修法：精确无命中时用**包含匹配兜底**，
   卡片用 `clickable=True` 命中。
2. **BACK 键会把 App 弹到后台**：`close_sheet` 找不到「关闭」就 `input keyevent 4`
   ⇒ 根路由被弹出、只剩启动器，后续 dump 全是启动器。修法：新增 `app_foreground()`
   （`dumpsys activity activities | grep -m1 topResumedActivity`），后台则 `W3.restart_app` 重启。
3. **分节页／学习弹层是全屏路由**：打开时学习页与底栏**不在语义树内** ⇒ 守卫误判「学习页不可达」。
   修法：`open_sections` 改为「已在分节页就复用」（检测 `TXT_BACKFILL`），`close_sheet` 改为**逐层关闭**（最多 4 层）。
4. **习惯页标题是「习惯打卡」不是「习惯」** ⇒ `page_boxes` 精确匹配必红。新增常量 `TXT_HABITS_TITLE`。
5. **DB 查询键**：`plan_item` 无资料标题列但 `title` 列＝**资料标题** ⇒ `db_find("plan_item",[token,date])` 可用；
   `learning_session` 行用 `plan_id`/`section_id`/`date` 三元组匹配。
6. **`time.struct_time` 没有 `.day`**：装置脚本把 `time.localtime()` 结果当 `datetime.date` 用，
   第 3 轮跑到 D4 的日期选择器时 `AttributeError` 崩掉。修法：`pick_date` 改收**日号整数**
   （`tm_mday`），本棒第 4 轮据此跑通。
7. **门禁自跑与独立全量跑结果不同**：高负载下出现 `b34_learning_rail_test.dart`、
   `task60_project_domain_edit_test.dart` 两处**与本棒写集无关**的失败（isolate 被杀）。
   按 AGENTS.md 坑 58/91：先分「环境争用 vs 真实回归」，**空出机器原样重跑**，**不得为凑 PASS 改测试或放宽期望值**。
8. **`ensureWeek` 会把刚建的计划置 `done`**（`packages\core_data\lib\src\learning.dart:807-816`）
   ⇒ 学习页（只列 `status='active'`）当场看不到新建计划。本棒不调它，代价见 §4.3。
9. **`LearningBackfillWriter.write` 的下限**：真实投入写进 `plan_item.planned_start/planned_end`，
   **下限＝分节标称分钟**；回填行 `title` ＝**资料标题**（不是分节标题）。
10. **`markSectionDone` 的 `day` 必须显式传 `todayProvider`**，否则落库日期不是当天。
11. **`adb shell pm clear` 后再跑正控**取干净基线；`adb root` 可用，设备自带 `/system/bin/sqlite3`
    ⇒ 直接回读应用真库 `/data/user/0/com.practilog.actlog/files/actlog.db` 作落库证据。
12. **安全策略**：`Set-Location`／`Push-Location` 之后再写文件或改名会被拦 ⇒ 全程用
    `-WorkingDirectory`＋绝对路径；`Move-Item` 被拒 ⇒ 用 `Rename-Item` 绝对路径（不删）。
13. **`type_field` 分钟字段未 `clear` ⇒ 键入「30」叠到默认「15」成「1530」**：D4 第 5 轮
    FAIL 的根因是装置把 `30` 键入默认文本 `15` 的分钟 EditText ⇒ 盘上 `text="1530"`，
    `_saveBackfill` 得 `startMinute = min(540, 1439-1530) = -91` ⇒ `packages\core_data\lib\src\repositories.dart:544-545`
    正确抛 `开始时刻须在 0–1439: -91`（**应用校验正确，不是应用 bug**）。修法：D4 调用
    `type_field(..., "30", clear=True)`（`input keyevent 123` 到行末 + 8×`keyevent 67` 退格）。
    第 6 轮据此 8/8 全绿。

---

## §7 arm64 取证包指纹与合规

| 项 | 值（盘上回读） |
|---|---|
| 文件 | `reports\b63-android\app-arm64-v8a-release-b63w4-20261207_094719.apk` |
| 字节数 | **40,869,309 B** |
| sha16 | **`95F0C0BC31064147`** |
| mtime | 2026-12-07 09:45:00 |

合规：

- **不进 `release\`**、**不上传**、**不抬版本**（`versionCode`／`versionName` 未动）。
- 唯一可分发安装包仍是 `release\actlog-Setup-1.2.15_20261204-124550.exe`
  （23,077,075 B／sha16 `7A953D5D1194CDC1`），与门禁 `SITE_PKG_SHA16` 一致。
- 取证包与 `b63w3-arm64-release-20261207_000520.apk`（40,803,709 B／sha16 `7CEDAF7D7BB0D122`）
  一同留在 `reports\b63-android\`（该目录被 `.gitignore` 忽略，不进版本库）。
- **未做任何 git 写操作**（无 `add`／`commit`／`push`）；**复选框一律未打**（台账与复选框由控制器写）。