# B80 台账 · 五项用户需求合批

> 批次：**B80**（2026-12-10 起）
> 仓库根：`F:\soft\00selfmade\fluxlog`
> 真源规范：`AGENTS.md`（§2 铁律 R1–R9、§3 验证装置地图、§5 本机工具坑、§7 状态快照）
> 权威文档优先级：用户当轮决定 > 派工书 > 计划正文 > handoff > README；证据：实测 > 运行时产物 > 源码 > 文档转述。

## §1 本批目标（用户当轮亲列 5 项）

1. PC 端同步页面「仍然是空的，没有配对和其他同步相关选项」。
2. 日志主页面「手填计划」选开始/结束时间，只有 +/- 按 15 分钟步幅 ⇒ 要**点数字弹下拉选时/分**。
3. 待办池列表项：标题、重要性、紧急性、到期时间**可直接编辑**，除标题外用**下拉**。
4. 日志主页面下方复盘模块：只能「记到项目」⇒ 要能**保存到当日且不设项目归属**。
5. **美化日历页面**（参考附图 Windows 11 新版日历），样式更简洁。

## §2 控制器已坐实的事实（盘上实测，不靠转述）

| 事实 | 证据 |
|---|---|
| 同步页**源码不空**：833 行 / 27,466 B，六卡（本机身份 / 口令 / 发现+配对 / 已配对设备 / 本机服务端 / 冲突箱）齐全 | `apps\desktop\lib\src\pages\sync_page.dart` |
| 同步页**已挂导航第 10 项** `id: 'sync'`，标签 zh/en 同序 | `widgets\shell\nav_rail.dart:89/108/128`；`app.dart:392-394` 路由 `'sync'` |
| **1.2.20 发布包里就有同步页** | `release\payload_20261209-211410\data\app.so` 字节内含 `SyncPage` / `syncPeer` / `同步`（UTF-8 与 UTF-16 两种解码均命中） |
| 同步页**早已有测试** | `apps\desktop\test\sync_page_test.dart` 493 行（B69 W3-C1），覆盖导航项 / 机器码 / 扫描超时 / 配对错误码 / 明文口令不落库 / 端口释放 / 冲突箱 |
| 导航栏可滚动、10 项、`sync` 排最末 ⇒ 用户可能没滚到 | `nav_rail.dart:200` `SingleChildScrollView` |
| 用户机器上很可能装的是 **1.2.18**（`release\fluxlog-Setup-1.2.18.exe.published-kept`，2026-12-08 21:44，**早于**同步页落盘 2026-12-09 02:01） | `release\` 目录盘上回读 |
| 复盘本体**早已自动落 `day_log`**，且 `day_log` **无 project_id 列** ⇒ "保存到当日且无项目归属"的数据路径已存在 | `widgets\review_section.dart:105-141`；`packages\core_db\lib\src\tables.dart:151-234`；`packages\core_data\lib\src\repositories.dart:184-205` |
| `TodoRepository` **无任何字段级更新方法** ⇒ 需求 3 必须先补数据层 | `packages\core_data\lib\src\repositories.dart:1102` 起 |
| 手动槽位**起止锁 15 分钟格线** | `widgets\timeline\slot_range_dialog.dart:41-45`；`slot_state.dart:22` `kSlotMinutes = 15` |
| 日历页**无「今天」按钮**；翻页用文本 `‹`/`›`；l10n key `calendar-today` **已存在** | `pages\calendar_page.dart:98-110/189-250`；`widgets\date_picker_sheet.dart:219` |
| `AGENTS.md:634` 指针**失效**：所指 `TOKENS.md §8「母题黑名单」L333` 不存在（§8 实为「迁移到 Flutter」）；四条禁令真身 = `TOKENS.md §7 L308` + `design-demos\DESIGN.md §5 L88-96` | 盘上逐字核对 |

## §3 本批裁决（控制器定案；根因明确 + 代价可逆 + 有判别性测试兜底）

| 编号 | 裁决 | 理由 |
|---|---|---|
| D1 | 需求 1 **不做 WebDAV / 云同步**。只做"同步页可见性加固"（顶部概览条 + 加载态有内容）+ 用既有测试补证据 | WebDAV 需改 `sync_peer.transport` 的 CHECK 约束（`core_db\tables.dart:1735`）⇒ schema v11 迁移 + 新传输实现 + 新配置模型（当前完全不存在），并**推翻 B69-1 用户当轮裁决**。这属于"显著改变架构方向"，须用户另行授权 |
| D2 | 需求 1 的真实成因判定为**用户装的是旧包**（1.2.18 早于 B69 同步页落盘），而非代码缺功能；**出包/装机需用户当轮授权**（R3） | 1.2.20 的 `app.so` 内已含同步页全部字符串证据 |
| D3 | 需求 2 的分钟下拉**只提供 00/15/30/45**，小时 0–23；**保留 15 分钟格线不变量**，不引入任意分钟 | 既有 `alignMinuteDown/Up`、`kSlotMinutes`、多个既有测试锁着这条不变量；需求本身只抱怨"交互只有 +/-"，不要求任意分钟 |
| D4 | 需求 3 的到期时间**维持纯日期 `YYYY-MM-DD`**，用既有 `DatePickerSheet` 弹出选择 + 清除；**不做 schema 迁移** | 带时分需 core_db 迁移 + 同步对端兼容 + 表单重做，代价远大于收益；用户描述的字段现存语义就是日期 |
| D5 | 需求 4 **不新建表、不做迁移**：复盘自动落 `day_log` 已存在，补**显式「保存到当日」动作**（立即冲刷草稿、不建 `project_increment`）+ 状态提示 + 一句说明 | `day_log` 无 project_id ⇒ 天然"无项目归属"；新表要动 `project_increment.project_id NOT NULL` + 级联删除 |
| D6 | 需求 5 **不做**农历/节日行（数据源全仓 0 命中）、**不做**事件条目（需改 `providers.dart` + `CalendarDaySummary` + 数据层）、**不动** `date_picker_sheet.dart` 第二套网格 | 三项都超出"美化样式"的边界；农历需引入新数据源（第三方依赖） |
| D7 | 日历"今天"标记改**实心块 + 形状/文字双通道**；周末用**中性灰**（不用 `accentInk` 标红） | `AGENTS.md` §7.1：赭石 `accent` 只承载"缺口/警示"语义，周末标红属违例 |
| D8 | 日历尺寸一律走 `DensityProfile` / `AppTokens` 档位，**禁在 widget 里写死像素** | `theme\density_profile.dart:4` 明令 |

## §4 写集划分（R1 / R8）

| Worker | 写集 | 任务 | 状态 |
|---|---|---|---|
| W1 | `packages\core_data\lib\src\repositories.dart`、`packages\core_data\test\todo_repository_test.dart` | 需求 3 的数据层：`setTitle` / `setQuadrant` / `setDueDate` + oplog | **已收口**（core_data 372 → **380**，+8） |
| W2 | `apps\desktop\lib\src\pages\{sync_page,todo_pool_page}.dart`、`widgets\review_section.dart`、`widgets\timeline\slot_range_dialog.dart`、`l10n\**`、相关测试 | 需求 1 可见性 + 需求 2 时间下拉 + 需求 3 就地编辑 UI + 需求 4 保存到当日 | **已收口**（4 测试文件 27/27 全绿；analyze 逐字 `No issues found!`） |
| W3 | `apps\desktop\lib\src\widgets\calendar_month_view.dart`、`pages\calendar_page.dart`、`theme\density_profile.dart`、日历相关测试 | 需求 5 日历美化 | **已收口**（4 测试文件 27 例全绿；G4 5/5 PASS） |
| W4 | `apps\desktop\test\l10n_base_test.dart`、`apps\desktop\test\l10n_harness.dart` | 解除 W2 遗留的 l10n 计数阻塞（853/927 + 访问器表补 17 行） | **已收口**（l10n 29 例绿；desktop 全量 **1678** 全绿；坏样本 `MUT_EXIT=1` ⇒ 已按位还原） |

### W1 收口要点（盘上回读）

- **契约纠错（控制器错、worker 对）**：控制器原写 `setTitle(int todoId, ...)`；`todo.id` 真实列类型是 **TEXT（uuid）**（`core_db\tables.dart:386`），`create()` 返回 `Future<String>`，同类 `PlanItemRepository.setTitle(String id, ...)` 也是 String ⇒ W1 按派工书「签名必须改先写明」改用 `String todoId` 并给出理由。**W2 已按 String 口径派工**。
- 落地签名（`core_data\repositories.dart:1219-1299` + 私有 `_patch` `:1533-1570`）：
  ```dart
  Future<void> setTitle(String todoId, String title);         // 空/空白标题抛 ArgumentError；同值幂等不写 oplog
  Future<void> setQuadrant(String todoId, Quadrant quadrant); // 只写 quadrant 列（important/urgent 为枚举派生，表内无冗余列）
  Future<void> setDueDate(String todoId, String? dueDate);    // null = 真 SQL NULL；非法日期抛 ArgumentError
  ```
- `_patch` 口径照 `PlanItemRepository._patch`：先判存在/墓碑（不存在或已软删 ⇒ `StateError`）→ 再判幂等 → `writeWithOplog(table: 'todo')` 主表写入与 oplog 记账同事务，抛错回滚；`changedFields` 只含业务列。
- 证据：`packages\core_data` analyze（**带与不带** `--no-pub`）均逐字 `No issues found!`；`flutter test` = **380 passed / 0 failed**（`todo_repository_test.dart` 35 → 43 条，新增 8）。
- 未做：未做 schema 迁移、未给到期时间加时分、未动 `apps\**` / `core_db` / `core_domain` / `models.dart`、未 commit。

### W2 收口要点（盘上回读 · 桌面端四项）

改动 8 个 lib + 4 个 test 文件（写集内，无越界）。完整细节见 `docs\handoff-b80-20261210.md` §4.2。

- **手填选时分**（`widgets\timeline\slot_range_dialog.dart`）：时间区改 `Row(key: fieldKey)` = `_FieldPicker`(时) + `Text(':')` + `_FieldPicker`(分)，`PopupMenuButton<int>` + **`itemBuilder`**（本 Flutter 版本无 `items`/`itemHeight`）+ `PopupMenuItem(height: 32)`；小时 0–23、分钟 [0,15,30,45]；走 `timelinePickHour`/`timelinePickMinute` tooltip；**未用** `showTimePicker`。**关键修正**：原钉死 `SizedBox(width: 64)` 致溢出 25px、点击被相邻 `+/-` 抢走 ⇒ 改宽度由内容自算（`mainAxisSize.min`）。
- **待办就地编辑**（`pages\todo_pool_page.dart`）：`_TodoRow` 改 StatefulWidget；标题 `TextField`（失焦/回车提交）；重要性/紧急性用 `PopupMenuButton<bool>` 真下拉，页面侧合成 `quadrantOf`；到期走既有 `DatePickerSheet`（只落 `YYYY-MM-DD`）；`_applyEdit` 捕 `StateError`/`ArgumentError` 并在行内显示，不静默吞。
- **复盘存当日**（`widgets\review_section.dart`）：新增 `_saveToDay`（先取消防抖再立即 `_persistTo`，只写 `day_log`，**不建** `project_increment`）；提示用独立 `_noticeOk` 字段做状态双通道；三块 UI 排在 FutureBuilder 外，无 active 项目时也可见；`dispose()` 补 `unawaited(_persistTo(...))`。
- **同步页可见性**（`pages\sync_page.dart`）：加载态改 `ListView`（标题+副标题+`LinearProgressIndicator(key: 'sync-loading')`+`syncOverviewLoading`）；顶部概览条五项只取现有 state，未新开 provider/DB 查询；加载态一律 `'—'`。
- **l10n 新增 17 键**（`l10n_keys.dart:3910-3928`，落在 `parts\timeline.dart`/`dialog.dart`/`today.dart`/`shell.dart`）。
- 证据：`flutter analyze --no-pub` 逐字 `No issues found!`（exit 0）；四个测试文件 **27/27 全绿**；与 W1 签名**无偏差**（盘上回读 `repositories.dart` L1233/L1259/L1283）。
- 鉴别力：② 修前 4/4 红（`RenderFlex overflowed by 25 pixels`）修后全绿；③ 修前红（退场动画 120ms 不足）改 `pumpAndSettle()` 后绿；① 加载态与 T6 修前红；**④ 两条用例未做坏样本验证**（如实标注）。
- 遗留：**到期无法清空**（`DatePickerSheet` 的「取消」与「无期限」都是 `pop(null)` 不可区分 ⇒ 按裁决「null 四义合一 ⇒ 一律保持原值」）；`24:00` 角例下小时菜单不标选中但显示值诚实为 `24:00`；未跑 desktop 全量（由 W4 补）、未做真机验收（R3 禁出包）。

### W4 收口要点（盘上回读 · l10n 计数同步）

W2 新增 17 键后 `l10n_base_test.dart` 硬编码计数与 `l10n_harness.dart` 访问器表未同步 ⇒ desktop 全量必红。写集严格 2 个测试文件。

- `l10n_base_test.dart`：L27 用例名 836→853；L28 `byGetter.length` 836→**853**；L29 `l10nAccessors.length` 836→**853**；L128 用例名「(836 + 6 + 68 = 910)」→「(853 + 6 + 68 = 927)」；L134 `all.length` 910→**927**。
- `l10n_harness.dart`：`l10nAccessors` 补 **17 行**（sync 8 / timeline 2 / today 3 / dialog 4）；陈年注释数字同步（705→853、列表型 4→6）。
- 盘上回读：两文件均 **LF / CRLF=0 / 无 BOM**；`l10n_harness.dart` sha256 `759B716D154BDFF472AAC804D956637388F97FADEABA029AB22B934F0DE665F6` / 77,224 B；`l10n_base_test.dart` sha256 `87116152BAB75C7A7808237E4D097E6F2E9C562146F32FE6BD0A370D58D9312A` / 39,999 B。
- **鉴别力（坏样本）**：删掉 `L10nKeys.syncOverviewDevice` 一行 ⇒ `Expected: <853> Actual: <852>`、`MUT_EXIT=1` ⇒ 断言确有牙齿；还原后 harness sha256 与变异前**逐位相同**（`RESTORE_MATCHES_BASELINE=True`），再复跑全量仍 1678 全绿。
- 证据：analyze 逐字 `No issues found!`；l10n 单文件 **29 例全绿**；desktop 全量 **1678 例全绿**（`03:05 +1678: All tests passed!`，exit 0）。证据文件（gitignored，不污染写集）：`apps\desktop\build\b80-w4-l10n-counts-evidence.txt`。

### W3 收口要点（盘上回读 · 日历页美化）

改动 6 个文件（写集内，无越界）：
- `apps\desktop\lib\src\theme\density_profile.dart` —— 新增 6 个尺寸档位（`calendarCellExtent` 48/56/64、`calendarCellPadH` 2/3/4、`calendarCellPadV` 3/3/4、`calendarDaySize` 14/15/16、`todayMarkSize` 20/22/24、`controlMinSize` 28/32/36），**未新增任何颜色 token、未改 `app_tokens.dart`**（禁写死像素，D8）。
- `apps\desktop\lib\src\widgets\calendar_month_view.dart` —— 今天标记改 `ink` **实心方块 + paper 反白日号 + w600**（颜色×形状双通道）；**周末去底、只降字色为 `meta`**（不用 `accentInk`，遵 D7）；**格子边框归零**（靠留白 + 格高分隔）；完成度洗底 `inkWash` alpha = 完成率×0.35（0.12 在浅色档每通道只差 1–2 阶、肉眼不可见，故上限取 0.35）；今天角标移到日号下方独立一行、中英同布局；去 `Stack`/`Positioned`，改普通 `Column`。
- `apps\desktop\lib\src\pages\calendar_page.dart` —— 翻页 `‹`/`›` → `Icons.chevron_left`/`chevron_right`；新增「今天」按钮（**复用既有 l10n key `calendar-today`**，未新增 key），回当前月但**不改选中日**；月份副标走 `density.labelSize` + `meta`。
- 测试：`calendar_month_view_test.dart`（重写）、`task61_calendar_today_badge_test.dart`（重写，删逐像素基线，改断 4 档视口几何意图）、`calendar_page_test.dart`（+1 例）；`task61_l10n_calendar_test.dart` **零改动**。

证据：
- `flutter analyze --no-pub`（`apps\desktop`）逐字 `No issues found!`；4 个日历测试文件 **27 例全绿**（`00:35 +27: All tests passed!`）。
- **鉴别力实证**：临时把今天标记换回普通日号 ⇒ `MUT_EXIT=1`、`+6 -8`（**8 例转红**），随后已还原生产代码并复跑全绿。
- **G4 对比度门禁 PASS**：`G4_FILES=5 / G4_RAN=5 / G4_FAILED=0 / G4_VERDICT=PASS / G4_EXIT=0`。（首跑 `EXIT=69` 是脚本内部 `flutter test` 未清死代理 `127.0.0.1:49183`（errno 1225）⇒ 清代理后 PASS，**环境问题非代码问题**。）
- 遗留（写集外，登记备查）：`widgets\date_picker_sheet.dart` 的周末仍用 `accentInk` 标红，与月视图新口径不一致；`calendar_page.dart` 保留 4 处既有字面量（24 / 2 / 12.5 / 18×18）。
- 未做：农历/节日行、事件条目、真机观感验证（无包无截图 ⇒ 需用户装机确认）。



- 控制器写集：`docs\**`、`reports\**`、`AGENTS.md`、`reports\task51-gate.ps1` 的 `$patterns` / `$expect` 登记。
- 派工书：`docs\b80-dispatch-w1-todo-field-updates.md`、`docs\b80-dispatch-w2-desktop-todo-time-review-sync.md`、`docs\b80-dispatch-w3-calendar-beautify.md`。
- **串行理由**：W2/W3 都要在 `apps\desktop` 跑 `flutter test`，并发会撞 `build\test_cache`（坑 178 的 OS Error 183 挂死），故 W1 → W2 → W3 串行。

## §5 门禁登记（控制器已做）

`reports\task51-gate.ps1` 的 `$patterns` 新增（B80 块）：
`docs/b80-*`、`reports/b80-*`、`packages/core_data/test/todo_repository_test.dart`、
`apps/desktop/test/sync_page_test.dart`、`apps/desktop/test/today_review_layout_test.dart`、
`apps/desktop/test/review_section_test.dart`、`apps/desktop/test/slot_range_dialog_test.dart`、
`apps/desktop/test/calendar_page_test.dart`。

（坑 183：`$patterns` 漏登记 ⇒ `OUT_OF_SET=1`。本批新增测试文件必须逐个登记。）

## §6 状态

- [x] 控制器调查完成（三路 explore + 亲自复核）
- [x] **四份**派工书落盘（W1 / W2 / W3 / W4）
- [x] 门禁 `$patterns` 登记 B80 写集；`$expect['core_data.test']` 已改 **372 → 380**（W1 盘上回读数）
- [x] **W1 数据层收口**：core_data **380 passed / 0 failed**，analyze 逐字 `No issues found!`（带与不带 `--no-pub` 各一次）
- [x] **W2 桌面端四项收口**：4 测试文件 **27/27 全绿**，analyze 逐字 `No issues found!`；与 W1 签名无偏差（盘上回读）
- [x] **W3 日历美化收口**：4 测试文件 **27 例全绿**；**G4 5/5 PASS**；鉴别力实证（去今天标记 ⇒ `MUT_EXIT=1`、8 例转红）⇒ 已还原
- [x] **W4 l10n 计数收口**：计数 836→**853**、910→**927**，访问器表补 **17 行**；l10n 29 例绿；desktop 全量 **1678** 全绿；坏样本 `MUT_EXIT=1` ⇒ 已按位还原（sha256 逐位相同）
- [x] **全量门禁复跑 PASS**（desktop 期望 **1678** = 当轮实测数；core_data 期望 **380**）
- [x] handoff 落盘（`docs\handoff-b80-20261210.md`）+ AGENTS.md §7 快照更新
- [x] **出包 + 静默装机已获当轮点名并完成**（用户 2026-12-11 当轮指令「出包装机验收」）：版本已抬到 **1.2.21+19**，本地安装包出到 `release\_candidate-1.2.21\`，已静默装到 `D:\Program Files\fluxlog`
- [x] **5 处界面改动的肉眼像素验收**：已补做并结清（2026-12-11 桌面解锁后，装置 = 新建 DPI-aware 驱动器 `reports\b80-accept\b80-nav-drive.ps1`，被测 = 装机版 1.2.21+19 跑隔离实例 `--data-dir=reports\b80-accept\probe-data`）⇒ 需求 **2/3/4/5 通过**、需求 **1 修复后复验通过**（同步页整页空白 = `ListView` 根拿到壳给的无界高度；代码已修 + 同版本重出包装机 + 像素复验通过 ⇒ **5 项需求全部通过**）—— 逐帧证据见 §8 与 §9、`docs\handoff-b80-20261210.md` §12 与 §13
- [x] **需求 1 的修复复验**：代码修复已落盘（worker `bg_ed064b91-e1a4-4ac2-b487-88f468b19908` succeeded，好坏样本判据有鉴别力）→ 用户 2026-12-11 当轮授权「出包并复验」→ 同版本 **1.2.21 重出包**（`release\_candidate-1.2.21-fix1\fluxlog-Setup-1.2.21.exe`，23,411,201 B）→ 静默装机 `INSTALLER_EXIT=0`、装机 `data\app.so` 与构建树逐位一致且 ≠ 旧包 → 活库 `userdata` 零写入 → 像素复验帧 `reports\b80-accept\frames-syncfix2\01-sync.png` 同步页**整页渲染**（概览条五项可见）⇒ **需求 1 由失败改为通过**（证据见 §9 与 `docs\handoff-b80-20261210.md` §13）
- [ ] 站内替换 / git tag / GitHub Release / APK / commit / push（**R3 未授权**，本轮一律不做）
- [ ] WebDAV 是否另起 B81（**待用户当轮决定**；需 schema v11 迁移 + 新传输 + 新配置模型，并推翻 B69-1）

### 盘上状态（2026-12-10 18:00 控制器回读）
- 工作树 `STATUS_LINES=90`（开工时 67）/ `HEAD=3227d33` / 分支 `main` / `AHEAD=0`。
- **最终树全量门禁 PASS**：`GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `DESKTOP_TESTS=1678`（= 期望，`ATTEMPTS=1` / `RETRY=NONE`）/ core_data 380 / core_db 212 / core_domain 94 / core_sync 38 / analyze **5/5 逐字 `No issues found!`**（VERBATIM）/ `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_SCANNED=786` / `PS1_NEW_NON_ASCII=0` / `PS1_ASCII_VIOLATIONS=0` / `SITE_VERSION_CHECK=PASS` / `ANDROID_GATE=SKIP` / `SCRIPT_EXIT=0`。产物：`reports\b80-gate-final2.txt`（首跑 `reports\b80-gate-final.txt` 因 handoff 文件名未被 `docs/b80-*` 覆盖而 `OUT_OF_SET=1`，补登记后复跑 PASS）。
- 四个 worker 全部终态 succeeded：W1 `bg_b6e09018-3f5b-41b1-8aeb-1d70dfeb87ae`、W3 `bg_3557652f-0834-49f0-a3d0-13a34c0e9fa7`、W2 `bg_1cf4990a-29a7-4609-a167-2390087a34ba`、W4 `bg_796f32dc-a77a-4a91-a4c3-2952db835b22`。
- **R3 边界更新（2026-12-11）**：用户当轮授权「出包装机验收」⇒ **已抬版本、已出本地安装包、已静默装机**；**站内替换 / tag / GitHub Release / APK / commit / push 一律未做**。顶层旧包 `release\fluxlog-Setup-1.2.20.exe`（23,374,856 B，sha256 `db0618c577bf05c91b3d1880f62b660b86caacb0c54aa929ae3f47a5383fc40d`）未触碰。

