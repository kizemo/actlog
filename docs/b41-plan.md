# B41 批次实施计划（2026-12-02）

> 本文件是 **B41 唯一实现契约**。控制器只写台账 / 计划 / 证据类文件；`apps\**` 与 `packages\**`
> 的任何改动一律由 worker 子会话完成（R1）。台账只走 `notes_append`，不起新链、不 bump
> `current_stage`（链 6/6 已封顶）。跨项目交接卡 `maintenance\task-state\LATEST.md` 属别的项目，
> 按 R7 忽略。

## 0. 本轮目标

**用户当轮亲列的三项界面调整：**

1. 左侧导航栏底部「设置」图标 → 改成**比较明显、通用的齿轮图标**，与左边栏上部导航**左对齐**，
   并**添加文字「设置」**。
2. 左侧导航栏在「待办池」**下面**新增「习惯」，指向新增的**「习惯管理」页面**：
   - 可**添加 / 编辑 / 删除**习惯；
   - 可对习惯**打卡**；
   - 添加习惯字段 = **字段名称** + **频率（每日几次 / 每周几次 / 每月几次）**；
   - 页面**最下面**为**完成记录**：按周期记录不同习惯的完成情况（**折线图**），
     折线图**可选择显示的时间范围**。
3. 导航栏**去除不同页面的编号**（原 `01`–`07` mono 序号）。

**收尾（用户当轮明确授权）：** commit + push 到 GitHub；purge 站内边缘缓存。

**本轮未获授权（收口时另行征询）：** 站内替换 1.2.6 安装包、GitHub Release `v1.2.6`、git tag `v1.2.6`。

## 1. 写集表（唯一写者）

| 角色 | 写集 | 说明 |
|---|---|---|
| 控制器（root） | `docs\**`、`reports\**`、`AGENTS.md` | 只写台账 / 计划 / 证据；**不得**碰 `apps\**`、`packages\**` |
| Worker A（数据层） | `packages\core_domain\**`、`packages\core_db\**`、`packages\core_data\**` | 频率模型 + 仓储 API + 测试 |
| Worker B1（导航外壳） | `apps\desktop\lib\src\widgets\shell\nav_rail.dart`、`apps\desktop\lib\src\widgets\goal_gear_button.dart`、`apps\desktop\test\b41_nav_no_number_test.dart`（**仅此三个文件**） | 去编号 + 设置齿轮 + 左对齐；**不改导航项数量**、不碰其它测试 |
| Worker B2（习惯管理页） | `apps\desktop\**`（除 B1 那三个文件外的一切） | 第 8 项「习惯」+ Ctrl+1…8 + key_bar + 习惯管理页 + 折线图 + l10n + 全部测试同步 + 版本号 |

Worker A 与 B1 的写集**不重叠** ⇒ 并行；**B2 与 A、B1 都有重叠/依赖** ⇒ 串行（A、B1 都完成后才派 B2）。
Worker 全程**禁止** git 写操作（add/commit/push/checkout/reset）。

## 2. 裁决（关键设计决定）

### 2.1 「每月几次」的落库方案 —— **加列，不改 CHECK，不动 schema_v1.sql**

**事实（已核对盘上源码）：**

- `docs\schema_v1.sql` 是**冻结件**，14 张表；`habit` 表在 v1 之内（L213–L238）。
- `packages\core_db\test\schema_consistency_test.dart`：
  - 表集合比对：v1 的 14 张 + 白名单 9 张（v2/v3/v5）= 23 张，**多一张少一张都红**；
  - 列比对：drift 列数必须 == v1 列数 + **精确白名单** `_schemaV4AllowedColumnAdditions` 的条目数；
  - **具名约束：drift 与 schema_v1.sql 逐字相等**（`expect(actual, expected)`，Map 全等）。
- `packages\core_db\test\enum_constraint_parity_test.dart`：`HabitScheduleType` 的取值集合
  必须与 `schema_v1.sql` 的 `habit_schedule_type_check` **逐字一致**。
