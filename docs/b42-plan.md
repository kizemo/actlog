# B42 派工契约（2026-12-02）

> 本文件是 B42 批次**唯一实现契约**。所有 worker 必须先读本文件，再读源码。
> 真源：`AGENTS.md`（铁律 R1–R9）。控制器不得改 `apps\**` / `packages\**`（R1）。

---

## 0. 本批次目标（用户 2026-12-02 当轮原话，共四组）

**第 1 组 · 习惯管理页列表改造**
1. 已添加的习惯**去除小铅笔编辑图标**。
2. **点击习惯文本**可直接进入「就地编辑 + 保存」模式（与「目标」页一致）。
3. 列表中**显示习惯频次与计时单位**（如「1次 每天」），**同样可点击直接编辑**。
4. 添加「**打卡**」按钮，**不要使用复选框**。
5. 打卡按钮**前**显示**打卡进度**：如「1/3 日」；每周 5 次、本周打卡 2 次显示「2/5 周」。
6. 打卡数据**写入软件数据库**，并**供习惯管理页面下方的图谱调用**。

**第 2 组 · 图谱（完成记录 → 习惯记录）**
7. 「完成记录」改名为「**习惯记录**」。
8. 习惯的**文本标题调整到折线图上方**（当前图例在图下方）。
9. **日习惯以「日」为单位显示；周习惯以「周」为单位显示**。
10. 习惯**达标**与**不达标**用**不同颜色的标记**区分。

**第 3 组 · 日志页面右栏习惯列表**
11. 同样添加「打卡」按钮和**打卡进度**。
12. 点击打卡时，**在日志主页面的记录中回写对应标记**。

**第 4 组 · 左侧边栏导航**
13. 所有导航**文本左侧**添加**对应含义的图标**。
14. 导航中**新增「心态」**（本轮**只做占位**，页面设计下一轮做）。
15. 「待办池」改名「**待办**」；「学习管理」改名「**学习**」。

---

## 1. 写集表（R1 硬约束：写集外任何改动 = 违规）

### 控制器（root session，唯一能写下列路径的角色）
```
docs\b42-plan.md                （本文件）
docs\handoff-b42-20261202.md    （收口 handoff）
docs\relay.json                 （仅 notes_append，先 dry-run）
reports\**                      （门禁、取证脚本与产物）
AGENTS.md                       （§7 回填）
```
控制器**不得**改 `apps\**` / `packages\**` 任何文件。

### Worker A —— 数据层（`packages\**`）
```
packages\core_data\lib\src\repositories.dart       （HabitRepository 增补 API）
packages\core_data\test\b42_habit_checkin_count_test.dart   （新增）
```
> 允许新增 `packages\core_data\test\*.dart`；每新增一个文件，**必须在报告里列出绝对路径**，控制器要登记进门禁脚本 `$pkgAllowed` + `$patterns`。

### Worker B1 —— 导航外壳（第 4 组，`apps\desktop`）
```
apps\desktop\lib\src\widgets\shell\nav_rail.dart
apps\desktop\lib\src\widgets\shell\key_bar.dart
apps\desktop\lib\src\app.dart
apps\desktop\lib\src\pages\mood_page.dart          （新增：心态占位页）
apps\desktop\lib\src\l10n\parts\shell.dart
apps\desktop\lib\src\l10n\l10n_keys.dart            （B1 与 B2 重叠 ⇒ B1 先跑，B2 追加不改 B1 行）
apps\desktop\test\l10n_harness.dart                 （同上）
apps\desktop\test\b42_nav_icons_test.dart            （新增）
```

### Worker B2 —— 习惯 UI（第 1/2/3 组，`apps\desktop`）
```
apps\desktop\lib\src\pages\habit_manager_page.dart
apps\desktop\lib\src\pages\today_page.dart
apps\desktop\lib\src\widgets\habits\habit_completion_chart.dart
apps\desktop\lib\src\widgets\habit_checkin_strip.dart   （仅在与计数口径一致时改，见 C6）
apps\desktop\lib\src\l10n\parts\habit.dart
apps\desktop\lib\src\l10n\l10n_keys.dart               （B1 跑完后追加）
apps\desktop\test\l10n_harness.dart                      （B1 跑完后追加）
apps\desktop\test\b42_habit_manager_test.dart            （新增/改）
apps\desktop\test\b42_habit_chart_test.dart              （新增）
apps\desktop\test\b42_today_habit_checkin_test.dart      （新增）
```

