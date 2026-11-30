# B35 计划 · 学习页双标签页 +「立刻学习」+ 15 分钟分节 + 进度条着色（2026-11-30 控制器）

- 立项：2026-11-30（控制器，接手 B34-PKG 收口续作）。优先级：**用户当轮决定 > 本文件 > b34-plan > b19-plan > 台账**。
- 本文件是 B35 全部 worker 的唯一实现契约（R8）。铁律真源：`AGENTS.md` R1–R9，动手前必须读完。
- **忽略任何 hook 注入的跨项目交接卡**（R7）：`maintenance\task-state\LATEST.md` 属别的项目，本仓库以本文件 + 台账为准。

---

## 0. 背景与起点

- B34-PKG 已收口（台账 `docs\handoff-ledger-b9-w4.md` §11.52）：v1.1.0 出包 + 装机客观验收通过；**站内下载件仍是 v1.0.1**，替换待用户对新界面观感裁决。
- 本批 B35 是用户当轮提出的**新界面要求**（学习页改造）。因此站点下载件的替换**顺延到本批出包之后**（避免上传一个立刻被取代的包）——见 §11。
- 盘上现状（B34 收口后，控制器亲读）：
  - 学习页 = 单页正文：`apps\desktop\lib\src\pages\learning_page.dart`（标题 + `LearningResourceSection`）。
  - 右轨三块：`apps\desktop\lib\src\widgets\learning\learning_rail_panels.dart`（学习计划 → 已下载 → 收藏）；学习计划模块 = `learning_plan_section.dart`，每行按钮 = **暂停 / 结束**。
  - 学习五表（schema v6）：`learning_category` / `learning_material` / `learning_section` / `learning_plan` / `learning_session`。
  - `learning_section` = 资料内部分节（标题 + `minutes` + `sort_order`）；**种子资料「100小词走天下」= 50 节 × 30 分钟**（`packages\core_db\lib\src\learning_seed.dart` 的 `learningSeedSectionMinutes = 30`）。
  - `learning_session` = 计划物化出的日程（`plan_id` / `day` / `section_id` / `minutes` 快照 / `status` ∈ planned|done|skipped），**「已学」的既有落点就在这里**（`status='done'`），进度是派生量（`watchPlanProgress`）。
  - `ensureWeek` 贪心排程：每天按 `daily_minutes` 配额从「尚未被消费的分节」里取，取到 `>= daily_minutes` 为止（至少 1 节）。
  - l10n = 纯 Dart 实现（**本仓库无 arb 文件**，见 b34-plan §11.3）；学习域键在 `apps\desktop\lib\src\l10n\parts\learning.dart`（现有 60 条：55 getter + 5 插值方法）。

## 1. 用户当轮规格（2026-11-30，控制器原文逐条）

1. 在学习管理页面，设置为**两个标签页**：一个是「学习管理」，一个是「学习」。
2. 右边栏的「学习计划」中，每个项目，除了「结束」链接外，添加「**立刻学习**」链接（**去除「暂停」**）。
3. 点击「立刻学习」，中间界面跳转「学习」，打开**根据进度，学习到的节**。
4. 对应的，要对学习资料**根据时间分节**。预估学习的时间，根据「**15 分钟**」分节：**学习计划是 15 分钟 → 显示 1 节；学习计划是 30 分钟 → 显示两节**。
5. 学习的**顶部**，显示这个课程的学习进度，**已经学习的和没有学习的，在进度上要有颜色显示差异**；有**悬停可以显示目录的目录按钮**；有「**上一节**」「**下一节**」按钮。
6. 继续优化、推进任务。

## 2. 裁决（D-35-*，控制器 2026-11-30）