- `habit` 现有具名约束：`habit_schedule_type_check CHECK (schedule_type IN ('daily','weekly_n','weekdays'))`、
  `habit_weekly_n_check CHECK (weekly_n BETWEEN 1 AND 7)`。

**结论：** 想让 `schedule_type` 多出 `'monthly_n'`，就必须同时改 `schema_v1.sql` 的 CHECK ——
这会**改动冻结件**，并让「v1 基线」不再是 v1（`migration_test.dart` 用 schema_v1.sql 造老库）。
**否决。**

**裁决：**

- **不改** `docs\schema_v1.sql`，**不改** 任何既有具名约束，**不新增** `schedule_type` 取值。
- **新增两个可空列**到 `habit`（与 v4 `project_milestone.start_date`、v6 `learning_material` 4 列
  **同款先例**：纯加列、不新增表）：
  - `frequency_unit TEXT`（可空）—— 取值 `day` / `week` / `month`；`NULL` = 旧语义（走 `schedule_type` / `weekly_n`）；
  - `frequency_times INTEGER`（可空）—— 每个周期内的次数 N。
- 在 `schema_consistency_test.dart` 的**精确白名单**里登记 `'habit': ['frequency_unit', 'frequency_times']`
  （白名单是精确清单，**不是放宽比较**：未登记的多余列、缺失列、改类型仍然报红）。
- **枚举位置**：`frequency_unit` 无 DB CHECK（加 CHECK 会撞具名约束逐字相等）⇒ 走
  `PriorityDisplayMode` 的既有先例：**core_domain 里定一个枚举 + 测试锁死取值集合**。
- 新枚举：`HabitFrequencyUnit { day('day'), week('week'), month('month') }`
  （放 `packages\core_domain\lib\src\enums.dart`，与 `HabitScheduleType` 同处）。
- `Habit` 域实体新增可选字段 `frequencyUnit`（`HabitFrequencyUnit?`）、`frequencyTimes`（`int?`），
  `validated()` 不变量：`frequencyUnit != null` ⇒ `frequencyTimes` 必填且在取值域内；
  `frequencyUnit == null` ⇒ `frequencyTimes` 必须为 `null`。
- **取值域**：`day` ⇒ 1..24；`week` ⇒ 1..7；`month` ⇒ 1..31。

### 2.2 迁移版本

- `packages\core_db\lib\src\migrations.dart`：`currentSchemaVersion` **7 → 8**，新增 v8 迁移分支
  （`ALTER TABLE habit ADD COLUMN frequency_unit TEXT` / `frequency_times INTEGER`），
  按本文件既定纪律：**版本号 +1 + 迁移分支，不允许原地改既有表定义**；不做 down migration。
- **物理列序**：drift 表定义里两个新列必须声明在 `rev` **之后**（`ALTER TABLE ADD COLUMN` 只能追加），
  保证「新建库」与「升级库」列序逐字一致。
- `packages\core_db\lib\src\connection.g.dart` 是 drift 生成代码 ⇒ 改 `tables.dart` 后
  必须重新生成（`dart run build_runner build --delete-conflicting-outputs`）。
  **若 build_runner 因网络/依赖不可用而阻塞，立刻回报控制器，不要手改生成代码。**

### 2.3 仓储 API 契约（Worker A 必须逐字实现，Worker B 按此调用）

`packages\core_data\lib\src\repositories.dart` 的 `HabitRepository`：

- 新增 **编辑**：`Future<void> updateHabit({required String id, String? name, String? description, HabitFrequencyUnit? frequencyUnit, int? frequencyTimes})`
  —— 走 oplog 同步写入（与既有 `archive` / `_patchHabit` 同路径），`rev` 递增、`updated_at` 刷新。
- 新增 **软删**：`Future<void> softDeleteHabit(String id)` —— 写 `deleted_at` 墓碑（**不物理删除**，
  **不动历史打卡**），从活跃清单消失但可恢复（R4：不删文件/不删数据）。
- `createHabit(...)` 增加可选参数 `HabitFrequencyUnit? frequencyUnit` / `int? frequencyTimes`。
- 既有 `listActive()` / `listCheckinsRange(start, end)` / `upsertCheckin(...)` / `findCheckin` /
  `deleteCheckin` / `archive` **保持可用**（旧 `HabitsPage` 仍在用，不得破坏）。

