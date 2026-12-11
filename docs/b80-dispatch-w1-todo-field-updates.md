# B80 派工书 · W1 · 待办字段级更新（数据层）

> 唯一实现契约。本文件优先于计划正文（AGENTS.md §2 R8）。
> 真源规范：`F:\soft\00selfmade\fluxlog\AGENTS.md`。动手前至少读完 §2 铁律 R1–R9、§3 验证装置地图、§5 本机工具坑 164–190。
> 仓库根：`F:\soft\00selfmade\fluxlog`。一切产出落在该目录内。

## 0. 硬约束（不可协商）

1. **R1 写集纪律**：你只能改 §2 列出的文件。**不得**改 `apps\**` 任何文件（含测试）、不得改 `packages\core_data` 以外任何包、不得改 `docs\**`、`reports\**`、`AGENTS.md`。
2. **R3 分发禁令**：不得抬版本、出包、站内替换、打 tag、发 GitHub Release、发 APK、`git commit`、`git push`。需要这些才能完成 ⇒ 停下并在报告里写明，不要自行执行。
3. **R4 不删文件**：永久删除禁止。清理一律 `Rename-Item` 改名归档。
4. **R7 项目边界**：仓库根 = `F:\soft\00selfmade\fluxlog`（`00selfmade` 带 d）。一律绝对路径 + `git -C <repo>`，不要 `Set-Location`。**禁止读取 `maintenance\task-state\LATEST.md`**（属别的项目）。
5. **R9 对外可见文本一律英文**；本仓库内部 docs 可中文。本任务不新增任何用户可见文案。
6. **门禁硬判据**：`packages\core_data` 的 `flutter analyze` 必须**逐字** `No issues found!`；`flutter test` 必须全绿。**不得放宽任何判据**。
7. **本机工具坑**：
   - 跑任何联网 Flutter/Dart 命令前先清 5 个代理环境变量（`ALL_PROXY` / `http_proxy` / `https_proxy` / `HTTP_PROXY` / `HTTPS_PROXY`，它们指向未运行的 `127.0.0.1:49183` ⇒ errno 1225）：
     ```powershell
     $env:http_proxy=$null; $env:https_proxy=$null; $env:ALL_PROXY=$null; $env:HTTP_PROXY=$null; $env:HTTPS_PROXY=$null
     ```
   - 不要裸跑 `git status`（0xE9 崩）：`& git --no-pager -C <repo> status --porcelain -uall`。
   - `Move-Item` 搬目录会被安全策略拦 ⇒ 只能 `Rename-Item` 改名。

## 1. 背景与目标

B80 批次用户需求第 3 项：待办池列表项要能**就地编辑**标题 / 重要性 / 紧急性 / 到期时间。桌面端 UI 由 W2 实现，**本任务负责数据层能力**：待办实体目前**没有任何字段级更新方法**，`TodoRepository` 方法全表只有 `listOpen` / `listWithDone` / `create` / `markDone` / `markUndone` / `softDelete` / `pullToPlan`（`packages\core_data\lib\src\repositories.dart:1102` 起）。W2 会按 §3 固定签名调用你新增的方法。

## 2. 写集（只有这三个）

| 文件 | 动作 |
|---|---|
| `packages\core_data\lib\src\repositories.dart` | 新增 `TodoRepository` 的三个字段级更新方法 + 私有 `_patch` 辅助 |
| `packages\core_data\test\todo_repository_test.dart` | 补测试用例 |
| `packages\core_data\lib\src\models.dart` | **仅当**确实需要新的载荷类型时才动；优先在 `repositories.dart` 内部私有实现，不动此文件 |

**不得**改：`packages\core_db\**`（本任务**不需要 schema 迁移**：到期时间维持纯日期 `YYYY-MM-DD`）、`packages\core_domain\**`、`apps\**`、其它 `packages\core_data\test\**` 文件。

## 3. 固定契约（W2 按此调用，签名不得擅自改动）

```dart
// packages/core_data/lib/src/repositories.dart，TodoRepository 内新增
Future<void> setTitle(int todoId, String title);
Future<void> setQuadrant(int todoId, Quadrant quadrant);
Future<void> setDueDate(int todoId, String? dueDate); // null = 清除到期时间
```

- 参数名与类型**逐字**按上表实现。
- `Quadrant` 来自 `packages\core_domain\lib\src\enums.dart:19-40`（4 值枚举，`isImportant` / `isUrgent` 为派生属性）。
- 若你认为签名必须改：**先在报告里写明理由与替代签名，不要单方面改**（W2 已按上表写调用）。

## 4. 实现要求

1. **先读真源**：
   - `packages\core_data\lib\src\repositories.dart:1102` 起 `TodoRepository` 全类。
   - `packages\core_data\lib\src\repositories.dart:869-880` `PlanItemRepository.setTitle`（字段级更新的既有写法）。
   - `packages\core_data\lib\src\repositories.dart:1189-1214` `create` 里的 `writeWithOplog`（**增量落 oplog**，保证改动能同步到移动端 —— 三个新方法必须同样写 oplog，不能只改主表）。
   - `packages\core_db\lib\src\tables.dart` 中 todo 表定义（确认 `quadrant` / 重要紧急相关列 / `due_date` 的真实列名与是否可空）。
   - `packages\core_data\test\todo_repository_test.dart` 现有用例与真库夹具写法。