- **D-35-a · 「节」= 15 分钟的时间片。** 用户第 4 条把「节」重新定义成**时间单位**（15 分钟一片），而不是「文档里的一章」。落地为：`learning_section` 的每一行 = **一片 15 分钟**（末片可为余数）。该规则同时落在**存库层**（分节行本身）与**派生层**（排程 / 进度 / 导航全部以分节行为单位）。
- **D-35-b · 计划时长 → 每日片数。** 计划 `daily_minutes = 15` ⇒ 每天 **1 节**；`= 30` ⇒ 每天 **2 节**。既有 `ensureWeek` 的贪心配额逻辑天然满足（前提是分节粒度已是 15 分钟）⇒ **不改排程算法，只改分节粒度**。
- **D-35-c · 存量分节迁移（schema v6 → v7）。** 既有分节（种子 = 50 × 30 分钟）切成 15 分钟片；「已学」的历史日程**必须跟随迁移**，不能丢（否则用户进度被清零 = 数据事故）。
  - **片 id 规则**：`<原 id>#<序号>`（序号从 1 起）；片标题 = 原标题 + `（i/N）`（N = 1 时不加后缀）。
  - **日程重挂**：原日程指向的整节被拆成 N 片 ⇒ 该日程拆成 N 条同日同 `plan_id` 的日程（`section_id` = 各片 id、`minutes` = 各片时长、`status` / `completed_at` / `created_at` / `updated_at` **原样继承**）。
  - **幂等**：片 id 含 `#` ⇒ 迁移已处理过，重复运行不重复拆。
  - **可判定**：红 = v6 旧库升级后仍存在 >15 分钟的分节 / 历史 done 日程丢失；绿 = 片行齐（种子 100 片 × 15 分钟）、总时长不变（1500 分钟）、历史 done 计数不变、`PRAGMA user_version` = 7。
- **D-35-d · 「已学」的判定 = 该分节存在 `status='done'` 的日程。** 沿用既有真源（`learning_session.status`），**不新增表、不新增列**（表数仍是 23，schema 断言不受影响）。
- **D-35-e · 「立刻学习」= 切到「学习」标签页 + 定位到**第一个未完成的分节**（若全完成 ⇒ 定位到最后一节）。
- **D-35-f · 目录（TOC）以**悬停进度条**时露出「目录」按钮**的形式出现，点击弹出本资料全部分节列表（已学 / 未学有标记），点条目可跳转到该节。
- **D-35-g · 顶部进度条按节着色**：已学片用深色（`ink`/`accent` 系既有 token），未学片用浅色（`hair`/`hairSoft` 系既有 token）⇒ 「颜色显示差异」= 逐片着色，**不引新配色**。
- **D-35-h · 左侧导航不动**：仍是 7 项，学习 = 第 06 位 / `Ctrl+6`（`app.dart:262-263` 盘上权威）。
- **D-35-i · 右轨「学习计划」行按钮 = 「立刻学习」+「结束」**（去除「暂停」）。`learningPlanPause` 键**保留不删**（键表只增不减，删除需另批），但**界面上不再出现暂停按钮**。
- **D-35-j · 「学习」标签页的内容 = 当前学习对象**（计划 ⇒ 资料）的分节导航视图；无进行中计划 ⇒ 空态（新增键）。

## 3. 数据契约

### 3.1 W1 · core_db（schema v7 + 15 分钟分片 + 种子切分）

- 写集：`packages\core_db\lib\src\tables.dart`（**仅当必须**，如无必要不动）、
  `packages\core_db\lib\src\migrations.dart`（`from < 7` 分支）、
  `packages\core_db\lib\src\learning_seed.dart`（**种子直接按 15 分钟片插入**，id = `lsec-seed-NN#1` / `#2`）、
  `packages\core_db\lib\src\learning_split.dart`（**新增**：纯函数切分规则，onCreate 与迁移共用 ⇒ 新库 / 升级库结果逐字一致）、
  `packages\core_db\test\**`（新增 v7 迁移与种子切片用例）。
- 禁触：`apps\**`、`packages\core_data\**`、`packages\core_domain\**`、`docs\**`、`tools\**`、`release\**`。
- 切分规则（**唯一真源函数**，onCreate 与迁移都必须调它）：
  ```
  split(id, title, minutes, unit = 15) -> [Piece(id: '$id#$i', title: N>1 ? '$title（$i/$N）' : title, minutes: i==N ? minutes-(N-1)*unit : unit)]
  N = ceil(minutes / unit)，minutes>0（DB CHECK 已保证）
  ```
- 迁移 `from < 7` 的动作（**一个事务内**）：
  1. 遍历 `learning_section` 全表；`id` 含 `#` ⇒ 跳过（幂等）。
  2. 按上式算出片行 → `INSERT` 新行。
  3. 把指向原 id 的 `learning_session` 行按片数拆成 N 条（同 `plan_id` / `day` / `status` / `completed_at` / `created_at` / `updated_at`，`section_id` = 片 id，`minutes` = 片时长，`sort_order` 继承原值）⇒ 删原行。
  4. 删除原分节行。
  5. `learning_material.total_minutes` **不变**（片分钟数之和 = 原分钟数；种子仍为 1500）⇒ 迁移里**不要**改 `total_minutes`（除极端脏数据外）。