### 串行规则（写集重叠必须串行）
- **第一棒**：A（packages）与 B1（导航）**可并行** —— 写集不相交。
- **第二棒**：B2 —— 依赖 A 的仓储 API，且与 B1 在 `l10n_keys.dart` / `l10n_harness.dart` 重叠 ⇒ **必须在 A、B1 都完成后开**。
- B2 在追加 `l10n_keys.dart` / `l10n_harness.dart` 时**只追加自己的行，不得回退或重排 B1 的行**。

---

## 2. 裁决（必须遵守；发现与源码冲突时以源码事实回报，不得臆造字段名）

### C1 打卡计数落库（不动 schema）
- 复用 `habit_checkin` 既有列：`value REAL DEFAULT 1` + `UNIQUE (habit_id, date)`。
- **禁止**改 `docs\schema_v1.sql`（冻结件，14 表）、**禁止**改既有具名 CHECK、**禁止**新增列或新表。
- 计数语义：**同习惯同一天只有一行**，该行的 `value` = 当天已打卡次数。
- A 需在 `HabitRepository` 增补下列 API（**命名可微调，语义必须一致**）：
  - `incrementCheckin({required habitId, required date})` → 该 (habit,date) 的 `value` +1，返回新值；无行则新建 `value=1`。
  - `decrementCheckin({required habitId, required date})` → `value` -1，**下限 0**；无行则返回 0 且不写库。
  - `checkinCount({required habitId, required date})` → 读当日 `value`（默认 0）。
  - `checkinCountInRange({required habitId, required from, required to})` → 区间内 `value` 之和（**周口径**用，闭区间）。
- 墓碑注意：既有 `upsertCheckin` 会**复活墓碑行**；increment 必须走同一条 upsert 路径，不得另写裸 SQL 绕过软删语义。
- 既有 `upsertCheckin` 的 `value` 参数是**覆盖**语义 ⇒ 底部卡带（`HabitCheckinStrip`）勾选时**不得**把已累加的 count 重置为 1（见 C6）。

### C2 打卡进度语义（格式必须逐字一致）
- **分母**：该习惯在当前周期的目标次数。
  - 日频习惯 → 当天的目标次数（字段以 `HabitData` 实际为准：可能是 `targetCount`，**必须读代码确认**）。
  - 周频习惯 → 每周目标次数（可能是 `weeklyN` / `frequencyTimes` 一类，**必须读代码确认**）。
  - **不得臆造字段名**；若 `HabitData` 里没有能直接取到「每周 N 次」的字段，必须在报告里说明并采用现有 `_frequencyLabel()` 所用的同一数据源推导。
- **分子**：
  - 日频 → **今天**该习惯的 `value`。
  - 周频 → **本周（周一 ~ 周日）**该习惯所有行 `value` 之和。
- **文案格式**：`<分子>/<分母> 日` 或 `<分子>/<分积> 周` —— 分子分母之间**无空格**、分母与单位之间**有一个空格**。
  - 正确示例：`1/3 日`、`2/5 周`、`0/3 日`、`3/3 日`。
  - **错误示例**：`1 / 3 日`、`1/3天`、`1/3 次`、`1/3 日（今天）`。
- **位置**：打卡按钮**前面**（同一行，左边进度、右边按钮）。

### C3 图谱（完成记录 → 习惯记录）
- 区块标题改为「**习惯记录**」（走 l10n，不硬编码中文）。
- **习惯文本标题移到折线图上方**：当前图例在图**下方**（`Wrap(key: habit-chart-legend)`）⇒ 改为图**上方**，且每条 series 的**文本标题**（习惯名）必须可见。
- **分桶单位**：
  - 日频习惯 → 按「**日**」分桶。
  - 周频习惯 → 按「**周**」分桶（**周一为周起点**）。
  - 每条线的桶宽由**该习惯自身的频次**决定，不再由全局 `rangeDays` 一刀切。
  - 多条线桶宽不同时，必须仍能对齐到同一时间轴；无法对齐时至少保证每条线自洽，并在图例中标注单位。
- **达标判定**：桶内累计 `value` ≥ 该习惯该周期目标次数 ⇒ **达标**。
- **达标 / 未达标用不同颜色的标记区分**：数据点标记颜色 + 图例都要能区分。
  - 颜色**只取** `apps\desktop\lib\src\theme\theme_tokens.dart` 既有 token；**禁止**引入第三方依赖；禁止引入新色板。
- 图谱数据源必须来自 **C1 的数据库计数**（`habit_checkin.value`），不是 UI 内存态。

