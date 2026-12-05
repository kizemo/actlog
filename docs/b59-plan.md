# B59 计划 · 移动端记录页可用化（第二轮）

> 批次：B59
> 立项日期：2026-12-05
> 前置：B58（移动端首版壳，三 tab 真实实现，desktop 测试基线 1469）
> 规范真源：`AGENTS.md`（§2 铁律 R1–R9、§5 坑速查、§7 状态快照）
> 本文件是 B59 的进度台账；复选框只有控制器（root session）可以打勾。

## §1 背景（盘上实测事实，非转述）

- B58 已交付移动端壳：`MobileShellApp`（`apps\desktop\lib\src\mobile_shell.dart`）+ 三个 tab
  （`today` / `records` / `capture`，`lib\src\mobile\mobile_home.dart`，762 行）+ 真实 DB Provider
  （`lib\src\mobile\mobile_data.dart`，91 行）+ 中文文案（`lib\src\mobile\mobile_strings.dart`）。
- B58 收口时三 tab 已零 TODO/零占位/零假数据兜底；因此 B59 不能写「补桩」，必须是新增量。
- 移动端现有交互深度（`grep` 实测，`mobile_home.dart` 全文件仅 5 处交互点）：
  - 底部导航 tab 切换（`onTap`，:250）
  - 习惯打卡 `Checkbox`（:438，写 `habit.upsertCheckin`，取消勾选写 `skip`）
  - 录入页两个 `TextField` + 保存按钮（:647 / :657 / :671）
  - **记录页 `_RecordsTab`（:489–555）是纯只读列表**：按日期分组渲染 `_EntryRow`，无搜索、无筛选、
    无点击、无编辑、无删除。
- 仓储层能力已具备（`packages\core_data\lib\src\repositories.dart`，`PlanItemRepository`）：
  `listByDate` / `listRange` / `watchByDate` / `setTitle` / `setDetail` / `setStatus` /
  `setResultNote` / `softDelete` / `moveToDate` / `setQuadrant` / `setPriorityAbc` / `promote`。
  ⇒ 记录页的查询、编辑、删除**全部可直接调用现有 API**，无需修改 `packages\**`，无 DB schema 变更。

## §2 目标

把移动端「记录」tab 从只读列表升级为可用的日常界面：

1. **可查**：关键词搜索（标题 + 备注，本地过滤）。
2. **可筛**：按状态筛选（全部 / 待办 / 已完成 / 已放弃），与搜索叠加。
3. **可改**：点条目打开详情底部弹层，可改标题、备注，可标记完成 / 已放弃。
4. **可删**：详情内软删除，二次确认。
5. **窗口合理**：记录页浏览窗口从 7 天扩到 30 天（新 provider 走 `listRange`），today tab 不变。
6. **可验**：新增 widget/单元测试 ≥ 12 例；四包 analyze 逐字 `No issues found!`；demo 基线不倒退。

## §3 非目标（本批明确不做）

- 不改 `packages\**` 任何文件（含 core_data / core_db / core_domain）。
- 不改数据库 schema、不新增迁移、不改 `SettingsRepository`。
- 不新增桌面端（`startDesktop`）行为，`lib\main.dart` 的 `startDesktop` 分支逐字不动。
- 不引入新第三方依赖（`pubspec.yaml` 的 dependencies 零变更）。
- 不做设置页、不做习惯管理（新增/编辑习惯）、不做多语言搬迁移（`mobile_strings.dart` 保持现状风格）。
- 不做 git 写操作（commit / push / tag 一律留给控制器在用户授权后执行）。

## §4 写集

| 角色 | 可写范围 |
|---|---|
| worker（W1） | `apps\desktop\**` |
| 控制器 | `docs\**`、`reports\**`、根 `AGENTS.md`（台账行） |

派工契约（R8）：worker 必须显式指定模型
`custom_provider:provider-aa5659/deepseek-v4.1-flash-1017` 与 `effort=max`。

## §5 棒次

- [x] T1 数据层：新增 30 天历史 Provider（`listRange`），沿用 `mobile_data.dart` 的 provider 风格；
      记录页 `_RecordsTab` 切到新 Provider；`mobileTodayEntriesProvider` 与 today tab 行为不变。
- [x] T2 搜索：记录页顶部搜索框，输入即时本地过滤（`title` + `detail` 包含匹配，大小写不敏感，
      去首尾空白）；空结果要区分「窗口内无记录」与「有记录但无匹配」两种文案。
- [x] T3 筛选：四个状态 `FilterChip`（全部 / 待办 / 已完成 / 已放弃），与搜索条件叠加生效；
      筛选后仍按日期倒序分组。
