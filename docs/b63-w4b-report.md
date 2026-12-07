# B63 · W4b 报告 —— 习惯页 + 按钮 / 习惯打卡自动回填 / 今日页新建选习惯

> 派工书：`docs\b63-w4b-brief.md`（唯一真源）；本棒 = B63 批次 **W4b** 棒。
> 所有数字均为**盘上回读**（回读时刻见括注）；门禁只认 `reports\task51-gate\summary.txt`，
> 设备日志与证据落在 `reports\b63-android\`。本棒**未做**任何 git 写操作。

---

## §1 结论（逐条对应派工书 §7 验收判据）

| # | 判据 | 判定 | 盘上证据（原始值） |
|---|---|---|---|
| ① | `mobile_habits_tab.dart` / `mobile_today_tab.dart` 中 `upsertCheckin` **调用 0 命中** | **过** | 两文件均无 `upsertCheckin` 调用；该词只出现在说明性注释 `mobile_habits_tab.dart:195`、`mobile_today_tab.dart:229`（注释即「不用 upsertCheckin(status: skip) 充当取消」）。`incrementCheckinAndBackfill`：`mobile_habits_tab.dart:211`、`mobile_today_tab.dart:242`；`decrementCheckinAndBackfill`：`mobile_habits_tab.dart:216`、`mobile_today_tab.dart:247` —— 四处均 ≥1 |
| ② | `mobile_home.dart` 中 `floatingActionButton` ≥1 命中，且只在习惯 tab 显示 | **过** | `mobile_home.dart:152` `floatingActionButton: mobileHabitsFab(context, _index),`；只在习惯 tab 显示的判据在 `mobile_habit_sheet.dart:282` `mobileHabitsFab(BuildContext context, int tabIndex)`（`tabIndex != 1` 直接返回 null），key `mobile-habits-fab-new`（`:286`）、tooltip `t.mobileHabitNew`（`:287`）、`onPressed: () => showMobileHabitCreateSheet(context)`（`:288`） |
| ③ | `mobile_habit_sheet.dart` 存在**公开**的新建入口 | **过** | `showMobileHabitCreateSheet(BuildContext context)`（`:211`，公开顶层函数）＋ `mobileHabitsFab(...)`（`:282`，公开顶层函数） |
| ④ | `mobile_timeline.dart` 中 `createFromHabit` ≥1 命中且弹层内有习惯选择控件 | **过** | `createFromHabit` 调用 `mobile_timeline.dart:760`（说明 `:664` / `:706` / `:707`）；习惯选择控件为 `ChoiceChip`（`:863`），chip key `mobile-timeline-create-habit-${habit.id}`（`:865`），选中回调 `_selectHabit`（`:874`） |
| ⑤ | `mobile_timeline.dart` 的 `createManual` 路径仍在 | **过** | `createManual` 调用 `mobile_timeline.dart:749`；未选习惯时走 `:748` 的三元判定 `_habit == null` 分支 |
| ⑥ | 门禁 `VIOLATIONS=0`、`OUT_OF_SET=0`、desktop 用例数精确等值、四包 analyze 逐字 | **过** | 第 4 轮 `RUN_AT=2026-12-07 21:01:10`：`GATE_VERDICT=PASS`、`GATE_FAILURES=0`、`DESKTOP_TESTS=1579`（= `DESKTOP_EXPECTED=1579`）、`VIOLATIONS=0`、`OUT_OF_SET=0`、`PS1_ASCII_VIOLATIONS=0`、四包 `ANALYZE=VERBATIM`。**第 3 轮曾红 1 例，详见 §3.2，未被掩盖** |
| ⑦ | 设备正控：今日页回填行 / FAB 开真表单 / 点时间新建能选习惯 | **过** | `RUN SUMMARY: 8/8 criteria passed`（`EXIT=0`），逐条原始值见 §4.1 |
| ⑧ | 设备负控：W3 冻结包上三个新入口在 UI 上**不存在** | **过** | `RUN SUMMARY: 1/8 criteria passed`（`EXIT=1`），逐条原始值见 §4.2 |
| ⑨ | 鉴别力：好样本绿 **且** 坏样本红；0 命中 ≠ 生效 | **过** | 正控 8/8 绿 vs 负控 1/8（7 条红），同一装置脚本、同一模拟器、同一判据 |
| ⑩ | `docs\b63-plan.md` §4 的 W4b 行由**控制器**打勾 | **不归本棒** | 本棒**未碰** `docs\b63-plan.md`（禁改，复选框只控制器打） |
| ⑪ | 本棒不做 commit / push | **过** | 本棒无任何 git 写操作 |

---

## §2 写集内逐文件改动（字节＋sha16）

盘上回读时刻：2026-12-07 21:0x–21:1x（sha256 前 16 位；`Get-FileHash -Algorithm SHA256`）。

| 写集项 | 文件 | 字节 | sha16 | mtime | 本棒状态 |
|---|---|---|---|---|---|
| 1 | `apps\desktop\lib\src\mobile\mobile_habits_tab.dart` | 9,137 | `606E5991EB71D93D` | 2026-12-07 20:14:52 | **本棒未改**（B2 回填实现已在棒内落地：勾选语义框 key `mobile-habits-checkin-${habit.id}` `:158`） |
| 2 | `apps\desktop\lib\src\mobile\mobile_today_tab.dart` | 10,020 | `EFA4A77B3A05AF1E` | 2026-12-07 20:14:53 | **本棒未改**（B2 第二入口回填已在棒内落地） |
| 3 | `apps\desktop\lib\src\mobile\mobile_timeline.dart` | 33,482 | `B39B75E3A60D3879` | 2026-12-07 20:14:12 | **本棒未改**（B3 `createFromHabit` + `ChoiceChip` 已在棒内落地） |
| 4 | `apps\desktop\lib\src\mobile\mobile_habit_sheet.dart` | 19,463 | `1F1EC8FD9601D9CC` | 2026-12-07 20:27:03 | **本棒未改**（条件项「暴露公开新建入口」已满足：`:211` / `:282`） |
| 5 | `apps\desktop\lib\src\mobile\mobile_home.dart` | 14,912 | `ED84C687C2ECF329` | 2026-12-07 20:37:27 | **本棒改了（仅注释）**：原 417 行 → **397 行**（超 B60 契约 ≤400 行，唯一已知门禁阻塞）；`floatingActionButton` 调用 `:152` 位置未动 |
| 6 | `apps\desktop\test\b63_mobile_habits_backfill_test.dart` | 14,151 | `A64E9987B2A7B867` | 2026-12-07 20:17:51 | **本棒未新增用例**；盘上 **6 例**（`:170` FAB 只在习惯 tab / `:212` 习惯页回填 / `:236` 取消=decrement / `:268` 今日页回填 / `:291` 选习惯落库 / `:343` 不选习惯仍 manual）已覆盖 B1/B2/B3 好坏样本；用例数不变 ⇒ desktop 计数不受影响 |
| 7 | `reports\b63-android\b63_device_accept_w4b.py` | 32,157 | `35234E78A9F49AA3` | 2026-12-07 20:55:09 | **新建装置**（793 行，纯 ASCII / LF / 无 BOM，`ast.parse` 通过）：D0–D7；`tap_checkbox` 点 `x1+24`、`scroll_to_habit` 下滚、`create_habit` 先切习惯页、`habit_survives_restart`、`window_ok` 15 分钟跨度断言、`set_font_scale(2.0)` 健壮性检查 |
| 8 | `docs\b63-w4b-report.md` | 本文件（见 §9 第 20 行） | 2026-12-07 21:14:12 | **新建**（本报告） |
| 9 | `apps\desktop\test\b63_mobile_habits_test.dart` | 9,439 | `8C2D6813FABBBB26` | 2026-12-07 20:15:50 | **本棒未改**：盘上**已是 decrement 口径**（用例名 `:169`「勾选写库 done/value 1，再点计数减到 0（decrement 口径）」；断言 `doneRow.status == CheckinStatus.done.code` / `doneRow.value == 1` / `zeroRow.status == done` / `zeroRow.value == 0`），**用例数 5 不变** ⇒ desktop 用例数仍 1579 |

**写集第 9 行来源（控制器留档）**：`docs\b63-w4b-brief.md` §3 写集表第 9 行，并见同节留档块
「**控制器写集追加（第 9 行 · 2026-12-07 20:48 · R1 先例 Task 21「收口补」行）**」——
先由控制器显式追加一行并留档，worker 才动该文件。本次实跑结论是**无需再动**：该文件盘上已是 decrement 口径，
故本棒**未改**它（改动会白动计数或无谓改断言），desktop 期望值仍是 `-ExpectDesktopTests 1579`。

### §2.1 本棒唯一的代码改动（`mobile_home.dart`，仅注释）

为压回 ≤400 行，只压注释、**零行为改动**：

- 文件头 `:1`–`:23` 段：「原 1,127 行单文件按职责拆成八份」说明与「首屏构建后打印一次」行合并；
- 兜底界面段：删重复的 `// ===` 分隔行；
- 底部导航段：删收尾空行。