- `PRAGMA user_version` 5 → 6 → **7**；`migrations.dart` 的 `if (from < 7) _splitLearningSections()`。
- 种子（**onCreate 路径**）：`learning_seed.dart` 必须按 15 分钟片**直接**插入（50 节 × 30 分钟 ⇒ **100 片 × 15 分钟**，id `lsec-seed-01#1` … `lsec-seed-50#2`，标题 `Day N｜…（1/2）` / `（2/2）`），`total_minutes` 仍 **1500**。
  - 种子 id 与迁移产生的片 id **必须逐字一致**（否则新库与升级库不可比）。
- **判据（先红后绿）**：
  - 红：v6 旧库（种子 50 × 30 分钟）升级后 `learning_section` 仍有 `minutes > 15` 的行；或历史 `status='done'` 日程条数减少。
  - 绿：升级后片行齐（种子 100 片 / 全部 15 分钟 / 末片余数合法）、总分钟数 = 1500、历史 done 计数不变、`user_version = 7`、**重复开库不重复拆**（第二次开库行数不变）。
- 既有「按版本列实体名」的断言（如 `schemaV5EntityNames` 一类）：v7 **不新增实体**（不加表不加列）⇒ 只需把版本号抬到 7。

### 3.2 W2 · core_data（分节进度 + 标记已学）

- 写集：`packages\core_data\lib\src\learning.dart`、`packages\core_data\lib\src\repositories.dart`（**仅当必须**，如新类型需导出）、`packages\core_data\test\**`（新增用例）。
- 禁触：`apps\**`、`packages\core_db\**`（**W1 未落地前编译不过属预期**，照写、如实汇报，不许自行改 core_db）、`packages\core_domain\**`、`docs\**`。
- 新增（**语义与参数不得变**；若既有风格不同，跟随该文件既有风格并**回报实际签名**）：
  ```dart
  /// 一片分节 + 它在本计划下的学习状态。
  class LearningSectionProgress {
    final String sectionId;   // 分节 id
    final String title;       // 分节标题
    final int minutes;        // 分节时长（分钟）
    final int sortOrder;      // 资料内顺序
    final bool done;          // 该计划下是否已有 done 日程
  }

  /// 某计划在某资料下的全部分节 + 学习状态（按 sort_order 升序）。
  Stream<List<LearningSectionProgress>> watchSectionProgress(String planId, String materialId);
  Future<List<LearningSectionProgress>> listSectionProgress(String planId, String materialId);

  /// 把某分节标记为「已学」：已有该分节日程 ⇒ 置 done；没有 ⇒ 补一条 done 日程
  /// （day 默认今天，minutes = 该分节时长，sort_order = 当天已有条数）。
  /// 幂等：重复调用不产生第二条日程（靠 learning_session_slot_unique 兜底）。
  Future<void> markSectionDone({required String planId, required String sectionId, String? day});
  ```
- **只读列表方法不得写库**；写入方法写完能立即读回。
- 新增测试至少覆盖：① 分节按 `sort_order` 升序返回；② `done` 只在存在 done 日程时为 true（**负样本必须真的被排除**）；③ `markSectionDone` 后读回 `done = true`；④ `markSectionDone` 重复调用**不新增第二条日程**（幂等）；⑤ 资料没有分节时返回空列表。

### 3.3 W3 · l10n（新键，getter 名逐字照抄，不得改）

| getter | zh | en |
|---|---|---|
| `learningTabManage` | 学习管理 | Manage |
| `learningTabStudy` | 学习 | Study |
| `learningStartNow` | 立刻学习 | Study now |
| `learningPreviousSection` | 上一节 | Previous section |
| `learningNextSection` | 下一节 | Next section |
| `learningTableOfContents` | 目录 | Contents |
| `learningSectionLearned` | 已学 | Learned |
| `learningSectionNotLearned` | 未学 | Not learned |
| `learningMarkSectionLearned` | 标记本节已学 | Mark section learned |
| `learningStudyEmpty` | 这门课还没有分节 | This course has no sections yet |
| `learningStudyNoPlan` | 还没有进行中的学习计划 | No active study plan |
| `learningSectionIndex`（插值方法） | 第 {index} 节 | Section {index} |