- [x] T4 详情与编辑：点条目打开 `showModalBottomSheet` 详情，可改标题、备注并保存
      （`setTitle` / `setDetail`，空标题拒绝保存并提示）；可一键标记完成 / 已放弃
      （`setStatus`）；写后 invalidate 相关 provider 并由列表体现。
- [x] T5 软删除：详情内「删除」按钮 → 二次确认对话框 → `softDelete`；取消不写库。
- [x] T6 文案：新增 getter 进 `mobile_strings.dart`，风格与 B58 现有 getter 一致（中文，非 l10n 搬移）。
- [x] T7 测试：新增 `apps\desktop\test\b59_mobile_records_test.dart`，≥12 例：
      搜索匹配/不匹配/大小写、状态筛选各分支、搜索+筛选叠加、空结果两态、编辑保存拒绝空标题、
      标记完成/放弃、删除确认与取消；既有 `b58_mobile_shell_test.dart` 13 例必须保持全绿。
- [x] T8 自验门禁：desktop `flutter analyze` 逐字 `No issues found!`；desktop 全量测试
      `1469 + 新增` 全绿；`packages\` 三包测试数不得变化（core_data 363 / core_db 177 / core_domain 94）；
      `git status --porcelain -uall` 必须只含声明写集内的路径。
- [x] T9 控制器复核 + 设备验收：控制器独立复跑 analyze/测试/`reports\task51-gate.ps1`；
      模拟器 `emulator-5554` 装 APK 验证搜索/筛选/编辑/删除可用并取帧（`-WithAndroid` 开态）。
- [x] T10 收口：`docs\handoff-b59-20261205.md`、本文件复选框全打勾、`AGENTS.md` §7 插入 B59 收口行。

## §6 验收判据（硬）

1. `flutter analyze`（desktop）逐字 `No issues found!`，不许用关键词计数代替。
2. desktop 全量测试：`1469 + 新增例数`，0 fail（实测数字以当轮为准，收口时盘上回读）。
3. `packages\core_data` 363 / `core_db` 177 / `core_domain` 94 三包测试数不变。
4. 越界比对：worker 交付路径全部落在 `apps\desktop\**` 内；`VIOLATIONS=0`、`OUT_OF_SET=0`。
5. 新增/修改的 `.ps1`（如有）纯 ASCII + CRLF + 无 BOM；Dart 源 LF、无 BOM、`print(` 计数 0。
6. 记录页四个能力在模拟器上可操作（开态设备验收 PASS）。
7. `release\` 顶层 exe 计数保持 1，唯一可分发包不发生替换（R3）。

## §7 风险与已知坑

- **磁盘**：`apps\desktop\build\test_cache` 累积约 43 GB，F 盘余量约 15.9 GB。跑全量前必须先把
  `apps\desktop\build\test_cache\build` 用 `Move-Item` / `Rename-Item` 改名挪走（同卷改名不耗空间），
  否则 OS Error 183 挂死。按 R4 不得删除归档目录。
- **门禁测试数**：`reports\task51-gate.ps1` 对 desktop 用例数是精确等值比较，复跑必须带
  `-ExpectDesktopTests <当轮实测>`；脚本内建 `$baseline=596` 输出的 `DESKTOP_DELTA` 不是本轮增量。
- **既有 13 例**：`b58_mobile_shell_test.dart` 断言了记录页现有结构（标题/空态文案/分组），
  改 `_RecordsTab` 时必须同步保持这些断言成立，否则改测试要说明理由并保证覆盖不减。
- **mobile strings**：中文 getter 暂留在 `mobile_strings.dart`（B58 的既定偏离），本批不搬 l10n。
- **`.ps1` 中文**：内嵌中文会触发 `PS1_ASCII_VIOLATIONS=1`，中文一律 `[char]0x....` 拼。
- **git**：工作树起点干净（HEAD `34e0174`，`origin/main` 同步）。worker 不做任何 git 写操作。

## §8 收口动作（控制器）

1. 独立复跑 analyze + 桌面/三包全量 + `reports\task51-gate.ps1 -ExpectDesktopTests <N>`。
2. 开态设备验收：`adb install` 新 APK，逐项操作 + 取帧，落 `reports\b59-android\`。
3. 写 `docs\handoff-b59-20261205.md`（完整全文，含盘上回读数字）。
4. 本文件 T1–T10 全打勾（等长替换）。
5. `AGENTS.md` §7 插入 B59 收口行（带当轮实测数字）。
6. git 写操作仅当用户当轮明确授权。