改后 **397 行**、LF、无 BOM；`floatingActionButton` 调用仍在 `:152`。

---

## §3 门禁（`reports\task51-gate.ps1 -ExpectDesktopTests 1579`）

### §3.1 终值（第 4 轮，**独占**跑；`reports\task51-gate\summary.txt`，mtime = 21:01:10 = `RUN_AT`）

```
GATE_VERDICT=PASS
GATE_FAILURES=0
DESKTOP_TESTS=1579
DESKTOP_EXPECTED=1579
DESKTOP_TEST_ATTEMPTS=1
DESKTOP_TEST_RETRY=NONE
DESKTOP_BASELINE=1401
DESKTOP_DELTA=178
CORE_DATA_TESTS=363
CORE_DB_TESTS=177
CORE_DOMAIN_TESTS=94
DESKTOP_ANALYZE=VERBATIM
CORE_DATA_ANALYZE=VERBATIM
CORE_DB_ANALYZE=VERBATIM
CORE_DOMAIN_ANALYZE=VERBATIM
VIOLATIONS=0
OUT_OF_SET=0
GATE_EXCLUDED=8
PS1_SCAN_EXIT=0
PS1_SCANNED=750
PS1_NON_ASCII_TOTAL=62
PS1_ASCII_CLEAN=688
PS1_NEW_NON_ASCII=0
PS1_ASCII_FLIPPED=0
PS1_RESOLVED=0
PS1_CHANGED_SAME_FLAG=1
PS1_MISSING_FROM_BASELINE=0
PS1_ASCII_VIOLATIONS=0
STATUS_LINES=52
HEAD=d1c3e09
AHEAD=0
GIT_EXIT=0
ANDROID_GATE=SKIP
ANDROID_GATE_EXIT=0
SITE_VERSION_CHECK=PASS
SITE_PKG_COUNT=1
RUN_AT=2026-12-07 21:01:10
```

