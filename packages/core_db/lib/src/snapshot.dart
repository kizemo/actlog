// =============================================================================
// core_db · 数据库快照 / 校验 / 恢复
// =============================================================================
// G8（B71-W1）：把「造快照 → 校验 → 恢复」做成可单测、可被门禁探针调用的能力。
//
// 纪律：
//   · 只用 package:sqlite3 直接开库，**不经 drift 句柄** —— 快照与恢复都是
//     跨连接的整文件动作，走 drift 的 executor 既拿不到确切文件边界，也没法在
//     句柄关闭前后做「先备份再覆盖」。
//   · 所有 sqlite3 / 文件系统异常一律转成 [SnapshotException]，绝不把
//     SqliteException / FileSystemException 漏给调用方。
//   · 不碰 snapshot_meta 表（schema v10 冻结：不新增表、不改迁移、不写索引行）。
// =============================================================================

import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

/// 快照 / 恢复失败时抛出的唯一异常类型。
///
/// 所有底层 `sqlite3` 异常与文件系统异常都会在这里被包成
/// [SnapshotException]，[message] 里带阶段名（`vacuum` / `inspect` /
/// `restore`），便于调用方区分失败环节。
class SnapshotException implements Exception {
  /// 人类可读的失败原因（含阶段名）。
  final String message;

  /// 用 [message] 构造异常。
  const SnapshotException(this.message);

  @override
  String toString() => 'SnapshotException: $message';
}

/// 一份数据库快照的元信息。
///
/// 由 [createDatabaseSnapshot]（自校验后）、[inspectSnapshot] 或
/// [listSnapshots] 返回。
class SnapshotInfo {
  /// 快照文件绝对路径。
  final String path;

  /// 快照文件字节数。
  final int byteLength;

  /// `PRAGMA integrity_check` 是否逐字返回 `ok`（且只有一行）。
  final bool integrityOk;

  /// 快照库的 `PRAGMA user_version`（读不到时为 0）。
  final int userVersion;

  /// 快照文件的最后修改时间（排序键）。
  ///
  /// 由 [listSnapshots] 填文件 mtime；[createDatabaseSnapshot] /
  /// [inspectSnapshot] 不填（保持既有行为，此字段为 null）。
  final DateTime? modifiedAt;

  /// 用给定字段构造快照元信息。
  const SnapshotInfo({
    required this.path,
    required this.byteLength,
    required this.integrityOk,
    required this.userVersion,
    this.modifiedAt,
  });
}

/// 一次恢复操作的结果。
class RestoreInfo {
  /// 是否已把 live 库换成快照内容。
  final bool restored;

  /// 恢复前 live 库的备份路径（live 库原本不存在时为 null）。
  ///
  /// 备份文件形如 `<live 路径>.pre-restore-<UTC 时间戳>.bak`，**保留不删**，
  /// 恢复结果不合预期时用户仍可回退。
  final String? backupPath;

  /// 是否清理了 live 库旁的 stale `-wal` / `-shm` 边车文件。
  final bool sidecarsRemoved;

  /// 用给定字段构造恢复结果。
  const RestoreInfo({
    required this.restored,
    required this.backupPath,
    required this.sidecarsRemoved,
  });
}

/// 一次快照目录扫描的结果（B72：桌面端「快照列表」的数据源）。
class SnapshotListResult {
  /// 可解析的快照，按 [SnapshotInfo.modifiedAt] 倒序（新在前）。
  ///
  /// `integrity_check` 不 ok 的快照也在这里（UI 要能显示「不完整」）。
  final List<SnapshotInfo> snapshots;

  /// 存在但读不成快照的绝对路径（不打断整体扫描）。
  final List<String> skippedPaths;

  /// 目录本身不存在（此时 [snapshots] / [skippedPaths] 均为空）。
  final bool directoryMissing;

  /// 用给定字段构造扫描结果。
  const SnapshotListResult({
    required this.snapshots,
    required this.skippedPaths,
    required this.directoryMissing,
  });
}

/// 恢复时必须清理的 stale 边车文件后缀（`-wal` / `-shm`）。
const List<String> _staleSidecarSuffixes = <String>['-wal', '-shm'];