## §7 出包与装机事实（2026-12-11 · 控制器盘上回读 · 完整正文见 `docs\handoff-b80-20261210.md` §11）

| 项 | 值 |
|---|---|
| 版本 | **1.2.21+19** |
| 安装包 | `release\_candidate-1.2.21\fluxlog-Setup-1.2.21.exe`（**23,410,931 B**，sha256 `74C8C752925FDB2745130F3204FC2423A42C6A3BCE1E4645550595931694D9EF`，mtime 01:59:56） |
| NSIS 校验 | 5 页安装器 + 2 页卸载器 / 813 条指令 / solid lzma / `pe_mz_magic=MZ` / `nullsoft_signature` @ 0x648FC / 7z `Type = Nsis; SubType = NSIS-3 Unicode` |
| payload | 源 44 文件 / 63,364,569 B ⇒ staging **40 文件 / 62,501,315 B**；剔除 4 文件 / 863,254 B（userdata 四个文件）⇒ **包内不含 userdata** |
| release 树 | 44 文件 / 63,364,569 B；`data\app.so` **11,158,408 B**；`fluxlog.exe` **486,912 B** / 1.2.21+19 / sha256 `3D2E45E9B7B835C568FAA86C5B6EC01DD1B81EABFD8F9852AC21169811AC0886` |
| W6 入包 | `data\app.so` 字节命中 **`_expectedSessionKey`** ⇒ W6 确在二进制内 |
| 装机 | `INSTALLER_EXIT=0`；装到 `D:\Program Files\fluxlog`；已装 exe 486,912 B / 1.2.21+19 / sha256 与 release 树**逐位相同**；已装 `app.so` 11,158,408 B 内同样命中 `_expectedSessionKey` |
| 卸载项 | `fluxlog_1.2.16` … `fluxlog_1.2.21` 共 6 条 |
| 真实账本 | `D:\Program Files\fluxlog\userdata` 装机**前后均** **16 文件 / 8,682,977 B** ⇒ 未被触碰 |
| 安装版启动 | probe-data `fluxlog_startup.log` 02:02:43 走完 `shell.start → title ok → taskbar → window shown → tray ready` |
| 像素验收 | **已由 §8 补做并结清、并由 §9 复验通过** —— 12-11 桌面解锁后用新 DPI-aware 装置 `reports\b80-accept\b80-nav-drive.ps1` 对装机版 1.2.21+19 做逐帧验收：需求 2/3/4/5 **通过**；需求 1 原判**失败（真实缺陷）**，经同版本重出包装机 + 像素复验后**改为通过** ⇒ **5 项需求全部通过**；§11.6 那条「未完成」是锁屏环境问题、不是代码问题，现已由 §8/§9 取代 |

