# B20 计划：目标页去序号 / 去铅笔 + 文本点击进编辑 / 学习管理页规划细化（B19-0b）

> 批次编号：**B20**（B19 续「学习管理页规划细化」+ 目标页族四项 UI 改动）。用户当轮指令见 §1。
> 控制器：本会话（root）。**控制器零改** `apps\**` / `packages\**`（AGENTS.md R1）；实现全部经 worker 子会话落盘。
> 计划建立时间 2026-11-27 晚。
> **数字纪律**：本文行号/计数为**计划期回读值**，落地每一棒当场回读盘上产物再引用（AGENTS.md R5 / 证据纪律）。

---

## 1. 用户当轮指令（逐条，含裁决）

| # | 用户原话 | 裁决 | 落点 |
|---|---|---|---|
| ① | 「起止日期下面的横线没了」 | **确认项（不是新需求）**：对台账 §11.31 挂账 1 第 1 问「蓝图页起止日期下方横线是否消失」的回答 = **已消失**，由用户肉眼确认 | 台账 §11.32 记「用户肉眼验收 PASS（①横线已消失、②字号已小于目标标题）」 |
| ② | 「日期字号明显小于目标标题」 | **确认项**：对挂账 1 第 2 问的回答 = **已小于目标标题**，肉眼确认通过 | 同上 |
| ③ | 「目标页中，去除序号」 | **只删「序号」列**（月页 + 年页，l10n 文案 `goalMonthColumnIndex` = 序号/No.）。**周表那列叫「优先顺序」**（`goalsColumnOrder`，值来自数据层 `item.order`，语义不同）⇒ **不在本批范围**，保留 | `goals_month_page.dart`、`goals_year_page.dart` |
| ④ | 「月目标中，待确认草稿模块、滚动候选模块，是否来自年目标的拆分？如果是这样，就是正确的，在周目标中也同样插入这个模块。」 | **条件不成立 ⇒ 不在周页插入**。实测：①「滚动候选」在盘上**已不存在**（B16 项 5 整块撤除，4 条守卫测试断言其不存在）；②「待确认草稿」是月页**恒空死队列**（页内无任何入口写入）；③两者**都不来自年目标拆分** —— `rollWeeklyDrafts`（`goal_store.dart:998-1055`）只读「上周未完成周目标」+「本月目标该周无执行实体」；年→月的真实链路是右栏上游面板的**即时落库**（`goals_month_page.dart:371-405` `_addFromYearly` → `saveWeeklyDrafts(kind: monthly)`），**不经这两个模块** | **追加 W3 波次**（用户当轮追加裁决：「月页那个恒空的『待确认草稿』块，接上真数据」）；周页**仍不插入**任何模块（④ 条件不成立那部分不变），见 §2 裁决 3 与 §10 |
| ⑤ | 「月目标、年目标、蓝图页中，去除铅笔图标，已经填入的内容，直接点击就可以进入编辑状态。」 | ① **月页 / 年页 / 蓝图页行尾铅笔下线**；② 年页**新增**「点目标文本进就地编辑」（月页/蓝图页已有，周页已有但**不在点名范围 ⇒ 保留**）；③ 周页铅笔**保留**（用户点名单只有月/年/蓝图；周页是共享组件的默认态，改成按页开关） | `goal_form_dialog.dart`（`GoalRowActions` 加按页开关）+ 月/年页 + `goal_blueprint_matrix.dart` |
| ⑥ | 「刚才的会话，没有按要求做出学习管理页面的规划，请细化这个页面和模块的内容。」 | **只细化规划，不实现**。`docs\b19-plan.md` 已追加 **§14「学习管理页面与模块内容规格」**（逐模块内容/数据/交互/状态/判据 + 线框 + 键 + A1–A12 可判定验收 + 回写点清单） | `docs\b19-plan.md` §14（控制器写，已落盘） |

**口径说明**：①与②是**对台账挂账项的肉眼回答**，不是新需求；本批不改蓝图页起止日期的横线与字号（那两项已在 B19 收口）。

---

## 2. 裁决（不再重开）

1. **「序号」只指月页/年页那两列**（表头文案 = `goalMonthColumnIndex`）。周表「优先顺序」列**保留** —— 列名不同、语义不同（数据层 `item.order`，`goal_store.dart:254`/`:923` 注释明写它是「按 quadrant 再按 priority_abc 排出来的显示序号」），删它会连带打掉 `task65_goals_week_test.dart:238` 与 `b18_week_row_center_test.dart:91-105` 的几何断言，且属**超出用户点名范围**。
2. **删序号列 = 删一列，不重排列宽**：表头宽度合计减少 32（月）/ 28（年），其余列宽**保持原值**，不重排；**禁止**出现横向溢出（断言 `tester.takeException()` 为空）。
3. **④「条件不成立」的部分不变 ⇒ 本批不在周页插入任何模块**（滚动候选已撤、待确认草稿不来自年目标拆分）。**但用户当轮已追加裁决**：月页那个恒空的「待确认草稿」块**接上真数据** ⇒ 本批新增 **W3 波次**（新增上层派生器，让未拆年目标真正进待确认队列，见 §10 派工书 · W3）。**周页仍不插入**；**「滚动候选」概念不恢复**。
4. **铅笔下线按页开关，不改共享组件默认行为**：`GoalRowActions` 新增开关（月/年关、周默认开），避免周页被顺带改掉（用户点名范围只有月/年/蓝图）。
5. **年页就地编辑照月页三段式范式**（`goals_month_page.dart:697-729` + `:423-462`）：非编辑态 `GestureDetector` 包标题 `Text`、编辑态 `TextField`、Esc 取消、空值/未变不落库、**只写 title**。**不改数据层语义**。
6. **l10n key 一律不删**（`goalMonthColumnIndex`、`goalBlueprintEditGoal`）：只删渲染引用；l10n 四件套（`l10n_keys.dart` / `parts/goals.dart` / `app_localizations.dart` / `l10n_harness.dart`）**本批零改动**。
7. **不动 `packages\**`、不动数据层派生函数、不动 `goal_week_table.dart`**；本批是纯 UI 呈现层改动。
8. **蓝图页文本点编辑必须保留**：`goal-blueprint-goal-text-<id>`（`:794`）→ `_startInline` → `goal-blueprint-inline-<id>`（`:877`）这条链**只删铅笔旁路，不动主链**。

