# B72-W2 派工书 · 设置页「数据快照」入口

- 批次：B72（计划 §73）· 角色：W2
- 模型（逐字）：`custom_provider:provider-aa5659/deepseek-v4.1-flash-1017`
- effort（逐字）：`max`
- 任务 id：派工后由控制器回写计划 §73.7

## 1 目标

`packages/core_db` 已有 `createDatabaseSnapshot` / `inspectSnapshot` /
`restoreDatabaseSnapshot`（B71），B72-W1 并行新增 `listSnapshots`。
但 `apps/desktop/lib` 目前**零引用** ⇒ 用户点不到这个功能。本单把它接进设置页。

## 2 W1 提供的契约（按此编码，不要自己另写一套）

```dart
class SnapshotListResult {
  final List<SnapshotInfo> snapshots; // 按 modifiedAt 倒序（新在前）
  final List<String> skippedPaths;    // 存在但读不成快照的绝对路径
  final bool directoryMissing;        // 目录不存在
}
Future<SnapshotListResult> listSnapshots(Directory directory);

class SnapshotInfo {
  final String path;
  final int byteLength;
  final bool integrityOk;
  final int userVersion;
  final DateTime? modifiedAt;         // 新增可选字段
}
```

W1 与你并行落盘；若 `listSnapshots` 尚未出现在
`packages/core_db/lib/src/snapshot.dart`，按上表签名先编码，编译期报缺就等 W1 或按
`SnapshotException`（`message` 带阶段名）做最小兼容，**不要修改 `packages/**`**。

## 3 写集

1. `apps/desktop/lib/src/pages/settings_page.dart`
2. `apps/desktop/lib/src/l10n/parts/settings.dart`（**全部语言**都要补 key，缺一不可）
3. `apps/desktop/test/**`（新增或扩展现有设置页用例）
4. 需要抽纯函数时：`apps/desktop/lib/src/data/` 下新文件

**不得**改 `packages/**`（W1 的地盘）、`tools/**`、`reports/**`、`AGENTS.md`、计划正文。

## 4 契约

- 快照目录：`<应用数据目录>\snapshots`（目录名常量 `snapshots`）。
  应用数据目录取现有解析结果（见 `apps/desktop/lib/src/app_paths.dart` 的
  `resolveDataDirectory`）。**先在盘上查它当前在启动链上被谁持有、从哪取**，
  不要自己重算一遍（重算会与运行时实际目录漂移）。
- live 库路径：`<数据目录>\fluxlog.db` —— 引用 `kDbFileName` 常量，
  **禁止**写 `'fluxlog.db'` 字面量。
- 设置页新增一个分组（沿用本文件现有的 `_sectionTitle` / `_SettingRow` /
  `_ActionButton` 体例，不要另起一套样式）：
  1. **立即备份**：`createDatabaseSnapshot(liveDb, <snapshots>\<UTC 时间戳>.db)`，
     成功后提示字节数与落盘路径。
  2. **刷新列表**：`listSnapshots(<snapshots>)`，每行显示时间 / 字节数 / 是否完整；
     `directoryMissing == true` 显示「还没有备份」的空态。
  3. **校验**：对选中项 `inspectSnapshot`。
  4. **恢复**：覆盖 live 库 ⇒ **必须走二次确认**（沿用本文件 `_confirmReset` 同款模式）；
     执行前**先关掉 drift 句柄**，恢复成功后**不就地重开**，提示「已恢复，请重启应用」
     并走与现有退出同一条路径关掉应用。
  5. **打开目录**：用系统文件管理器打开 `<snapshots>`。
- **逃生口（必须遵守）**：如果你在盘上确认「drift 句柄无法在本进程内安全关闭并退出」，
  则**砍掉第 4 项**，只交付 1 / 2 / 3 / 5，并在报告里写清盘上证据（`文件:行号`）。
  **不许**硬造一个不关句柄的恢复入口。

## 5 门禁与自检

- 先设镜像；`flutter` / `dart` 一律绝对路径：
  `F:\soft\flutter\flutter\bin\flutter.bat`、`F:\soft\flutter\flutter\bin\dart.bat`。
- 跑全量 `flutter test` **前**：把
  `F:\soft\00selfmade\fluxlog\apps\desktop\build\test_cache\build`
  用 `Move-Item` **改名挪走**（不删），目标写**字面全路径**；否则 OS Error 183 挂死。
- `flutter test --reporter compact` 全绿，报告实测 `+N`（B71 收口基线 1643）。
  `--reporter compact` 不打印通过用例名属正常，**0 命中 ≠ 没跑**。
- `flutter analyze`：逐字 `No issues found!`。
- Dart 源 = **LF 无 BOM**；新增代码不出现 `print(`。
- **不新增依赖**：`pubspec.yaml` / `pubspec.lock` 零改动。

## 6 交付

- 代码直接落盘。
- `reports\task73-w2-report.md` 必须包含：
  1. 设置页新增分组的控件清单与 `Key` 名（真机截图拿不到时用「用例名 + 断言点」代替）；
  2. 全部新增 l10n key 与覆盖语言数；
  3. `flutter test` 实测 `+N`；
  4. `flutter analyze` 逐字输出；
  5. 「恢复」这一项**是否交付**及盘上依据（`文件:行号`）；
  6. `pubspec.yaml` / `pubspec.lock` 未改的证明（`git diff --stat`）；
  7. **「已验证」与「未验证」分开写**。