## §8 像素验收结论（2026-12-11 · 控制器 · 桌面解锁后补做 · 完整正文见 `docs\handoff-b80-20261210.md` §12）
- **本节（§8）是修复前的验收结论；需求 1 的修复后复验结论见 §9**（同版本重出包装机 + 静默装机 + 像素复验 ⇒ 需求 1 改为通过，5 项需求全部通过）。

### §8.1 装置与被测对象

- 装置：新建 `reports\b80-accept\b80-nav-drive.ps1`（DPI-aware；物理 2520×1575 ⇒ 逻辑 1440×900，SCALE=1.75；`click`/`rclick`/`wheel`/纯 `waitMs`；每步强制前台 `AttachThreadInput`+`BringWindowToTop`+`SetForegroundWindow`，失败即 `VERDICT=BLOCKED_NOT_FOREGROUND` exit 7；`PrintWindow(2)` 抓物理帧缩放成逻辑 PNG；`Measure-Ink` 出 distinct/bytes）。纯 ASCII / CRLF / 无 BOM。
- 历史装置 `reports\b80-install-acceptance.ps1` 非 DPI-aware 且坐标失效 ⇒ 其 nav 帧**不作证据**。
- 被测对象：装机版 `D:\Program Files\fluxlog\fluxlog.exe`（1.2.21+19），跑**隔离实例** `--data-dir=reports\b80-accept\probe-data`（PID 746084）⇒ 用户真实账本 `D:\Program Files\fluxlog\userdata`（16 文件 / 8,682,977 B）前后未变。