---

## 3. 关键代码锚点（探针实测，落地须当场回读）

| 锚点 | 位置 | 事实 |
|---|---|---|
| 月页序号 | `goals_month_page.dart:626`（表头 `SizedBox(width:32)`）、`:670`（行内 `SizedBox(width:32, Text('${index+1}'))`）、`:612-617`（`indexById` 生成）、`:641`（传参） | 删列后 `indexById` 全文件无引用，可一并删 |
| 年页序号 | `goals_year_page.dart:356-359`（表头宽 28）、`:387`（`Text('$index')`）、`:326-331`（`order[goal.id]=i+1` 生成）、`:341-345`（rowBuilder） | 同上 |
| 周表顺序列 | `goal_week_table.dart:118`（表头）、`:245-248`（`Text('${item.order}')`，key `goal-week-order-<id>`）、`:82`（`orderWidth=44`） | **不动** |
| 共享行操作组 | `widgets/goals/goal_form_dialog.dart:703-807`；铅笔 `:769-777`（key 传入 `editKey`，icon `Icons.edit_outlined`，iconSize 16，约束 28×28）；删除 `:781`；`width=56` `:718`；`doneWidth=24` `:721` | 月 `:676` / 年 `:411` / 周 `:293` 三处调用 |
| 表头宽度耦合 | 月 `goals_month_page.dart:633`（`GoalRowActions.width + GoalRowActions.doneWidth`）、年 `goals_year_page.dart:372`、周 `goal_week_table.dart:95-99` | 铅笔下线 ⇒ 这三处宽度表达式必须跟着改；周保持 56 |
| 蓝图动作组 | `goal_blueprint_matrix.dart:1028-1068`：铅笔 `:1033-1041`（key `goal-blueprint-edit-<id>`）、拆分 `:1042-1048`、删除 `:1049-1065`；`_compactButton` `:1071-1094` | 删铅笔块、保留拆分/删除；宽度随之调整 |
| 蓝图文本编辑 | `goal_blueprint_matrix.dart:794`（`goal-blueprint-goal-text-<id>`）→ `_startInline` `:324-330` → `_inlineEditor` `:871-909`（`goal-blueprint-inline-<id>` `:877`） | **主链保留** |
| 月页就地编辑 | `goals_month_page.dart:697-729`；`_startTitleEdit` `:423`、`_cancelTitleEdit` `:432`、`_submitTitleEdit` `:440-462` | 年页照此实现 |
| 年页现状 | `goals_year_page.dart:390-394` 标题是裸 `Text(key:'goal-year-row-<id>')`，**无** GestureDetector；文件内无 `_editingId` / `_titleEditing` | 年页是本批唯一需新增交互的页面 |

**必改既有测试断言**（删列/删铅笔后必然红）：

| 文件 | 行 | 断言内容 |
|---|---|---|
| `apps/desktop/test/b18_month_page_test.dart` | `:277` | 断言 `zh.goalMonthColumnIndex` 存在 |
| `apps/desktop/test/b18_year_page_test.dart` | `:174` / `:195` | 表头存在 + `_cellCount` 计列数 |
| `apps/desktop/test/task66_goals_month_page_test.dart` | `:9` | 注释/断言声明月页有「序号」列 |
| `apps/desktop/test/task66_goals_year_page_test.dart` | `:5` | 注释/断言声明年页有「序号」列 |
| `apps/desktop/test/task66_goals_blueprint_page_test.dart` | `:411-425` / `:498` | `find.byIcon(Icons.edit_outlined)` findsWidgets；「不给铅笔与拆分」 |
| `apps/desktop/test/b14_inline_edit_test.dart` | `:47-48`、`:108`、`:120`、`:126`、`:218`、`:238`、`:265` | `_pencil` finder 及相关断言 |
| `apps/desktop/test/task73_b8_w1_blueprint_edit_test.dart` | `:311`、`:588`、`:643`、`:662`、`:671` | 铅笔 / 28×28 尺寸统一口径 |
| `apps/desktop/test/b18_blueprint_test.dart` | `:201` | iconSize 16 与铅笔一致 |

**不得改动**（本批范围外）：`task65_goals_week_test.dart`、`b18_week_row_center_test.dart`、`task65_data_goals_test.dart`（测的是数据层 `item.order`）。

**已知的过时注释**（不要据注释推断现状）：`goals_week_page.dart:526`、`goals_month_page.dart:829-830`、`goals_year_page.dart:458-459` 声称「本仓库禁用 Material 图标（`Icons.` 全仓零命中）」—— 实测 `Icons.` 多处命中，**注释已过时**；`goals_blueprint_page.dart:50` 称有「待确认待办」段，正文实测无此段（`:16` 的注释才对）。

---

## 4. 写集表（独占路径，R1）