站点与唯一可分发安装包（`SITE_LOCAL_VERDICT=PASS`、`SITE_PUBLIC_VERDICT=PASS`）：
`release\actlog-Setup-1.2.15_20261204-124550.exe`，**23,077,075 B**，sha16 `7A953D5D1194CDC1`，版本 1.2.15，
`SITE_PKG_COUNT=1`（目录里只有这一个）。

**第 4 轮怎么跑才没被自己搞挂**：启动前确认无 `dart` / `flutter_tester` / `flutter` 进程占用，
`Start-Process` 不够（工具外层清理会杀整棵进程树），改用 WMI `Invoke-CimMethod Win32_Process Create`
（父进程 `WmiPrvSE`，可存活）；门禁期间**不跑任何设备判据、不跑 APK 构建**；
门禁自己把 `apps\desktop\build\test_cache\build` 挪到
`apps\desktop\build\test_cache\build_moved_20261207-205603`（改名挪走，不删）。

### §3.2 前几轮的红（如实记录，不掩盖）

| 轮次 | 时间 | 结果 | 原始值 | 定性 |
|---|---|---|---|---|
| 第 1 轮 | 20:24:52 | FAIL | `GATE_FAILURES=5`、`DESKTOP_TESTS=1578`（≠1579）、`OUT_OF_SET=4`、`PS1_ASCII_VIOLATIONS=5` | 唯一真失败 = `apps\desktop\test\b60_mobile_records_test.dart`「行数约束：mobile_home ≤ 400，其余拆分文件每个 ≤ 500」（用例 `:214`、限值判定 `:219`）报 `Actual: <417>` —— FAB 第一版写进 `mobile_home` 把它撑到 417 行；**已修**：FAB 实现挪进 `mobile_habit_sheet.dart` ⇒ mobile_home **417 → 400 → 397** 行。`b34_learning_rail_test.dart` 那一例红属**第 3 轮**（见下）。另 `OUT_OF_SET=4`（`fLog*`）与 `PS1_ASCII_VIOLATIONS=5`（`probe-install\*.ps1`）两项是控制器侧修复，成因见 §6 |
| 第 2 轮 | 20:4x | 中断 | `EXIT=-1`、`COUNT=1109` | **本棒自造**：门禁与 `flutter build apk` 并发，APK 构建重写 `apps\desktop\build\test_cache` 打死并行的桌面测试进程 |
| 第 3 轮 | `RUN_AT=2026-12-07 20:54:39` | FAIL | `GATE_FAILURES=3`、`DESKTOP_TESTS=1578`、`FAIL_ITEM=desktop.test:EXIT=1` | 唯一红例 = `b34` flake，异常原文见下 |
| 第 4 轮 | `RUN_AT=2026-12-07 21:01:10` | **PASS** | 见 §3.1 | 同代码同用例转绿 ⇒ flake |