### C4 就地编辑（范式照抄「目标」页）
- 参考实现：`apps\desktop\lib\src\widgets\goal_week_table.dart` 的 `_titleCell`（约 350 行起）与 `goal_blueprint_matrix.dart` 的 `_inlineEditor`。
- 范式要点：**页面持有** `editingId` + `TextEditingController` + `FocusNode`；命中 `editingId` 时渲染 `TextField`；**Esc 取消、回车 / 失焦提交**。
- 习惯管理页需要两个可点编辑的文本：
  1. **习惯名称** → 进入编辑 → 保存写库。
  2. **频次 / 单位文本**（如「1次 每天」）→ 进入编辑 → 保存写库（至少可改「次数」与「单位/频次」）。
- 编辑态必须有**可断言的 Key**（如 `habit-manager-name-edit-<id>` / `habit-manager-freq-edit-<id>`），便于 widget 测试定位。
- **删除**铅笔图标：移除 `IconButton(Icons.edit_outlined)`（原 key `habit-manager-edit-<id>`）。删除后**不得**有其它等价的「进编辑弹窗」入口顶替它（弹窗式 `_HabitEditorDialog` 若保留，只能作为「添加」用；名称/频次的**修改**必须走就地编辑）。

### C5 打卡 UI（不用复选框）
- 用**按钮**（建议文案「打卡」）表达打卡动作，**禁止** `Checkbox` / `LedgerCheckbox`。
- 按钮左侧显示 C2 的进度文案。
- 建议带一个小的「撤销」以便误点回退（worker 可选，但不得影响主判据）。
- 建议 Key：`habit-manager-checkin-<id>`（按钮）、`habit-manager-progress-<id>`（进度文案）、`today-habit-checkin-<id>`、`today-habit-progress-<id>`。

### C6 日志页右栏（`HabitOverviewPanel`）
- 右栏习惯列表加**同样**的「打卡」按钮 + 进度（与习惯管理页口径一致、同一个 provider）。
- 点击打卡 → 写库（同 C1）→ **主页面面的记录中回写对应标记**：
  - 主区必须能显示「今日已打卡」的习惯标记（例如今日记录 / 时间轴里出现带 habit id 的可识别标记）。
  - 主区标记必须是**读**同源数据（`habitCheckinsProvider`）得到的**回显**，不得引入第二个写入点。
- 当前源码注释写「勾选动作只有卡带一处」，本轮**允许两个写入点**（右栏按钮 + 底部卡带），但**两处显示的计数必须一致**：
  - 底部卡带勾选**不得**把已累加的 `value` 重置为 1；
  - 底部卡带取消**不得**抹掉其它来源的计数。

### C7 导航（第 4 组）
- 每个导航项**文本左侧**加**语义对应**的 Material 图标；图标彼此**不得重复**（建议：今日 `today`、待办 `checklist`、习惯 `repeat`、蓝图 `architecture`、目标 `flag`、项目 `folder`、学习 `school`、日历 `calendar_month`、心态 `self_improvement`）。
- **新增「心态」**导航项 → **占位页**：新建 `apps\desktop\lib\src\pages\mood_page.dart`，显示标题「心态」+ 一句占位说明（下一轮做页面设计）。占位页**不得**复用 `MoodSection`（那是日志页内的区块，与本轮占位页是两回事）。
- 「待办池」→「**待办**」；「学习管理」→「**学习**」（改 l10n 取值即可，**不要**改 Key 名）。
- 导航项由 8 → 9 ⇒ **快捷键与键帽必须同步**：`key_bar.dart` 的 `Ctrl+1…N` 键帽、`app.dart` 的 `_NavIntent` 与数字映射。
- 9 项 + 底部设置行在常用窗口高度下**不得溢出**（必要时让导航区可滚动）。

### C8 l10n 登记规则（漏一处就红）
新增任何 getter 必须**同时**改四处：
1. `apps\desktop\lib\src\l10n\l10n_keys.dart` —— 加常量 **且** 在 `byGetter` 加一行；
2. `apps\desktop\test\l10n_harness.dart` —— 在 `l10nAccessors` 加一行；
3. 中英文取值 —— 走既有 `l10n/parts\*.dart` 结构；
4. **`apps\desktop\test\l10n_base_test.dart` 的硬编码计数** —— 该文件里有
   `expect(L10nKeys.byGetter.length, 731)` / `expect(l10nAccessors.length, 731)` /
   `expect(all.length, 801)`（另有 `byListGetter.length == 6`、`byMethod.length == 64`）。
   新增 getter 后这三个数必须**同步改**，否则 `l10n_base_test.dart` 必红。
   ⇒ 该文件必须列入写集。