| 波 | 主题 | 可写文件（**且仅**这些） | 前置 |
|---|---|---|---|
| **W1** | 目标页族：月/年去序号列 + 月/年去铅笔 + 年页新增文本点编辑 | `apps/desktop/lib/src/pages/goals_month_page.dart`、`apps/desktop/lib/src/pages/goals_year_page.dart`、`apps/desktop/lib/src/widgets/goals/goal_form_dialog.dart`（**仅** `GoalRowActions` 一段）、`apps/desktop/test/b18_month_page_test.dart`、`apps/desktop/test/b18_year_page_test.dart`、`apps/desktop/test/task66_goals_month_page_test.dart`、`apps/desktop/test/task66_goals_year_page_test.dart` | — |
| **W2** | 蓝图页去铅笔（保留拆分/删除与文本点编辑） | `apps/desktop/lib/src/widgets/goal_blueprint_matrix.dart`（**仅** `_actions` 铅笔块与该组宽度）、`apps/desktop/test/task66_goals_blueprint_page_test.dart`、`apps/desktop/test/b14_inline_edit_test.dart`、`apps/desktop/test/task73_b8_w1_blueprint_edit_test.dart`、`apps/desktop/test/b18_blueprint_test.dart` | — |
| **W3** | 月/年页删铅笔后的**等价编辑入口**补齐（行编辑入口搬到「方法和措施」格 + 年页周期格可点）+ W1 遗留 5 条写集外红断言迁移 + 月页「待确认草稿」**接上真数据**（新增纯计算派生器） | `apps/desktop/lib/src/pages/goals_month_page.dart`、`apps/desktop/lib/src/pages/goals_year_page.dart`、`apps/desktop/lib/src/data/goal_store.dart`（**仅**新增纯计算函数）、`apps/desktop/lib/src/l10n/l10n_keys.dart`、`apps/desktop/lib/src/l10n/parts/goals.dart`、`apps/desktop/test/l10n_harness.dart`（+ `apps/desktop/lib/src/l10n/app_localizations.dart` 若为手写源则一并改；路径按门禁白名单 `reports/task51-gate.ps1:196/:207/:260/:328` 实测校正）、`apps/desktop/test/b17_month_page_test.dart`、`b17_year_page_test.dart`、`task74_goal_pages_edit_test.dart`、`b18_month_page_test.dart`、`b18_year_page_test.dart`、`task66_goals_month_page_test.dart` | W2 完成（写集修订见 `reports\b20-writeset-amendment-w3.md`） |
| **控制器** | 台账 / 计划 / 门禁 / 出包 | `docs\b20-plan.md`、`docs\b19-plan.md`、`docs\handoff-ledger-b9-w4.md`、`AGENTS.md`、`reports\task51-gate.ps1`（**仅** 白名单补录，不动阈值） | W1+W2 |

- **W1 / W2 / W3 写集不重叠**，但同在 `apps\desktop`，`flutter test` 会争 `build\native_assets\windows\sqlite3.dll` ⇒ **串行执行**（W1 → W2 → W3），不得并发。W3 写集是 W1/W2 之外的**新增修订**，修订留档 = `reports\b20-writeset-amendment-w3.md`。
- **控制器零改** `apps\**` / `packages\**`（R1）；worker 只改自己那一行；发现必须写写集外文件 ⇒ **立刻停下报控制器**，由控制器在 `reports\b20-writeset-amendment-w<N>.md` 追加留档后再继续。
- **不新建测试文件**：新守卫用例**加进既有白名单测试文件**（见 §3 表），避免门禁白名单缺口；`reports\task51-gate.ps1` 仅在门禁报 `OUT_OF_SET` 时**补录**模式（不碰阈值）。

---

## 5. 派工书 · W1（唯一实现契约）

**目标**：① 月页与年页的「序号」列整列下线；② 月页与年页行尾铅笔下线（周页保留）；③ 年页新增「点目标文本进就地编辑」。

**必须改的代码点（行号为计划期值，落地当场回读）**

1. **月页去序号**（`goals_month_page.dart`）：删 `:626` 表头 `SizedBox(width:32, ...)`、删 `:670` 行内 `SizedBox(width:32, ...)`、删 `:612-617` 的 `indexById` 生成与其在 `:641` 的传参；**表头宽度合计随之减 32**，其余列宽不动。
2. **年页去序号**（`goals_year_page.dart`）：删 `:356-359` 表头、`:387` 行内 `Text('$index')`、`:326-331` 的 `order` 生成、`:341-345` 的传参；**表头宽度合计随之减 28**，其余列宽不动。
3. **共享行操作组按页开关**（`widgets/goals/goal_form_dialog.dart` 的 `GoalRowActions`，`703-807`）：
   - 加一个开关参数（建议 `showEditButton`，**默认 true** ⇒ 周页行为零变化）；
   - 宽度常量改为可求值：新增 `GoalRowActions.widthFor({required bool showEditButton})`（开 = 56，关 = 28），**保留** `width`/`doneWidth` 常量本体语义，`width` 可保持 = 56；
   - **不得**改动 `GoalRowActions` 之外的任何逻辑（该文件同时是目标表单弹窗本体）。
4. **月页/年页关铅笔**：月 `:676`、年 `:411` 传 `showEditButton: false`；**表头宽度表达式同步**：月 `:633`、年 `:372` 改用 `widthFor(showEditButton: false)`（= 28）；**周 `goal_week_table.dart:95-99` 保持 56 不动**。
5. **年页新增就地编辑**（`goals_year_page.dart`）：照月页三段式（`goals_month_page.dart:697-729` + `:423-462`）：
   - 新增页面级 `_editingId` / `_titleEditing` 字段；
   - 非编辑态：`GestureDetector(key:'goal-year-title-<id>', onTap:_startTitleEdit)` 包住**现有** `Text(key:'goal-year-row-<id>')` —— **`goal-year-row-<id>` 必须仍在 Text 上**（既有测试依赖），不得改名；
   - 编辑态：`TextField(key:'goal-year-title-edit-<id>')`，Esc 取消（`CallbackShortcuts`），提交只写 title，空值/未变**不落库**；
   - **不改数据层语义**（沿用既有保存路径）。
