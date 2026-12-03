# B48 计划 · 删格子行连带清原始记录 + GUI 设计优化方案（2026-12-03）

> 本文件是 B48 的权威计划：**写集表 = 独占路径真源**，派工书是实现的唯一契约。
> 上游：`docs\handoff-b47-20261203.md`（B47 已收口，HEAD `2137ccc`）。
> 门禁真源：`reports\task51-gate\summary.txt`。

---

## 1. 背景与本轮目标

用户当轮两条指令：

1. **在日志主页面，通过打卡、学习回填进表格中的记录，如果直接在表格中删除，也应该同步去除学习和习惯的原始记录，数据库应同步。**
2. **参考给定方案，制定项目的 GUI 设计优化方案**（四条机制见 §4）。

范围即这两条。指令 1 是**缺陷修复**（现行为不符预期）；指令 2 是**方案产出**（文档 + 可执行判据），不含 Flutter 界面大改。

---

## 2. 指令 1 的根因（已坐实，全部有源码行号）

### 2.1 现象

日志主页面（日网格）里，一条**由打卡回填**或**由学习回填**产生的条目，在表格中被删除后：

- 该条目本身消失（`plan_item` 软删）—— 符合预期；
- 但**习惯打卡记录 / 学习分节完成记录仍然留在库里** —— 不符预期；
- 于是「习惯页显示今天打过卡」「学习页显示这一节已学」，而日志里那条已不在。

### 2.2 根因（三处源码，逐字坐实）

| # | 位置 | 事实 |
|---|---|---|
| ① | `packages\core_data\lib\src\repositories.dart:919`（`PlanItemRepository.softDelete`） | 仓储注释 `:918` 逐字写「**计划条目的删除不会触碰 habit_checkin**」。这就是「原始记录不被清理」的制度性来源。 |
| ② | `apps\desktop\lib\src\widgets\timeline\day_grid.dart:1460`（`_confirmDelete`）、`:1478`（`_deleteByDragOut`）、`:1361`（详情窗删除分支） | **三条删除通道**全部只调 `planItem.softDelete(id)`，没有第二动作。 |
| ③ | 源记录与 `plan_item` 的对应关系 | 习惯：`source_type='habit'` + `source_id=habit.id` + 同日 `date` + `is_habit_ref=1`；学习：`origin_ref='learning:<materialId>:<sectionId>'`。 |

### 2.3 两条源链的精确结构

**习惯链**

- 写入方：`HabitRepository.incrementCheckinAndBackfill`（`repositories.dart:2232`）—— 一个事务内做两件事：`incrementCheckin`（`habit_checkin` 计数 +1）+ `_backfillHabitPlanItem`（`repositories.dart:2135`）。
- `habit_checkin` 结构：`UNIQUE(habit_id, date)`（`packages\core_db\lib\src\tables.dart:536` 起的 `HabitCheckin` 表 + `habit_checkin_pair_unique`），`value REAL` 承载「同一习惯同一天已打卡次数」，`status` 默认 `done`，**有 `deleted_at`**。
- **幂等**：同一天重复打卡只**刷新同一条** `plan_item`（`_habitPlanItemIdToday` 命中即更新，不新建）。⇒ 打卡次数 N 次 ⇒ `habit_checkin` **一行**（value=N）⇔ `plan_item` **一行**。
- **反向原语已存在**：`HabitRepository.deleteCheckin(checkinId)`（`repositories.dart:2003`）—— 软删墓碑、保留审计痕迹，正是本轮要用的那一个。

**学习链**

- 写入方：`_MarkSectionDone`（`apps\desktop\lib\src\widgets\learning\learning_study_view.dart:532`）先 `PlanItemRepository.createLearningBackfill`（`repositories.dart:520`，写 `origin_ref='learning:<materialId>:<sectionId>'` + `source_type='manual'`），**再** `LearningRepository.markSectionDone`（`packages\core_data\lib\src\learning.dart:994`）。
- `learning_session` 结构：`UNIQUE(plan_id, day, section_id)` + `CHECK (status IN ('planned','done','skipped'))` + `completed_at` 可空（`tables.dart:1592-1638`）。⚠️ **该表没有 `deleted_at` 列** ⇒ 不能做墓碑，只能改状态。
- **反向原语不存在** ⇒ 本轮要新增。
- `plan_id` 不在 `origin_ref` 里，只有 `materialId`。现成解析路径见 `day_grid.dart:1151` `_learningProgressLabel`：`origin_ref` 切前两段 ⇒ `materialId` + `sectionId`，再用 `learningActivePlansProvider` 按 `materialId` 找 `planId`。

### 2.4 「数据库应同步」的口径边界（必须如实登记）

- `plan_item` **在** oplog 同步白名单里（`packages\core_db\lib\src\oplog_writer.dart:40-55`，14 张表含 `plan_item`）⇒ 删除动作本身**会**同步到其它设备。
- `habit_checkin` **也在**白名单里 ⇒ 习惯侧原始记录删除**会**跨设备同步。
- ⚠️ **`learning_session` 不在白名单**（`allTables` = 14 同步表 + 3 本机表 + `oplog`；`learning_*` 五张表两张集合都不在）⇒ 学习侧原始记录**本就不跨设备同步**。本轮能保证的是「本机库一致 + `plan_item` 删除走 oplog」，**不能**声称学习侧跨设备同步。**禁止**在台账里写「学习记录已同步」。

---

## 3. 写集表（独占路径 · R1）

