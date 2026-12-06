# B63 · 移动端功能对齐 — 差距盘点与分期计划（v1 草案）

- 落盘：2026-12-06 ~15:10 GMT+0800 · 控制器会话 `mvs_3b70feef7fb44c41aeb29d6f6cc3b28e`
- 状态：**草案，待用户裁决**（D1/D2 见 §6）。未派任何实现 worker。
- 触发：用户自行把 B62 P3 的 arm64 取证包装上真机，确认基本功能可用（能添加日志/待办），
  随即指出移动端与桌面端差异过大，指令「请继续进行完善」。

## 1. 用户指令（verbatim，2026-12-06 ~15:00，ts 1796540398415）

> 已经自行安装手机端日志，可以添加待办。但app和PC端差异过大，比如日志主页面，没有图形化的记录和回填界面。这个是最核心部分。也缺少待办、学习、循环任务、复盘等等模块或页面。请继续进行完善

解读：核心＝日志主页面的**图形化记录/回填**（用户明示「最核心」）；
另点名补齐**待办、学习、循环任务、复盘**四类模块/页面。

## 2. 现状盘点（盘上证据，本轮实读）

### 2.1 移动端（`apps\desktop\lib\src\mobile\`，共 9 文件）

| 文件 | 职责 |
|---|---|
| `mobile_shell.dart`（src 顶层） | Android 冷启动落点；三纪律：不 import 桌面插件 / 数据全真 / 不写死高度 |
| `mobile_home.dart` | 壳＋底栏＋共用行组件；:125-131 `IndexedStack` 固定 **3 tab**（today/records/capture），底栏 :239-253 |
| `mobile_today_tab.dart` | 今日概览：统计 chips＋最近 3 条**只读**＋习惯打卡行（可勾选）＋习惯管理弹层入口 |
| `mobile_records_tab.dart` | 记录：近 30 天列表＋搜索＋4 状态筛选＋区间弹层＋详情/新增弹层 |
| `mobile_capture_tab.dart` | 快速记一条（用户真机确认「可以添加待办」即此通道） |
| `mobile_entry_detail_sheet.dart` | 条目详情/新增弹层 |
| `mobile_habit_sheet.dart` | 习惯管理弹层（B61 T1，`listActive()` 口径） |
| `mobile_records_range_sheet.dart` | 自定义起止区间面板（B61 T2） |
| `mobile_data.dart` / `mobile_strings.dart` | provider 接线（→ `core_data` 仓储，与桌面同库同口径）/ 文案 |

结论：移动端**全部是文本列表形态**，无任何图形化时间轴；无独立模块页。

### 2.2 桌面端（`apps\desktop\lib\src\`）

- **15 个 pages**：today / todo_pool / learning / habits / habit_manager /
  goals / goals_week / goals_month / goals_year / goals_blueprint /
  projects / mood / calendar / settings / about。
- **日志主页面 `pages\today_page.dart`**（本轮实读 :1-180）自上而下：
  日期条（壳吸顶）→ QuoteBanner → **DayGrid 方格时间轴（:148）** → 习惯标记（:149）
  → **UnscheduledStrip 未排期带（:151）** → 手写一条 `_AddPlanItemBar`（:160）
  → 添加习惯/添加待办入口（:166-180，复用专页同一份弹窗）→ 复盘/心态段
  （imports `review_section` / `mood_section`）。
- **图形化记录/回填的承载**＝`widgets\timeline\{day_grid, slot_state, slot_*, timeline_store, unscheduled_strip, todo_rail_panel}`。
  方格时间轴本身就是排期与待办的主入口（today_page.dart:44-45 注释）。
- **循环任务**＝`widgets\recurring_rail_panel.dart` + `recurring_task_dialog.dart` + `providers_recurring.dart`。
- **复盘**＝`widgets\review_section.dart`（晚复盘）+ `standup_section.dart`（晨站会）+ `goal_month_review.dart`。
- **学习**＝`pages\learning_page.dart` + `widgets\learning\*`（13 文件）+ `data\learning_store.dart`。
- **域规则**：未来日只可预排，打卡/回填/复盘/心态一律不开放（today_page.dart:123-124，spec §H-1）；
  习惯回填窗口＝B44 口径（`kHabitBackfillSpanMinutes`）。

## 3. 差距清单

