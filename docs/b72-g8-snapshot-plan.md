# B71 · G8 快照可恢复能力落地 —— 派工书（计划节 §72 · Task 72）

> 本文件是本批**唯一实现契约**（AGENTS.md §2 R8：派工书 brief 优先于计划正文）。
> worker 拿到本文件后**不得自行扩大范围**；需要越出写集时，先回报控制器追认。

---

## 0. 背景（为什么做这一批）

B69 收口遗留 ⑥：**G8 快照可恢复能力 ABSENT**（`tools/gates/g8_snapshot_recover.ps1`
装置已就位，但它只做能力**扫描**：`packages/core_db/lib` 等目录里出现
`VACUUM INTO` / `restoreSnapshot` / `createSnapshot` / `backupDatabase` /
`DatabaseBackup` 任一字样，即判 `G8_VERDICT=FAIL`；否则 `G8_VERDICT=ABSENT` exit 0）。

本批把 `ABSENT` 变成**真能力 + 真判据**：

- **W1**：`packages/core_db` 落地「造快照 → 校验 → 恢复」能力 + 单测（产品能力）。
- **W2**：`tools/gates` 把 G8 从**扫描器**升级成**真判据**（自己造数据 → 造快照 →
  破坏 → 恢复 → 比对），并带**负控样本**证明判据有牙。

> ⚠️ **同批收口红线**：W1 一旦落地 `VACUUM INTO` 字样，**旧的** G8 扫描器会立刻判
> `FAIL`。所以 **W1 与 W2 必须同批收口**；两波之间的门禁必然红，属预期，
> **不得据此判红本批**，但收口时必须给出「最终树绿 + 中间态红（预期）」两条读数。

---

## 1. 写集表（R1：控制器零改 `packages\` / `apps\` / `tools\`，实现全部经 worker 落笔）

| 角色 | 独占路径 | 波次 |
|---|---|---|
| worker W1 | `packages/core_db/lib/src/snapshot.dart`（**新建**） | W1 |
| worker W1 | `packages/core_db/lib/core_db.dart`（**只许追加一行 export**，既有 5 行逐字不动） | W1 |
| worker W1 | `packages/core_db/test/snapshot_recover_test.dart`（**新建**） | W1 |
| worker W1 | `reports/task72-w1-report.md`（证据报告） | W1 |
| worker W2 | `tools/gates/g8_snapshot_recover.ps1`（**整体重写**） | W2 |
| worker W2 | `tools/gates/g5g8/g8_snapshot_recover.dart`（**新建**） | W2 |
| worker W2 | `reports/task72-w2-report.md`（证据报告） | W2 |
| 控制器 | 本计划 §72、`docs/b72-*.md`、`docs/handoff-b71-*.md`、`docs/B1_验收记录.md`、`.superpowers/sdd/2026-11-07-b1-flutter-implementation/{progress.md,handoff.md}`、`AGENTS.md`（§7 快照）、`reports/task72-*`、`reports/task51-gate.ps1`（**只登记路径**） | 全程 |

**波次 = W1 → W2 串行。** 理由：两波写集互不重叠，但**运行期有依赖** —— W2 的
探针必须调用 W1 的产品 API 才编译得起来、并依赖 W1 的能力才跑得通；并行会逼出
「探针写完无法自验」的僵局。R8 的并行条件是「写集互不重叠**且**无运行期依赖」，
此处取串行。

---

## 2. 派工书 · W1（core_db 快照/恢复能力）

### 2.1 目标

在 `packages/core_db` 落地一个**可单测、可被门禁探针调用**的数据库快照 / 恢复能力。

### 2.2 写集（只许动这三个 + 一份报告）

- `packages/core_db/lib/src/snapshot.dart`（新建）
- `packages/core_db/lib/core_db.dart`（**只许在既有 export 块末尾追加**
  `export 'src/snapshot.dart';` **一行**；既有 5 行 export 逐字不动）
- `packages/core_db/test/snapshot_recover_test.dart`（新建）
- `reports/task72-w1-report.md`（新建）