### §8.2 判定总表

| # | 需求 | 判定 | 决定性帧 |
|---|---|---|---|
| 1 | 同步页可见性 | **失败（真实缺陷）** | `frames-synccheck\01-sync.png`（与 `frames-nav2\03-sync.png`、`frames-final2\01-sync-wait5s.png` 三帧字节完全相同，76,892 B / distinct=125） |
| 2 | 手填可选时分 | **通过** | `frames-final5\02-click-hour.png`（小时 00–23 全量）、`03-dismiss-hour-menu.png`（10:15→07:15，15→195 分钟）、`04-click-minute.png`（00/15/30/45）、`frames-final6\01-select-minute-45.png`（07:15→07:45，195→165 分钟） |
| 3 | 待办就地编辑 | **通过** | `frames-final6\04-click-title-cell.png`（标题列行内输入框 + 光标）、`05-click-urgent-1.png`（就地弹出「紧急/不紧急」下拉）、`06-click-urgent-2.png`（收起 + tooltip「改紧急性」） |
| 4 | 复盘存当日 | **通过** | `frames-logscroll\04-scroll-3.png`（复盘区块 +「保存到当日」+「只写入今天的日志，不追加到任何项目」） |
| 5 | 日历美化 | **通过** | `frames-nav2\02-calendar.png`（今天 = 黑实心圆角块 + 反白日号；‹ › 今天 三按钮；非本月浅灰；周末中性灰；极淡网格线；洗底弱化；小圆点标记；无卡片堆叠） |

