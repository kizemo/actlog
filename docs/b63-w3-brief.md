# B63 W3 派工书 · 底栏改版（习惯 / 学习 取代 记录 / 记一条）

- 文档编号：B63-W3
- 派发：控制器会话 `mvs_08fc80b784d648a981829e1d66de04a0`
- 上游裁决：用户真机答复（2026-12-06 ~22:19，原话见 §0）
- 本棒定位：B63 第三批（原计划 P3/P4 被本次裁决取代，见 §7）

## 0. 变更缘起（用户原话，不得改写）

> 「记录页和PC端没有对应页面，可以去除，记一条也去除，分别改为习惯/学习」

同一份答复里，现象题选的是「以上四项都正确」——即底栏标签缺失/重叠/顺序错、
待办新建失败或重启丢失、200% 字号截断溢出、崩溃闪退空白页**四类都没发生**。
所以本棒**不是查缺陷**，是改页面集合：移动端比 PC 多出的两页退场，PC 有而移动端
缺的两页补上。若你在实现中发现四类缺陷之一确实存在，**立即停止并报告**，不要顺手改。

## 1. 目标形态（底栏 5 tab，顺序即下表）

| 位 | tab id | 中文标签 | 英文标签 | 图标（默认/选中） | 内容页 |
|---|---|---|---|---|---|
| 1 | `today` | 今日 | Today | `today_outlined` / `today` | 不变（`MobileTodayTab`） |
| 2 | `habits` | 习惯 | Habits | `check_circle_outline` / `check_circle` | **新** `MobileHabitsTab` |
| 3 | `learning` | 学习 | Learning | `menu_book_outlined` / `menu_book` | **新** `MobileLearningTab` |
| 4 | `todo` | 待办 | To-do | `checklist_outlined` / `checklist` | 不变（`MobileTodoTab`） |
| 5 | `more` | 更多 | More | `more_horiz` / `more_horiz` | 不变（`MobileMoreTab`） |

- 「记录」「记一条」**退出底栏与 `IndexedStack`**，但 `mobile_records_tab.dart`、
  `mobile_capture_tab.dart` 及 `mobile_home.dart` 的 `export` 行**保持原样不删、不改名**
  （R4：不删文件；且 b58/b59 既有测试仍能拿到符号）。
- 顺序＝原「记录」位放「习惯」、原「记一条」位放「学习」（用户「分别改为」的字面义）。
- 必须同步三处：`mobile_data.dart:29` 的 `kMobileTabIds`、`mobile_home.dart` 的
  `IndexedStack.children`、`_MobileBottomBar` 的 `tabs`；另加 `mobile_home.dart:244`
  的 `_tabLabel` switch 两个新分支、`:202` 的 `_offlineRows` 五行兜底说明。
- `probeMobileReadyLine` 的 `screens` 仍为 5（`kMobileTabIds.length`），
  `b58_mobile_shell_test.dart` 里写死的 `screens: 5` 不受影响。

## 2. 两个新页的内容与数据源

### 2.1 习惯页 `mobile_habits_tab.dart`

内容（全部真数据，禁占位）：
1. 今日习惯清单：名称、今日值/目标值、单位；每行一个打卡动作（写入走既有仓储，
   与 `mobile_habit_sheet.dart` 已用的写入路径一致，**不得另造第二套写入**）。
2. 页内「管理习惯」入口 → 打开既有 `showMobileHabitSheet`（新建/编辑/归档能力现成）。
3. 空态用 `mobile_strings.dart` 已有的 `mobileHabitEmpty`（真空态文案，不算占位页）。
4. 200% 字号不 overflow：清单用 `ListView`，行内不写死高度。

数据源：复用 `providers.dart` 里习惯相关 provider / `repos.habit.*`（以仓内实际命名为准）。
**禁止裸 `db.execute` 手拼 SQL。**

### 2.2 学习页 `mobile_learning_tab.dart`（v1 只读概览，范围硬边界）

内容：
1. 本周学习统计：本周学习时长（分钟）、今日已记录的学习条目数——读库真值统计。
2. 学习计划卡列表：计划名、材料数、本周是否已学（真值标记）。
3. 点计划卡 → 只读明细弹层：该计划下材料清单（名称 + 状态）。
4. **本棒不做**：开始学习/计时、学习记录回填写入、资源下载、收藏、PDF/markdown 阅读器、
   PC 端 tab 切换状态机。这些留给 W4。
5. 空态：无计划时给真实空态文案（新增到 `mobile_strings.dart`）。

数据源：允许复用 `apps\desktop\lib\src\data\learning_store.dart` 的 provider——它只依赖
`core_data` / `core_db` / `flutter` / `flutter_riverpod` / `../providers.dart`，**不在桌面
插件链上**（已由控制器实读 imports 核过）。禁止 import `window_manager`、`tray_manager`、
`desktop_shell.dart`。

若发现学习数据只用 `core_data` 仓储取不到，**先报告再定**，不要自造 SQL。

## 3. 允许写集（唯一，其它一律不碰）