6. **测试同步**（必改，见 §3 表）+ **新增守卫用例**（加进既有文件，**不新建文件**）：
   - `b18_month_page_test.dart`：月页**无** `Icons.edit_outlined`、**无**「序号」表头与行内序号数字；月页文本点击仍能进编辑（`goal-month-title-<id>` → `goal-month-title-edit-<id>`，**回归保护**）。
   - `b18_year_page_test.dart`：年页**无** `Icons.edit_outlined`、**无**「序号」列；**新增**：点 `goal-year-row-<id>` 进编辑 → `goal-year-title-edit-<id>` 出现 → 输入新标题保存 → 库中 title 更新；Esc 取消 → 库未变；空值保存 → 库未变。
   - `task66_goals_month_page_test.dart` / `task66_goals_year_page_test.dart`：同步「有序号列」的注释与断言。
7. **红→绿证据**：先写用例跑到**红**（贴失败行逐字），再改实现跑到**绿**；`flutter analyze` 逐字 `No issues found!`；只跑写集内测试文件 + **回归跑** `task65_goals_week_test.dart`、`b18_week_row_center_test.dart`（只读不改，证明周页未受影响）。
8. **测试装置**：沿用既有范式 —— `openInMemoryActLogDatabase()`（`packages\core_db\lib\src\connection.dart:85`）+ `ActLogRepositories(db, deviceId:'...')` + `GoalStore(repos)` + `ProviderScope(overrides:[currentPreferencesProvider.overrideWithValue(...)])` + `l10nScope(...)`；**禁用 `pumpAndSettle` 改用既有 `_settle` 范式**（全项目禁用 `pumpAndSettle`，drift 流会挂）。

**禁止**：不改 `packages\**`；不改 l10n 四件套；不删 l10n key；不动 `goal_week_table.dart`；不动 `goal_blueprint_matrix.dart`；不删文件（要「清掉」一律 `Move-Item` 改名）；不新增裸 `fontSize:`；不改数据层派生函数。

**交付**：改动清单（file:line 前后对照）+ 红→绿失败/通过行逐字 + analyze 逐字输出 + 跑过的测试文件与用例数。

---

## 6. 派工书 · W2（唯一实现契约）

**目标**：蓝图页行尾**铅笔图标下线**；拆分/删除按钮保留；**文本点击进编辑必须保留**。

1. **`apps/desktop/lib/src/widgets/goal_blueprint_matrix.dart`**：在 `_actions`（`:1028-1068`）内删铅笔块 `:1033-1041`（key `goal-blueprint-edit-<id>`、`Icons.edit_outlined`、iconSize 16、28×28 约束），**保留**拆分 `:1042-1048`（`Icons.call_split`）与删除 `:1049-1065`；该按钮组宽度随之收窄（`_compactButton` 28×28 口径不变）；**不得**触碰起止日期相关代码。
2. **⚠️ 该文件有未提交的 B19 改动**（起止日期字号走 `textTheme.labelSmall` + `tokens.ink`）：**不得回退、不得改写**这些改动；`git diff` 里那部分必须逐字保留。
3. **保留链**：`goal-blueprint-goal-text-<id>`（`:794`）→ `_startInline`（`:324-330`）→ `goal-blueprint-inline-<id>`（`:877`）**一字不改**；`goal-blueprint-cell-<id>` 展开/收起语义不变。
4. **测试同步**（见 §3 表 4 行）+ **新增守卫**（加进 `b18_blueprint_test.dart`，不新建文件）：蓝图格内 `find.byIcon(Icons.edit_outlined)` = **findsNothing**；同时断言 `goal-blueprint-goal-text-<id>` **仍存在**且点击后 `goal-blueprint-inline-<id>` 出现（**不得**把文本点编辑的断言削弱掉）。
5. **红→绿证据**：先红后绿；`flutter analyze` 逐字 `No issues found!`；跑 4 个写集内测试文件。

**禁止**：不改 `packages\**`；不删 l10n key；不动月/年/周页文件；不删文件；不新增裸 `fontSize:`。

**交付**：改动清单（file:line 前后对照）+ 红→绿失败/通过行逐字 + analyze 逐字输出 + 跑过的测试文件与用例数。

---

## 7. 门禁与出包口径（控制器亲跑）

```powershell
# 跑全量前必须先把测试缓存改名挪走（不删）
$tc='F:\soft\00selfmade\practilog\apps\desktop\build\test_cache\build'
if (Test-Path $tc) { Rename-Item -LiteralPath $tc -NewName ('build_moved_' + (Get-Date -Format 'yyyyMMdd-HHmmss')) }

$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
& 'F:\soft\flutter\flutter\bin\flutter.bat' analyze      # 逐字 No issues found!
& 'F:\soft\flutter\flutter\bin\flutter.bat' test --reporter compact --concurrency 4
pwsh -NoProfile -ExecutionPolicy Bypass -File 'F:\soft\00selfmade\practilog\reports\task51-gate.ps1' -ExpectDesktopTests <当轮实测数>
```

- desktop 全量基线 **1122**（B19 续收口值）⇒ 本批用例数**必然变大**，`-ExpectDesktopTests` **必须传当轮实测数**（脚本内建 `$baseline=596` 不是增量，AGENTS.md R2）。
- 全量用 `--concurrency 4`（`reports\task51-gate.ps1:92` 已固定）——默认 8 曾在 B19 续撞上 `flutter_tester` 偶发僵死。
- **越界比对** `VIOLATIONS=0` / `OUT_OF_SET=0`；若因**新建测试文件**（本批设计为零）报 `OUT_OF_SET`，在 `reports\task51-gate.ps1` **补录模式**（不碰阈值）后**不带 `-ExcludePaths`** 重跑。
- **出包严格两步**（坑 127）：① 在 `apps\desktop` 内 `flutter build windows --release`；② `tools\build\make_installer.ps1 -Version '1.0.0'`。重编判据只比 `data\app.so` 的 **sha16**（`actlog.exe` 恒不变，不得作判据）。
- **装机**：`reports\task103-install-b14.ps1`（控制器亲跑）⇒ 装机 `D:\Program Files\actlog\data\app.so` 与构建树 sha16 逐字一致 + 用户活库 `userdata\actlog.db` 零写入；装完重新拉起供肉眼验收。
- **git 写操作是人工验收点**：本批**不 commit、不 push**（用户未要求）。

