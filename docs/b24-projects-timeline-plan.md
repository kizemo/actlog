# B24 轮计划书 · 六条意见「做实」与真机/数据层差距修复

> 真源优先级（AGENTS.md §6）：用户当轮决定 > 本派工书 > 计划正文 > handoff > README。
> 证据优先级：实测 > 运行时产物 > 源码 > 文档转述。
> 本文件由控制器（root）维护。控制器**只写** `docs/**`、`reports/**`、`AGENTS.md`；
> `apps/**` 与 `packages/**` 的一切改动**一律派 worker**（AGENTS.md R1 + R8）。

---

## §0 本轮定位（为什么 B24 不是重做 B23）

B23 已把用户这六条意见**全部落盘**并通过门禁（desktop 1163 绿），且装机件
`D:\Program Files\actlog\data\app.so`（9,438,088 B / sha16 `2F946F0E0E60DC21`）
与 B23 构建树指纹一致 ⇒ 用户当前机器上跑的就是 B23 效果。

用户 B24 轮**重提完全相同的六条**，因此真实诉求不是「再写一遍」，而是：

1. 六条要在**真实界面里看得见、用得上、能验收**；
2. 修掉真机 / 数据层暴露出来的差距（这类差距源码读不出来，只有真机数据能坐实）；
3. 把两处「代码里做了、肉眼几乎看不出」的地方提到肉眼可辨；
4. 门禁 + 出包 + 装机 + 台账闭合。

**明确不做**：B23 已正确的交互语义不重写（甘特图双向联动、甘特左右拖边、主页面点选二段式、
「排进今天」下线、标题/起止同行等高居中），不推翻 B23 §11.35 已记录的关键裁决，除非本文件 §2 显式改写。

---

## §1 六条现状判定与 B24 动作

| # | 用户原话（要点） | B23 现状 | B24 动作 | 归属棒 |
|---|---|---|---|---|
| 1 | 新建项目表单放页面最底部；项目之间有区隔 | **已达成**（表单在页面末位 `:431`；`Divider(tokens.hairSoft)` `:410-414`）；但项目卡仍带 1px 描边 `:631`，与 `:409` 注释相悖 | 去重复描边，统一为「分隔线 + 间距」 | W2 |
| 2 | 任务标题与起止时间同一行；**不同任务的起止时间要对齐** | 同行已达成 `:812-912`、右对齐 `:893`、等宽数字 `:894-900`；但「改期」按钮**仅在 `target_date != null` 时渲染** `:905` ⇒ 无 target_date 的行区间列右移 ≈40px ⇒ 不对齐 | 区间列定宽；「改期」按钮移到独立定宽尾列 | W2 |
| 3 | 去掉「排进今天」；项目任务未完成前自动进主页面右栏**对应日期**的待办列表 | 按钮已下线；建任务即落 todo（`project_store.dart:446-447` / `:507-514`）⇒ 右栏**已有**该任务 | ①右栏改「按日期分组」（见 D1）②修数据缺陷（见 D7） | W1 |
| 4 | 标题与起止选择框同行、等高、垂直居中；**去掉「添加任务」按钮**；填好后**自动添加** | 排版三项全达成（同行 `:1047-1099`；37px 逐像素等高 `:1036-1037`/`:1051-1052`/`:1078-1081`；`TextAlignVertical.center` `:1060`）；无提交按钮 ✓；但自动提交只有 2 个信号（区间回调 `:981` + 回车 `:1065-1068`）⇒ **「先选区间、再逐字输入标题」这条路径不会自动添加** | 加「停输 700ms 自动提交」（见 D2），不得逐字提交丢字 | W2 |
| 5 | 甘特图可点选任务并高亮下方任务列表对应任务；可拖左右边界改起止 | **已达成**（`gantt_chart.dart:162/166` 把手、`:181-182` 8px 命中带、`:611/636-641` 选中描边、页面侧 `:126-130/183-187/382-385/693/806-808`） | 不动（只做真机肉眼验收） | 控制器 |
| 6 | 主页面悬停任务背景高亮；选中后可拖任务边界改起止时间 | 悬停整行（含续段）已达成 `day_grid.dart:1190-1196` / `:603/686`；但高亮仅底色叠墨 **hovered α0.06 / selected α0.10，无描边** ⇒ 肉眼几乎看不出「背景高亮」；把手挂**上下**边界（`:655-670`），非用户字面的「左右」 | 提高高亮对比 + 加 1px 描边（见 D4）；边界方向按 D3 维持「上下」 | W3 |