---

## 3. 验收判据（worker 自验 + 控制器复验）

### 3.1 静态
- 四个包 `flutter analyze` / `dart analyze` 输出**逐字** `No issues found!`。
- Dart 源：**LF、无 BOM**。`.ps1`：**纯 ASCII、CRLF、无 BOM**（中文用 `[char]0x....`）。

### 3.2 测试（**实测值精确等值**，`-ExpectDesktopTests` 只能用实测数）
基线（B41 门禁读数 `reports\task51-gate\summary.txt`）：
```
desktop 1332 / core_data 293 / core_db 152 / core_domain 94
```
- `apps\desktop`：`1332 + 本批次新增用例数`（精确等值）。
- `packages\core_data`：`293 + 本批次新增用例数`（精确等值）。
- `core_db` 152 / `core_domain` 94：**不变**（除非确有必要改动，报报告说明）。
- ⚠️ 静态扫 `testWidgets(` 得出的数 **不等于** 运行期用例数，**不可**当判据。

### 3.3 功能判据（本批次必须新增的测试覆盖）
| 判据 | 断言要点 |
|---|---|
| 习惯管理行 | 无 `habit-manager-edit-*` 铅笔节点；有 `habit-manager-checkin-*` 按钮；有 `habit-manager-progress-*` 且文案形如 `N/M 日` / `N/M 周` |
| 就地编辑 | 点名称文本 → 出现 `habit-manager-name-edit-*` TextField → 输入 → 回车 → 库中名称已变 |
| 频次就地编辑 | 点频次文本 → 出现 `habit-manager-freq-edit-*` → 保存 → 库中频次已变 |
| 计数落库 | 打卡 2 次 → `habit_checkin` 该行 `value == 2`；撤销 → `value == 1` |
| 周口径进度 | 构造「每周 5 次」习惯，本周打 2 次 → 文案 `2/5 周` |
| 图谱 | 标题为「习惯记录」；图例/习惯文本标题在图**上方**；日频按日桶、周频按周桶；达标与未达标标记**颜色不同** |
| 右栏打卡 | 点 `today-habit-checkin-<id>` → 库中 `value` 增加 → 主区出现该习惯的今日标记 |
| 导航 | 9 项，每项文本左侧有图标节点；文案含「待办」「学习」「心态」；不含「待办池」「学习管理」 |
| 心态占位 | 点「心态」→ 占位页可达且显示标题「心态」 |
| l10n | `l10n_base_test.dart` 键数 == getter 数 |

