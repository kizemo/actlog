# B72-W1 派工书 · `core_db` 快照列表（只读扫描）

- 批次：B72（计划 §73）· 角色：W1
- 模型（逐字）：`custom_provider:provider-aa5659/deepseek-v4.1-flash-1017`
- effort（逐字）：`max`
- 任务 id：派工后由控制器回写计划 §73.7

## 1 目标

B71（计划 §72）已把「造快照 / 校验 / 恢复」落进
`packages/core_db/lib/src/snapshot.dart`：
`createDatabaseSnapshot` / `inspectSnapshot` / `restoreDatabaseSnapshot`。
桌面端要列出现有快照，`core_db` 侧缺一个**只读目录扫描**。本单只加这一个能力。

## 2 写集（只碰这三处）

1. `packages/core_db/lib/src/snapshot.dart`（追加）
2. `packages/core_db/lib/core_db.dart`（仅当需要补 export）
3. `packages/core_db/test/snapshot_recover_test.dart`（追加用例）

**不得**改 `tables.dart` / `connection.dart` / `connection.g.dart` / 任何迁移文件 ⇒
`user_version` 必须仍为 10；`snapshot_meta` 表**不写任何行**。

## 3 契约（W2 按此写 UI，签名与语义不得改）

```dart
/// 一次快照目录扫描的结果。
class SnapshotListResult {
  /// 可解析的快照，按 modifiedAt 倒序（新在前）。
  final List<SnapshotInfo> snapshots;

  /// 存在但读不成快照的绝对路径（不打断整体扫描）。
  final List<String> skippedPaths;

  /// 目录本身不存在（此时 snapshots / skippedPaths 均为空）。
  final bool directoryMissing;
}

Future<SnapshotListResult> listSnapshots(Directory directory);
```

语义：

- `directory` 不存在 ⇒ 返回 `directoryMissing: true` 的空结果，**不抛异常**。
- 只扫 `directory` **顶层**、扩展名 `.db`（大小写不敏感）的普通文件；**不递归**。
- 每个候选走现有 `inspectSnapshot`；捕获 `SnapshotException` ⇒ 该路径进
  `skippedPaths`，**不得**打断整体扫描。
- `integrityOk == false` 的快照**保留在 `snapshots` 里**（UI 要能显示「不完整」），
  不要因为不完整就丢进 `skippedPaths`。
- 排序键取文件 mtime；mtime 读不到时排到末尾（不得抛）。

## 4 `SnapshotInfo` 的向后兼容增补

- 新增可选字段 `final DateTime? modifiedAt;`，构造参数为可选命名参数，`const` 保留。
- 由 `listSnapshots` 填文件 mtime。
- `createDatabaseSnapshot` / `inspectSnapshot` / `restoreDatabaseSnapshot` 的**现有行为、
  现有报错文本、现有测试断言一条都不许改**（已有 7 条用例必须原样通过）。

## 5 门禁与自检

- 跑任何 dart 命令**前**先设镜像（否则 `pubspec.lock` 漂成 pub.dev）：
  `$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'; $env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'`
- `dart` 必须用绝对路径 `F:\soft\flutter\flutter\bin\dart.bat`（裸 `dart` 不在 PATH，
  会「假绿」）。
- `packages\core_db` 下 `dart test`：全绿，报告**实测用例总数**（B71 收口基线 202）。
- `dart analyze`：逐字 `No issues found!`。
- **不新增依赖**：`pubspec.yaml` / `pubspec.lock` 零改动；改了就回退。
- Dart 源文件 = **LF 无 BOM**；新增代码不出现 `print(`。

## 6 交付

- 代码直接落盘。
- `reports\task73-w1-report.md` 必须包含：
  1. 改了哪几个文件、各多少行；
  2. `listSnapshots` 新增用例清单（用例名 + 断言点），逐条对应 §3 / §4 的语义；
  3. `dart test` 实测用例总数；
  4. `dart analyze` 逐字输出；
  5. `pubspec.yaml` / `pubspec.lock` 未改的证明（`git diff --stat` 输出）；
  6. **「已验证」与「未验证」分开写**。