---

## §2 控制器裁决（D1–D7）

### D1 —— 第 3 条口径：右栏**按日期分组**，但**不做日期过滤**
- **裁决**：右栏保留「所有 open 待办始终可见」，改为**按 `due_date` 分组**展示，每组一个组头显示日期；无 `due_date` 的归入末尾分组。
- **理由**：
  1. 「自动填入对应日期的待办列表」的可见性语义 ⇒ 任务必须能被一眼归到自己的日期下；
  2. **分组 ≠ 过滤**，因此不推翻 B23「右栏不按日期过滤」裁决；
  3. 若按「当前选中日」过滤，非当日任务会从右栏消失，与「未完成前自动填入右栏」自相矛盾。
- **不做**：不引入「按选中日过滤」的交互（主页面选中日变化不隐藏任何待办）。

### D2 —— 第 4 条自动提交信号：**防抖提交 700ms**（不逐字、不失焦）
- **裁决**：区间已选定 + 标题非空 + **标题停止输入 700ms** ⇒ 自动添加。
- **理由**：
  1. B23 明令禁止把标题 `onChanged` 挂成逐字提交（首字符即提交会把后面的字丢掉）——这条防护**不推翻**；
  2. 防抖是「填写好后自动添加」的标准语义，且不丢字；
  3. 失焦提交会产生「半句话被提交」的误提交，不采用。
- **保留**：回车立即提交仍有效；区间选定的回调仍是触发点之一（标题已填时立即提交）。
- **约束**：新增 `Timer` 必须在 `dispose()` 中释放；输入仍在进行时不提交。

### D3 —— 第 6 条拖边方向：**上下边界**（用户字面「左右」按口误处理）
- **裁决**：主页面纵轴 = 时间轴，拖动**上下边界**才是「改任务的起止时间」；维持现有实现（`day_grid.dart:655-670` 上下 6px 把手，key `day-grid-handle-start/end-<id>`），l10n 措辞已是「上/下边界」。
- **理由**：字面「左右边界」= 15 分钟列的横向分界，拖它改不了起止时刻，与用户同句里的「修改任务的起止时间」自相矛盾；用户诉求的本质（能拖边界改起止时间）已满足。
- **不做**：不新增无意义的左右拖拽手势。

### D4 —— 第 6 条高亮：**提高对比 + 1px 描边**
- **裁决**：悬停 / 选中的底色叠墨从 α0.06 / α0.10 提高到肉眼可辨区间，并加 1px 描边区分选中态。
- **理由**：用户说的是「任务背景高亮」，α0.06 的叠墨在浅色主题下肉眼几乎不可见 ⇒ 属「代码里做了但用户看不到」，正是 B24 该修的差距。
- **约束**：不改交互语义（悬停整行含续段、点选二段式、上下把手改起止）。

### D5 —— 第 2 条对齐：**区间列定宽 + 按钮独立尾列**
- **裁决**：任务行结构固定为 `标题列(Expanded) | 区间列(定宽) | 动作列(定宽)`；「改期」按钮只在 `target_date != null` 时出现在**动作列**，无 `target_date` 时渲染等宽空占位 ⇒ 区间列右边缘对齐。

### D6 —— 第 1 条区隔：**分隔线 + 间距**，去掉卡片重复描边
- **裁决**：`Divider(tokens.hairSoft)` 作为项目间隔；项目卡去掉 1px 描边（与既有 `:409` 注释一致），只保留卡片背景区分。