**不得**改：`tables.dart` / `migrations.dart` / `connection.dart` / `connection.g.dart` /
任何 `pubspec.yaml` / `pubspec.lock` / `apps/**` / `tools/**` / `docs/**` /
`packages/**` 下其它任何文件。

### 2.3 API 契约（签名与语义照抄，不得改名、不得增删参数）

文件 `packages/core_db/lib/src/snapshot.dart`：

**(a) 异常**

```dart
class SnapshotException implements Exception {
  final String message;
  const SnapshotException(this.message);
  @override
  String toString() => 'SnapshotException: $message';
}
```

**(b) 快照元信息**

```dart
class SnapshotInfo {
  final String path;        // 快照文件绝对路径
  final int byteLength;     // 快照文件字节数
  final bool integrityOk;   // SQLite integrity_check 是否逐字为 'ok'
  final int userVersion;    // 快照库的 PRAGMA user_version
  const SnapshotInfo({required this.path, required this.byteLength,
      required this.integrityOk, required this.userVersion});
}
```

**(c) 恢复结果**

```dart
class RestoreInfo {
  final bool restored;         // 是否已把 live 库换成快照内容
  final String? backupPath;    // 恢复前 live 库的备份路径（live 库原本不存在时为 null）
  final bool sidecarsRemoved;  // 是否清理了 stale -wal / -shm
  const RestoreInfo({required this.restored, required this.backupPath,
      required this.sidecarsRemoved});
}
```

**(d) 三个顶层函数**

```dart
Future<SnapshotInfo> createDatabaseSnapshot(File databaseFile, File snapshotFile);
Future<SnapshotInfo> inspectSnapshot(File snapshotFile);
Future<RestoreInfo> restoreDatabaseSnapshot(File snapshotFile, File databaseFile);
```

**语义（逐条照做）**

1. `createDatabaseSnapshot`
   - `databaseFile` 不存在 ⇒ 抛 `SnapshotException`（消息含 `source database not found`）。
   - `snapshotFile` **已存在 ⇒ 先删掉**（`VACUUM INTO` 的目标已存在会直接报错）。
   - `snapshotFile` 的父目录不存在 ⇒ 先创建。
   - 用 `package:sqlite3`（**不是 drift 句柄**）直接打开 `databaseFile`，
     先 `PRAGMA busy_timeout = 5000`，再执行 `VACUUM INTO ?`（目标路径作绑定参数）。
     若该 SQLite 构建不接受绑定参数，改用单引号转义后的字面量 —— **两种写法都可以，
     但报告里必须写明实测用的是哪一种**。
   - 成功后调用 `inspectSnapshot` 自校验，返回其结果。
   - 任一步失败 ⇒ 抛 `SnapshotException`，消息里带阶段名（`vacuum` / `inspect`）。
2. `inspectSnapshot`
   - 快照文件不存在 ⇒ 抛 `SnapshotException`（消息含 `snapshot not found`）。
   - 用 sqlite3 只读打开，跑 `PRAGMA integrity_check` 与 `PRAGMA user_version`。
   - `integrity_check` 的结果字符串**逐字**等于 `ok` 才算 `integrityOk = true`。
   - `byteLength` 取快照文件的实际字节数。
3. `restoreDatabaseSnapshot`
   - 先 `inspectSnapshot(snapshotFile)`；`integrityOk == false` ⇒ 抛
     `SnapshotException`（消息含 `snapshot integrity check failed`）。
   - live 库存在 ⇒ 先把 live 库**复制**成
     `<live 路径>.pre-restore-<UTC 时间戳>.bak`（**保留，不删** —— 恢复失败时用户
     还有退路），`backupPath` 返回该路径；live 库原本不存在 ⇒ `backupPath = null`。
   - 把快照文件字节**覆盖写**到 live 库路径。
   - 删除 live 库旁的 stale `-wal` 与 `-shm` 边车文件（存在才删）。
   - 返回 `RestoreInfo(restored: true, backupPath: ..., sidecarsRemoved: true/false)`。
   - **前置条件（必须写进 doc 注释）**：调用方必须**先关掉 live 库的 drift 句柄**
     再调用本函数 —— 换文件时句柄必须已关闭。