---

## 8. 风险与回填点

1. **④条件不成立的后果**：本批**不在周页插入模块**。若用户仍想要「周页也有来自上层的候选区」，那是**新增数据层派生器**（year→week / month→week 的候选池）的独立需求，不属本批，回填点 = 另起一棒 + 新增 `rollWeeklyDrafts` 同族函数。
2. **月页「待确认草稿」块 —— 用户已拍板 (b) 接上真数据**（用户 2026-11-27 当轮原话：「月页那个恒空的『待确认草稿』块，接上真数据（新增上层派生器，让年目标拆分项真正进待确认队列）」）。⇒ 落 **W3 波次**，见 §10 派工书 · W3。**(a) 删除该空块**选项作废；**「滚动候选」概念不恢复**（B16 已撤，三页无此段）。
3. **删铅笔的宽度联动**：`GoalRowActions.width` + 三处表头宽度表达式是**同一契约**；只删图标不改宽度 ⇒ 表头与行尾错位 28px（探针明确警告）。W1 必须出「改动前后宽度断言」。
4. **蓝图页有未提交 B19 改动**：W2 不得回退；收口前 `git diff` 逐行核对该文件两批改动都在。
5. **观感项不得据 widget 契约记 PASS**：序号是否真的「不显眼」、点击编辑是否顺手，一律等用户在新装机包上肉眼判（AGENTS.md §7.1 B15/B16/B18 口径）。
6. **本批零学习功能实现**：学习管理页**只出规划**（`docs\b19-plan.md` §14）；schema v4 / 仓储 / 页面 / 右轨的开工仍需用户确认波次与验收口径（§11.31 挂账 2 未闭合）。

---

## 9. 验收清单

**代码层（控制器可判定）**：门禁 `GATE_VERDICT=PASS` / `VIOLATIONS=0` / `OUT_OF_SET=0` / desktop 用例数 = 当轮实测数 / 四包 analyze 逐字 `No issues found!`；月页与年页**无**序号列、**无**铅笔；年页点文本可进编辑（Esc/空值不落库）；蓝图页**无**铅笔且文本点编辑仍在；**周页零变化**（顺序列 + 铅笔都在）。

**用户肉眼（新装机包）**：① 蓝图页起止日期下方横线已消失（用户已确认）；② 蓝图页日期字号已小于目标标题（用户已确认）；③ 月/年页不再出现序号列；④ 月/年/蓝图页行尾没有铅笔，点目标文字直接进编辑；⑤ 周页的顺序列与铅笔**仍在**（未被顺带删）。

**B20-W3 补充验收项**

- **代码层**：月/年页 `goal-<scope>-row-edit-<id>` 挂在**「方法和措施」格**上、点击能打开全量表单（类别/备注/档位/期限/周期恢复可达）；月/年页 `Icons.edit_outlined` **零命中**、行尾只剩完成/删除两个按钮；年页 `goal-year-period-<id>` 可点 → 周期弹窗可达；月页待确认队列：夹具**有**未拆年目标 ⇒ 出队 1 条 + 确认按钮可用 + **打开页面零写库** + 确认后库增量 = 条目数且该月目标 `serves` 该年目标 + 队列清空；无候选 ⇒ 空态 + 按钮禁用；「滚动候选」段在三页仍**零渲染**。
- **用户肉眼（新装机包）**：⑥ 月/年页点「方法和措施」格能打开完整表单；年页点起止时间格能改周期；⑦ 月页「待确认草稿」块会列出未拆的年目标，确认后写出草稿月目标。

---

## 10. 派工书 · W3（唯一实现契约）

**写集修订**：`reports\b20-writeset-amendment-w3.md`（本节即该修订的契约正文）。

**本棒三件事**（共享 `goals_month_page.dart`，故合并为一棒）：① 月/年页删铅笔后的**等价编辑入口**补齐；② W1 遗留 **5 条写集外红断言**迁移（保持断言本体不变）；③ 月页「待确认草稿」**接上真数据**（未拆年目标 → 待确认队列 → 确认落库）。

### 10.1 编辑入口补齐（Part ①）

1. **月页「方法和措施」格**（`goals_month_page.dart` 行渲染里 `Text(goal.keywords ?? '—')` 一带，计划期 `:656-659`）：包 `GestureDetector`/`InkWell`，**key 复用 `goal-month-row-edit-<id>`**（挂到格子上，**不再**是铅笔），onTap → 既有 `_editGoal(goal)`（计划期 `:467`）打开全量表单。
2. **年页「方法和措施」格**（`goals_year_page.dart` 计划期 `:437-440`）：同上，key `goal-year-row-edit-<id>` → `_editGoal`（计划期 `:228`）。
   - **为什么复用原 key**：W1 遗留的 5 条红断言正是 tap 这两个 key（`b17_month_page_test.dart:316/:352`、`b17_year_page_test.dart:199`、`task74_goal_pages_edit_test.dart:96` helper `_renameViaRow`）。**把 key 迁移到文字格** ⇒ 4 处 tap 锚点与断言本体**零改动**即转绿，覆盖不丢；改 key 则要改 4 处测试并重写 `b18` 语义。