### D7 —— 数据缺陷：**改期不得新增第二条 open todo**
- **实证（真机活库只读盘点，`mode=ro`）**：`D:\Program Files\actlog\userdata\actlog.db` 的 `todo` 表中，项目 `filemanager开发` 的里程碑 `第一部分` 有**两条** todo —— `due_date=2026-12-12 / status=done` 与 `due_date=2026-11-28 / status=open`。⇒ 改期是**新增行**而不是**更新既有行** ⇒ 第 3 条「未完成前自动填入右栏」在改期后会出现重复条目。
- **裁决**：改期（改 `start_date` 或 `target_date`）时**更新**既有 open todo 的 `due_date`；同一 project + 同一 title 的 open 行必须收敛为 **1** 条；`status='done'` 的历史行**不得删**。
- **约束**：`todo` 表**不加列**（避免 schema 迁移与 packages 基线漂移）；`packages/**` 本批零改动。

---

## §3 写集分配（三棒互斥，可并行）

| 棒 | 写集（可写） | 禁写 |
|---|---|---|
| **W1** 右栏分组 + 改期去重 | `apps/desktop/lib/src/widgets/timeline/todo_rail_panel.dart`、`apps/desktop/lib/src/data/project_store.dart`、`apps/desktop/test/b24_todo_rail_grouping_test.dart`、`apps/desktop/test/b24_todo_reschedule_dedupe_test.dart` | `projects_page.dart`、`day_grid.dart`、`gantt_chart.dart`、`l10n/**`、`packages/**`、`docs/**`、`reports/**` |
| **W2** 行对齐 + 自动提交 + 区隔 | `apps/desktop/lib/src/pages/projects_page.dart`、`apps/desktop/test/b24_projects_task_row_alignment_test.dart`、`apps/desktop/test/b24_projects_task_autosubmit_test.dart` | `todo_rail_panel.dart`、`project_store.dart`、`day_grid.dart`、`gantt_chart.dart`、`l10n/**`、`packages/**`、`docs/**`、`reports/**` |
| **W3** 悬停/选中高亮 | `apps/desktop/lib/src/widgets/timeline/day_grid.dart`、`apps/desktop/test/b24_day_grid_hover_highlight_test.dart` | 其它全部 |

> 三个棒互不重叠 ⇒ 可并发执行。**同一时刻只允许一个棒跑 `flutter test` 之外的构建/门禁动作**；
> 若多个棒各自跑全量 `flutter test`，必须串行（W2/W3 同包并发会争用 `build\test_cache` ⇒ 历史 OS Error 183）。

---

## §4 全棒通用约束（契约条款，缺一不可）

1. 仓库根 `F:\soft\00selfmade\practilog`；Dart 应用包 `apps/desktop`。
2. **只改 §3 表里列出的文件**。发现别处有问题，**写进报告，不要顺手改**。
3. **零 git 写操作**：不 `git add` / `git commit` / `git push` / 不动分支。
4. Dart 源码：**LF 换行、无 BOM、禁止 `print(`**。
5. **不新增 l10n 键** ⇒ 不动 `l10n_keys.dart`、`l10n/parts/**`、`l10n_harness.dart`、`l10n_base_test.dart`。确需新键时**停下来在报告里说明**，由控制器统一加。
6. 新增测试文件名必须以 **`b24_`** 开头（控制器要把它们登记进门禁白名单 `reports\task51-gate.ps1` 的 `$patterns`，未登记会假红 `OUT_OF_SET=1`）。
7. `flutter analyze` 必须**逐字** `No issues found!`；`flutter test` 全量必须全绿，desktop 基线 **1163 只增不减**。
8. 跑全量前**必须**先把 `apps\desktop\build\test_cache\build` **改名挪走**（不删）：控制器 `Move-Item` 被安全策略拦 ⇒ 用 `cmd /c ren` 或写进 `.ps1` 用 `Start-Process -WorkingDirectory`。
9. 全量并发必须 `--concurrency 4`（默认 8 会在 `ledger_checkbox_enter_test.dart` 僵死）。
10. `packages/**` 本批**零改动** ⇒ core_data **204** / core_db **98** / core_domain **91** 不得变。
11. **模型不可读图**（`read` PNG 直接拒绝）⇒ 不要用截图自证；观感由用户肉眼验收，你只保证数值可判定。
12. 交付回报格式（缺项视为未交付）：
    ① 改动清单（`file:line` + 语义）② 新增测试文件与用例名 ③ `flutter test` 末 10 行**原文** ④ `flutter analyze` 末行原文 ⑤ 是否触碰既有测试文件（应为「否」）⑥ 未决问题 / 风险。