2. **三个方法的语义**：
   - `setTitle`：更新标题；**空串或全空白标题必须被拒**（与 `create` 的既有校验口径对齐：先读 `create` 怎么校验，就怎么拒；拒绝方式用既有同款异常类型，不要新造异常体系）。失败时**不得**留下半写状态（要么整条不动，要么整条成功）。
   - `setQuadrant`：把 `quadrant` 落到主表对应列；**若表里同时存在 important/urgent 派生列或冗余列，必须同步更新**，不能只改一列导致两处不一致。落库后 `listOpen` / `listWithDone` 读出的 `isImportant` / `isUrgent` 必须与传入的 `Quadrant` 一致。
   - `setDueDate`：写入 `YYYY-MM-DD`；传 `null` 时**清除**到期时间（置 NULL，而不是写空串）。写入值不做本地化/格式化改写，保持与 `create` 相同的规范化口径。
3. **oplog**���三个方法都要追加与 `create` 同构的 oplog 条目（内容变化才写；值没变时不写脏日志 —— 若 `create` 的写法无法区分"值没变"，就照 `PlanItemRepository.setTitle` 的口径来）。
4. **幂等与并发**：同一 todo 连续两次 `setTitle` 到同一标题不应产生异常；不要在方法里做跨方法的批量事务（与既有仓储风格一致即可）。
5. **不要顺手重构** `TodoRepository` 的其它方法、不要改列名、不要改表结构、不要加索引。

## 5. 测试要求（`packages\core_data\test\todo_repository_test.dart`）

至少覆盖（沿用该文件既有的真库夹具与断言风格）：
1. `setTitle` 改标题后，`listOpen` / `listWithDone` 读到的就是新标题；oplog 增量 +1。
2. `setTitle` 传空串/空白 ⇒ 被拒，且**库中标题保持原值**。
3. `setQuadrant` 切象限后，重要/紧急派生值与传入 `Quadrant` 一致（四个象限至少各测一遍或参数化）。
4. `setDueDate` 写入日期后能读回；传 `null` 后到期时间被清除（不是空串）。
5. 三个方法都**不改动** `status` / 完成标记 / `deleted` 等其它字段。
6. 对不存在的 todoId 调用 ⇒ 行为与既有方法一致（照抄 `markDone` / `softDelete` 对不存在 id 的处理口径：抛错或静默，不要自创第三种）。

测试断**行为与数据**，不断字形/像素。

## 6. 验证装置（你必须自己跑，并贴真实输出）

```powershell
$ErrorActionPreference = 'Continue'
$B = 'F:\soft\00selfmade\fluxlog'
$env:http_proxy=$null; $env:https_proxy=$null; $env:ALL_PROXY=$null; $env:HTTP_PROXY=$null; $env:HTTPS_PROXY=$null
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
& 'F:\soft\flutter\flutter\bin\flutter.bat' analyze --no-pub    # 在 packages\core_data 下跑，期望逐字 No issues found!
& 'F:\soft\flutter\flutter\bin\flutter.bat' test --no-pub      # 期望全绿，并报出**新增后的真实用例总数**
```
（`flutter` 可执行路径以本机实际为准；若 `F:\soft\flutter\flutter\bin\flutter.bat` 不存在，用 `Get-Command flutter` 找到的真实路径，并在报告里写明你用的路径。）

**注意**：core 四包的 `analyze` 在总门禁里是**不带** `--no-pub` 跑的（`reports\task51-gate.ps1` L173 保持 `@('analyze')`），所以你必须**额外**跑一次不带 `--no-pub` 的 analyze，确认也干净。

## 7. 报告格式（贴进最终回答，别写文件）

1. 实际改动的文件清单（相对仓库根）+ 每个文件改了什么（方法级）。
2. `flutter analyze`（带与不带 `--no-pub` 两种）与 `flutter test` 的**真实输出摘要**：analyze 是否逐字 `No issues found!`；`core_data` 用例总数**新增后是多少**（控制器要拿它更新门禁期望值，必须是盘上回读的真实数）。
3. 新增用例名清单（每条一行 + 一句断言意图）。
4. 与 §3 契约的任何偏差（没有就写"无偏差"）。
5. 明确写出**未做**的事（例如"未做 schema 迁移""未动 apps\**"）。
6. 自检：你是否改过 §2 写集之外的文件？逐条回答（应为"否"，若为"是"必须给出路径和原因）。

## 8. 不要做的事

- 不要动 `packages\core_db\**`（不需要迁移）。
- 不要改 `packages\core_data` 里**除** `TodoRepository` 之外的仓储类。
- 不要给到期时间加时分秒（本批裁决：到期时间维持纯日期）。
- 不要 commit / push / 出包。
- 不要读 `maintenance\task-state\LATEST.md`。