### 2.4 页面与路由

- 新页：`apps\desktop\lib\src\pages\habit_manager_page.dart`（**新文件**），
  路由键 `'habit_manager'`（`app.dart` 的 `_content()` switch 新增一条）。
- **旧 `habits_page.dart` 保留不动、不删**（R4）；`'habits'` 仍指向旧 `HabitsPage`。
- 打卡日期取 `selectedDateProvider` 当天（沿用旧页口径：未来日只读），打卡写入
  `habit_checkin`（同习惯同日唯一行，`upsertCheckin`）。

### 2.5 折线图

- **自绘 `CustomPainter`**：`apps\desktop\pubspec.yaml` **无图表依赖**，本轮**不新增第三方依赖**。
- 先例：`day_grid.dart` / `goal_balance_wheel.dart` / `goal_blueprint_band.dart`。
- **颜色只从 `theme_tokens.dart` 取，禁新色值**；多习惯用同一套在册语义色 + **不同线型/标记**区分，
  配图例（习惯名）。
- 纵轴 = 每个时间桶内的完成次数（或完成率）；横轴 = 时间桶，桶宽随所选范围与频率单位自适应。
- **时间范围可选择**：至少三档（如近 7 天 / 近 30 天 / 近 90 天），控件用既有设计语汇。

### 2.6 导航与序位（B16 硬契约）

- 导航 7 项 → **8 项**；「习惯」插在**「待办池」之后**。
- `Ctrl+1…7` → **`Ctrl+1…8`**，`key_bar.dart` 快捷键提示清单**逐位同步**，
  导航 / 键条相关测试**全部同步更新**（§8 B16：左导航序位是硬契约）。
- `kShellNavItems`（7 项常量，既有测试逐字断言）与运行期清单 `shellNavItemsFor(t)` **同步加第 8 项**，
  两份清单保持逐字一致（文件自带注释「zh 态的取值与 `kShellNavItems` 逐字相同」必须仍为真）。
  既有逐字断言该常量的测试由 B2 同步更新。
- **去编号**：删 `_NavRow` 里的序号盒子（`SizedBox(width: scaledLabelSize * 1.5)`）与 `_pad2(widget.index + 1)`，
  `_pad2` 辅助函数一并删除；`Flexible` 标签保留。
- **对齐**：设置行的「图标 + 文字」左缘与**去编号后的导航文字左缘**一致 ⇒ 两者用**同一个 padding 常量**，
  **禁在 widget 里逐处写死像素**（§7.1）。
- 设置图标：改用 Material **`Icons.settings` / `Icons.settings_outlined`**（§7.1 已把设置类 Material
  图标列入在册），**单色、语义明确**，并有文字「设置」伴生；弃用当前 16px 自绘 6 齿小齿轮
  （`goal_gear_button.dart` 保留文件不删，但不再用于左栏底部；横排模式一并统一）。

### 2.7 版本号

- `apps\desktop\pubspec.yaml`：`1.2.5+6` → **`1.2.6+7`**；
  `app_version.dart` 与版本字面量测试**三处一致**。
- 出包：`make_installer.ps1 -Version '1.2.6'`（**必须显式传 -Version**，默认仍是 1.0.0）。

### 2.8 中段修订（2026-12-02，Worker A / B1 交付后控制器订正）

- **Worker A（数据层）已交付**：core_domain **+94**（基线 91）/ core_db **+152**（基线 144）/
  core_data **+293**（基线 274），三包 analyze 全逐字 `No issues found!`。
  频率模型 = `habit` 加两列 `frequency_unit` / `frequency_times`（core_db schema **v8**），冻结件
  `docs\schema_v1.sql` 未动、既有 CHECK 未改。
- **Worker B1（导航外壳）已交付**：`nav_rail.dart` 去编号 + 底部「设置」改 Material `Icons.settings` + 文字，
  与导航文字左缘共用 `_navContentInsetX = 8`（实测同为 22.0px）；新测试
  `apps\desktop\test\b41_nav_no_number_test.dart` 3 例全绿。