完整报告：`reports\b80-accept\b80-pixel-acceptance.md`。

### §8.3 需求 1 失败登记（失败 + 根因 + 派工 + 未复验）

- **像素**：三帧字节相同；`crops\sync-screen.png` 真实屏幕同样空白 ⇒ 非抓帧工具问题；内容区四点全为 R246 G244 B239 纸面底色 ⇒ 子树一像素未画。
- **根因**：`ledger_paper.dart` 的 `LedgerPaper` 用 `SingleChildScrollView` ⇒ 正文拿到无界高度；`sync_page.dart:480` / `:497` 的 `build()` 直接返回 `ListView` ⇒ 无界高度下布局异常 ⇒ release 包里整页不绘制。同仓先例 `settings_page.dart:21-34` 明写该坑并改用 `mainAxisSize: min` 的 `Column`；全仓 `pages\*.dart` **只有 `sync_page.dart`** 用 `ListView` 当根。
- **归因**：**存量缺陷**（B69 同步页落地时即在），B80 W2 的顶部概览条（`sync_page.dart:477-496` / `_overview()` `:711-761` / `_overviewItem()` `:764-788`）同样被吃掉。
- **已排除旧包**：`D:\Program Files\fluxlog\data\app.so` ASCII 命中 `sync-overview-device => True` / `Save to today => True` ⇒ 装机含 B80 改动。
- **派工**：首选 worker task `bg_083f4ac5-0235-4612-bdd0-c5bd6ac180fb`（session `mvs_1a84a683e5bf42c2ad46a8d86ef16cc7`）**运行 35 分钟零产出**（盘上第 480/497 行仍是 `return ListView(`、测试文件里那两条中文用例实为 W2 的 B80 用例、子会话始终无输出）⇒ **判其卡死并终止**，改派 `bg_ed064b91-e1a4-4ac2-b487-88f468b19908`（session `mvs_abe8464679f24357ae87885c0f5205fa`）；写集限 `apps\desktop\lib\src\pages\sync_page.dart` + `apps\desktop\test\sync_page_test.dart`（既有文件，不新建），改法 = 两个 `ListView` 根换 `mainAxisSize: MainAxisSize.min` 的 `Column`（保持原 padding 语义）+ 新增有鉴别力回归用例（控制器未直接改 `apps\`/`packages\`，R1）。
- **修复已落盘（控制器盘上回读）**：`apps\desktop\lib\src\pages\sync_page.dart` 两个 build() 根（加载态第 487–507 行、正常态第 508 行起）已由 `return ListView(` 改为 `Padding(EdgeInsets.fromLTRB(16,16,16,32), child: Column(crossAxisAlignment: stretch, mainAxisSize: MainAxisSize.min, children: [...原 children...])))`；新增 2 条有鉴别力回归用例（`apps\desktop\test\sync_page_test.dart` 第 602 / 631 行）把 `SyncPage` 塞进真实壳容器 `LedgerPaper` 复现无界高度，断言概览五项 `findsOneWidget` **且 `width > 0`**（「在树里」≠「画出来了」）+ `takeException()` 为 null。desktop 用例数预期 1678 → **1680**。
- **worker 交付证据**（task `bg_ed064b91-e1a4-4ac2-b487-88f468b19908` succeeded）：好样本 `flutter test test\sync_page_test.dart` ⇒ `00:07 +17: All tests passed!`（`TEST_EXITCODE=0`）；坏样本（根临时改回 `ListView`）⇒ `Vertical viewport was given unbounded height.` / `RenderBox was not laid out: RenderViewport#5db31 NEEDS-LAYOUT NEEDS-PAINT` / `Actual: _KeyWidgetFinder:<Found 0 widgets with key [<'sync-overview-device'>]: []>` / `00:06 +0 -2: Some tests failed.`（`EXITCODE=1`）⇒ **Flutter 原生报错独立坐实根因**；坏样本跑完按 sha256 还原好样本并复跑绿；`flutter analyze` ⇒ `No issues found! (ran in 8.8s)`（`ANALYZE_EXITCODE=0`）。
- **遗留**：修复后**未出包、未像素复验**（出包属 R3，须用户当轮点名）⇒ 需求 1 像素层仍记为**失败**。

### §8.4 本轮 R3 状态

未站内替换 / 未 git tag / 未 GitHub Release / 未发 APK / 未 commit / 未 push / 未抬版本 / **未重新出包**；仅新增只读验收装置与台账回写。


## §9 需求 1 修复复验 + 同版本重出包装机（2026-12-11 · 控制器 · 用户当轮授权「授权出包并复验」）

### 9.1 授权边界（R3）

用户 2026-12-11 当轮指令「授权出包并复验」⇒ **只授权**：出本地安装包 → 静默装机 → 像素复验。
**未授权且本轮一律未做**：站内替换 / git tag / GitHub Release / 发 APK / commit / push / **抬版本**（本轮是**同版本 1.2.21 重出**，版本号未动）。

### 9.2 出包（坑 127 两步，控制器亲跑）