/// 把 UTC 时刻格式化成文件名安全的紧凑时间戳（`2026-12-09T02-05-30-123Z`）。
String _utcStamp(DateTime utc) {
  return utc.toIso8601String().replaceAll(':', '-').replaceAll('.', '-');
}

/// 读 `PRAGMA user_version`（读不到时返回 0）。
int _readUserVersion(Database db) {
  final ResultSet result = db.select('PRAGMA user_version;');
  if (result.isEmpty) {
    return 0;
  }
  final Object? raw = result.first.values.first;
  if (raw is int) {
    return raw;
  }
  return int.tryParse(raw?.toString() ?? '') ?? 0;
}

/// `PRAGMA integrity_check` 是否逐字等于 `ok`（且只有一行）。
bool _readIntegrityOk(Database db) {
  final ResultSet result = db.select('PRAGMA integrity_check;');
  if (result.length != 1) {
    return false;
  }
  final Object? raw = result.first.values.first;
  return raw is String && raw == 'ok';
}

/// 给 `databaseFile` 造一份 `SQLite` 快照到 `snapshotFile`。
///
/// 语义：
/// - [databaseFile] 不存在 ⇒ 抛 [SnapshotException]（`source database not found`）。
/// - [snapshotFile] 已存在 ⇒ 先删掉（`VACUUM INTO` 的目标已存在会直接报错）；
///   父目录不存在 ⇒ 先创建。
/// - 用 `package:sqlite3` 直接打开源库（**不经 drift 句柄**），先设
///   `PRAGMA busy_timeout = 5000`，再执行 `VACUUM INTO <snapshotFile>`。
/// - 成功后调用 [inspectSnapshot] 自校验，通过则返回其结果；自校验失败 ⇒
///   抛 [SnapshotException]（阶段名 `inspect`）。
///
/// 调用方须保证此刻没有别的写者正在改 [databaseFile]（最稳的做法是先关掉
/// 应用自己的 drift 句柄）；`VACUUM INTO` 只读源库，不会改动源库内容。
Future<SnapshotInfo> createDatabaseSnapshot(
  File databaseFile,
  File snapshotFile,
) async {
  if (!databaseFile.existsSync()) {
    throw SnapshotException('source database not found: ${databaseFile.path}');
  }

  final File target = snapshotFile.absolute;
  Database? handle;
  try {
    if (target.existsSync()) {
      target.deleteSync();
    }
    final Directory parent = target.parent;
    if (!parent.existsSync()) {
      parent.createSync(recursive: true);
    }
    handle = sqlite3.open(databaseFile.absolute.path);
    handle.execute('PRAGMA busy_timeout = 5000;');
    // 目标路径以**绑定参数**传入（实测该 SQLite 构建接受）。
    handle.execute('VACUUM INTO ?', <Object?>[target.path]);
  } on Object catch (error) {
    throw SnapshotException('vacuum failed: $error');
  } finally {
    if (handle != null) {
      try {
        handle.close();
      } on Object {
        // 关连接失败不影响已落盘的快照文件。
      }
    }
  }

  final SnapshotInfo info;
  try {
    info = await inspectSnapshot(target);
  } on Object catch (error) {
    throw SnapshotException('inspect failed: $error');
  }
  if (!info.integrityOk) {
    throw SnapshotException(
      'inspect failed: integrity_check did not return exactly "ok" '
      '(${info.path})',
    );
  }
  return info;
}

