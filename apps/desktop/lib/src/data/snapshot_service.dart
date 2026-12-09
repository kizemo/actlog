import 'dart:io';

import 'package:core_db/core_db.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../desktop_shell.dart' show quitApp;
import '../providers.dart';

/// 快照目录名（应用数据目录下的子目录）。
const String kSnapshotsDirName = 'snapshots';

/// 设置页与 `packages/core_db` 快照 API 之间的薄服务层。
///
/// 为什么要有这一层：设置页要碰三样「不能直接长在 widget 里」的东西 ——
/// 真实数据目录、drift 句柄、进程退出。把它们收进一个可替换的实现后：
///   · 数据目录取运行时真值（`PRAGMA database_list`），不重算
///     `resolveDataDirectory` —— 重算会漏掉 `--data-dir` 启动参数；
///   · widget test 注入假实现即可，既不碰真实数据目录，也不会把测试进程
///     `exit(0)` 掉。
abstract class SnapshotService {
  /// 当前进程**真实**的数据目录；取不到（内存库）返回 null。
  Future<Directory?> dataDirectory();

  /// 扫描快照目录，直接复用 core_db 的 `listSnapshots`。
  Future<SnapshotListResult> list(Directory directory);

  /// 立即备份：把一个快照写进 [directory]，返回其元信息。
  Future<SnapshotInfo> create({
    required File live,
    required Directory directory,
  });

  /// 校验一份快照（`PRAGMA integrity_check`）。
  Future<SnapshotInfo> verify(File snapshot);

  /// 关库句柄 → 用快照覆盖 live 库。
  ///
  /// 顺序由调用方保证：**先** [closeDatabase]，**再**调本方法。
  Future<RestoreInfo> restore({
    required File snapshot,
    required File live,
  });

  /// 用系统文件管理器打开目录。
  Future<void> openDirectory(Directory directory);

  /// 关掉 drift 句柄（恢复前必须，否则 Windows 上文件被占用）。
  Future<void> closeDatabase();

  /// 走与现有「退出」同一条路径终止应用。
  Future<void> quit();
}

/// 生产实现：真实文件系统 + 真实 drift 句柄 + 真实退出。
class DesktopSnapshotService implements SnapshotService {
  /// 用运行时数据库实例构造；[quit] 仅供测试替换退出动作。
  DesktopSnapshotService({
    required this.db,
    Future<void> Function()? quit,
  }) : _quit = quit ?? quitApp;

  final FluxLogDatabase db;
  final Future<void> Function() _quit;

  @override
  Future<Directory?> dataDirectory() async {
    // 运行时真值：drift 打开的库里 `main` 落在哪个文件。
    // 这样 `--data-dir` 覆盖、以及未来任何启动参数都对得上，不用重算解析链。
    final rows = await db.customSelect('PRAGMA database_list').get();
    for (final row in rows) {
      if (row.data['name'] != 'main') {
        continue;
      }
      final Object? file = row.data['file'];
      if (file is String && file.isNotEmpty) {
        return Directory(p.dirname(file));
      }
    }
    return null;
  }

  @override
  Future<SnapshotListResult> list(Directory directory) =>
      listSnapshots(directory);

  @override
  Future<SnapshotInfo> create({
    required File live,
    required Directory directory,
  }) async {
    await directory.create(recursive: true);
    final File target = _freeTarget(directory, DateTime.now().toUtc());
    return createDatabaseSnapshot(live, target);
  }

  @override
  Future<SnapshotInfo> verify(File snapshot) => inspectSnapshot(snapshot);

  @override
  Future<RestoreInfo> restore({
    required File snapshot,
    required File live,
  }) =>
      restoreDatabaseSnapshot(snapshot, live);

  @override
  Future<void> openDirectory(Directory directory) async {
    // 目录可能还没建（用户一次也没备份过）：先建再开，避免资源管理器报错。
    await directory.create(recursive: true);
    if (Platform.isWindows) {
      await Process.start('explorer', <String>[directory.path]);
      return;
    }
    final String opener = Platform.isMacOS ? 'open' : 'xdg-open';
    await Process.start(opener, <String>[directory.path]);
  }

  @override
  Future<void> closeDatabase() => db.close();

  @override
  Future<void> quit() async {
    // 留一小段时间让「已恢复」那一行真能被看见，再走既有退出路径。
    // 延迟放在服务层而不是页面里：widget test 注入的假 quit 不背这个定时器。
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    await _quit();
  }

  /// 同秒内重复备份时避免覆盖：`<stamp>.db` 已被占就退到 `<stamp>-2.db`。
  File _freeTarget(Directory directory, DateTime utc) {
    final String stamp = _utcStamp(utc);
    File candidate = File(p.join(directory.path, '$stamp.db'));
    int suffix = 2;
    while (candidate.existsSync()) {
      candidate = File(p.join(directory.path, '$stamp-$suffix.db'));
      suffix += 1;
    }
    return candidate;
  }
}

/// 文件名安全的 UTC 紧凑时间戳（`20261209T114530123Z`）。
String _utcStamp(DateTime utc) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${utc.year}${two(utc.month)}${two(utc.day)}T'
      '${two(utc.hour)}${two(utc.minute)}${two(utc.second)}'
      '${utc.millisecond.toString().padLeft(3, '0')}Z';
}

/// 生产用服务；测试用 `snapshotServiceProvider.overrideWithValue(...)` 替换。
final Provider<SnapshotService> snapshotServiceProvider =
    Provider<SnapshotService>(
  (ref) => DesktopSnapshotService(db: ref.watch(databaseProvider)),
);