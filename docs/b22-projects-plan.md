# B22 · 项目页改造（甘特置顶 / 任务起止双日期 / 去领域与增量）

> 本文件是**唯一实现契约**（R8：派工书优先于计划正文）。worker 不得自行扩大范围。
> 只读参照：`AGENTS.md` §2 铁律、§5 工具坑；`docs\handoff-ledger-b9-w4.md` §11.33。

## 1. 用户指令原文（2026-11-28）

1. 项目页中，最上部要以甘特图形式展示已经建立的项目和项目包含的任务；
2. 新建的项目中，添加「添加任务」按钮，可以使用「+」。新建项目，**只需要输入项目名称**，
   去除目标、开始日期、结束日期字段。项目的起止日期，**通过内部的任务来自然生成**；
3. 添加任务，只需要「任务名称」、「起止日期」两个字段；通过起止日期，**确定甘特图的起止范围**；
   起止日期，**通过日历盘选择**；
4. 去除 所属领域、增量、写一条增量等模块。

## 2. 控制器裁决（不得另做设计决策）

### D1 · schema v4：`project_milestone.start_date`（可空 TEXT）

- 任务是**闭区间**：`start_date`..`target_date`，两端都是 `YYYY-MM-DD`。
- `target_date` 语义**原地升级为「结束日」**（不新增 `end_date` 列、不改列名）：
  待办同步（`due_date = target_date`）、既有测试、既有数据全部照旧成立。
- `start_date IS NULL` = 单日任务（历史行与未选范围的旧数据），甘特块退化为单日块。
- 迁移：`currentSchemaVersion` 3 → 4；v4 分支用 `Migrator.addColumn` 补这一列，
  不复建表、不碰 v1 的 14 张表的其它定义。`docs/schema_v1.sql`（FROZEN）**一个字节都不许改**。
- `packages\core_db\test\schema_consistency_test.dart` 的「每张表的列完全一致」要放行**恰好一条**
  白名单增量（`project_milestone.start_date`），并且**反向断言**该列确实存在
  （白名单不是「忽略」，是「按清单精确增列」）。表数量断言仍是 18。
- `packages\core_db\test\migration_test.dart` 里两处硬编码 `user_version == 3` 改成
  `currentSchemaVersion`；新增一条 v3 → v4 升级用例（构造真 v3 库：按 v4 建库后
  `ALTER TABLE project_milestone DROP COLUMN start_date` + `PRAGMA user_version = 3`，
  再打开，断言列已补、旧数据行仍在）。
- 全仓 `grep currentSchemaVersion` 收口：所有「== 3」的断言改引用常量。

### D2 · 项目起止日期派生（不写库）

- 新建项目只落 `name`（`goal` / `start_date` / `end_date` / `domain` 一律留空/NULL）。
- `ProjectRow` 增两个 getter（纯派生，不产生写操作）：
  - `effectiveStartDate` = 全部任务 `startDate ?? targetDate` 的最小值，没有任务日期时回落到
    `project.start_date`；
  - `effectiveEndDate` = 全部任务 `targetDate` 的最大值，没有时回落到 `project.end_date`。
- 卡片上显示的区间、甘特条的两端，**都取这两个 getter**。

### D3 · 任务表单 = 名称 + 起止日期（日历盘）

- 字段只留两个：任务名称 `TextField`；「起止日期」按钮（未选时显示占位文案，
  选后显示 `YYYY-MM-DD → YYYY-MM-DD`），点开 `showDateRangePicker`（首末日期跨度给足，
  如 `2000-01-01`..`2100-12-31`，初始范围 = 今天..今天+6）。
- 通过构造参数注入 picker（`Future<DateTimeRange?> Function()? pickRange`）以便 widget test
  不去驱动真实日历盘；默认实现才是 `showDateRangePicker`。
- 提交时：名称为空 ⇒ 现有 `projectsTaskTitleRequired`；未选日期 ⇒ 新增 l10n 文案
  （键名 `projectsTaskRangeRequired`）；`start > end` 不可能（picker 保证），但数据层仍要
  在 `createMilestone` / `setMilestoneRange` 里校验并抛
  `ProjectValidationError.dateRangeInvalid`（新错误码 `project.date_range.invalid`）。
- 「添加任务」入口用 `＋`（key `project-add-task-<projectId>`），点开/收起内联表单。

### D4 · 甘特图：项目一行 + 每个任务一行

- 布局改成「项目行（横条 = `effectiveStartDate..effectiveEndDate`）+ 该项目每个已排期任务一行
  （块 = `startDate..targetDate` 的连续横条，标题写在块内）」。
  理由：任务有了跨度后，同项目内时间重叠必然发生，挤在项目行里会互相覆盖。
