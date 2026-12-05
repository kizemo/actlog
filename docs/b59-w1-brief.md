# B59 · W1 派工书（worker 唯一写集：`apps\desktop\**`）

> 你是本批唯一实现 worker。派工模型：`custom_provider:provider-aa5659/deepseek-v4.1-flash-1017`，effort `max`。
> 你不是根会话，没有父会话上下文。本文件自包含，读完即可开工。
> 规范真源：仓库根 `AGENTS.md`（先读 §2 铁律与 §5 坑速查）。本文与 `docs\b59-plan.md` 是 B59 的执行依据。

## §1 项目与仓库

- 仓库根：`F:\soft\00selfmade\practilog`（下文路径均相对此根）。
- Flutter：`F:\soft\flutter\flutter\bin\flutter.bat`；Dart：`F:\soft\flutter\flutter\bin\dart.bat`。
- 产品：PractiLog 桌面版（Flutter Windows）+ 移动端壳。移动端代码全部在 `apps\desktop\lib\src\mobile*\*\*`。
- 你**只能**改 `apps\desktop\**`。严禁改 `packages\**`、`docs\**`、`reports\**`、根 `AGENTS.md`、
  `pubspec.yaml` 依赖段、`android\` 原生代码（本批不涉及）。
- **严禁任何 git 写操作**（不 add / 不 commit / 不 push / 不 tag / 不 stash）。只读 `git status` 允许。

## §2 必读（按顺序，全部用 read 工具）

1. `AGENTS.md` §2（铁律 R1–R9 与门禁表）+ §5（坑速查）。
2. `docs\b59-plan.md`（本批目标、写集、10 个棒次、硬判据）。
3. `apps\desktop\lib\src\mobile\mobile_data.dart`（91 行，Provider 风格 + `mobileReadyLine` 日志行）。
4. `apps\desktop\lib\src\mobile\mobile_home.dart`（762 行；重点 `_RecordsTab` :489、`_EntryRow` :712、
   `_HabitRow` :422、`_CaptureTab` :561、`_MobileBottomBar` :215）。
5. `apps\desktop\lib\src\mobile\mobile_strings.dart`（中文 getter 现有风格，新增文案照抄风格）。
6. `apps\desktop\test\b58_mobile_shell_test.dart`（13 例，既有断言的写法与 harness 搭建方式；
   你的新测试可以复制其 harness，但不得改弱既有断言）。
7. `packages\core_data\lib\src\repositories.dart` 的 `PlanItemRepository`（:307 起，重点
   `listRange` :323、`setTitle` :869、`setDetail` :848、`setStatus` :808、`softDelete` :926）。
   **只读**，不要改。

## §3 现状事实（已验证，不要重新猜）

- `PlanItemData` 字段至少有：`id`、`date`（`YYYY-MM-DD` String）、`title`、`detail`、`status`、
  `createdAt`。以你读到的源码为准。
- `mobileRecentEntriesProvider` = 近 7 天 `planItem.listRange`。
- `_RecordsTab` 现状：`AsyncValue` 三态（loading / error / empty）+ 按 `date` 倒序分组渲染
  `_EntryRow`，外层 `RefreshIndicator` 下拉刷新 invalidate 两个 provider。
- 移动端纪律：不得 import `window_manager` / `tray_manager` / `desktop_shell.dart`；
  页面数据必须全部来自真实 DB 仓储，禁止硬编码 / 假数据兜底。
- desktop 当前测试基线 **1469**（B58 收口实测），你的新增例数应让总数 = 1469 + N（N ≥ 12）。

## §4 任务（严格按 T1–T7 顺序，全部完成）

### T1 30 天历史 Provider
- 在 `mobile_data.dart` 新增 `mobileHistoryEntriesProvider`：读 `planItem.listRange(start, today)`，
  start = today 往前 29 天（共 30 天），日期计算沿用该文件既有日期工具/`todayProvider` 风格。
- `_RecordsTab` 改用新 Provider；`mobileTodayEntriesProvider` / today tab 行为逐字不变。
- 刷新逻辑同步覆盖新 Provider。

### T2 搜索
- 记录页顶部加搜索输入框（`TextField`，带清除按钮即可，不强制 `SearchBar`）。
- 过滤在内存中对 `title` + `detail` 做包含匹配：`toLowerCase()`，输入去首尾空白，空输入 = 不过滤。
- 空结果两种文案：窗口内无记录 vs 有记录但无匹配（新增两个 getter）。

### T3 状态筛选
- 四个 `FilterChip`：全部 / 待办 / 已完成 / 已放弃（映射 `PlanStatus` 枚举，以源码为准）。
- 与搜索叠加（先筛选后搜索或反之均可，结果必须一致）；筛选结果仍按日期倒序分组。

### T4 详情与编辑
- `_EntryRow` 增加点击 → `showModalBottomSheet` 详情：
  - 显示日期、当前状态、标题（可编辑 `TextField`）、备注（可编辑多行 `TextField`）。
  - 「保存」：标题 trim 后为空 ⇒ 不写库并提示；否则 `setTitle` + `setDetail`，成功后
    invalidate `mobileHistoryEntriesProvider` + `mobileTodayEntriesProvider` 并关闭弹层。
  - 「标记完成」「标记已放弃」：`setStatus`，写后同样 invalidate 并由列表体现。
- 错误路径要 `SnackBar` 提示（参考 `_toggleHabitCheckin` :461 的写法），不得静默吞异常。

### T5 软删除
- 详情内「删除」按钮 → `AlertDialog` 二次确认 → `softDelete(id)`；
  取消 / 点外部关闭 ⇒ 不写库。成功后 invalidate + 关弹层。

### T6 文案
- 所有新文案以中文 getter 加进 `mobile_strings.dart`，命名与现有 `mobile*` 前缀风格一致。
  不要新建 l10n 文件，不要改 `l10n\parts\**`。

### T7 测试
- 新建 `apps\desktop\test\b59_mobile_records_test.dart`，≥12 例，至少覆盖：
  1) 搜索命中 / 不命中 / 大小写不敏感；
  2) 四个筛选 chip 各自结果；
  3) 搜索 + 筛选叠加；
  4) 空结果两种文案的区分；
  5) 编辑保存：正常写入、空标题被拒绝；
  6) 标记完成 / 已放弃调用 `setStatus`；
  7) 删除：确认后调用 `softDelete`、取消不调用。
- 数据来源用测试内 fake/真内存 DB（照抄 `b58_mobile_shell_test.dart` 的既有做法），
  不得为了测试在生产代码里塞可变全局开关。
- 既有 `b58_mobile_shell_test.dart` 13 例必须保持通过；若因结构变更必须改断言，
  只能改「结构性定位」，不得降低覆盖或删除断言，并在交付说明里逐条解释。

## §5 编码纪律

- Dart 源文件：**LF** 行尾、UTF-8 无 BOM、禁止 `print(`（用调试日志走既有 logger）。
- 不新增依赖；不引入 `dart:io` 到移动端 UI 层（除非既有代码已这么用）。
- 保持 `mobile_*.dart` 现有分层：数据 → `mobile_data.dart`，视图 → `mobile_home.dart`，
  文案 → `mobile_strings.dart`。若单个 widget 文件超 1000 行，可拆 `mobile\mobile_records.dart`，
  但拆出后必须同步 import 与测试。
- 注释写「为什么」，不写「是什么」。中文注释允许（与既有文件一致）。
- 不改 `lib\main.dart` 的 `startDesktop` 分支；不改 `android\`、`ios\`、`windows\` 原生目录。

## §6 自验（交付前你本人必须跑，并把原始输出贴进交付说明）

```powershell
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
$root='F:\soft\00selfmade\practilog'
# 0) 跑测试前必须先改名挪走测试缓存（不得删除）
$tc = Join-Path $root 'apps\desktop\build\test_cache'
if (Test-Path (Join-Path $tc 'build')) { Rename-Item (Join-Path $tc 'build') ('build_b59w1_' + (Get-Date -Format 'yyyyMMdd_HHmmss')) }
# 1) analyze（desktop）
& 'F:\soft\flutter\flutter\bin\flutter.bat' analyze   # 在 apps\desktop 内执行，期望逐字 No issues found!
# 2) 全量测试（desktop）
& 'F:\soft\flutter\flutter\bin\flutter.bat' test --reporter compact   # 期望 1469+N 全绿
# 3) 确认 packages 零改动
git -C $root status --porcelain -uall    # 只允许出现 apps\desktop\ 下的路径
```

- 若 analyze 或测试失败，修到全绿再交付；不要把红色结果交上来。
- 测试数必须盘上回读（`--reporter compact` 末行 `All tests passed!` 前的计数或 `+N`），
  不许估算。

## §7 交付格式（你的最终回答必须包含）

1. **改动文件清单**（每个文件一行：路径 + 动作 + 行数变化）。
2. **T1–T7 逐项完成情况**（每条一行，未做写「未做 + 原因」）。
3. **自验原始输出**：analyze 末行、测试汇总行（含总用例数）、`git status --porcelain -uall` 全文。
4. **测试数字**：desktop 总数（旧 1469 → 新 N）、新增用例文件与例数。
5. **偏离与风险**：任何与派工书的偏离、你发现但未修的隐患、需要控制器决策的点。
6. **不要**在回答里贴大段源码；用「路径:行号 + 一句话说明」代替。