/// 只读检查一份快照文件是否可用。
///
/// 语义：
/// - [snapshotFile] 不存在 ⇒ 抛 [SnapshotException]（`snapshot not found`）。
/// - 用 sqlite3 **只读**打开，跑 `PRAGMA integrity_check` 与 `PRAGMA user_version`。
/// - `integrity_check` 逐字等于 `ok` 才算 [SnapshotInfo.integrityOk] 为 true；
///   返回多行（SQLite 会逐条列出问题）同样判 false。
/// - [SnapshotInfo.byteLength] 取快照文件的实际字节数。
///
/// 文件根本不是 SQLite 库（连 PRAGMA 都跑不动）时抛 [SnapshotException]
/// （阶段名 `inspect`），不会漏出原始 `SqliteException`。
Future<SnapshotInfo> inspectSnapshot(File snapshotFile) async {
  if (!snapshotFile.existsSync()) {
    throw SnapshotException('snapshot not found: ${snapshotFile.path}');
  }

  final int byteLength;
  try {
    byteLength = snapshotFile.lengthSync();
  } on Object catch (error) {
    throw SnapshotException(
      'inspect failed: cannot stat ${snapshotFile.path}: $error',
    );
  }

  Database? handle;
  try {
    handle = sqlite3.open(snapshotFile.path, mode: OpenMode.readOnly);
    // 只读连接上设超时也是安全的：别的连接短暂持锁时不要立刻失败。
    handle.execute('PRAGMA busy_timeout = 5000;');
    final int userVersion = _readUserVersion(handle);
    final bool integrityOk = _readIntegrityOk(handle);
    return SnapshotInfo(
      path: snapshotFile.absolute.path,
      byteLength: byteLength,
      integrityOk: integrityOk,
      userVersion: userVersion,
    );
  } on Object catch (error) {
    throw SnapshotException(
      'inspect failed: cannot read ${snapshotFile.path}: $error',
    );
  } finally {
    if (handle != null) {
      try {
        handle.close();
      } on Object {
        // 只读检查的收尾失败不改变结论。
      }
    }
  }
}

/// 用 [snapshotFile] 的内容**覆盖** [databaseFile]（live 库）。
///
/// 语义：
/// - 先 [inspectSnapshot] 校验；快照不存在或不完整 ⇒ 抛 [SnapshotException]
///   （消息含 `snapshot integrity check failed`），**不动 live 库**。
/// - live 库存在 ⇒ 先复制成 `<live 路径>.pre-restore-<UTC 时间戳>.bak`
///   （**保留不删**），[RestoreInfo.backupPath] 返回该路径；
///   live 库原本不存在 ⇒ [RestoreInfo.backupPath] 为 null。
/// - 把快照文件字节覆盖写到 live 库路径。
/// - 删除 live 库旁的 stale `-wal` 与 `-shm` 边车文件（存在才删），结果反映在
///   [RestoreInfo.sidecarsRemoved]。
///
/// **前置条件**：调用方必须**先关掉 live 库的 drift 句柄**再调用本函数 ——
/// 换文件时同一路径上不能还有打开的连接（Windows 上文件被占用会直接失败，
/// 而且旧连接的 -wal 会把恢复好的内容再污染回去）。
///
/// 恢复是「先备份、再覆盖」：覆盖失败时 live 库可能处于半新半旧状态，
/// 调用方应先检查 [RestoreInfo.backupPath] 处的备份是否存在，再决定回退。
Future<RestoreInfo> restoreDatabaseSnapshot(
  File snapshotFile,
  File databaseFile,
) async {
  final SnapshotInfo info;
  try {
    info = await inspectSnapshot(snapshotFile);
  } on SnapshotException catch (error) {
    throw SnapshotException(
      'snapshot integrity check failed: ${error.message}',
    );
  }
  if (!info.integrityOk) {
    throw SnapshotException(
      'snapshot integrity check failed: ${info.path} integrity_check != ok',
    );
  }

  String? backupPath;
  bool sidecarsRemoved = false;
  try {
    if (databaseFile.existsSync()) {
      backupPath =
          '${databaseFile.path}'
          '.pre-restore-${_utcStamp(DateTime.now().toUtc())}.bak';
      databaseFile.copySync(backupPath);
    }
    final Directory parent = databaseFile.parent;
    if (!parent.existsSync()) {
      parent.createSync(recursive: true);
    }
    final List<int> bytes = snapshotFile.readAsBytesSync();
    databaseFile.writeAsBytesSync(bytes, flush: true);

    bool removedAny = false;
    for (final String suffix in _staleSidecarSuffixes) {
      final File sidecar = File('${databaseFile.path}$suffix');
      if (sidecar.existsSync()) {
        sidecar.deleteSync();
        removedAny = true;
      }
    }
    sidecarsRemoved = removedAny;
  } on Object catch (error) {
    throw SnapshotException('restore failed: $error');
  }

  return RestoreInfo(
    restored: true,
    backupPath: backupPath,
    sidecarsRemoved: sidecarsRemoved,
  );
}