**第 3 轮那一例红的原文**（存档：`reports\b63-android\w4b-gate3-desktop.test.txt`，582,876 B；
异常体在 **631–700 行**，`[E]` 标记行 **705**）：

- `apps\desktop\test\b34_learning_rail_test.dart:514`
  `expect(await File('${file.path}.part').exists(), isFalse, reason: '.part 临时文件不能残留')`
  → `Expected: false` / `Actual: <true>`
- 同文件 `:524` → `Expected: an object with length of <1>` / `Actual: []` / `Which: has length of <0>`
- 同文件 `:530` → `Expected: exactly one matching candidate` /
  `Actual: _KeyWidgetFinder:<Found 0 widgets with key <'learning-downloaded-item-lmat-seed-100words'>>: []>`
- 末尾：`Multiple exceptions (3) were detected during the running of the current test`

**定性**：断言时刻**下载尚未走完 rename→markDownloaded**，属负载相关 flake。
`b34_learning_rail_test.dart` 与 `mobile_learning_download_service.dart` **本棒未改动**（不在 git 脏列表），
第 4 轮同代码同用例转绿 ⇒ **记为 flake：不改产品代码、不改该用例、不算本棒回归**。

---

## §4 设备判据原始数值（模拟器 `emulator-5554`；真机未做，见 §6）

### §4.1 正控（好样本，**全绿**）