| 行 | 写集（独占） | 写者 | 内容 |
|---|---|---|---|
| W-48-1 | `packages\core_data\lib\src\repositories.dart`<br>`packages\core_data\lib\src\learning.dart`<br>`packages\core_data\test\b48_source_sync_delete_test.dart`（新）<br>`apps\desktop\lib\src\widgets\timeline\day_grid.dart`<br>`apps\desktop\test\b48_source_sync_delete_test.dart`（新） | worker A | 指令 1 的完整实现 + 两层单测 |
| W-48-2 | `docs\gui-design-optimization-plan-20261203.md`（新）<br>`docs\b48-plan.md`（本文件）<br>`docs\B1_验收记录.md`<br>`docs\handoff-b48-20261203.md`（新）<br>`AGENTS.md`（§7） | 控制器 | 指令 2 的方案文档 + 台账收口 |
| W-48-3 | `tools\visual\capture_design_baseline.py`（新）<br>`tools\visual\README.md`（新）<br>`design-demos\baseline\**`（新） | 控制器 | 指令 2 机制③的 Playwright 截图基线（锁死定稿方向） |
| W-48-4 | `reports\task51-gate.ps1`（白名单登记 `docs/b48-*` / `docs/handoff-b48-*` / `tools/visual/*` / `design-demos/baseline/*`）<br>`reports\b48-*`<br>`reports\task51-gate\*` | 控制器 | 门禁与越界比对 |

**写集之外出现任何改动 = 违规**，收口前必须跑越界比对，判据 `VIOLATIONS=0` / `OUT_OF_SET=0`。

**并发纪律**：本批**串行**。W-48-1 在 `apps\desktop` 跑 `flutter test` 时，控制器**不得**同时跑任何 flutter/dart 命令 —— 两者共用 `apps\desktop\build\test_cache\build`，并发即 `OS Error 183` 永久挂死（R2）。

---

## 4. 指令 2 的四条机制（落地方案摘要）

完整方案见 `docs\gui-design-optimization-plan-20261203.md`。此处只记与本批相关的边界：

| 机制 | 本批做 | 本批不做 |
|---|---|---|
| ① `uipro search.py … --design-system --stack flutter --tokens dtcg --persist -p ActLog` ⇒ `design-system\actlog\`，token 落 `ThemeExtension` 一次生成全局生效 | 方案写清命令、产物清单、`ThemeExtension` 落地映射表、生成脚本位置 | **不执行**（`uipro` 未安装，`npm i -g` 属全局装环境，须用户当轮授权；本批只落方案与可执行脚本入口） |
| ② `impeccable` 只用 `init` / `document` / `critique` / `native audit` | 方案写清四条命令各自在本仓的落点与产出 | **禁用** `detector` / `live` / `hook`（上游明写 web-only，扫不到 Flutter ⇒ 「0 命中 = 生效」的假绿） |
| ③ `design-demos/` 三代方向 + `b11-blueprint` + `COMPARE.md` 用 Playwright 建截图基线锁死定稿 | **本批执行**：写 `tools\visual\capture_design_baseline.py`，产出 `design-demos\baseline\**` + sha256 清单 | 不改 HTML 原型本身（改动会让基线失去意义） |
| ④ Flutter 真界面用 golden 测试，不上浏览器工具 | 方案写清 golden 基线位置、字体装载前置、判据与门禁接法 | **本批不落地** golden 用例（属 `apps\desktop\test\**` 写集 ⇒ 须 worker；按 §5 排入下一棒） |

**定稿口径（不可改）**：`design-demos\direction-approved.md` §1.1 记用户 2026-11-07 19:56 原话「修改样式选择为 B 墨径账页流」⇒ **现行方向 = B `v2-ledger.html`**；C `v3-grid` 同日被改选替代、A `v1-bigtype` 未选 ⇒ 两者**保留作对比基准**，基线要锁但**不是目标**。§5 另有 Task 36「A 悬浮气泡」骨架增量。

---

## 5. 下一步排期

| 序 | 内容 | 写集 | 触发条件 |
|---|---|---|---|
| 1 | 指令 1 实现（W-48-1） | 见 §3 | 本批 |
| 2 | 门禁 PASS（desktop / core_data / core_db / core_domain + analyze 逐字 + VIOLATIONS=0） | W-48-4 | W-48-1 完成后 |
| 3 | Playwright 基线（W-48-3） | 见 §3 | 本批 |
| 4 | `uipro` 生成 `design-system\actlog\`（DTCG） | `design-system\**` + `apps\desktop\lib\src\theme\**`（worker） | 须用户当轮授权安装 CLI |
| 5 | Flutter golden 基线 + `ThemeExtension` 落地 | `apps\desktop\test\golden\**` + `apps\desktop\lib\src\theme\**`（worker） | 序 4 之后 |
| 6 | `impeccable init` → `PRODUCT.md`；`document` → `DESIGN.md` | `PRODUCT.md` / `DESIGN.md`（仓库根） | 序 4 之后 |

---

## 6. 门禁判据（R2 · 精确等值）

| 判据 | 期望 |
|---|---|
| desktop `flutter test` | **1401 + 本轮真实新增 N 例**（脚本 `-ExpectDesktopTests` 传当轮新数，沿用旧数必判红） |
| core_data `dart test` | **355 + 本轮新增 N 例** |
| core_db `dart test` | **177**（本轮不改 `packages\core_db`，应为 177） |
| core_domain `dart test` | **94**（本轮不改，应为 94） |
| 四包 `flutter analyze` / `dart analyze` | 逐字 `No issues found!` |
| 越界比对 | `VIOLATIONS=0` / `OUT_OF_SET=0` |
| `.ps1` ASCII | `PS1_ASCII_VIOLATIONS=0` |

跑门禁前**必须**先把 `apps\desktop\build\test_cache\build` 改名挪走（`Move-Item`，不删）。