- 「总时长 / 共 N 节 / 已学 x/y 节」**复用既有** `learningMaterialTotalMinutes` / `learningMaterialSectionCount` / `learningMaterialProgress`，**不新造同义键**。
- 登记要求（缺一必红）：`apps\desktop\lib\src\l10n\l10n_keys.dart` + `apps\desktop\lib\src\l10n\parts\learning.dart`
  （`LearningL10n` 抽象声明 + zh/en 两套实现）+ **`apps\desktop\test\l10n_harness.dart` 逐条登记新 getter** +
  `apps\desktop\test\l10n_base_test.dart` 计数同步。
- 本仓库**无 arb 文件**（b34-plan §11.3 已裁决）⇒ 不要臆造 arb 目录。

### 3.4 W4 · 桌面 UI（双标签页 + 立刻学习 + 进度条 + 目录 + 上一节/下一节）

- 写集：`apps\desktop\lib\src\pages\learning_page.dart`、
  `apps\desktop\lib\src\widgets\learning\**`（新增 `learning_study_view.dart` 等同职责新文件；改
  `learning_plan_section.dart` / `learning_rail_panels.dart`）、
  `apps\desktop\lib\src\data\learning_store.dart`（跨组件共享的「当前标签页 / 当前学习对象 / 当前节」状态）、
  `apps\desktop\test\b35_*.dart`（**新文件**）。
- 禁触：`apps\desktop\lib\src\l10n\**`（W3 全部）、`packages\**`、`docs\**`、`apps\desktop\test\l10n_*.dart`（W3 全部）。
- UI 细则（逐条落地）：
  1. **两个标签页**（学习页内部）：「学习管理」/「学习」。标签样式跟随项目既有标签页做法（参考 `goals_blueprint_page.dart` 的四标签页实现，键名 `learning-tab-manage` / `learning-tab-study`）。
  2. **「学习管理」标签页** = 现有内容（标题 + `LearningResourceSection`）。
  3. **「学习」标签页** = 学习视图：
     - **顶部进度条**：按分节逐片着色（已学深 / 未学浅，D-35-g），右侧显示 `已学 x/y 节`（复用 `learningMaterialProgress`）+ 资料标题。
     - **悬停进度条 ⇒ 露出「目录」按钮**（`Icons.list_outlined` 或既有等价图标，tooltip = `learningTableOfContents`）；点击 ⇒ 弹出本资料全部分节列表（已学 / 未学有文字标记），点条目 ⇒ 跳到该节。
     - **当前节**内容区：节标题（`第 N 节` 用 `learningSectionIndex`）+ 节标题文本 + 时长（`learningSectionMinutes`）+ 「标记本节已学」按钮（`learningMarkSectionLearned`）。
     - **「上一节」「下一节」**按钮：到头时禁用；键 `learning-study-prev` / `learning-study-next`。
     - 无进行中计划 ⇒ 空态 `learningStudyNoPlan`；计划无分节 ⇒ 空态 `learningStudyEmpty`。
  4. **右轨「学习计划」行**：按钮改为「**立刻学习**」（键 `learning-plan-start-<planId>`）+ 「结束」（键沿用 `learning-plan-end-<planId>`）；**删除暂停按钮**（键 `learning-plan-pause-<planId>` 一并消失）。
     - 点「立刻学习」⇒ 中间界面切到「学习」标签页 + 打开该计划的资料 + **定位到第一个未完成的节**（全完成 ⇒ 最后一节）。实现走共享 provider（`learning_store.dart`），**不允许用全局可变单例**。
  5. **不引新配色**：只用既有 `ThemeTokens` / `AppTokens`。
  6. 左导航不动（7 项 / 学习 = 第 06 位 / `Ctrl+6`）。
- 测试要求（`apps\desktop\test\b35_*.dart`，**新文件**，不碰 `l10n_*`）：
  - 标签页存在且可切换（学习管理 ⇄ 学习）；
  - 右轨计划行**有**「立刻学习」、**没有**「暂停」（**负断言**，必须先证明旧键存在过 → 见 §6 鉴别力）；
  - 点「立刻学习」后中间界面为「学习」标签页，且定位到第一个未完成的节（用**已完成前 N 节**的夹具构造）；
  - 进度条：已学片与未学片的**颜色不同**（断言渲染出的 `Color` 值不相等 —— 不能只断言「有个进度条」）；
  - 「上一节」「下一节」可跳转，首/末禁用；
  - 悬停进度条出现「目录」按钮，点击后可见目录列表。

## 4. 波次与写集（写集不重叠才并行；表外改动 = 违规）