| # | 模块 | 桌面承载 | 移动端现状 | 级别 |
|---|---|---|---|---|
| G1 | **图形化记录/回填（日志主页面）** | DayGrid 方格时间轴＋未排期带＋手写一条 | 无（只有统计＋只读列表） | **核心，用户明示** |
| G2 | 待办池 | todo_pool_page＋quick_todo_dialog＋todo_rail_panel | capture 可建条目，无池管理/排期页 | 用户点名 |
| G3 | 循环任务 | recurring_rail_panel＋recurring_task_dialog＋providers_recurring | 无 | 用户点名 |
| G4 | 复盘 | review_section（晚复盘）＋standup_section（晨站会） | 无 | 用户点名 |
| G5 | 学习 | learning_page＋learning/* 13 件＋learning_store | 无 | 用户点名 |
| G6 | 目标（5 页）/项目/心情/日历/设置/关于 | goals_* / projects / mood / calendar / settings / about | 无（习惯打卡＋管理弹层已部分覆盖 habits） | **未点名，另行裁决** |

有利条件：两端共用 `core_data`/`core_db`/`core_domain` 与同一数据库，
移动端 provider 接线已存在（`mobile_data.dart`）；补页面**不需要动数据架构**。

## 4. 分期建议（串行，每批 1 个 worker，R8 契约）

- **P0 前置＝B62 收口**：P3 口径裁决＋P4 台账收口＋commit/push（须当轮授权）。
  理由：B62 有 11 条未提交脏路径，其中 `mobile_records_tab.dart` 等与 B63 写集同区叠加。
- **P1＝W1 核心图形化日志主页面（G1）**：移动端日时间轴（点按格位记录/回填过去格位）
  ＋未排期带＋快速写入面；域规则与桌面同口径（§H-1、B44 窗口）；
  底栏导航重构提案（3 tab 装不下后续模块，建议 今日/记录/快速记/待办/更多，W1 定稿）。
  交互为移动原生（点按/长按），不复刻鼠标拖拽。
- **P2＝W2 待办池＋循环任务（G2+G3）**：待办池页（捞取/排期/状态管理）＋循环任务页
  （规则编辑/生成预览），复用 `providers_recurring` 与桌面弹窗字段集（不另造第二套表单）。
- **P3＝W3 复盘（G4）**：晨定计划/晚复盘段进移动今日页或独立页（W3 brief 定），
  复用 review/standup 的域口径。
- **P4＝W4 学习（G5）**：学习页＋记录/统计，复用 `learning_store`。
- **P5＝收口**：handoff-b63、AGENTS.md §7、活体 progress 追加、commit/push（须授权）、
  全量 arm64 取证包交用户真机确认。
- G6 是否纳入、何时纳入：待 D2 裁决，默认**不纳入本批**。

**每批共同出口判据**（控制器核，复选框只控制器打）：
1. 四包 analyze 逐字 `No issues found!`（镜像进程内设置）。
2. 桌面全量测试全绿，基线随批显式抬（`-ExpectDesktopTests`）；core 三包测试全绿。
3. 新增 widget 测试覆盖新功能，判据有鉴别力（好/坏样本）。
4. b57 模拟器门禁 `GATE_VERDICT=PASS`（arm64 分包，plain install 正确选 arm64-v8a）。
5. arm64 取证包产出交用户手动装机确认（**不进 release\、不上传、不抬版本**；R3）。
6. 跑门禁前 test_cache 改名挪走（不删）；只认 summary 判据不认退出码（坑 95）。

## 5. 技术边界与风险

- **复用优先**：`timeline_store`/`slot_state` 等的平台纯净性（是否 import 桌面插件）
  由 W1 brief 阶段核验；纯净则复用逻辑层，渲染/交互层移动原生重写。
- **域规则不变**：回填窗口（B44）、未来日限制（§H-1）、状态字符串（`PlanStatus.code`）
  与桌面同一口径；不新增第二套状态映射。
- **l10n 同源**（zh/en 走 `AppLocalizations`/`mobile_strings`），不硬编码文案。
- **移动壳三纪律不变**（B57/B58 遗产）：不 import 桌面插件、数据全真、不写死高度
  （200% 字号不 overflow）。
- **导航重构**是本批最大的形态变化：W1 出提案＋真机帧，用户装机后确认观感。
- **验证装置**：b57 门禁原样复用；b60/b61 装置冻结不改；如需新设备验收判据，
  新建 `reports\b63-android\` 装置（新文件，不改旧装置）。
- **真机 adb 不可见**（手机未暴露 ADB 接口，PnP 实证）⇒ 设备证据口径＝
  模拟器装置证据＋用户手动装机确认（与 B62 P3 合并口径一致）；不外推性能结论。
- **提交前核对** reports\ 证据是否被 gitignore（疑是，未实测确认）。
- 本模型不能读图：像素判据用 System.Drawing 统计，观感裁决交用户。

## 6. 用户裁决（已回，2026-12-06 ~15:13，ts 1796541224885）

- **D1＝选项 (a)**：B62 按「模拟器装置证据＋用户真机手动确认」合并口径闭合 P3；
  P4 台账收口；11 处改动＋新文档单次 commit＋push **当轮授权已给**。
  收口完成后 B63 从干净基线开工。
- **D2＝选项 (a)**：四批串行 **核心(G1)→待办+循环(G2+G3)→复盘(G4)→学习(G5)**，
  每批出 arm64 取证包交用户真机确认后再下一批；**G6 不纳入本批，另行裁决**。
- P0（B62 收口）＝本轮立即执行；P1＝W1 brief 随后派发（R8 契约）。

## 7. 执行日志

- 2026-12-06 ~15:10 v1 草案落盘（控制器）。盘点证据＝本轮实读
  `mobile_shell.dart` / `mobile_home.dart` / `mobile_today_tab.dart` /
  `mobile_records_tab.dart` / `today_page.dart`:1-180 ＋ 首批文件清单盘点。
  待 D1/D2。
- 2026-12-06 ~15:12 独立回读复核：9,099 B / SHA16 `DBE70A92DA377837` / LF120 CR0；
  glob 核 `src\mobile\` 恰 9 文件（mobile_data / mobile_habit_sheet 等盘上名），
  `mobile_shell.dart` 确在 src 顶层（Test-Path=True）；HEAD=`53256e9`；
  git 脏路径 12 条（11 B62 ＋ 本草案），无并行会话改动。
- 2026-12-06 ~15:13 问卷 D1/D2 均回选项 (a)（见 §6）。开始执行 P0＝B62 收口。