**异常纪律**：任何 sqlite3 / 文件系统异常都必须被捕获并转成 `SnapshotException`，
**绝不允许**把原始 `SqliteException` / `FileSystemException` 抛给调用方。

### 2.4 约束

- `public_member_api_docs: true` ⇒ 三个类、每个 public 成员、三个顶层函数**都要**
  `///` 文档注释（中文 OK）。
- 新文件：**LF 换行、无 BOM、无 NUL 字节、`print(` 计数 = 0**（要输出就用
  `stdout.writeln` 或用 `expect` 断言）。
- 文件名纯英文 ASCII。
- **不加任何新依赖**：`pubspec.yaml` / `pubspec.lock` 一律不动；只许用已声明的
  `sqlite3` 与 `drift`。
- **不碰 `snapshot_meta` 表**：schema v10 本批冻结 —— 不新增表、不改迁移、不写索引行。
- 不得改动 `core_db` 既有 187 条用例的语义（只许**新增**用例文件）。
- 不得使用 `print`（`print(` 计数必须为 0）。

### 2.5 单测（`packages/core_db/test/snapshot_recover_test.dart`，**至少 9 条**，逐条如下）

| # | 用例 | 断言要点 |
|---|---|---|
| T1 | 快照文件被创建 | 文件存在、`byteLength > 0`、`SnapshotInfo.path` 正确 |
| T2 | 快照自校验通过 | `integrityOk == true` |
| T3 | 快照的 user_version 与源库一致 | 两个 `userVersion` 相等 |
| T4 | 快照内容与源库一致 | 同一批数据在快照里读出来条数与内容逐条相等 |
| T5 | 破坏后恢复，数据回到快照态 | live 库行数与内容 == 快照内容 |
| T6 | 恢复前留有 live 库备份 | `backupPath != null`、该 `.pre-restore-*.bak` 文件存在且字节数 > 0 |
| T7 | 恢复后 stale 边车被清 | live 库旁的 `-wal` / `-shm` 不存在 |
| T8 | 负控 A：源库不存在 | `createDatabaseSnapshot` 抛 `SnapshotException` |
| T9 | 负控 B：快照被截断/损坏 | `inspectSnapshot` / `restoreDatabaseSnapshot` 抛 `SnapshotException`（**不是**原始 sqlite3 异常） |
| T10 | 负控 C：快照文件不存在 | `inspectSnapshot` 抛 `SnapshotException` |

- 测试库用**磁盘文件**（放在 `Directory.systemTemp.createTempSync(...)` 造出的临时目录
  里，测试结束自行清理自己造的临时目录），**不得**用 `:memory:`（快照/恢复要跨文件）。
- 造数据用 `settings` 表（列：`id` / `key` / `value` / `created_at` / `updated_at` /
  `deleted_at` / `origin_device_id` / `rev`；写入时 `deleted_at` 传 null）。
  用 `customStatement(...)` 写，**不要**用 drift companion（避免碰 codegen）。
- 跑法：`dart test`（在 `packages/core_db` 目录内）。
- **报告里必须写明新用例的准确条数与 `dart test` 的最终行数**（控制器要把它写进门禁期望值）。

### 2.6 W1 自验（做不完不算交付）

1. `dart analyze`（在 `packages/core_db`）⇒ 逐字 `No issues found!`。
2. `dart test`（在 `packages/core_db`）⇒ 全绿，**并记录最终用例总数**。
3. 文件卫生自检：新文件 LF、无 BOM、无 NUL、`print(` = 0；`core_db.dart` 只多了 1 行 export。

---

## 3. 派工书 · W2（G8 真判据装置）

### 3.1 目标

把 `tools/gates/g8_snapshot_recover.ps1` 从**能力扫描器**升级成**真判据**：
自己造数据 → 造快照 → 破坏 → 恢复 → 比对 ⇒ 判 PASS；并且必须带**负控**证明判据有牙。

### 3.2 写集