| 棒次 | 包 / 层 | 写集 | 禁触 |
|---|---|---|---|
| **W1** | core_db（schema v7 + 15 分钟分片） | `packages\core_db\lib\src\{tables,migrations,learning_seed}.dart`、新增 `learning_split.dart`、`packages\core_db\test\**` | `apps\**`、`packages\core_data\**`、`docs\**` |
| **W2** | core_data（分节进度 + 标记已学） | `packages\core_data\lib\src\{learning,repositories}.dart`、`packages\core_data\test\**` | `apps\**`、`packages\core_db\**`、`docs\**` |
| **W3** | l10n（新键） | `apps\desktop\lib\src\l10n\{l10n_keys,parts\learning}.dart`、`apps\desktop\test\{l10n_harness,l10n_base_test}.dart` | `apps\desktop\lib\src\pages\**`、`apps\desktop\lib\src\widgets\**`、`packages\**` |
| **W4** | 桌面 UI | `apps\desktop\lib\src\pages\learning_page.dart`、`apps\desktop\lib\src\widgets\learning\**`、`apps\desktop\lib\src\data\learning_store.dart`、`apps\desktop\test\b35_*.dart` | `apps\desktop\lib\src\l10n\**`、`apps\desktop\test\l10n_*.dart`、`packages\**`、`docs\**` |
| 控制器 | 门禁 / 台账 / AGENTS 补登 / 出包 / 站点 | `docs\**`、`reports\**`、`AGENTS.md`、`release\**` | `apps\**`、`packages\**` |

- **W1 ∥ W2 ∥ W3 并行**（写集互不重叠）；**W4 在 W2 + W3 落地后串行**（依赖两者的 API 与键名）。
- 控制器**不碰** `apps\**` / `packages\**`（R1）；越界比对判据 `VIOLATIONS=0`。

## 5. 判据（硬数字）

| 项 | 期望 |
|---|---|
| `packages\core_db` `dart test` | 全绿，报**新总数**（基线 125） |
| `packages\core_data` `dart test` | 全绿，报**新总数**（基线 242） |
| `packages\core_domain` `dart test` | 全绿，报**新总数**（基线 91） |
| `apps\desktop` `flutter test` | 全绿，报**新总数**（基线 1255） |
| 四包 `analyze` | 逐字 `No issues found!` |
| 越界比对 | `VIOLATIONS=0` / `OUT_OF_SET=0` |
| PS1 卫生 | `PS1_ASCII_VIOLATIONS=0` |
| 越界行数 | `VIOLATIONS=0` |

- **门禁必须带当轮真实用例数**（`reports\task51-gate.ps1 -ExpectDesktopTests <实测 N>`）；沿用旧数会假红（R2）。
- **鉴别力**：每个负断言（无暂停按钮 / 颜色不同 / 负样本被排除）都必须**先证明旧行为存在**（好样本跑一次、坏样本跑一次）；0 命中不能当生效证据（R5）。
- **观感不得据 widget 契约记 PASS**：界面观感由用户裁决。

## 6. 纪律（所有 worker）

- 禁 git commit / push / tag（**本轮 git 传输通道被网络掐断**，仓库写操作走 `gh api`；控制器负责，worker 一律不碰 git 写）；禁写集外文件；**禁删文件**（R4，要清一律 `Move-Item` 改名）；复选框只控制器打（R6）。
- Flutter 镜像必须**进程内**设置：
  `$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'`