- **B1 留下的 13 条必然红**（去编号 / 换齿轮导致，既有测试尚未同步），由 **B2 同步**：
  `shell_nav_rail_test.dart`（4）/ `task64_nav_gear_test.dart`（4）/ `b16_nav_learning_test.dart`（2）/
  `b17_nav_seven_test.dart`（2）/ `nav_rail_footnote_test.dart`（1）。
- **B1 的归因错误，须由 B2 重测定性**：`scale200_overflow_test.dart`「英文态 200% 今日页零溢出」红
  （`RenderFlex overflowed by 91 pixels on the right.`）。B1 判「与本写集无交集」，**但该用例挂的是
  整棵 `ActLogApp(textScale: 2.0)`（含左栏）而非裸 `TodayPage`** ⇒ 该溢出很可能是新增的「设置」文字
  在英文态 200% 下撑破左栏。B1 事后已把该文案改为 `Flexible` 包裹 ⇒ **B2 必须重测**：仍红则由 B2
  定位并修复，绿则记为 B1 已解决。
- **全量用例数**：B40 基线 1319 + B1 新增 3 = 1322；B2 交付时必须报**精确总数**（控制器据此传
  `-ExpectDesktopTests`，是精确等值硬判据）。

## 3. 验收判据（全部要盘上证据，不靠源码阅读）

1. **门禁**：`reports\task51-gate.ps1 -ExpectDesktopTests <当轮实测数>`
   （跑前**必须**先 `Move-Item apps\desktop\build\test_cache\build …\build_stale_b41_<ts>`，
   否则 OS Error 183 挂死）。期望：`flutter analyze` 逐字 `No issues found!`；
   desktop 测试数 = 当轮实测；core_data / core_db / core_domain 不低于现基线 274 / 144 / 91；
   `VIOLATIONS=0`；`OUT_OF_SET=0`；`PS1_ASCII_VIOLATIONS=0`。
2. **越界比对**：控制器写集外**零**改动 ⇒ `VIOLATIONS=0`。
3. **出包**：`flutter build windows --release`（cwd = `apps\desktop`）+ `make_installer.ps1 -Version 1.2.6`；
   判据用构建树 `data\app.so` 的 sha16（**启动器 `actlog.exe` 恒定不可作判据**，坑 110）。
4. **装机验收**：装到 `D:\Program Files\actlog`，启动 + 截图/取帧，确认
   ① 左栏无编号 ② 底部「⚙ 设置」且左对齐 ③ 「待办池」下方有「习惯」 ④ 习惯管理页可增删改 + 打卡
   ⑤ 底部折线图可切时间范围。
5. **分发**：`release\` 顶层 exe 计数 = 1；旧包**改名归档**到 `reports\_release_archive_b41\`（不删，R4）。
6. **commit + push**（已授权）；**purge 边缘缓存**（已授权）⇒ cache-bust 回读命中新版本。

## 4. 本轮工具坑（已踩）

- 跑全量前先挪走 `apps\desktop\build\test_cache\build`（改名，不删）。
- `flutter build` 必须在 `apps\desktop` 目录内跑。
- `make_installer.ps1` 默认 `$Version` = 1.0.0，必须显式传。
- 启动器 `actlog.exe` 恒定不可作判据。
- `docs\relay.json` 台账：只 `notes_append`；先 dry-run 再正式；判据标记
  `LEDGER_CAS_OK` → `LEDGER_RULES_OK` → `LEDGER_DRYRUN verified=true` → `LEDGER_COMMITED`。
- 站内回读**必须带 cache-busting 参数**，裸读可能是边缘旧副本；`download.php` 是 `no-store` 不受影响。
- `git push` 代理断（unexpected eof）与直连断（Recv failure）两种都要试；**不改用户全局 git config**。
- 可恢复删除只有 `mavis-trash.cmd -- "<绝对路径>"` 一条路；项目口径是**改名归档**。
- 改 `packages\core_db\lib\src\tables.dart` 后**必须**重新生成 `connection.g.dart`。