- `tools/gates/g8_snapshot_recover.ps1`（**整体重写**）
- `tools/gates/g5g8/g8_snapshot_recover.dart`（**新建**）
- `reports/task72-w2-report.md`（新建）

**不得**改：`tools/gates/g5*.ps1` / `g6*.ps1` / `g7*.ps1` / `g7_offline_usable.dart` /
`g5_sync_idempotent.dart` / `g6_schema_parity.dart` / `_probe_import.dart` /
`packages/**` / `apps/**` / `docs/**`。

### 3.3 Dart 探针 `tools/gates/g5g8/g8_snapshot_recover.dart`

调用范式照抄 `tools/gates/g5g8/g7_offline_usable.dart`：

- `import 'package:core_db/core_db.dart';`（拿 `openFluxLogDatabase` 与 W1 的快照 API）
- 需要时 `import 'package:sqlite3/sqlite3.dart';`
- **只用 `stdout.writeln`**；`print(` 计数必须 = 0；文件 LF、无 BOM。
- `main(List<String> args)`：`args[0]` = 工作目录（由 ps1 传入）；
  可选参数 `--negative-only`（只跑负控腿并以退出码 1 结束，用于**端到端红演示**）。

**输出契约（ps1 逐行解析，行首即键）**：

```
G8_SNAPSHOT_CREATED=0|1
G8_SNAPSHOT_BYTES=<n>
G8_SOURCE_ROWS=<n>
G8_SNAPSHOT_ROWS=<n>
G8_AFTER_DESTROY_ROWS=<n>
G8_AFTER_RESTORE_ROWS=<n>
G8_RESTORE_MATCH=0|1
G8_NEGATIVE_CONTROL=0|1            // 负控腿是否成功构造
G8_NEGATIVE_CONTROL_DETECTED=0|1    // 负控样本（破坏后不恢复）确实被检出
G8_VIOLATION=<detail>               // 零条或多条
G8_VIOLATION_COUNT=<n>
G8_DART_FATAL=<detail>              // 仅致命路径
```

退出码：`0` = 零违规，`1` = 有违规，`2` = 致命。

### 3.4 探针必须做的几步（顺序固定）

1. **造真实 FluxLog 库**：用 `openFluxLogDatabase(File)` 在工作目录开一个**磁盘库**
   （真实 25 张表 + 学习种子），写入**至少 3 行** `settings`，记 `G8_SOURCE_ROWS`；
   然后**关掉句柄**。
   - 写 `settings` 前先读 `packages/core_db/lib/src/tables.dart` 的 `Settings` 类确认列名。
   - 用 `customStatement(...)` 写，**不要**用 drift companion（避免碰 codegen）。
2. **造快照**：调 W1 的 `createDatabaseSnapshot(liveDb, snapshotFile)` ⇒
   `G8_SNAPSHOT_CREATED=1`、`G8_SNAPSHOT_BYTES=<实际字节数>`；再开快照读行数
   `G8_SNAPSHOT_ROWS`，必须 == `G8_SOURCE_ROWS`。
3. **破坏**：重开 live 库，**删掉那 3 行**（或 `DROP TABLE settings`），记
   `G8_AFTER_DESTROY_ROWS`（必须 < 源行数），关句柄。
4. **恢复**：调 W1 的 `restoreDatabaseSnapshot(snapshotFile, liveDb)`，再开 live 库读
   行数 `G8_AFTER_RESTORE_ROWS`，必须 == `G8_SOURCE_ROWS` ⇒ `G8_RESTORE_MATCH=1`。
5. **负控（每次都真跑，不许只写常量）**：另造一份**同样的破坏后不恢复**的库，
   交给**同一个校验函数**；该函数**必须**报出不一致 ⇒ `G8_NEGATIVE_CONTROL_DETECTED=1`。
   若校验函数对「没恢复」的库也报一致 ⇒ **判据没牙** ⇒ 记一条 violation、退出码 1。
   （本批的核心鉴别力要求：好样本与坏样本各跑一次。）

### 3.5 ps1 重写要求（`tools/gates/g8_snapshot_recover.ps1`）