/// 取路径的文件名部分（兼容 `\` 与 `/` 两种分隔符）。
String _fileNameOf(String path) {
  final int backslash = path.lastIndexOf('\\');
  final int slash = path.lastIndexOf('/');
  final int cut = backslash > slash ? backslash : slash;
  return cut >= 0 ? path.substring(cut + 1) : path;
}

/// 文件名是否以 `.db` 结尾（大小写不敏感；`.db` 裸名不算扩展名）。
bool _hasDbExtension(String path) {
  final String name = _fileNameOf(path);
  return name.length > 3 && name.toLowerCase().endsWith('.db');
}

/// 读文件 mtime；读不到时返回 null（只读扫描不得因此抛异常）。
DateTime? _readModifiedAt(File file) {
  try {
    return file.lastModifiedSync();
  } on Object {
    return null;
  }
}

/// 快照排序：mtime 新的在前；mtime 为 null 的排末尾；同一时刻按路径升序兜底。
int _newestFirst(SnapshotInfo a, SnapshotInfo b) {
  final DateTime? aTime = a.modifiedAt;
  final DateTime? bTime = b.modifiedAt;
  if (aTime != null && bTime != null) {
    final int byTime = bTime.compareTo(aTime);
    if (byTime != 0) {
      return byTime;
    }
  } else if (aTime == null && bTime != null) {
    return 1;
  } else if (aTime != null && bTime == null) {
    return -1;
  }
  return a.path.compareTo(b.path);
}

/// 扫描 [directory] **顶层**的快照文件，返回可解析清单与跳过清单。
///
/// 语义：
/// - [directory] 不存在（或该路径不是目录）⇒ 返回 `directoryMissing` 为 true
///   的空结果，**不抛异常**。
/// - 只认顶层、扩展名 `.db`（大小写不敏感）的普通文件；**不递归**，目录与
///   符号链接一律跳过。
/// - 每个候选调用 [inspectSnapshot]；抛 [SnapshotException] 的路径进
///   [SnapshotListResult.skippedPaths]，**不打断**其余候选的扫描。
/// - `integrity_check` 不 ok 的快照**保留**在 [SnapshotListResult.snapshots]，
///   让调用方能显示「不完整」。
/// - 排序键取文件 mtime，读不到时排到末尾（不抛）；同一时刻按路径升序兜底。
/// - 列目录本身失败（存在但读不了）⇒ 抛 [SnapshotException]（阶段名 `list`）。
Future<SnapshotListResult> listSnapshots(Directory directory) async {
  final Directory dir = directory.absolute;
  if (!dir.existsSync()) {
    return const SnapshotListResult(
      snapshots: <SnapshotInfo>[],
      skippedPaths: <String>[],
      directoryMissing: true,
    );
  }

  final List<FileSystemEntity> entries;
  try {
    entries = dir.listSync(followLinks: false);
  } on Object catch (error) {
    throw SnapshotException('list failed: cannot read ${dir.path}: $error');
  }

  final List<SnapshotInfo> snapshots = <SnapshotInfo>[];
  final List<String> skippedPaths = <String>[];
  for (final FileSystemEntity entity in entries) {
    if (entity is! File) {
      continue;
    }
    if (!_hasDbExtension(entity.path)) {
      continue;
    }
    final SnapshotInfo info;
    try {
      info = await inspectSnapshot(entity);
    } on SnapshotException {
      skippedPaths.add(entity.absolute.path);
      continue;
    }
    snapshots.add(
      SnapshotInfo(
        path: info.path,
        byteLength: info.byteLength,
        integrityOk: info.integrityOk,
        userVersion: info.userVersion,
        modifiedAt: _readModifiedAt(entity),
      ),
    );
  }

  snapshots.sort(_newestFirst);
  return SnapshotListResult(
    snapshots: snapshots,
    skippedPaths: skippedPaths,
    directoryMissing: false,
  );
}