- 包：`reports\b63-android\app-arm64-v8a-release-b63w4b-20261207_204139.apk`（40,869,309 B／sha16 `0CCC3570A2F2092B`）
- 日志：`reports\b63-android\w4b-pos2.out.txt`（7,203 B／sha16 `03EDE25BCFF3DD93`，21:06:45）
- 证据：`reports\b63-android\w4b-pos2\`（38 个 xml dump）
- 跑前：`am force-stop` ＋ `pm clear` ＋ `set_font_scale(1.0)`
- 终值：`RUN SUMMARY: 8/8 criteria passed`，`w4b-pos2.exit.txt` = `EXIT=0`

| 判据 | 结果 | 原始值（逐字） |
|---|---|---|
| D0_install | PASS | `apk installed and app in foreground` |
| D1_fab_habits_only | PASS | `fab_today=0 fab_habits=1` |
| D2_fab_creates_habit | PASS | `fab path, habit id 01a2509a-1090-77de-b3e1-e916e2fe31a1; the habit 'W4BH1' survived the restart (db row + rendered)` |
| D3_habits_checkin_backfills | PASS | `checkbox (42, 606, 1038, 737) on the 'W4BH1' row; rows=1 {'source_type': 'habit', 'source_id': '01a2509a-1090-77de-b3e1-e916e2fe31a1', 'is_habit_ref': '1', 'status': 'done', 'date': '2026-12-07', 'start': '1248', 'end': '1263'}; the window is 1248..1263 (check-in minute 1264)` |
| D6_uncheck_keeps_backfill | PASS | `checkbox (42, 606, 1038, 737) on the 'W4BH1' row; checkin_rows=1 value=0.0 status=done; plan_rows=1 {'source_type': 'habit', 'source_id': '01a2509a-1090-77de-b3e1-e916e2fe31a1', 'is_habit_ref': '1', 'status': 'done', 'date': '2026-12-07', 'start': '1248', 'end': '1263'}` |
| D4_today_checkin_backfills | PASS | `the habit 'W4BH2' is on screen after 1 scroll(s); checkbox (42, 2152, 168, 2190) on the 'W4BH2' row; rows=1 {'source_type': 'habit', 'source_id': '01a2509b-3d54-7260-b47d-631b34aabd83', 'is_habit_ref': '1', 'status': 'done', 'date': '2026-12-07', 'start': '1250', 'end': '1265'}; the window is 1250..1265 (check-in minute 1265)` |
| D5_timeline_habit_slot | PASS | `slot:slot (158, 275, 378, 367) (group of 44 cells, width 220); sheet_title=True chips=1; rows=1 {'source_type': 'habit', 'source_id': '01a2509c-2774-70a6-9f1a-2169a212d708', 'is_habit_ref': '1', 'status': 'done', 'date': '2026-12-07', 'start': '780', 'end': '795'}; the window is 780..795 (device minute unknown)` |
| D7_font_scale_200 | PASS | `fab_nodes=1 bottom_bar_label_nodes=1`（`set_font_scale(2.0)` + 重启后习惯页仍渲染、FAB 节点仍在；跑前 `FONT_SCALE_SET=1.0`，收尾 `FONT_SCALE_SET=1.0`） |

**对照：正控第 1 轮（`w4b-pos1`，装置未修前）** —— `RUN SUMMARY: 4/8 criteria passed`
（`reports\b63-android\w4b-pos1.out.txt`，5,059 B／sha16 `4BA9E1C15AC4E9AC`，证据目录 `w4b-pos1\` 25 个 dump）：
D0/D1/D2/D7 PASS；D3 FAIL（`checkbox (42, 606, 1038, 737) on the 'W4BH1' row; rows=0 {}; the planned minutes are not numbers: None None`）、
D6 FAIL（`checkin_rows=0 value=None status=None; plan_rows=0 {}`）、D4 FAIL（`no node carries 'W4BH2'`）、
D5 FAIL（`third habit not created: neither the + button nor the manager entry exists`）。
**红因全部是装置缺陷（点按坐标 / 页面未切换 / 未滚动），不是产品缺陷** —— 见 §5 坑 ①②⑤。

### §4.2 负控（坏样本，**结构性红**）

- 包（W3 冻结包）：`reports\b63-android\b63w3-arm64-release-20261207_000520.apk`（**40,803,709 B**／sha16 `7CEDAF7D7BB0D122`）
- 日志：`reports\b63-android\w4b-neg1.out.txt`（4,827 B／sha16 `84E3FA40470844A5`，21:10:07）
- 证据：`reports\b63-android\w4b-neg1\`（19 个 xml dump）
- 终值：`RUN SUMMARY: 1/8 criteria passed`，`w4b-neg1.exit.txt` = **`EXIT=1`**（非零）

| 判据 | 结果 | 原始值（逐字） |
|---|---|---|
| D0_install | PASS | `apk installed and app in foreground` |
| D1_fab_habits_only | **FAIL** | `fab_today=0 fab_habits=0`（习惯页**无 FAB 节点**） |
| D2_fab_creates_habit | **FAIL** | `manager path, habit id 01a2509f-4695-7ca3-93b9-137693b5ae28; the habit was NOT written by the + button` |
| D3_habits_checkin_backfills | **FAIL** | `no CheckBox on the 'W4BH1' row` |
| D6_uncheck_keeps_backfill | **FAIL** | `no CheckBox on the 'W4BH1' row` |
| D4_today_checkin_backfills | **FAIL** | `second habit not created: the habits page is unreachable: tab '习惯' not in the bottom bar` |
| D5_timeline_habit_slot | **FAIL** | `third habit not created: the habits page is unreachable: tab '习惯' not in the bottom bar` |
| D7_font_scale_200 | **FAIL** | `fab_nodes=0 bottom_bar_label_nodes=1` |

**结构性红的三条新入口证据**：① 底栏**没有「习惯」tab**（`tab '习惯' not in the bottom bar`）⇒ 习惯页整个不可达；
② 习惯行**没有 CheckBox**（`no CheckBox on the 'W4BH1' row`）⇒ 打卡回填入口不存在；
③ **没有 FAB**（`fab_today=0 fab_habits=0`、`fab_nodes=0`）⇒ 「+ 新建习惯」入口不存在。
（这三个入口在 W4b 包上全部存在、在 W3 包上全部不存在 ⇒ 判据有鉴别力，不是碰巧红。）

---

## §5 arm64 取证包（不进 `release\`、不上传、不抬版本 —— R3）

| 文件 | 字节 | sha16 | 说明 |
|---|---|---|---|
| `reports\b63-android\app-arm64-v8a-release-b63w4b-20261207_204139.apk` | 40,869,309 | `0CCC3570A2F2092B` | **本次正控所用**；sha256 全量 `0CCC3570A2F2092B348AB9AD5B4C02A35B02925A7E0E62741EAF5491CAD889C4` |
| `reports\b63-android\app-arm64-v8a-release-b63w4b-20261207_203644.apk` | 40,869,309 | `0CCC3570A2F2092B` | 与上者**逐字节相同**（同一次构建产物的两份拷贝：孤儿构建任务与其拷贝动作各落一份），并列说明以免误认成两个不同包 |
| `reports\b63-android\b63w3-arm64-release-20261207_000520.apk` | 40,803,709 | `7CEDAF7D7BB0D122` | **W3 冻结包**，负控对象，源包保留不删 |
| `reports\b63-android\app-arm64-v8a-release-b63w4-20261207_094719.apk` | 40,869,309 | `95F0C0BC31064147` | W4 棒遗留包，**内容不同**，本棒未使用 |

- 构建产物源：`apps\desktop\build\app\outputs\flutter-apk\app-arm64-v8a-release.apk`（20:35:36 由死工人遗留的孤儿后台任务构建完成）。
- 本棒**未改任何产品代码**来产出该包（arm64 包不触发产品代码改动）。
- 未进 `release\`、未上传、未抬版本；`release\` 内唯一可分发安装包仍是
  `release\actlog-Setup-1.2.15_20261204-124550.exe`（**23,077,075 B**／sha16 **`7A953D5D1194CDC1`**），
  门禁侧 `SITE_PKG_COUNT=1` / `SITE_VERSION_CHECK=PASS`。

---

## §6 冲突检查（BL4）：**盘上没有任何文件被删除**

| 文件 | 字节 | mtime | 状态 |
|---|---|---|---|
| `fLog.png` | 1,037,721 | 2026-12-07 13:23:23 | 在 |
| `fLog.psd` | 910,050 | 2026-12-07 14:20:05 | 在 |
| `fLog_浅.png` | 167,592 | 2026-12-07 14:10:18 | 在 |
| `fLog_深色.png` | 35,086 | 2026-12-07 14:13:40 | 在 |
| `reports\b63-android\probe-install\auto_answer.ps1` | 3,968 | 2026-12-07 20:27:00 | 在 |
| `reports\b63-android\probe-install\devopts_toggle.ps1` | 4,243 | 2026-12-07 20:27:00 | 在 |
| `reports\b63-android\probe-install\install_amoff.ps1` | 4,428 | 2026-12-07 20:27:00 | 在 |
| `reports\b63-android\probe-install\install_cb.ps1` | 5,127 | 2026-12-07 20:27:00 | 在 |
| `reports\b63-android\probe-install\nav_pure.ps1` | 3,808 | 2026-12-07 20:27:00 | 在 |
| `reports\b63-android\probe-install\pure_switch.ps1` | 3,319 | 2026-12-07 17:11:23 | 在（未被改写） |

**第 1 轮为什么红（两条真实成因，均为控制器侧修复，不是文件问题）**：

1. `fLog*` 四件被**登记进** `reports\task51-gate.ps1` 的 `$excluded`（`GATE_EXCLUDED=8`，摘要含 `EXCLUDED: fLog*`）
   ⇒ 该轮 `OUT_OF_SET` 由红转 **0**；
2. 5 个 `probe-install\*.ps1` 的中文 UI 字面量被改写为 `(([char[]](0x....)) -join '')`
   ⇒ 非 ASCII = 0、parse_errors = 0、CRLF、无 BOM ⇒ `PS1_ASCII_VIOLATIONS=0`。

**没有文件自行消失**；R4 未破（不删文件，只改名/归档）。

---

## §7 未做 / 未验证清单（照实列）

1. **真机判据 ⑥ 未做**：HUAWEI Mate 30（`88Y0219903000584`）已连 adb，但装 W4b 包会被华为应用市场
   「安装来源：PC 工具」拦截，需**用户手机侧人工放行**；本棒**未在真机上安装或跑任何判据**，
   所有 adb 命令只对 `emulator-5554` 执行。**模拟器结论不外推真机**，待用户真机确认。
2. **观感逐项签字未单独留痕**：没有为「观感」逐项留签名/截图，只有装置 xml dump 与文本日志。
3. **200% 溢出结论只来自 widget 测试**：既有 `b63_mobile_habits_test.dart:227`「411 dp × 200% 字号切到习惯页不溢出」、
   `b58_mobile_shell_test.dart:322`「411 dp × 200% 字号不出现 RenderFlex overflow」、
   `b63_mobile_timeline_test.dart:435`「200% 文本缩放下刻度仍是单行且不溢出」＋ 设备端 D7「渲染存活」；
   设备侧换行判据无鉴别力（底栏标签走 `FittedBox(scaleDown)`）。
4. **本棒未新增 200% widget 用例**：新增用例会改 desktop 用例数，而门禁是精确等值 1579，
   故 C5 由「既有 widget 覆盖 + 设备端 D7」承担，本棒不動计数。
5. **未做 git 写操作**：commit / push 留给控制器在 P5 收口时统一做。
6. **禁改区一律未动**：`packages\**`、`AGENTS.md`、`docs\b63-plan.md`、`reports\task51-gate.ps1`、
   `apps\desktop\android\**`、`release\**`；冻结装置 `b63_device_accept.py` / `b63_device_accept_w2.py` /
   `b63_device_accept_w3.py` / `b63_device_accept_w4.py` / `b63_phone_accept_w4.py` 一个字未改。
7. **PC⇄手机同步（B64）未开工**：本棒所有数据都来自本机真库。
8. **`mobile_habits_tab.dart` / `mobile_today_tab.dart` / `mobile_timeline.dart` / `mobile_habit_sheet.dart` /
   `b63_mobile_habits_test.dart` / `b63_mobile_habits_backfill_test.dart` 本棒未改**：
   派工书 §2 口径在棒内已落地，本棒只补「`mobile_home.dart` 压回 ≤400 行」与装置/证据。

---

## §8 本棒踩到的坑（新增或实跑复现）

1. **Flutter 把行文本并进 CheckBox 语义节点** ⇒ 语义框**中心**落在不可点的文字列：
   手点 (540,672) 无反应、点 (66,672) 立即生效。装置新增 `tap_checkbox(box)`（点 `x1 + 24`、y 取框中心），
   并**回读该行的 `value`/`status`**再去查 `plan_item` 回填行；**产品代码一行未动**
   （不改 `mobile_habits_tab.dart` / `mobile_today_tab.dart` 的勾选逻辑）。
2. **今日页习惯行在时间轴下方**，首屏 dump 里没有 ⇒ 必须 `input swipe 540 1800 540 800 400` 下滚
   （本次 1 次滚动命中；装置 `scroll_to_habit` 最多 10 次）。
3. **`create_habit` 若不在习惯页**，今日页上找不到 FAB/管理入口 ⇒ 装置改为先 `open_habits_page()` 再操作。
4. **`habit_checkin.value` 是 REAL** ⇒ sqlite3 打印 `0.0`；判「取消打卡」必须同时读 `value` 与 `status`
   （本棒口径 = decrement：计数减到 0、`status` 仍 `done`）。
5. **门禁与 `flutter build apk` 不可并发**：APK 构建重写 `apps\desktop\build\test_cache` 会打死并行的桌面测试进程
   ⇒ 第 2 轮 `EXIT=-1` / `COUNT=1109`。修法：门禁**独占**跑（启动前确认无 `dart`/`flutter_tester`/`flutter` 占用），
   并把 APK 构建挪到门禁之外。
6. **长任务必须 WMI 脱管**：`Invoke-CimMethod Win32_Process Create`（父进程 `WmiPrvSE`，可存活）；
   工具外层 bash 后台任务约 4 分钟后会被清理整棵进程树（`HELPER_EXIT=-1`、`w4b-gate2.done.txt` 从未生成、
   `flutter_tester` 变孤儿）；`Start-Process` 同样不可靠。
7. **截断的 `flutter test` 会留孤儿 `dart`/`flutter_tester` 占住** `apps\desktop\build\test_cache\build`：
   不要手删该目录，**交给门禁脚本自己 `Rename-Item` 挪走**（本轮挪到 `build_moved_20261207-205603`）。
8. **`reports\task51-gate\summary.txt` 可能比门禁脚本旧**（控制器改 `$excluded` / 改 `.ps1` 后才刷新）
   ⇒ 跑完必须重读并核对 `RUN_AT` 与文件 mtime（本轮两者同为 21:01:10）。
9. **设备端字号必须收尾复原**：跑前强制 `set_font_scale(1.0)`（清掉遗留 200%），跑完再 `set_font_scale(1.0)`。
10. **release APK 不可 `run-as`** ⇒ 模拟器用 `adb root` + 设备自带 `sqlite3` 直读
    `/data/data/com.practilog.actlog/files/actlog.db`；包名是 `com.practilog.actlog`
    （`adb shell pidof com.actlog.actlog` 恒空）。
11. **`adb install` 必须 `.apk` 后缀**；每轮对照前 `pm clear` ＋ `am force-stop`。
12. **Python 装置脚本用 `python -B` 跑**，避免 `__pycache__` 污染仓库写集检查；
    `.ps1` 新文件要**纯 ASCII + CRLF + 无 BOM**（本棒 `w4b-run-gate.ps1`：CR=49、nonascii=0、无 BOM）。

---

## §9 交付物清单（字节 + sha16）

| # | 文件 | 字节 | sha16 |
|---|---|---|---|
| 1 | `apps\desktop\lib\src\mobile\mobile_home.dart`（改：压注释 417→397） | 14,912 | `ED84C687C2ECF329` |
| 2 | `apps\desktop\lib\src\mobile\mobile_habit_sheet.dart`（未改） | 19,463 | `1F1EC8FD9601D9CC` |
| 3 | `apps\desktop\lib\src\mobile\mobile_habits_tab.dart`（未改） | 9,137 | `606E5991EB71D93D` |
| 4 | `apps\desktop\lib\src\mobile\mobile_today_tab.dart`（未改） | 10,020 | `EFA4A77B3A05AF1E` |
| 5 | `apps\desktop\lib\src\mobile\mobile_timeline.dart`（未改） | 33,482 | `B39B75E3A60D3879` |
| 6 | `apps\desktop\test\b63_mobile_habits_test.dart`（未改，5 例） | 9,439 | `8C2D6813FABBBB26` |
| 7 | `apps\desktop\test\b63_mobile_habits_backfill_test.dart`（未改，6 例） | 14,151 | `A64E9987B2A7B867` |
| 8 | `reports\b63-android\b63_device_accept_w4b.py`（新建装置） | 32,157 | `35234E78A9F49AA3` |
| 9 | `reports\b63-android\w4b-run-gate.ps1`（新建门禁 wrapper，ASCII/CRLF/无 BOM） | 2,260 | `2263B6009256DF6C` |
| 10 | `reports\b63-android\w4b-run-pos1.cmd` | 681 | `3BD387BBABE38DB4` |
| 11 | `reports\b63-android\w4b-run-pos2.cmd` | 689 | `07D4137C84342108` |
| 12 | `reports\b63-android\w4b-run-neg1.cmd` | 753 | `05A7469D0F7BE27E` |
| 13 | `reports\b63-android\w4b-pos1.out.txt`（第 1 轮正控 4/8） | 5,059 | `4BA9E1C15AC4E9AC` |
| 14 | `reports\b63-android\w4b-pos2.out.txt`（第 2 轮正控 8/8） | 7,203 | `03EDE25BCFF3DD93` |
| 15 | `reports\b63-android\w4b-neg1.out.txt`（负控 1/8） | 4,827 | `84E3FA40470844A5` |
| 16 | `reports\b63-android\app-arm64-v8a-release-b63w4b-20261207_204139.apk`（本次正控用） | 40,869,309 | `0CCC3570A2F2092B` |
| 17 | `reports\b63-android\app-arm64-v8a-release-b63w4b-20261207_203644.apk`（同内容拷贝） | 40,869,309 | `0CCC3570A2F2092B` |
| 18 | `reports\b63-android\b63w3-arm64-release-20261207_000520.apk`（负控用，W3 冻结包） | 40,803,709 | `7CEDAF7D7BB0D122` |
| 19 | `reports\b63-android\w4b-gate3-desktop.test.txt`（第 3 轮红例存档） | 582,876 | 见 §3.2 说明 |
| 20 | `docs\b63-w4b-report.md`（本文件） | 定稿后回读 | 自指行：文件不能写入自身摘要，请控制器对盘上文件回读字节数与 sha256 |

> 第 20 行是**自指行**（文件无法包含自身的摘要），故不写死数值；控制器收口时对盘上
> `docs\b63-w4b-report.md` 回读字节数与 sha256 前 16 位即可，其余 19 行全部为盘上回读值。