- 跑测试前若报 OS Error 183：把 `apps\desktop\build\test_cache\build` **改名挪走**（`Move-Item`，不删）后重试；`flutter test` 必须 `--concurrency 4`。
- `.ps1` 纯 ASCII / CRLF / 无 BOM；Dart 源 LF / 无 BOM / **无 `print(`**。
- 汇报必含：改动文件清单（全路径）、测试数（基线 + 新增 = 总数）、analyze 逐字输出、证据路径（落 `reports\`，**纯 ASCII 文件名**）、W2 附实际方法签名、W3 附新 getter 的 zh/en 逐字清单。
- 遇到与本文件冲突的既有事实（读到的代码与本文件描述不符）：**以盘上代码为准**，并在汇报里点名冲突，不要硬改。

## 7. 进度复选框（控制器独占，等长替换）

- [x] W1 core_db v7 + 15 分钟分片收口
- [x] W2 core_data 分节进度 + 标记已学收口
- [x] W3 l10n 新键收口
- [x] W4 桌面 UI 收口
- [x] 全量门禁 PASS（desktop / core_data / core_db / core_domain + 越界比对）
- [x] 台账 §11.53 + AGENTS §7 补登
- [x] 出包 v1.2.0 + 装机客观验收
- [ ] 站点下载件替换 + version.json + 公网回读
- [ ] commit / push（须用户当轮授权；本轮 git 通道掐断 ⇒ 走 `gh api`）

## 8. 与上批的衔接（控制器）

- B34-PKG §11.52 遗留项「站内下载件仍是 v1.0.1」**顺延**：本批会改界面 ⇒ 先出 v1.2.0 包、用户裁决观感后再替换站点，避免上传一个立刻被取代的包。**上传属对外发布动作，替换前须用户当轮确认。**
- 本地 `origin/main` 引用因 git 通道中断未刷新（日记 §11.52 ②）⇒ git 恢复后执行一次 `git fetch origin && git reset --hard origin/main` 对齐。

## 9. 父会话裁决补记（2026-11-30 11:45 · W1/W2/W3/W5 回读后）

以下裁决由控制器在棒次回读后作出，**覆盖本文件前文的对应措辞**，并已随派工发给在飞棒次。

- **D-35-e（补）· 迁移绿判据修正。** D-35-c 同时要求「日程拆成 N 条」与绿判据「历史 done 计数不变」——二者自相矛盾（一条 30 分钟 done 被切成 2 条 15 分钟 done ⇒ done 条数**必增**）。**裁决：绿判据改为「done 条数不减少 + done 分钟数原样守恒 + `status`/`completed_at` 逐条原样继承 + 完成比例不变」**。W1 已按此实现，并留有**先红后绿**证据（`reports\b35-w1\red.log` = 14 通过 / 5 失败 ⇒ 还原 v7 分支后全绿）。
- **D-35-f（补）· 未知计划的语义。** 分节属于**资料**而非计划 ⇒ `listSectionProgress` 在**计划不存在**时仍返回该资料的全部分节、`done` 全为 `false`；只有**资料不存在**才是空列表。UI 口径：顶部进度条显示「全未学」+ 用 l10n `learningStudyNoPlan` 给一句提示（还没有进行中的学习计划）。**不得**为此改数据层语义。
- **D-35-g（补）· l10n 键名以 §3.3 为准。** 实际落地为 `learningPreviousSection` / `learningNextSection`；§3.4 草稿里写的 `learning-study-prev` / `learning-study-next` **未创建**，任何消费方不得引用。
- **D-35-h（补）· 桌面既有测试文件的写集归属。** W1 报出 `apps\desktop\test\b19_learning_page_test.dart:181` 的断言「共 50 节 · 总时长 1500 分钟」在 v7 下应为「**共 100 节 · 总时长 1500 分钟**」。W4 的写集只许**新增**测试文件 ⇒ 该修复另派 **W6**（写集 = `apps\desktop\test\**` 既有测试文件的断言对齐；禁碰 W4 的 `b35_learning_study_test.dart`）。
- **D-35-i（补）· 版本口径。** W5 已把 `apps\desktop\pubspec.yaml` 抬到 `1.2.0+1`、`app_version.dart` 的 `kAppVersion` 抬到 `'1.2.0'`（build number 仍 `+1`）。**出包必须显式传 `-Version 1.2.0`**——`tools\build\make_installer.ps1:16` 的默认值仍是 `1.0.0`。
- **D-35-j（补）· `WeekdayMask` 红点归 W4。** `WeekdayMask` 定义在 `packages\core_domain\lib\src\recurring_task.dart:24`，并由 `packages\core_domain\lib\core_domain.dart:15` 公开导出 ⇒ `apps\desktop\test\b35_learning_study_test.dart` 的 2 条 `undefined_identifier` 是**缺 import**，不是产品缺陷，由 W4 在其写集内修。
- **D-35-k（补）· `learningSeedSectionMinutes = 30` 保留不动。** 其语义改为「**源 Day 时长**」，实际插入由 `splitLearningSection(...)` 切成 2×15 片（桌面 `b19_learning_plan_dialog_test.dart` 引用该常量，删改会直接打断桌面测试）。
- **D-35-l（补）· 打包前的实例处置。** 盘上此刻有 **2 个 `actlog.exe`** 在跑（`D:\Program Files\actlog\actlog.exe`，PID 8172 / 434028，均为 B34 的 1.1.0 装机件）⇒ **出包前必须先停实例**（Flutter release 树同时是应用数据目录，实例占着会让重编/覆盖与装机验收失真）。