3. **年页「起止时间」格**（`goals_year_page.dart` 计划期 `:441-451`）：包 `InkWell`，**新 key `goal-year-period-<id>`**（与蓝图页 `goal-blueprint-period-tap-<id>` 同族命名），onTap → 新增 `_editGoalPeriod(goal)`，**照抄**蓝图页 `goals_blueprint_page.dart:617-657` 的 `showGoalPeriodDialog` 范式（**先回读该处再写**，不得自造）。
4. **红线**：`Icons.edit_outlined` 在月页/年页仍必须**零命中**（`b18` 断言钉死）；**不得**恢复铅笔；**不得**新增裸 `fontSize:`、新图标、渐变、emoji、胶囊化（§7.1）。
5. 可发现性：方法格是灰色次级文本，**允许**加既有 l10n 文案的 `Tooltip`（如 `goalBlueprintEditGoal`），但**必须先回读** `b18_month_page_test.dart` / `b18_year_page_test.dart` 里 `_cellCount` 的实现；若 Tooltip 会改变格数断言 ⇒ **不加 Tooltip**，改为纯点击（发现性由用户肉眼判）。
6. 落库路径不变：月/年页的全量表单仍是 `showGoalFormDialog`（`goal_form_dialog.dart`），**本棒不动该文件**（W1 已完）。

### 10.2 5 条红断言迁移（Part ②）

| 文件 | 行 | 处置 |
|---|---|---|
| `b17_month_page_test.dart` | `:316` / `:352` | **零改动**（key 迁移后仍命中）；若因 `GestureDetector` 包裹导致 tap 落不到，改用 `tester.tap(find.byKey(...))` 命中 GestureDetector，**不得删断言** |
| `b17_year_page_test.dart` | `:199` | **零改动**（同上） |
| `task74_goal_pages_edit_test.dart` | `:96`（helper 名 `_renameViaRow`，定义 `:89`） | **零改动**（key 模板 `goal-$scope-row-edit-$id` 对 month/year 命中文字格、对 week 仍命中铅笔） |
| `b18_month_page_test.dart` | `:335-341` | `goal-month-row-edit-<id>` 由 `findsNothing` 改 `findsOneWidget`；**必须保留/加强**「`Icons.edit_outlined` 零命中」+「该 key 下无 `IconButton`」+「行尾只剩完成/删除两个按钮」三条断言（证明铅笔确实下线，只是入口换到文字格） |
| `b18_year_page_test.dart` | `:262-266` | 同上 |

**禁止**用「删用例」或「弱化断言」过关；**禁止**把 `findsNothing` 改成不判定的空断言（R5）。

### 10.3 待确认草稿接真数据（Part ③）

**10.3.1 口径（控制器已钉死，不得另选）**
- 候选 = **未完成的年目标** ∧ **其周期与当前月所属自然年相交** ∧ **本月尚未被月目标 serves**。
- 「本月已拆」= 本月已有月目标 serves 该年目标（与既有 `_alreadyServedYearly`（`goals_month_page.dart:408-420`）及 `_addFromYearly` 守卫（`:371-375`）**逐字同口径**）：跨月不判（本年 9 月拆过 ⇒ 10 月仍可再拆）。
- 相交判据必须用仓库既有 `GoalPeriod` / 日期工具，**不得自造日期算法**；实现前先回读 `packages/core_domain/lib/src/goal.dart` 的 `GoalPeriod` 与 `goals_year_page.dart` 的年度筛选代码。

**10.3.2 派生器（`goal_store.dart`）**
- 新增 1 个**纯计算**函数（形状照 `rollWeeklyDrafts` `:998-1055`，命名自拟，如 `rollYearlyMonthlyDrafts`）：输入 = 未完成年目标列表 + 本月已 serves 的年目标 id 集合 + 当前月周期边界；输出 `List<GoalDraft>`；**只算不写**。
- 每条 `GoalDraft`：`kind: monthly`、`parentId: yearly.id`、`sourceGoalId: yearly.id`、`origin: fromUpperLayer`（**不新增** `GoalDraftOrigin` 枚举值）、`title/domain/quadrant/priorityAbc/note` 逐字继承该年目标、`periodStart/periodEnd` = 当前月边界。
- **零写库红线**：`b16_goal_input_drag_test.dart:404-405` 断言「打开页面零写库」⇒ 派生器与页面加载路径**不得**写库。

**10.3.3 页面接线（`goals_month_page.dart`）**
- 数据来源用**既有** `yearOpenGoalsProvider`（provider 定义在 `providers.dart`，月页消费处计划期 `:188-197`）⇒ **不新增 provider、不改 `providers.dart`**。
- 「本月已 serves 的年目标 id 集合」由既有 `data.servedByMonthGoal`（`_load` 计划期 `:140-143`）反推（父目标 `kind == yearly` ⇒ 记其 id）。
- `_pending`（`:77`）在数据加载完成后由派生结果**播种**；同一 `sourceGoalId` **不得出现两条**（去重）。
- 确认路径沿用既有 `_confirmPending`（`:767-795`）→ `saveWeeklyDrafts`（落库为 `status='draft'` 的月目标，关系 `serves`+`derives`，与 `_addFromYearly` `:380-392` 逐字同构）⇒ **不新增落库路径**；确认后 `_load()` 重算 ⇒ 已写入的年目标不再出队。
- **队列语义**：整队确认（既有单按钮 `goal-month-draft-confirm`，文案 `goalDraftConfirm`）⇒ **不新增逐条按钮、不新增移除/跳过按钮**。
- **key 口径**：旧 key `goal-month-pending-<title>`（用标题拼）**必须改**为 `goal-month-pending-<yearlyId>`（同标题两条会触发重复 key 断言）；旧 key 改后**零命中**（可加一条守卫）。
- **禁止**回收「滚动候选」语义：不得渲染 `goalsDraftSection` / `goalsDraftEmpty` / `goal-month-candidate-*` / `goal-year-candidate-*`（`b16` 守卫钉死）。