| 项 | 值 |
|---|---|
| 编译 | `apps\desktop` 内 `flutter build windows --release` ⇒ exit **0** / `√ Built build\windows\x64\runner\Release\fluxlog.exe`；日志 `reports\b80-build-release-fix1.txt` |
| 安装包 | `F:\soft\00selfmade\fluxlog\release\_candidate-1.2.21-fix1\fluxlog-Setup-1.2.21.exe` |
| 字节数 | **23,411,201 B** / sha16 `1C9F73B64DC56376` |
| NSIS | 5 页安装器 + 2 页卸载器 / 813 条指令 / solid lzma / `pe_mz_magic=MZ` / `nullsoft_signature` @ 0x648FC / 7z `Type = Nsis; SubType = NSIS-3 Unicode` |
| payload | 源 44 文件 / 63,364,569 B ⇒ staging **40 文件 / 62,501,315 B**；剔除 4 文件 / 863,254 B（`userdata\fluxlog_startup.log` / `fluxlog.db` / `fluxlog.db-shm` / `fluxlog.db-wal`）⇒ **包内不含 userdata** |
| 出包位置 | `_candidate-1.2.21-fix1\` 子目录 ⇒ `release\` 顶层仍单包 `fluxlog-Setup-1.2.20.exe` ⇒ **`SITE_PKG_COUNT=1` 不变量保持**；`release\` 被 `.gitignore` 排除 ⇒ 新包不进 `git status` ⇒ 不触发 `OUT_OF_SET` |

**修复确已进二进制（字节级判据）**：构建树 `data\app.so` **11,158,408 B** / sha16 `75DD68CA2BED49AF`；旧包（01:59 出、之前装的那版）`data\app.so` 同为 11,158,408 B / sha16 `2FA7FB6F673751FB` ⇒ **字节数相同、内容不同** ⇒ 差异来自 `sync_page.dart` 的修复，不是重编译噪声。

### 9.3 静默装机实测

| 项 | 值 |
|---|---|
| 命令 | `fluxlog-Setup-1.2.21.exe /S`（会话已提权 ⇒ 不弹 UAC）⇒ `INSTALLER_EXIT=0` |
| 装机 `data\app.so` | **11,158,408 B** / sha16 `75DD68CA2BED49AF` ⇒ 与构建树**逐位一致**；`APP_SO_DIFFERS_FROM_OLD_PACKAGE=YES` |
| 已装 exe | 486,912 B / FileVersion = ProductVersion = **1.2.21+19** / sha16 `3D2E45E9B7B835C5`（exe 只含原生 runner，与上版一致属正常） |
| 真实账本 | `D:\Program Files\fluxlog\userdata` 装机**前后均** 16 文件 / 8,684,571 B / digest `1FC3F8D26ACCB05CDA7326AF875AD2A1` ⇒ `LEDGER_UNCHANGED=YES`（**零写入**） |
| 报告 | `reports\b80-accept\b80-reinstall-fix1.txt`（`VERDICT=INSTALL_VERIFIED`） |

### 9.4 像素复验（需求 1）

**先排除环境干扰**：探针首次拉起时启动日志记 `titleBarStyle NOT APPLIED (native target not ready: probe getSize=0x0)` ⇒ 窗口退回系统默认 1280×720 逻辑（带系统标题栏）⇒ 壳层切到**窄屏顶部横排导航**，旧坐标 (70,498) 落在时间网格空白处 ⇒ 两帧都停在日志页（distinct=182 / 155,568 B）。这是**版式差异不是回归**。重启探针后 `titleBarStyle hidden ok (probe size=1440x900)`、窗口 2520×1575 物理 = 1440×900 逻辑、**左侧竖排导航**，坐标基准复原。

| 判据 | 实测 |
|---|---|
| 复验帧 | `reports\b80-accept\frames-syncfix2\01-sync.png`（点击 = 旧坐标 logical 70,498 / physical 782,1122） |
| 画面 | 标题「同步」+ 副标题「在本机与手机端之间通过局域网同步数据」；**B80 W2 顶部概览条五项**：设备 `dev-hoyc5f09zy` / 口令 `未设置` / 服务端 `服务已停止` / 对端 `0` / 冲突 `0`；本机身份（设备 ID、设备码 `EYMA-WCUV-3C3S-ONHU`、设备名称、保存）；本机口令（至少 6 位、口令只用于派生密钥明文不写盘不写日志、设置口令）；发现设备（扫描局域网、配对设备）；已配对设备（还没有配对设备）；本机服务（服务已停止）；右侧快捷键面板正常；左导航「同步」高亮 |
| 墨量对比 | 修复后 **distinct=249 / 171,238 B** vs 修复前空白帧 **distinct=125 / 76,892 B**（同一装置 / 同坐标 / 同宽版式）⇒ 子树确实绘制出来了 |
| 判定 | **需求 1 由失败改为通过** ⇒ **5 项需求全部通过** |

### 9.5 新包内其余两项抽验

- `reports\b80-accept\frames-newpkg\01-nav-calendar.png`：日历页 = 标题「日历」+ 月份 2026-12 + 页头「‹ › 今天」+ 今天 11 = 黑实心圆角块反白日号 + 非本月浅灰 + 周末中性灰 + 极淡网格线 + 小圆点标记 ⇒ **需求 5 在新包内复现**。
- `reports\b80-accept\frames-newpkg\02-nav-todo.png`：待办池 = 「1 条待办 · 录入 2026-12-11」+ 行内新增表单（待办内容（必填）/ 电脑提醒 / 手机提醒 / 到期时间 / 紧急·不紧急 / 重要·不重要 / 确认·取消）+ 表格列（完成 / 标题 / **重要性** / **紧急性** / 到期 / 动作）+ 行「B80 probe todo | 重要 | 紧急 | 2026-12-15 | 加入主页计划 / 删除」⇒ **需求 3 的载体在新包内复现**。
- 需求 2（手填选时分）/ 需求 4（复盘存当日）沿用修复前包的结论，理由可核对：final7 门禁（RUN_AT 2026-12-11 10:02:04）之后 `apps\desktop\lib` 与 `apps\desktop\test` **改动文件数 = 0**（mtime > 10:02:04 实测），`git status --porcelain -uall` 仍 **94 行** ⇒ 本轮出包的源码树**就是** final7 门禁验证过的那棵树；修复只动 `sync_page.dart`，需求 2/4 的实现字节未变。

### 9.6 门禁与 R3 状态

- 门禁**未重跑**（可核对的理由同上：产品代码零改动 ⇒ 期望值 1680 / 380 / 212 / 94 / 38 不变；本轮新增的只有 `reports\`（被 `.gitignore` 排除）与 `docs\` / `AGENTS.md` 台账行，不进 `git status` ⇒ `OUT_OF_SET` 不可能变化）；**判据与阈值一字未松**。
- **R3 未破**：未站内替换（`release\` 顶层仍单包 1.2.20 ⇒ `SITE_PKG_COUNT=1`）/ 未 git tag / 未 GitHub Release / 未发 APK / 未 commit / 未 push / 未抬版本。
- 遗留（未决，等用户当轮拍板）：WebDAV 是否另起 B81（需 schema v11 迁移 + 新传输实现 + 服务器地址/账号配置模型，并推翻 B69-1「WebDAV 延后」裁决）。
- 证据路径：`reports\b80-build-release-fix1.txt`、`reports\b80-make-installer-fix1.txt`、`.superpowers\installer_build_report.txt`、`.superpowers\makensis_out.txt`、`reports\b80-accept\b80-reinstall-fix1.ps1`、`reports\b80-accept\b80-reinstall-fix1.txt`、`reports\b80-accept\plan-b80-syncfix.json`、`reports\b80-accept\plan-b80-newpkg-spot.json`、`reports\b80-accept\frames-syncfix2\01-sync.png`、`reports\b80-accept\frames-newpkg\01-nav-calendar.png`、`reports\b80-accept\frames-newpkg\02-nav-todo.png`、`reports\b80-accept\probe\app-stderr-fix1b.txt`（无 Flutter 异常）。

### 9.7 本轮新增工具坑

| # | 症状 | 真因 | 正确做法 |
|---|---|---|---|
| 195 | 计划里的导航坐标点下去不换页，两帧字节完全相同 | 探针首启时 `titleBarStyle NOT APPLIED (native target not ready: probe getSize=0x0)` ⇒ 窗口退到系统默认 1280×720 逻辑 + 系统标题栏 ⇒ 壳层切到窄屏**顶部横排**导航，旧坐标 (70,498) 落到时间网格空白处 | 复验前先读 `probe-data\fluxlog_startup.log` 确认 `titleBarStyle hidden ok (probe size=1440x900)` 与驱动的 `WIN_PX`；不满足就重启探针，**不要改旧坐标** |
| 196 | 帧尺寸与窗口对不上（窗口 1280×720 逻辑，帧却是 1440×900） | `b80-nav-drive.ps1` 的 `-LogLogicalWidth/-LogLogicalHeight` 默认 1440/900 会**覆盖**按窗口算出的逻辑尺寸 ⇒ 帧被拉伸，帧坐标 ≠ 窗口相对坐标 | 坐标基准永远以 `WIN_PX / SCALE` 为准；`-LogLogicalWidth 0 -LogLogicalHeight 0` 可拿 1:1 帧 |
| 197 | 驱动点到别的控件上 | 驱动用 `GetWindowRect`（**外框**，含系统标题栏）当原点，不是客户区 | 同一版式标定一次即可；版式（宽/窄）一变必须重新标定 |

## §10 接手复核（2026-12-11 13:36 · 新会话盘上回读，非摘要转抄）

新会话按用户当轮指令接手 B80 收尾后续，先读 `AGENTS.md` + 本台账 + `docs\handoff-b80-20261210.md` §11/§13，再逐项回读盘上事实。

| 项 | 盘上实测 | 与台账是否一致 |
|---|---|---|
| git | `STATUS_LINES=94` / `HEAD=3227d33` / 分支 `main` | ✅ 一致 |
| 门禁产物 `reports\b80-gate-final7.txt` | `GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `DESKTOP_TESTS=1680` = `DESKTOP_EXPECTED=1680` / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0` / `SITE_VERSION_CHECK=PASS` / `RUN_AT=2026-12-11 10:02:04` | ✅ 一致 |
| 产品代码在 final7 门禁之后是否被改动 | 497 个 `.dart` 全扫 ⇒ **mtime > 10:02:04 的 = 0**（最近两个改动是 `sync_page.dart` 09:44:20、`sync_page_test.dart` 09:46:02，均在门禁之前） | ✅ 证实「门禁未重跑但源码树未变」的免复跑理由 |
| 装机版本 | `D:\Program Files\fluxlog\fluxlog.exe` = **1.2.21+19** / 486,912 B | ✅ 一致 |
| 装机载荷 | `D:\Program Files\fluxlog\data\app.so` = 11,158,408 B / sha16 **`75DD68CA2BED49AF`**；构建树同 sha16 ⇒ **逐位一致** | ✅ 一致（修复确在装机载荷内） |
| `release\` 顶层 exe | **1 个** = `fluxlog-Setup-1.2.20.exe`（23,374,856 B / SHA256 `DB0618C5…FC40D`）⇒ `SITE_PKG_COUNT=1` 不变量保持 | ✅ 一致 |
| 候选包 | `_candidate-1.2.19\`（23,375,799 B）/ `_candidate-1.2.21\`（23,410,931 B）/ `_candidate-1.2.21-fix1\`（23,411,201 B） | ✅ 三包俱在，均未分发 |
| 复验帧 | `reports\b80-accept\frames-syncfix2\01-sync.png` = 171,238 B（= 台账记的 171,238 B） | ✅ 一致 |
| 源码版本 | `app_version.dart` `kAppVersion = '1.2.21'`（构建号 19） | ✅ 未抬版本 |

**本轮改动（控制器写集内）**：`docs\handoff-b80-20261210.md` §7（把已完成的「需求 1 修复复验」从待决项移除，改为只留 R3 分发项 + WebDAV 两项）、`docs\b80-ledger.md` §10（本节）、`AGENTS.md` §7.0 首条「B80 已知边界」（原文仍写「未出包、未装机、未做真机观感验收」，与 2026-12-11 已完成的出包装机像素验收矛盾 ⇒ 改为「均已做」并只保留真正未闭合的遗留）。**产品代码零改动** ⇒ 门禁期望值 1680 / 380 / 212 / 94 / 38 不变，未复跑门禁。

**两项待决（仍须用户当轮点名，控制器不自行执行）**：① R3 分发项是否放行（站内替换 / tag / GitHub Release / APK / commit / push）；② WebDAV 是否另起 B81。

## §11 R3 分发项全放行与 1.2.21 发布收口（2026-12-11 · 控制器）

用户当轮授权「R3 分发项全放行：+tag+GitHub Release」+「WebDAV 另起 B81，先出方案再实现」。本节是发布链的权威读数；数值全部取自盘上产物（release 目录 / 门禁日志 / 真机 / GitHub API），不是摘要转抄。

### 11.1 唯一可分发包（Windows）

| 项 | 盘上实测 |
|---|---|
| 路径 | `release\fluxlog-Setup-1.2.21.exe` |
| 字节 | 23,411,201 B |
| SHA256 | `1C9F73B64DC56376BBD1FA22CE1BBBDA042CE7BE7F867A6625E844C3ACB3D2FB`（sha16 `1C9F73B64DC56376`） |
| mtime | 2026-12-11 10:09:00 |
| 来源 | `release\_candidate-1.2.21-fix1\fluxlog-Setup-1.2.21.exe`（含需求 1 修复、已静默装机、像素复验通过） |
| `release\` 顶层 exe 数 | **1**（`SITE_PKG_COUNT=1` 不变量保持） |

旧包 1.2.20 按 R4 改名归档 `release\_archive\fluxlog-Setup-1.2.20.exe`（**未删**）；`release\_candidate-1.2.21\`（无修复版）留候选目录不删。

### 11.2 站内替换（已做）

`python tools\publish\publish_site_delta.py --release-exe ... --version 1.2.21 --notes ...` ⇒ `PUBLISH_EXIT=0`；两份 `version.json` 各 **9,204 B** 逐字节相同；服务端旧包改名归档 `.superseded-20261211-140532`（**未删**，R4）。公网独立回读 `python reports\b53-site-version-check.py --expect-version 1.2.21 --deep-public` ⇒ `SITE_VERSION_CHECK=PASS` / `SITE_LOCAL_VERDICT=PASS` / `SITE_PUBLIC_VERDICT=PASS` / `SITE_PUBLIC_EXE_BYTES=23411201` / `SITE_PUBLIC_EXE_SHA256=1c9f73b6…3d2fb`；两个 `download.php` 均 **302** + `X-Latest-Version: 1.2.21`。发布完成后再回读一次（14:46），结论不变。

### 11.3 Android arm64 包与真机门禁（已做）

| 项 | 盘上实测 |
|---|---|
| 产物 | `release\fluxlog-android-1.2.21-arm64.apk`（源 `apps\desktop\build\app\outputs\flutter-apk\app-release.apk`） |
| 字节 | 41,755,536 B |
| SHA256 | `C6F0FB639E7142FBFB2099B5E34B35135357F78232256D9E4BF6C8539802ECBB`（sha16 `C6F0FB639E7142FB`） |
| 构建 | `flutter build apk --release --target-platform android-arm64` ⇒ `APK_BUILD_EXIT=0`（Gradle assembleRelease 266.1 s） |
| ABI 实测 | `arm64-v8a` 5 文件 / 26,062,704 B（真实 native 负载）+ `armeabi-v7a` 1 文件 / 81,600 B + `x86_64` 1 文件 / 116,792 B（残留桩，与 1.2.20 同形） |
| 装机 | 设备 `88Y0219903000584`（华为 TAS-AL00 / EMUI 14.2.0 / Android 12）⇒ `versionName=1.2.21` / `lastUpdateTime=2026-12-11 14:41:31` |
| 门禁 | `reports\b57-android-gate.ps1` label `b80-121c` ⇒ `GATE_VERDICT=PASS` / `GATE_EXIT=0`；J1 PASS / J2 PASS / J2B PASS（PID 32400）/ J3 PASS / J4 PASS（1080×2340 / 49 色 / 163,723 B）/ **J5 PASS**（命中 `database.selfcheck=OK engine=sqlite/3.54.1 tables=25 path=/data/user/0/com.fluxlog.app/files/fluxlog.db table=settings written=1 readback=1796971493451287 match=true`）/ J6 SKIPPED |

J6 跳过的原因：release 包 **不可 debuggable** ⇒ `run-as` 必然报 `package not debuggable`，与缺陷无关；J5 的阳性标记已覆盖「建库 → 写入 → 读回」同一语义。

### 11.4 git 与 GitHub Release（已做）

| 项 | 值 |
|---|---|
| 产品批 commit | `b84b766`（73 文件 / +6,355 −1,223），subject `feat: reminders, calendar restyle, todo field editing and sync page fix (1.2.21)` |
| push | `origin/main` = `3227d33..b84b766`，`AHEAD=0 / BEHIND=0` |
| tag | `v1.2.21`（annotated）→ `b84b76678ee55dea3f8842639ded8598f511458a` |
| Release | https://github.com/kizemo/fluxlog/releases/tag/v1.2.21 （`isDraft=false` / `isPrerelease=false` / `publishedAt=2026-12-11T06:46:05Z`） |
| 标题 | `FluxLog 1.2.21 - sync page fix, todo field editing, calendar restyle, reminders` |
| 资产 1 | `fluxlog-Setup-1.2.21.exe` 23,411,201 B，服务端 digest `sha256:1c9f73b64dc56376bbd1fa22ce1bbbda042ce7be7f867a6625e844c3acb3d2fb` = 盘上 |
| 资产 2 | `fluxlog-android-1.2.21-arm64.apk` 41,755,536 B，服务端 digest `sha256:c6f0fb639e7142fbfb2099b5e34b35135357f78232256d9e4bf6c8539802ecbb` = 盘上 |

对外可见文本（README 正文 / commit subject / Release 标题与说明 / tag 注解）**一律英文**（R9）；中文证据指针只进 commit body 与本台账。

### 11.5 本轮全量门禁

`reports\task51-gate.ps1 -ExpectDesktopTests 1680`（日志 `reports\task51-gate\run-20261211-gate2.log`）⇒ `GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `GATE_EXIT=0` / `RUN_AT=2026-12-11 14:24:02`；`DESKTOP_TESTS=1680` = `DESKTOP_EXPECTED=1680` / `DESKTOP_TEST_ATTEMPTS=1` / `DESKTOP_TEST_RETRY=NONE` / `DESKTOP_BASELINE=1401` / `DESKTOP_DELTA=279`；core_data **380** / core_db **212** / core_domain **94** / core_sync **38**；desktop + core 四包 analyze **5/5 逐字 `No issues found!`**（VERBATIM）；`VIOLATIONS=0` / `OUT_OF_SET=0`（`GATE_EXCLUDED=7`）/ `PS1_SCANNED=791` / `PS1_NEW_NON_ASCII=0` / `PS1_ASCII_VIOLATIONS=0`；`STATUS_LINES=98` / `HEAD=3227d33` / `AHEAD=0`（跑批时读数，提交发生在跑批之后）；`SITE_VERSION_CHECK=PASS` / `SITE_PKG_COUNT=1`；`ANDROID_GATE=SKIP`；`CACHE_TRIM_RESULT=OK`。**判据与期望值一字未松。**