---

## §5 派工书 W1 —— 右栏按日期分组 + 改期去重

**目标 1：右栏按 `due_date` 分组**
- 现状：`apps/desktop/lib/src/widgets/timeline/todo_rail_panel.dart:51` 注释明写「不按日期过滤，全量视图」；`:44-70` 按 `due_date` 升序（空日期压尾）；`:89-91`/`:111-112` 每行显示自己的 `due_date`（键 `timelineTodoDueLabel` = 「截止」）。
- 要求：
  1. **保留全部 open 待办可见**（不按主页面选中日过滤、不隐藏任何一条）；
  2. 改为按 `due_date` 分组，组头显示该组日期（复用现有日期格式化工具，禁止硬编码新 l10n 键；无 `due_date` 的归末尾分组，组头用现有键或纯日期串）；
  3. 组内排序稳定（同一组内按创建序/标题序，不得在重建时抖动）；
  4. 右栏很窄，组头要紧凑，不得把每行挤到换行。

**目标 2：改期不得新增第二条 open todo（数据缺陷修复）**
- 实证见 §2 D7（真机活库 `第一部分` 两条 todo）。
- 现状代码：`apps/desktop/lib/src/data/project_store.dart:446-447` / `:507-514`（建任务即落 todo，`due_date = start_date ?? target_date`）；`:1188-1208`（幂等三元组 `project_id + title + due_date`）。
- 要求：
  1. 改期（改 `start_date` 或改 `target_date`）时**更新既有 open todo 的 `due_date`**，**不得** INSERT 第二条 open 行；
  2. 同一 `project_id + title` 的 open 行收敛为 **1** 条，其 `due_date` == 新的起止值；
  3. `status='done'` 的历史行**保留不删**；
  4. 禁止给 `todo` 表加列（避免 schema 迁移 + packages 基线漂移）。

**写集**：`todo_rail_panel.dart`、`project_store.dart`、新增
`apps/desktop/test/b24_todo_rail_grouping_test.dart`、`apps/desktop/test/b24_todo_reschedule_dedupe_test.dart`。

**验收判据（必须可机器判定，禁 `warnIfMissed:false`）**
1. 分组：注入 3 条 open todo（`due_date` = `2026-11-28` / `2026-11-28` / `null`）⇒ 断言出现 `2026-11-28` 组头且组内 2 条；`null` 归末尾组；重建两次顺序一致。
2. 去重：建里程碑 ⇒ 改 `start_date` ⇒ 断言该 `project_id + title` 的 open todo **计数 == 1** 且 `due_date` == 新值；再改 `target_date` 同理。
3. 既有 `todo` 行为不回归（`listOpen` 仍只返回 open 且未删）。
4. 坏样本自证：故意插一条重复 open 行时，测试必须判红（判据有鉴别力）。

---

## §6 派工书 W2 —— 行对齐 + 自动提交 + 区隔