### 3.4 门禁（控制器亲跑）
```
& pwsh -NoProfile -ExecutionPolicy Bypass -File F:\soft\00selfmade\practilog\reports\task51-gate.ps1 -ExpectDesktopTests <实测值>
```
期望：`GATE_VERDICT=PASS` / `GATE_FAILURES=0` / `VIOLATIONS=0` / `OUT_OF_SET=0` / `PS1_ASCII_VIOLATIONS=0`。
- 控制器必须先把 `apps\desktop\build\test_cache\build` **改名挪走**（脚本自动做）。
- **PASS 轮没有 `FAIL_ITEM` 行** ⇒ 提取前先判空（坑 164）。
- 控制器必须把 B42 新增文件登记进 `$patterns`（**`$patterns` 不是 `$pkgAllowed`**；`packages\` 下新文件两处都要登记）。

### 3.5 打包态证据（控制器收口阶段做，worker 不做）
- 出包 `1.2.7` → 装机 → 真机取帧，证明：导航 9 项图标、「待办」「学习」「心态」文案、习惯管理页打卡按钮 + 进度、图谱「习惯记录」。
- `release\` 顶层**只允许 1 个可分发 exe**（R3）。

---

## 4. 工具坑（worker 必读）

1. **只用绝对路径**、**不 `Set-Location`**、不 `Push-Location` + 相对路径写文件（安全策略会拦）。
2. **`flutter` 命令**：`& 'F:\soft\flutter\flutter\bin\flutter.bat'`；需在**同一进程内**设镜像：
   ```powershell
   $env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
   ```
3. **一次只跑一套 `flutter test`** —— 并发跑两套会互相杀 dart 编译 isolate（报 `Connection closed before test suite loaded`）。
4. 跑测试前把 `apps\desktop\build\test_cache\build` **改名挪走**（`Move-Item`，不删），否则 OS Error 183 挂死。
5. `flutter analyze` 在 `apps\desktop` 内跑；三个纯 Dart 包在各自包目录内跑。
6. **`.ps1` 纯 ASCII + CRLF + 无 BOM**；中文用 `[char]0x....` 构造。
7. `edit` 工具一次调用只吃一组 `old_string`/`new_string`；同一文件多处改动**分次调用**，改完 `grep` 逐处复核。
8. 仓库根逐字符比对：`F:\soft\00selfmade\practilog`（`00selfmake` 少 d / `practilog.superpowers` 多点 = 历史事故）。
9. 不删文件：需要「删」就 `Move-Item` 改名归档。
10. 不碰 `docs\schema_v1.sql`；不新增 `schedule_type` 取值；不改既有具名 CHECK。

---

## 5. 派工书（三份，逐字下发）

### 5.1 Worker A（数据层）
> 你是 B42 批次的 Worker A，写集**仅限** `packages\core_data\lib\src\repositories.dart` 与你在 `packages\core_data\test\` 下新增的测试文件。**不得**改 `apps\**`、其它 `packages\**` 文件、`docs\`、`reports\`。
>
> 任务：按 `F:\soft\00selfmade\practilog\docs\b42-plan.md` 的 **C1** 给 `HabitRepository` 增补打卡计数 API（increment / decrement / count / count-in-range），复用 `habit_checkin.value` 承载「当天已打卡次数」，**不得**改 schema、不得改既有 CHECK。
>
> 硬约束：`UNIQUE (habit_id, date)` ⇒ 同一天只有一行；increment 必须走既有 upsert 路径（注意墓碑行会被复活）；decrement 下限 0。
>
> 自验：`packages\core_data` 全量用例 = **293 + 你新增的用例数**（实测值精确等值）；`dart analyze` 逐字 `No issues found!`；core_db / core_domain 用例数**不变**。
>
> 交付报告必须包含：① 新增/修改文件的**绝对路径清单**（控制器要登记门禁）；② 新增 API 的**精确签名**；③ 自验的**实测用例数**与 analyze 原始输出末行；④ 你对「每周 N 次」字段来源的**结论**（用了哪个字段 / 如何从 `HabitData` 推导），供 B2 直接使用。

### 5.2 Worker B1（导航外壳）
> 你是 B42 批次的 Worker B1，写集**仅限** `docs\b42-plan.md` §1 的 Worker B1 段所列文件。**不得**改 `apps\desktop\lib\src\pages\habit_manager_page.dart` / `today_page.dart` / `widgets\habits\habit_completion_chart.dart` / `widgets\habit_checkin_strip.dart`，**不得**改 `packages\**`。
>
> 任务：按 `F:\soft\00selfmade\practilog\docs\b42-plan.md` 的 **C7 + C8** 完成第 4 组：
> ① 9 项导航每项文本左侧加语义对应且互不重复的 Material 图标；
> ② 新增「心态」导航项 + 占位页 `apps\desktop\lib\src\pages\mood_page.dart`（只占位，下一轮做页面设计；**不得**复用 `MoodSection`）；
> ③ 「待办池」→「待办」、「学习管理」→「学习」（改 l10n 取值，不改 Key 名）；
> ④ 快捷键与键帽（`key_bar.dart` / `app.dart` 的 `_NavIntent` 与数字映射）同步到 9 项；
> ⑤ 导航区在常用窗口高度下不溢出。
>
> 新增 l10n getter **必须**三处同改（`l10n_keys.dart` 常量 + `byGetter`、`test\l10n_harness.dart` 的 `l10nAccessors`、取值）。
>
> 自验：`apps\desktop` 全量用例 = **1332 + 你新增的用例数**（实测值精确等值）；`flutter analyze` 逐字 `No issues found!`；新增 `apps\desktop\test\b42_nav_icons_test.dart` 覆盖「9 项 + 图标 + 新文案 + 心态页可达」。
>
> 交付报告必须包含：① 新增/修改文件绝对路径清单；② 图标 ↔ 导航项对照表；③ 快捷键映射表；④ 实测用例数与 analyze 末行。

### 5.3 Worker B2（习惯 UI，第二棒）
> 你是 B42 批次的 Worker B2，写集**仅限** `docs\b42-plan.md` §1 的 Worker B2 段所列文件。**不得**改 `apps\desktop\lib\src\widgets\shell\nav_rail.dart` / `key_bar.dart` / `app.dart` / `pages\mood_page.dart`，**不得**改 `packages\**`。
>
> 前置条件（未满足就停）：Worker A 已完成（仓储计数 API 可用）、Worker B1 已完成（`l10n_keys.dart` / `l10n_harness.dart` 已含 B1 的行）。你在这两个文件上**只追加**，**不得**回退或重排 B1 的行。
>
> 任务：按 `F:\soft\00selfmade\practilog\docs\b42-plan.md` 完成第 1/2/3 组，严格遵守 C2 / C3 / C4 / C5 / C6：
> ① 习惯管理页：去铅笔图标、名称与频次两处就地编辑（范式照抄 `goal_week_table.dart` 的 `_titleCell`）、显示「频次 + 单位」（如「1次 每天」）、加「打卡」按钮 + 按钮左侧进度文案（`N/M 日` / `N/M 周`）、**不用复选框**；
> ② 图谱：「完成记录」→「习惯记录」、习惯文本标题移到折线图**上方**、日频按日桶 / 周频按周桶（周一起点）、达标与未达标**不同颜色标记**（颜色只取 `theme_tokens.dart` 既有 token）、数据来自数据库计数；
> ③ 日志页右栏 `HabitOverviewPanel`：同样打卡按钮 + 进度，点击写库，**主页面面的记录中回写对应标记**（读同源数据回显，不引入第二个写入点）；底部卡带不得把已累加的 `value` 重置。
>
> 自验：`apps\desktop` 全量用例 = **1332 + 本批次新增用例数**（实测值精确等值，注意含 B1 的新增）；`flutter analyze` 逐字 `No issues found!`；新增/改写测试覆盖 §3.3 表中全部「习惯管理行 / 就地编辑 / 计数落库 / 周口径进度 / 图谱 / 右栏打卡」六项。
>
> 交付报告必须包含：① 新增/修改文件绝对路径清单；② 实测用例数与 analyze 末行；③ 「日/周」判定实际用了哪个字段；④ 达标/未达标两色的 token 名。

---

## 6.5 补充裁定（探子回报后补，**优先级高于上文冲突处**）

### §6.5.1 源码事实订正（探子逐字核实）
- `HabitData` / `HabitCheckinData` 实际定义在 **`packages\core_db\lib\src\connection.g.dart`**（drift 生成），core_data 侧只是引用。
- `day_grid.dart` 实际路径是 `apps\desktop\lib\src\widgets\timeline\day_grid.dart`。
- **就地编辑范式本体在 `apps\desktop\lib\src\pages\goals_month_page.dart`**（`_startTitleEdit` / `_cancelTitleEdit` / `_submitTitleEdit`，`:85-92` 持 `_editingId` + `_titleEditing` + `_titleFocus`，`:682-714` 渲染 `TextField`，key `goal-month-title-edit-<id>`，Esc 取消 / 回车提交）；`goal_blueprint_matrix.dart` 是「失焦即提交 + IME 保护」变体。**`goals_page.dart` 本体没有就地编辑**（它只是页签容器）。
- `HabitCheckinStrip`（`apps\desktop\lib\src\widgets\habit_checkin_strip.dart`）与 `habit_section.dart` 的 `HabitSection` **在生产代码中都没有挂载点**（B2 起迁出今日页；`ledger_dock_test.dart` 还断言「任何页面都不挂 HabitCheckinStrip」）⇒ **C6 里「底部卡带不得重置计数」在生产链路上不成立**，B2 **不必**改 `habit_checkin_strip.dart`（写集里那一条可不动）。
- 习惯的现行交互落点是 `apps\desktop\lib\src\pages\habits_page.dart`（`HabitsPage`）与右栏 `HabitOverviewPanel`；**本批次的「习惯管理页」= `habit_manager_page.dart`（`HabitManagerPage`，导航 id `habit_manager`）**。
- `l10n/parts\habit.dart` 的 `habitManagerChartTitle` 中文现值 **「完成记录」**、英文 `Completion history` ⇒ 第 2 组改名是**改取值**，不需要新 key。
- 导航文案 getter 现值：`shellNavInbox` = 「待办池」、`shellNavLearning` = 「学习管理」 ⇒ 改名同样是**改取值**，不改 Key 名。

### §6.5.2 导航顺序与快捷键裁决（覆盖 C7 的未定义处）
- 「心态」**追加为第 9 项**，排在「日历」之后、底部「设置」行之前 ⇒ 导航显示序 = 日志 / 待办 / 习惯 / 蓝图 / 目标 / 项目 / 学习 / 日历 / 心态。
- 快捷键：沿用既有「显示序 ≠ 快捷键序」的既有约定 ⇒ **新项 = `Ctrl+9`**（现有 digit1…8 映射**一字不动**：1=today 2=inbox 3=blueprint 4=goals 5=projects 6=learning 7=calendar 8=habit_manager）。
- 键帽文案 `'Ctrl+1…8'` → **`'Ctrl+1…9'`**，共两处：`key_bar.dart` 的常量 `kShellKeyHints` 与运行时 `shellKeyHintsFor(t)`。

### §6.5.3 导航 8→9 会被打红的既有测试（Worker B1 必须同步更新）
以下文件断言了「8 项导航 / `Ctrl+1…8` / 「学习管理」文案」，B1 跑全量时若红，**按新事实更新断言**（9 项、末项 `mood`、`Ctrl+1…9`、「待办」「学习」），不要为了让红变绿而改回旧文案：
```
apps\desktop\test\b16_nav_learning_test.dart        （8 项 / id 序 / zh 标签 / en 序 / 点击落点）
apps\desktop\test\b17_nav_seven_test.dart            （8 项 / kShellKeyHints.length==10 / 'Ctrl+1…8'）
apps\desktop\test\b41_habit_manager_test.dart         （:480-599 导航 8 项 / Ctrl+8 落点 / 8 项文案）
apps\desktop\test\b41_nav_no_number_test.dart        （7 项标签 / 无 01-08 序号）
apps\desktop\test\task64_nav_gear_test.dart           （8 项 / last.id=='calendar' / kShellKeyHints.length==10）
apps\desktop\test\shell_key_hints_test.dart           （'Ctrl+1…8' / length 10）
apps\desktop\test\shell_key_bar_test.dart             （'Ctrl+1…8'）
apps\desktop\test\nav_shortcut_test.dart              （:159 「Ctrl+5 项目 / Ctrl+6 学习管理 / …」文案）
apps\desktop\test\task61_l10n_shell_test.dart         （遍历导航 label）
apps\desktop\test\l10n_base_test.dart                （731 / 801 / byListGetter / byMethod 硬编码计数）
```
> **写集归属**：`b41_habit_manager_test.dart` 里**导航相关**的断言归 B1；**习惯页功能**断言归 B2 ⇒ B2 **不得**改 `b41_habit_manager_test.dart`（B2 的习惯页新测试一律放新文件 `b42_habit_manager_test.dart`）。

---

### §6.5.4 Worker A 已交付的**确切 API**（B2 直接调用，勿再猜）
写在 `packages\core_data\lib\src\repositories.dart` 的 `HabitRepository`（:1786–1883）：
```dart
Future<double> checkinCount({required String habitId, required String date});
Future<double> incrementCheckin({required String habitId, required String date});
Future<double> decrementCheckin({required String habitId, required String date});
Future<double> checkinCountInRange({required String habitId, required String from, required String to});
```
- 返回类型统一 **`double`**（`value` 是 REAL 列）⇒ 显示时自行取整（`count.toInt().toString()`）。
- `incrementCheckin`：无活行 ⇒ `upsertCheckin` 新建 `value=1`；墓碑在同一 upsert 路径复活、行 id 稳定；有活行 ⇒ `value+1` 且保留 `status`/`note`。
- `decrementCheckin`：无活行 ⇒ 返回 0 且**不写库**；有活行 ⇒ `value-1` **下限 0**；减到 0 **保留该行**（不软删）。
- `checkinCountInRange`：**闭区间** `[from..to]` 求和，只算活行；`from > to` 返回 0。
- A 自验：`core_data` 实测 **312** 例全过（基线 293 + 新增 19），`dart analyze` 逐字 `No issues found!`。

### §6.5.5 「每周 N 次」的**权威字段结论**（A 实测，覆盖 C2 的模糊表述）
> **用 `HabitData.frequencyUnit` + `HabitData.frequencyTimes`；不要用 `weeklyN`。**
> - `frequencyUnit == HabitFrequencyUnit.day` ⇒ 日口径：目标次数 = `frequencyTimes`，实际 = `checkinCount(habitId, today)`。
> - `frequencyUnit == HabitFrequencyUnit.week` ⇒ 周口径：目标次数 = `frequencyTimes`，实际 = `checkinCountInRange(habitId, mondayOf(today), mondayOf(today)+6天)`。
> - `weeklyN` 是**排程间隔/每周指定几天**（`scheduleType='weekly_n'` 语义），**不是**「每周目标 N 次」—— 用它是最容易踩错的地方。
> - **兜底（B2 决定）**：`frequencyUnit == null` 或 `== month` 时**退化按「日」口径展示**（分母取 `frequencyTimes`，分子取今日计数）。

---

## 6. 状态

- 本批次编号 **B42**，版本号 **1.2.7**。
- B41 遗留 **D1**（底部齿轮行打包态像素未闭合）**未闭合**；B42 不宣称 D1 已验收。
- 本轮**不执行**站内替换 / GitHub Release / `git tag`（需当轮明确授权）。
- `git commit` + `git push`（直连、英文 subject）已获授权，由控制器在收口时执行。


## 7. 进度快照（控制器持续回填）

- 2026-12-02 16:30 探子完成源码勘查，本文件 §6.5 为补充裁定（优先级最高）。
- 2026-12-02 16:45 Worker A 交付：`packages\core_data\lib\src\repositories.dart` 新增 4 个打卡计数 API；新增 `packages\core_data\test\b42_habit_checkin_count_test.dart`（19 例）；`core_data` 实测 312 例全过（基线 293）；`dart analyze` 逐字 No issues found!。
- 2026-12-02 17:05 Worker B1（导航外壳）仍在迭代全量 `flutter test`，已连续修正既有导航断言（b17 / b37 / b38 / task46 等）。B2 按 §1 串行规则等待 B1 终态后再开。
- Worker B2 派工补充（覆盖 §5.3 的两处笔误，其余条款不变）：
  1. 就地编辑范式照抄 `apps\desktop\lib\src\pages\goals_month_page.dart`（`_startTitleEdit` / `_cancelTitleEdit` / `_submitTitleEdit`，持有 `_editingId` + `_titleEditing` + `_titleFocus`，渲染 key `goal-month-title-edit-<id>`，Esc 取消 / 回车提交），**不是** `goal_week_table.dart` 的 `_titleCell`。
  2. B2 **不必**改 `apps\desktop\lib\src\widgets\habit_checkin_strip.dart`（该组件生产代码无挂载点，见 §6.5.1）。
- B41 遗留 D1（底部齿轮行打包态像素）仍未闭合；B42 不得宣称已验收。

### §7.1 Worker B1 交付回执与写集追认（控制器裁定，2026-12-02 17:20）

> 本节追认与 §1 写集表**等效**；与 §1 / §5 冲突时以本节为准。

- B1 实测：`flutter analyze` 末行逐字 `No issues found! (ran in 9.5s)`；desktop 全量 `flutter test --reporter compact` 末行逐字 `02:56 +1339: All tests passed!`；**1339 = 基线 1332 + B1 新增 7**（`b42_nav_icons_test.dart` 6 例 + `nav_shortcut_test.dart` 1 例 `Ctrl+9`）。
- B1 三轮日志归档为 `reports\b42-b1-test.out.txt` / `b42-b1-test2.out.txt` / `b42-b1-test3.out.txt`（原名 `b42b1-*` 不匹配门禁白名单 `reports/b42-*`，已按 R4 改名归档，**未删除**）。
- **写集追认（7 个文件）**：导航项数量/文案变化必然连带前 4 个既有测试；版本号 1.2.7+8 必然连带后 3 个版本守卫测试。
  | 文件 | 追认理由 |
  |---|---|
  | `apps\desktop\test\shell_nav_rail_test.dart` | 断言 8 项导航 + 旧文案 |
  | `apps\desktop\test\nav_rail_footnote_test.dart` | 断言 8 项 + 几何锚点 |
  | `apps\desktop\test\ledger_dock_test.dart` | `tap('待办池')` |
  | `apps\desktop\test\ledger_shell_integration_test.dart` | `tap('待办池')` |
  | `apps\desktop\test\b38_learning_alignment_test.dart` | 版本守卫钉死 `1.2.6+7` |
  | `apps\desktop\test\b37_learning_display_test.dart` | 同上 |
  | `apps\desktop\test\task46_font_version_test.dart` | 同上 |

- **门禁预检（控制器按门禁自身匹配逻辑实跑，2026-12-02 17:18）**：工作树 55 个变更路径 ⇒ **OUT_OF_SET=0、PACKAGES_TOUCHED=0**（`docs/relay.json` / `docs/relay/*` 命中门禁 `$excluded`，属台账链资产，不随批次提交）。
- **B2 写集追加授权**：`apps\desktop\test\b41_habit_manager_test.dart` 的**习惯页功能段**（B2 去铅笔 / 就地编辑 / 打卡会打红 B41 原断言；若不打红则该段保持原样）。B1 已写好的**导航段**断言一字不得回退。B2 的新用例一律另放 `b42_*` 新文件。
- **B2 的 `reports\` 授权**：仅 `reports\b42-b2-*.out.txt`（放测试日志）。
- B2 已开棒（2026-12-02 17:16），写集与 B1 不重叠；`flutter test` 全程单实例，禁止并发。