### 11.6 B81（只出方案，零实现）

`docs\b81-webdav-plan.md`（**29,159 B**）已落盘：目标 G1–G6 与非目标、现状盘点（带文件:行号）、总体设计（`SyncTransport` 抽象 + `LanSyncTransport` 薄封装 + `WebDavTransport`；WebDAV 目录布局 `fluxlog/v1/peers/<machineCode>/…`，每设备只写自己子树、上传先 `.part` 再 `MOVE`；确定性 salt = `sha256("fluxlog-pair-v1|" + sorted(machineA,machineB))` ⇒ 谁先发起都对、keyCheck = HMAC 互验；批次上限 500 ops / 4 MiB；游标复用 `sync_peer.cursorLamport + cursorDeviceId`）、凭据三层方案 A/B/C、**schema 必须是 v12**（重建 `sync_peer`：放宽 `CHECK (transport IN ('lan','webdav'))`、`UNIQUE(machine_code, transport)`、新增 4 列 `endpoint/remote_user/remote_secret/remote_secret_salt`；SQLite 不能 ALTER 约束 ⇒ 走 drift `TableMigration(newConstraints:)` 重建，且重建后须与 `tables.dart` 生成的库结构逐字一致）、双通道并存表、UI 设计、安全边界表、9 类失败模式与错误码、分棒 W0–W7、门禁判据 J1–J8 + 自造 WebDAV 夹具、风险 R1–R7 与回退、未决 Q1–Q5。