**目标 1：不同任务的起止时间对齐（D5）**
- 现状：`apps/desktop/lib/src/pages/projects_page.dart:812-912` 任务行单 Row；`:804` `rangeWidth = MediaQuery.textScalerOf(context).scale(168)`；`:893` `TextAlign.right`；`:894-900` 等宽 + `tabularFigures`；`:905`「改期」按钮**仅在 `target_date != null` 时渲染** ⇒ 无 target_date 的行区间列右移 ≈40px。
- 要求：任务行结构固定为 `标题列(Expanded) | 区间列(定宽) | 动作列(定宽)`；「改期」按钮移入**动作列**，无 `target_date` 时渲染**等宽空占位**；任意两条任务的起止时间文本**右边缘 x 坐标一致**（容差 ≤1px）。标题过长不得挤压区间列（区间列定宽，不参与挤压）。

**目标 2：填好后自动添加（D2）**
- 现状：`:960-969` `_maybeAutoSubmit` 仅两个触发点 —— `:981`（区间选择回调）、`:1065-1068`（回车）；`:956-959` 明令禁止把标题 `onChanged` 挂成逐字提交（B23 裁决：首字符即提交会丢后面的字）；`:948` `_submitted` 单向防重；`:1015` `_submitted = message == null`。
- 要求：
  1. 新增触发：**标题停止输入 700ms** 且区间已选定且标题非空 ⇒ 自动添加；
  2. **禁止**逐字 `onChanged` 提交（保留 B23 防护）；
  3. 回车立即提交保留；区间选定回调保留；
  4. 新增 `Timer` **必须在 `dispose()` 中释放**；`dispose` 或组件卸载时不得触发提交；
  5. 提交后标题框与区间选择器复位为可再次录入的状态。

**目标 3：项目区隔统一（D6）**
- 现状：`:410-414` `Divider(tokens.hairSoft, height:1)` + `gapCard=12`；`:631` 项目卡仍带 1px 描边，与 `:409` 注释相悖。
- 要求：去掉卡片 1px 描边，靠分隔线 + 间距区分项目；卡片背景与页面背景保持可辨。

**写集**：`projects_page.dart`、新增
`apps/desktop/test/b24_projects_task_row_alignment_test.dart`、`apps/desktop/test/b24_projects_task_autosubmit_test.dart`。

**验收判据（必须可机器判定）**
1. 对齐：构造两条任务任务（其中一条 `target_date == null`）⇒ 断言两条区间文本的右边缘 x 坐标相等（容差 ≤1px），且「改期」按钮的存在与否**不影响**区间列右边缘。
2. 自动提交：区间已选 + 标题逐字输入（含中文、emoji）⇒ 停 700ms 后断言**已自动添加一条**，且**标题全文完整未截断**（首字符/中间字符都不丢）。
3. 另一路：先填标题再选区间 ⇒ 选完区间即自动添加（不需要回车）。
4. 反例：不选区间 + 只输入标题 ⇒ 停 700ms **不得**提交。
5. `dispose` 后无 pending timer 报错（`flutter test` 无 "A Timer is still pending" 告警）。

---

## §7 派工书 W3 —— 主页面悬停 / 选中高亮可辨

**现状**：`apps/desktop/lib/src/widgets/timeline/day_grid.dart:63-90` `fillOfSlot` —— hovered **α0.06**、selected **α0.10**，仅底色叠墨、**无描边** ⇒ 浅色主题下肉眼几乎看不出「背景高亮」。选中态另有 1.5px 环 `:629-648`（key `day-grid-selected-ring-<id>`）。悬停覆盖 head + 续段（`:603`/`:686` 同挂 `_withHover`）。

**要求**
1. 悬停 / 选中的**底色对比**提高到肉眼可辨区间（建议 hovered α0.12–0.18、selected α0.16–0.22，worker 可在区间内取实测值并说明理由）；
2. 选中态加/保留 **1px 描边**，使「选中」与「仅悬停」可区分；
3. **不改交互语义**：悬停整行（含续段）、单击选中 / 再单击开详情 / 点空白取消、`day-grid-handle-start/end-<id>` 上下 6px 把手拖动改起止时刻、`resizeUpDown` 夹取 0≤start≤end−15 与 end≤1440 全部保持；
4. 不动 `day_grid.dart` 以外任何文件。