- **纯 ASCII**（中文一律 `[char]0x....` 码点拼）、**CRLF**、**无 BOM**。
- 保留 `Test-Ps1Format` 自检（ASCII / CRLF / BOM）与 `G8_FATAL=PS1_FORMAT` 早退。
- 仿 `tools/gates/g7_offline_usable.ps1` 的调用范式：`Push-Location $RepoRoot` →
  `& $DartExe run $helper $WorkDir` → 取 `$LASTEXITCODE` → 逐行回显 →
  解析 `^G8_VIOLATION_COUNT=\d+$` 与 `^G8_DART_FATAL=`。
- **退出码与计数互证**：`rc != 0` 且 `count == 0` ⇒ `G8_FATAL=EXIT_CODE_CONTRADICTS_COUNT`
  ⇒ 判红；`rc == 0` 且 `count > 0` ⇒ 记 `G8_WARN=EXIT_ZERO_WITH_VIOLATIONS`。
- 输出 `G8_VIOLATIONS=<n>` 与 `G8_VERDICT=PASS|FAIL`（**不再输出 `ABSENT`**）。
- **删除旧的能力扫描段**（旧实现扫 `VACUUM INTO` 等字样即判 FAIL）：那是
  「能力出现就判红」的旧语义，与真判据直接冲突；新装置一律实跑探针。
- 探针缺失 / dart 缺失 ⇒ `G8_FATAL=...` + `G8_VERDICT=FAIL` + exit 1。

### 3.6 W2 自验（做不完不算交付；原始输出必须进报告）

1. `& 'F:\soft\flutter\flutter\bin\cache\dart-sdk\bin\dart.exe' run tools/gates/g5g8/g8_snapshot_recover.dart <workdir>`
   ⇒ `G8_VIOLATION_COUNT=0`、退出码 0。
2. **端到端红演示**：
   `... g8_snapshot_recover.dart <workdir> --negative-only` ⇒ 必须
   `G8_VIOLATION_COUNT>=1`、退出码 1。**原始输出贴进报告。**
3. `& pwsh -NoProfile -ExecutionPolicy Bypass -File tools/gates/g8_snapshot_recover.ps1`
   ⇒ `G8_VERDICT=PASS`、exit 0。
4. **格式自检**：`.ps1` 逐字节无非 ASCII、无 BOM、全 CRLF；`.dart` 逐字节无 BOM、全 LF、
   `print(` 计数 = 0。

---

## 4. 控制器收口判据（worker 知道即可，不必自行满足）

| 判据 | 证据形态 |
|---|---|
| 能力真落地 | core_db 快照/恢复 API + 单测 ≥ 9 条，全绿 |
| 判据真落地 | G8 装置实跑探针，`G8_VERDICT=PASS` |
| 判据有牙 | `--negative-only` 端到端红演示（退出码 1 + violation ≥ 1） |
| 静态分析零 issue | 五包 analyze 全逐字 `No issues found!` |
| 单测零回退 | desktop 全量 = 当轮实测数（基线 1643，精确等值）、core_data 363、core_db = 当轮实测数（基线 187）、core_domain 94、core_sync 38 |
| 写集纪律 | `VIOLATIONS=0` / `OUT_OF_SET=0` |
| 文件卫生 | Dart LF / 无 BOM / `print(`=0；`.ps1` 纯 ASCII + CRLF + 无 BOM |

---

## 5. 本批明确不做（登记，不判 PASS）

1. **不出包、不装机、不抬版本、不发布、不改站内**（R3 未获当轮授权）。
2. **零 git 写操作**（commit / push / tag / GitHub Release 均需用户当轮点名授权）。
3. **不做**二维码配对、**不做**广域网 / WebDAV 公共中继、**不做**真机联调。
4. **不改 schema**：不新增表、不改迁移、不改 `snapshot_meta` 表结构（schema v10 冻结）。
5. **不写 `snapshot_meta` 索引行**（算 sha256 需要新依赖，本批不加依赖 ⇒ 留到下一批；
   如实登记为遗留）。
6. 不改 `packages/core_db` 既有 187 条用例的语义，不改其它包的任何文件。