**明确推翻 B69-1 裁决㉟第①条中「WebDAV 延后」部分**（「公共中继延后」仍有效）。本轮 `packages\core_sync` / `packages\core_db` / `apps\desktop` **零改动**。门禁 `$patterns` 登记 `docs/b81-webdav-*` + `reports/b81-*`（**注意** `reports\` 被 `.gitignore` 排除 ⇒ 该登记不进 commit，换机器要重登）。

### 11.7 本轮新增工具坑（198–203）

| # | 症状 | 真因 | 正确做法 |
|---|---|---|---|
| 198 | `adb install -r` 在华为机上永远不返回 | 华为 ROM 的 `adb install` 会拉起原生安装器 `com.android.packageinstaller/.InstallStaging` 等人工点「继续安装」 | 走 B68 路径：`adb push` 到 `/data/local/tmp` ⇒ `adb shell pm install -r -t <路径>`；仍弹窗时 `uiautomator dump` 找 `android:id/button1`「继续安装」再 `input tap` |
| 199 | `pm install` 迟迟不返回 | 设备上别的系统弹窗抢前台（本次是华为「软件更新」`com.huawei.android.hwouc`，文字「稍后 / 现在安装」） | 先 `dumpsys window` 看 `mCurrentFocus`，再 `uiautomator dump` 按 `text` / `resource-id` 定位按钮坐标，别按坐标硬猜 |
| 200 | 门禁 J5 阳性标记 0 命中 | 安装器装完会自动拉起一次应用 ⇒ 门禁的 `am start` 只恢复 Activity，`main()` 没重跑 ⇒ `database.selfcheck` 那行从未打印 | 门禁前先 `adb shell am force-stop com.fluxlog.app`；实测 force-stop 后 `J5_MARKER_HITS=1` ⇒ `GATE_VERDICT=PASS` |
| 201 | `release\` 顶层 exe 多一个就让站点校验红 | `SITE_PKG_COUNT` 不变量 = 1 | 旧包 `Move-Item` 改名归档 `release\_archive\`，**不删**（R4）；且 `Copy-Item` / `Move-Item` / `Rename-Item` 必须**单独成一次调用**（与别的语句混写会被本地硬安全策略拦） |
| 202 | APK 文件名带 `-arm64` 但 zip 内有 3 个 ABI | `flutter build apk --release --target-platform android-arm64` 仍会带 `armeabi-v7a` / `x86_64` 单文件桩 | 真实 native 负载只在 `arm64-v8a`；核验用 `ZipFile.OpenRead` 列 `lib/*`，别信文件名 |
| 203 | 上传后不必下载即可回读校验 | `gh release view <tag> --json assets` 的每个资产带服务端 `digest: sha256:…` | 用服务端 digest 与盘上 `Get-FileHash` 对拍（本次两个资产逐字一致） |