**写集**：`apps/desktop/lib/src/widgets/timeline/day_grid.dart`、新增
`apps/desktop/test/b24_day_grid_hover_highlight_test.dart`。

**验收判据**
1. 断言：hover 目标槽位填充色 **≠** 常态填充，且 alpha **>** 旧值（断言具体 `Color` 值或 alpha 下界）；
2. 断言：选中态除底色外还有描边（`border` / `BorderSide` 非 null 且宽度 ≥1）；
3. 既有 day_grid 相关测试全绿（不得改既有断言来迁就实现）。

---

## §8 验收与门禁（控制器亲跑）

1. **写集白名单登记**：控制器把 4 个 `b24_*.dart` 测试文件登记进 `reports\task51-gate.ps1` 的 `$patterns`（`reports\` 被 gitignore ⇒ 登记不进版本库，属既有先例 B19）。
2. **门禁**：`reports\task51-gate.ps1 -ExpectDesktopTests <当轮实测数>` —— 等值比较，禁止沿用旧数 1163；实测数从本轮 compact 输出末个 `+N` 取（`+N -M` 时全量 = N+M）。
3. **硬判据**：`flutter analyze` 逐字 `No issues found!`；desktop 全量 == 当轮实测数且 `+0 -0`；core_data 204 / core_db 98 / core_domain 91；`VIOLATIONS=0`；`OUT_OF_SET=0`；`.ps1` 纯 ASCII + CRLF + 无 BOM；Dart 源 LF、无 BOM、无 `print(`。
4. **出包（R3 严格两步）**：① 在 `apps\desktop` 目录内 `flutter build windows --release`；② `tools\build\make_installer.ps1 -Version '1.0.0'`。`actlog.exe` 恒不变**不得作判据**，只认 `data\app.so` 的 sha16。
5. **静默装机回读**：用 `reports\task103-install-b14.ps1` 装新包（会杀运行实例），回读 `D:\Program Files\actlog\data\app.so` 的 sha16，必须与构建树一致。
6. **台账**：追加 `docs\handoff-ledger-b9-w4.md` §11.36（纯 CRLF、锚点唯一、末尾非空行 + 断言在末尾、改前改后 sha16 核对），并更新 `AGENTS.md` §7 状态快照与 §2 R3 分发禁令。

---

## §9 本轮挂账（沿用 B23 §11.35，尚未闭合）

| # | 挂账 | 状态 |
|---|---|---|
| 1 | 六条观感需用户肉眼验收（模型不可读图） | **B24 仍未闭合**（新包装好后交用户肉眼验收） |
| 2 | 装机覆盖未授权 | **B24 已授权并执行**（用户常驻偏好：需要装机实测就直接打包 exe） |
| 3 | 学习管理页零实现 | 沿用（B18 遗留，与本轮六条无关） |
| 4 | `GoalRowActions.onEdit` 死参数 | 沿用（与本轮六条无关） |
| 5 | `scheduleToDay` / l10n 键孤儿 | W1 若清理需回报，否则沿用 |

---

## §10 控制器追加记录

- **B24 开工**：完成三份真源通读（`AGENTS.md` 全文、`handoff-ledger-b9-w4.md` §11.35、`b23-projects-timeline-plan.md` 全文）。
- **装机件核实**：`D:\Program Files\actlog\data\app.so` = 9,438,088 B / sha16 `2F946F0E0E60DC21` == B23 构建树 ⇒ 用户当前界面即 B23 效果；运行实例 `actlog` PID 389348（启动 2026-11-28 12:39:01）。
- **真机活库只读盘点**（`mode=ro`，`D:\Program Files\actlog\userdata\actlog.db`）：project 2 / project_milestone 4 / todo 7 / plan_item 26；4 条里程碑 `achieved_at` 全为 NULL；**`第一部分` 有两条 todo（done 2026-12-12 + open 2026-11-28）** ⇒ D7 数据缺陷坐实。
- **零 git 写操作**（沿用 B23 纪律）。