- 位置：**页面最上部**（标题 / 副标题之下，错误横幅与新建项目表单之上）。
- 保留全部既有定位 key 与静态成员：`GanttChart.blockKey` / `barKey` / `unscheduledKey` /
  `visibleRange` / `parseDay` / `formatDay` / `dayWidth` / `headerLabel` / `emptyLabel` /
  `unscheduledLabelBuilder`。`GanttMilestone` 增字段 `startDate`（可空，默认 `null` 以保兼容）。
- `visibleRange` 的端点集合加上任务 `startDate`。
- 未选日期的任务不画块，仍在项目行左侧记「未排期 N 条」。
- 单日任务块宽度保持 `cell - 4`（下限 8），跨度块宽度 = `span * cell - 4`。

### D5 · 下线（只下线渲染，不删文件、不删 key）

- 不再渲染：`ProjectDomainStatsPanel`（领域分布面板）、项目卡里的领域 `ChipRow` 与改领域入口、
  `_IncrementSection`（增量流水 + 「写一条增量 / 追加增量」+ 每条增量的「→ 今天」）。
- `project_domain_stats_panel.dart` / `project_domain_stats.dart` / `project_domain_catalog.dart` /
  `chip_row.dart` / `outcome_composer.dart` **文件保留**；`ProjectStore.setProjectDomain` /
  `appendIncrement` / `listIncrements` 等数据通道**保留**（同步与历史数据仍要能读写）。
- `projects_page.dart` 里因此变成未引用的**私有** widget（`_IncrementSection` 等）必须删掉，
  否则 `unused_element` 会让 analyze 变红；删的是页面内的私有类，不是文件。
- l10n 的 `projectsIncrement*` / `projectsDomain*` 等 key **全部保留**（R4）。
- 项目卡的「＋ 排进今天」（`scheduleToDay`，项目级）**保留** —— 用户没要求去掉。

### D6 · 页面顺序

`projectsTitle` 标题 → 副标题 → **甘特图** → 错误横幅 → 新建项目表单（仅名称） → 加载/空态 →
项目卡片列表。

## 3. 写集（互不重叠）

| 波次 | 写者 | 写集 |
|---|---|---|
| W1 | worker-schema | `packages\core_db\lib\src\tables.dart`、`packages\core_db\lib\src\migrations.dart`、`packages\core_db\lib\src\connection.g.dart`（build_runner 生成）、`packages\core_db\test\schema_consistency_test.dart`、`packages\core_db\test\migration_test.dart` |
| W2 | worker-desktop | `apps\desktop\lib\src\data\project_store.dart`、`apps\desktop\lib\src\widgets\gantt_chart.dart`、`apps\desktop\lib\src\pages\projects_page.dart`、`apps\desktop\lib\src\l10n\parts\projects.dart`（抽象 getter + 中文表 + 英文表三处）、`apps\desktop\lib\src\l10n\l10n_keys.dart`（键常量 + 映射表）、`apps\desktop\lib\src\l10n\app_localizations.dart`（若确需）、`apps\desktop\test\**`（只改与本批相关的用例，含新增 `b22_projects_page_test.dart`、`l10n_harness.dart` 的键覆盖表） |
| 门禁 | 控制器 | 全量 analyze / test、出包、台账 |

W2 必须在 W1 之后（依赖生成的 `ProjectMilestoneData.startDate`）。
除上述文件外一律只读；`docs\schema_v1.sql`、`AGENTS.md`、`release\` 不在任何 worker 写集内。

## 4. 判定标准

- `dart analyze`（packages\core_db、packages\core_data、apps\desktop）逐字 `No issues found!`。
- `packages\core_db` 的 `dart test` 全绿；`packages\core_data` 的 `dart test` 全绿。
- `apps\desktop` 全量 `flutter test --concurrency 4` 全绿（控制器跑，数字当场实测）。
- `git status --porcelain` 里 `docs/schema_v1.sql` 零改动。
- 新用例必须能**判红**：把 `start_date` 从写入里去掉、或把甘特块宽度改回单日，
  对应断言应当失败（worker 说明自己怎么验证过判红，允许临时改后还原）。

## 5. 禁止事项

- 不删文件、不删 l10n key、不动 `docs\schema_v1.sql`、不动 `AGENTS.md`。
- 不新增第三方依赖。
- 不顺手重命名既有 key / 公共 API（`GanttChart.blockKey` 等要保持可用）。
- 不在 `packages\**` 里做 Flutter 依赖，不在 UI 里写死中文字符串（一律走 l10n）。