**10.3.4 l10n**
- 新增 **1 个** getter（如 `goalMonthPendingEmpty` = 「本月没有待确认的上层拆分项。」/ "No pending upper-layer splits for this month."），登记 `apps/desktop/lib/src/l10n/l10n_keys.dart` + `apps/desktop/lib/src/l10n/parts/goals.dart` + `apps/desktop/test/l10n_harness.dart` 映射；`apps/desktop/lib/src/l10n/app_localizations.dart` 若是**生成产物** ⇒ **不得手改**，改走既有生成流程（先回读确认）；若是手写源则一并登记。
- **既有 key 一律不删**（`goalMonthDraftEmpty` 等只是不再渲染）；本棒只增不改既有文案。

**10.3.5 测试（写集内既有文件，**不新建文件**）**
- `task66_goals_month_page_test.dart`：现有「队列恒空 + 确认按钮禁用 + 零增量」断言（计划期 `:248-300`）**必须改写**为：
  1. 夹具**有**未拆年目标 ⇒ 队列出现对应条目（`goal-month-pending-<yearlyId>`）+ 确认按钮**可用**；
  2. **打开页面仍零写库**（原「零增量」断言**必须保留**，只改「恒空」那部分）；
  3. 点确认 ⇒ 库增量 = 队列条目数 + 新月目标 `serves` 该年目标 + 队列清空；
  4. 另保留一条「无未拆年目标 ⇒ 空态 + 按钮禁用」。
- 新增守卫（可加进同一文件）：旧 key `goal-month-pending-<title>` 零命中；打开页面零写库。
- 写集外测试（`b16_goal_input_drag_test.dart` 等）**只读不改**：若红了 ⇒ **停下报控制器**，不得自行改（写集修订在控制器手里）。

### 10.4 禁止（整棒）

不改 `packages\**`；不改 `goal_week_table.dart` / `goals_week_page.dart`（周页铅笔与「优先顺序」列**必须仍在**）；不改 `goal_blueprint_matrix.dart`（W2 独占）；不改 `goal_form_dialog.dart`（W1 已完）；不改 `providers.dart`；不改既有 `rollWeeklyDrafts` 与其它派生函数；不新增 `GoalDraftOrigin` 枚举值；不删 l10n key；不删文件（要「清掉」一律 `Move-Item` 改名）；不新增裸 `fontSize:`；**不做任何 git 写操作**（不 commit / push / stash / checkout）。

### 10.5 交付

改动清单（file:line 前后对照）+ 红→绿失败/通过行逐字 + analyze 逐字输出 + 跑过的测试文件与用例数 + 「队列语义 / 相交口径 / 是否加 Tooltip」三项落地说明。

---

## 11. W4 派工书（修缺棒 · 出包前必修）

> 触发：verifier 对 W1/W2/W3 的独立复核（结论 `PARTIAL`）给出必须修项；控制器复核时又实测出 1 处坏字符。
> 门禁在 W1/W2/W3 状态下**已 PASS**（`GATE_VERDICT=PASS` / `DESKTOP_TESTS=1128` / `VIOLATIONS=0` / `OUT_OF_SET=0`），但 W4 改代码 ⇒ **必须重跑 desktop 全量与门禁**（用例数会变，禁止沿用 1128）。
> **本棒是用户点名功能「月页待确认草稿接真数据」的收口棒**：② 若不修，用户装到机上的包里的待确认队列是**陈旧数据**（新建的年目标永不进队列、已拆的永不出队）。

### 11.1 修缺四项（逐条，含判定口径）

**① 年页补 2 条守卫（`b18_year_page_test.dart`）**

- 现状（实测行号）：`:257-261` 铅笔零命中 / `:262-266` 入口 key `findsOneWidget` / `:269-273` 完成单选 / `:276-280` 周期 key / `:283-287` 格数逐位对应 —— **缺**「入口格下无 `IconButton`」与「行尾恰好 2 个 `IconButton`」两条（§10.2 表里写的「同上」两条没有落地）。
- 写法**逐字照抄** `b18_month_page_test.dart:343-347`（`find.descendant(of: rowEdit, matching: find.byType(IconButton))` → `findsNothing`）与 `:367-372`（行尾 `IconButton` → `findsNWidgets(2)`）。
- 年页行定位写法照抄月页 `:350-357`：`find.ancestor(of: find.byKey(ValueKey<String>('goal-year-row-<id>')), matching: find.byType(Row)).first`。
- 数量依据（已核对实现 `goals_year_page.dart:505-516`）：年页行尾是 `GoalRowActions(showEditButton: false)` + `onToggleDone` 非空 ⇒ 行尾恰为「完成单选 + 删除」2 个 `IconButton`，与月页同构。
- **禁止**弱化 / 删断言 / 改成 `findsAtLeast`；实测数量若不是 2 ⇒ **停下报控制器**，不得自行放宽。

**② 队列数据源陈旧（`goals_month_page.dart`）**