1. `apps\desktop\lib\src\mobile\mobile_home.dart`
2. `apps\desktop\lib\src\mobile\mobile_data.dart`（仅当需要新 provider 或改 `kMobileTabIds`）
3. `apps\desktop\lib\src\mobile\mobile_habits_tab.dart`（新建）
4. `apps\desktop\lib\src\mobile\mobile_learning_tab.dart`（新建）
5. `apps\desktop\lib\src\mobile\mobile_strings.dart`（新增文案；已有键不改义）
6. `apps\desktop\test\b63_mobile_habits_test.dart`（新建）
7. `apps\desktop\test\b63_mobile_learning_test.dart`（新建）
8. `apps\desktop\test\b58_mobile_shell_test.dart`、`b60_*`、`b63_mobile_todo_test.dart`
   ——**只在它们硬编码旧五 tab 标签/顺序时**改断言，且改成新口径后断言不得变弱
   （`found` 的期望集合、`ordered` 判定都要保留）。
9. `reports\b63-android\b63_device_accept_w3.py`（**新建**，不改 `b63_device_accept_w2.py`）
10. `reports\task51-gate.ps1`——**只允许**往允许集 `$patterns` / `$pkgAllowed` 补新文件模式；
    其它任何行不许动。改完报告字节数与 sha16。
11. `docs\b63-w3-report.md`（新建，见 §6）

**不得**动：`apps\desktop\lib\src\mobile\mobile_records_tab.dart`、
`mobile_capture_tab.dart`、`mobile_habit_sheet.dart` 的既有行为、桌面端任何文件、
`packages\**`、`release\**`、`AGENTS.md`、`docs\b63-plan.md`（复选框与状态由控制器写）。

## 4. 硬约束

- R3：唯一可分发包仍是 `release\actlog-Setup-1.2.15_20261204-124550.exe`；arm64 取证包
  **不进 `release\`、不上传、不抬版本**。
- R4：不删文件，归档一律改名。R9：新文件名一律英文。
- 移动壳三纪律：不 import 桌面插件；数据全真（禁假数据、禁占位页）；不写死高度
  （200% 字号无 overflow，`tester.takeException()` 为 null）。
- 文案只进 `mobile_strings.dart`（形态 `String get xxx => _en ? ... : ...`），
  与 `AppLocalizations` 的中英文同源，不硬编码中文到 widget。
- 不写 `print(`（用 `debugPrint`）。Dart 源 LF、无 BOM。
- `.ps1` / `.py` 新装置：`.ps1` 纯 ASCII、CRLF、无 BOM；`.py` 内中文用 `\uXXXX` 转义。
- 不做任何 git 写操作（`add` / `commit` / `push` / `tag` 全禁）。

## 5. 验收判据（自跑，数值写进报告）

1. 四包 analyze 逐字 `No issues found!`（镜像进程内设置：
   `$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'`）。
2. 桌面全量测试全绿；跑前先把 `apps\desktop\build\test_cache\build` 用 `Rename-Item`
   绝对路径改名挪走（不删），否则 OS Error 183 挂死。报告新的 desktop 用例数与
   `-ExpectDesktopTests` 应填值（上一棒 1555）。
3. core_data / core_db / core_domain 三包测试全绿（基线 363 / 177 / 94）。
4. `reports\task51-gate.ps1` 跑出 `GATE_VERDICT=PASS`、`OUT_OF_SET=0`、`VIOLATIONS=0`；
   只认 `reports\task51-gate\summary.txt`（坑 95：不认退出码）。
5. 新 widget 测试要有鉴别力：好样本绿、坏样本红。至少覆盖
   ① 新五 tab 的标签集合与顺序；② 习惯页打卡后数值变化；③ 学习页空态与有计划态；
   ④ 200% 字号下两页 `takeException()` 为 null。
6. 新设备装置 `b63_device_accept_w3.py`：正控用本棒 arm64 包（须 6/6 或列明的等价判据全绿），
   **负控用上一棒 W2 包**（`app-arm64-v8a-release.apk`，40,803,745 B / sha16
   `FC64523B9BC5BAA1`，或它改名后的同一文件）跑同一装置必须红（因旧包无习惯/学习两 tab）。
   日志与产物落 `reports\b63-android\`，日志用 `Start-Process -RedirectStandardOutput`
   收（不要用 `2>&1 | Out-File`，实测丢行）。
7. 产出 arm64 取证包交控制器核指纹，由控制器转交用户真机确认；**本棒不打 P3 复选框**。

## 6. 报告 `docs\b63-w3-report.md` 必备

改了什么（逐文件一行）、判据实测数值（analyze 逐字结论、各包用例数、门禁 summary 关键行、
设备正控/负控结论）、明确未做/未验证项、踩到的坑。报告 LF、无 BOM。

## 7. 本棒明确不做

- 复盘（G4）整块：原 P3 顺延，待 W3 真机确认后另派。
- 学习页交互版（开始学习/回填/下载/收藏/阅读器）：W4。
- G6（目标/项目/心情/日历/设置/关于）：不纳入 B63。
- 提交与收口：commit/push、handoff、`AGENTS.md` §7、`docs\b63-plan.md` 复选框
  全部留给控制器。