- 根因（实测）：`providers.dart:924` `yearOpenGoalsProvider = FutureProvider<List<GoalRow>>(...)`，Riverpod 3 下 **非 autoDispose**（autoDispose 需显式 `.autoDispose`），全仓**无任何 `invalidate` 调用** ⇒ 首次读取后**永久缓存**。用户新建的年目标永远不进待确认队列、已拆的年目标永远不出队。
- **唯一允许的修法**：在 `goals_month_page.dart::_load()` 内、读 provider **之前**调用 `ref.invalidate(yearOpenGoalsProvider)`，再 `await ref.read(yearOpenGoalsProvider.future)`。
  - API 依据（控制器已核对本机包源码 `flutter_riverpod-3.5.0/lib/src/core/widget_ref.dart:400`）：`void invalidate(ProviderOrFamily provider, {bool asReload = false})` 存在且可用。
  - `invalidate` 紧贴 `ref.read` 之前、放在既有 `try` 内；`on Object` 兜底保持不变（读失败 ⇒ 队列退化为空、页面照常渲染）。
  - `_load()` 的 `await` 都在 `invalidate` 之前 ⇒ `invalidate` 不落在 build 阶段（Riverpod 3 对 build 期变更会断言）。
  - **不改 `providers.dart`**（不把它改 autoDispose、不加 provider）；**不在页内自造 `listGoals` 过滤**（保持与 `_openOnly` 单一真源）。
- 回归用例（写进 `task66_goals_month_page_test.dart`，**同一文件**内新增用例，不新建文件）：
  1. 首次打开页面 ⇒ 队列含未拆年目标；
  2. **同一 ProviderContainer / 同一测试作用域内**新建一条未拆年目标 ⇒ 触发重新 `_load()`（重新 pump 或重开页面，按该文件既有夹具可行的方式）⇒ 队列**必须**出现新条目（证明缓存已破）；
  3. 拆掉一条（落库为月目标且 `serves` 该年目标）⇒ 重载 ⇒ 该条**必须**出队（证明「本月已拆」过滤按最新数据生效）。
  - **先回读该文件既有夹具**（容器怎么建、页面怎么 pump、`_load()` 怎么触发）再写用例；夹具不支持时**停下报控制器**，不得改 `providers.dart` 或改夹具语义。
- **零写库红线照旧**：`b16_goal_input_drag_test.dart:404-405`「打开页面零写库」必须仍绿（本棒只读不写）。

**③ 坏字符修复（`goal_store.dart`，必做）**

- 实测：`goal_store.dart:257` 有 **3 个 U+FFFD 坏字符**：`/// 「服务于」列：它 serves 的上层目标（通常␦␦␦本月目标）。` ⇒ 修为 `（通常是本月目标）。`
- **验收**：改完该文件 U+FFFD 计数 = 0（控制器已实测其余 16 个 worker 写入文件均为 0）。

**④ 注释订正 + 末尾换行**

- `goal_store.dart:1068` 注释称「落库时生成 `serves` + `derives` 两条链」—— **先回读 `saveWeeklyDrafts` 实现核对**；若与实现不符（`derives` 仅在 `sourceGoalId != parentId` 时才写，而本棒派生项两者相等 ⇒ 只写 `serves`）⇒ **只改注释**为如实描述，**不得改实现**。
- `goal_form_dialog.dart:694-702` 类注释「宽度固定 [width]（= 两个 28 的点击区）」已过时（现由 `widthFor({required bool showEditButton})` 求值：开 56 / 关 28）⇒ 只改注释，**不动逻辑**。
- 末尾换行（实测末字节 `3B 0A 7D` ⇒ `endsWithLF=False`）：`b18_month_page_test.dart` / `b18_year_page_test.dart` / `b18_blueprint_test.dart` 各补 1 个 LF 结尾。

### 11.2 写集（唯一；越界即失败）

| 文件 | 允许动作 |
|---|---|
| `apps/desktop/test/b18_year_page_test.dart` | 补 2 条守卫（§11.1①）+ 末尾补 LF |
| `apps/desktop/test/b18_month_page_test.dart` | **仅**末尾补 LF |
| `apps/desktop/test/b18_blueprint_test.dart` | **仅**末尾补 LF |
| `apps/desktop/lib/src/pages/goals_month_page.dart` | `ref.invalidate` 接线（§11.1②） |
| `apps/desktop/test/task66_goals_month_page_test.dart` | 新增实时性回归用例（§11.1②） |
| `apps/desktop/lib/src/data/goal_store.dart` | **仅注释**：坏字符修复 + `:1068` 描述订正 |
| `apps/desktop/lib/src/widgets/goals/goal_form_dialog.dart` | **仅注释**：宽度描述订正 |
| `reports/b20-w4-*.txt` | 证据日志 |

**禁改**：`providers.dart`、`packages/**`、`goal_week_table.dart` / `goals_week_page.dart` / `goal_blueprint_matrix.dart`、其它测试文件、任何 l10n 文件、任何 `docs/**` 与 `AGENTS.md`（控制器写集）。
**禁做**：任何 git 写操作（不 commit / push / stash / checkout / add）；删文件；新增裸 `fontSize:` / 新图标 / 渐变 / emoji / 胶囊化；弱化或删除任何断言。

### 11.3 验证口径（本棒自证）

- `flutter analyze` 逐字 `No issues found!`。
- 写集内 5 个测试文件 + `b16_goal_input_drag_test.dart`（零写库守卫）+ `b17_*` / `task74_*`（W3 遗留 tap 锚点回归）+ `l10n_base_test.dart` 全绿 ⇒ 给出逐字 `All tests passed!` 行与用例数。
- 跑测试一律 `--concurrency 4`（默认 8 会在 `ledger_checkbox_enter_test.dart` 卡死）；跑前若 `apps\desktop\build\test_cache\build` 存在 ⇒ `Move-Item` 改名挪走（**不删**）。
- 红→绿证据：每条守卫先写「会红的断言」并记录红态输出行，再改实现/夹具转绿 ⇒ 两态行都写进 `reports\b20-w4-*.txt`。

### 11.4 交付

改动清单（file:line 前后对照）+ 红→绿失败/通过行逐字 + analyze 逐字输出 + 跑过的测试文件与用例数 + 「② 的缓存破裂怎么证明 / ③ 坏字符计数 / ④ 注释订正依据」三项落地说明。
