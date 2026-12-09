// =============================================================================
// core_db · 数据库快照 / 校验 / 恢复（G8）
// =============================================================================
// 覆盖 B71-W1 契约 T1–T10，另加 4 条边界 / 负控。
//
// 全部用例都用**磁盘临时库**：WAL 库没有文件边界就没有快照语义，
// `:memory:` 上测不到任何一条。造数据走 settings 表 + customStatement，
// 不引入 drift companion（避免把生成代码的行为混进断言）。
// =============================================================================

import 'dart:io';

import 'package:core_db/core_db.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

/// 在 [dir] 下拼出名为 [name] 的文件。
File _fileIn(Directory dir, String name) =>
    File('${dir.path}${Platform.pathSeparator}$name');

/// 建磁盘库并写入 [rows] 条 settings 行（库是 WAL 模式，drift 正常关库）。
Future<void> _seedLive(File live, {int rows = 3}) async {
  final FluxLogDatabase db = openFluxLogDatabase(live);
  try {
    for (int i = 1; i <= rows; i++) {
      await db.customStatement(
        'INSERT INTO settings '
        '(id, key, value, created_at, updated_at, deleted_at, '
        'origin_device_id, rev) '
        'VALUES (?, ?, ?, ?, ?, NULL, ?, ?)',
        <Object?>[
          i,
          'key_$i',
          'value_$i',
          1700000000000 + i,
          1700000000000 + i,
          'dev-snapshot-test',
          1,
        ],
      );
    }
  } finally {
    await db.close();
  }
}

/// 清空 settings（模拟「恢复前的破坏状态」）。
Future<void> _clearSettings(File live) async {
  final FluxLogDatabase db = openFluxLogDatabase(live);
  try {
    await db.customStatement('DELETE FROM settings;');
  } finally {
    await db.close();
  }
}

/// 用 sqlite3 直接读 settings（按 key 排序），逐条比对用。
List<Map<String, Object?>> _readSettings(String path) {
  final Database db = sqlite3.open(path);
  try {
    final ResultSet rows = db.select(
      'SELECT key, value, rev FROM settings ORDER BY key;',
    );
    return <Map<String, Object?>>[
      for (final Row row in rows)
        <String, Object?>{
          'key': row['key'],
          'value': row['value'],
          'rev': row['rev'],
        },
    ];
  } finally {
    db.close();
  }
}

/// 读文件的 `PRAGMA user_version`。
int _userVersionOf(String path) {
  final Database db = sqlite3.open(path);
  try {
    final ResultSet result = db.select('PRAGMA user_version;');
    return result.first.values.first as int;
  } finally {
    db.close();
  }
}

/// 在 [dir] 下造一份**合法快照**（写入 3 条 settings 行），返回快照文件。
Future<File> _seedSnapshot(Directory dir) async {
  final File live = _fileIn(dir, 'live.db');
  final File snap = _fileIn(dir, 'seed.db');
  await _seedLive(live);
  await createDatabaseSnapshot(live, snap);
  return snap;
}

/// 把 [source] 复制成 [dir] 下的 [name]，返回新文件。
File _copyInto(Directory dir, File source, String name) {
  final File target = _fileIn(dir, name);
  source.copySync(target.path);
  return target;
}

/// 在 [source] 末尾追加一整页 0x00，并把文件头 page count（偏移 28，大端）加一，
/// 造一份「能打开、`PRAGMA integrity_check` 报 `Page N: never used`」的库。
///
/// 为什么不用「改页类型」那种腐蚀：那会让 SQLite 在读页时直接抛
/// `SQLITE_CORRUPT`，`inspectSnapshot` 把它包成 `SnapshotException`，
/// 结果是文件进 skippedPaths，测不到「不完整但保留」这条语义。
/// 追加的页没有任何 b-tree / freelist 引用，SQLite 只会走 integrity_check
/// 的「未使用页」报告路径，返回非 ok 文本 —— 这正是
/// `SnapshotInfo.integrityOk == false` 的来源。
File _appendUnusedPage(Directory dir, File source, String name) {
  final List<int> bytes = source.readAsBytesSync();
  int pageSize = (bytes[16] << 8) | bytes[17];
  if (pageSize == 1) {
    pageSize = 65536;
  }
  final int pageCount =
      (bytes[28] << 24) | (bytes[29] << 16) | (bytes[30] << 8) | bytes[31];
  final int next = pageCount + 1;
  bytes[28] = (next >> 24) & 0xff;
  bytes[29] = (next >> 16) & 0xff;
  bytes[30] = (next >> 8) & 0xff;
  bytes[31] = next & 0xff;
  final List<int> padded = <int>[...bytes, ...List<int>.filled(pageSize, 0)];
  final File target = _fileIn(dir, name);
  target.writeAsBytesSync(padded, flush: true);
  return target;
}

/// 在 [parent] 下拼出名为 [name] 的目录（**不创建**）。
Directory _dirIn(Directory parent, String name) =>
    Directory('${parent.path}${Platform.pathSeparator}$name');

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('fluxlog_snapshot_test_');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('createDatabaseSnapshot', () {
    test('T1 造出快照文件，path 为绝对路径、byteLength 与磁盘一致', () async {
      final File live = _fileIn(tempDir, 'live.db');
      final File snap = _fileIn(tempDir, 'snap.db');
      await _seedLive(live);

      final SnapshotInfo info = await createDatabaseSnapshot(live, snap);

      expect(snap.existsSync(), isTrue);
      expect(snap.lengthSync(), greaterThan(0));
      expect(info.byteLength, snap.lengthSync());
      expect(info.path, snap.absolute.path);
    });

    test('T2 快照自校验通过：integrityOk == true', () async {
      final File live = _fileIn(tempDir, 'live.db');
      final File snap = _fileIn(tempDir, 'snap.db');
      await _seedLive(live);

      final SnapshotInfo info = await createDatabaseSnapshot(live, snap);

      expect(info.integrityOk, isTrue);
      // 独立复核：另开只读连接，不许只信 create 的自述。
      final SnapshotInfo again = await inspectSnapshot(snap);
      expect(again.integrityOk, isTrue);
    });

    test('T3 userVersion 与源库一致，且等于 currentSchemaVersion', () async {
      final File live = _fileIn(tempDir, 'live.db');
      final File snap = _fileIn(tempDir, 'snap.db');
      await _seedLive(live);

      final SnapshotInfo info = await createDatabaseSnapshot(live, snap);

      expect(_userVersionOf(live.path), currentSchemaVersion);
      expect(info.userVersion, _userVersionOf(live.path));
      expect(info.userVersion, currentSchemaVersion);
    });

    test('T4 快照内容与源库逐条相等', () async {
      final File live = _fileIn(tempDir, 'live.db');
      final File snap = _fileIn(tempDir, 'snap.db');
      await _seedLive(live, rows: 3);

      await createDatabaseSnapshot(live, snap);

      final List<Map<String, Object?>> expected = _readSettings(live.path);
      final List<Map<String, Object?>> actual = _readSettings(snap.path);
      expect(expected.length, 3);
      expect(actual, expected);
      expect(actual.first['key'], 'key_1');
    });
  });

  group('restoreDatabaseSnapshot', () {
    test('T5 破坏后恢复回到快照态；无 stale 边车时 sidecarsRemoved == false', () async {
      final File live = _fileIn(tempDir, 'live.db');
      final File snap = _fileIn(tempDir, 'snap.db');
      await _seedLive(live);
      await createDatabaseSnapshot(live, snap);

      await _clearSettings(live);
      expect(_readSettings(live.path), isEmpty);

      final RestoreInfo info = await restoreDatabaseSnapshot(snap, live);

      expect(info.restored, isTrue);
      expect(info.sidecarsRemoved, isFalse);
      expect(_readSettings(live.path).length, 3);
    });

    test('T6 恢复前把 live 库备份成 .pre-restore-*.bak，内容是破坏前状态', () async {
      final File live = _fileIn(tempDir, 'live.db');
      final File snap = _fileIn(tempDir, 'snap.db');
      await _seedLive(live);
      await createDatabaseSnapshot(live, snap);
      await _clearSettings(live);

      final RestoreInfo info = await restoreDatabaseSnapshot(snap, live);

      final String? backupPath = info.backupPath;
      expect(backupPath, isNotNull);
      final File backup = File(backupPath!);
      expect(backup.existsSync(), isTrue);
      expect(backup.lengthSync(), greaterThan(0));
      expect(backupPath, contains('.pre-restore-'));
      expect(backupPath, endsWith('.bak'));
      // 备份是「恢复前」的库：settings 已被清空，所以 0 行。
      expect(_readSettings(backupPath), isEmpty);
      // live 本体已是快照内容。
      expect(_readSettings(live.path).length, 3);
    });

    test('T7 恢复时清掉 live 旁的 stale -wal / -shm', () async {
      final File live = _fileIn(tempDir, 'live.db');
      final File snap = _fileIn(tempDir, 'snap.db');
      await _seedLive(live);
      await createDatabaseSnapshot(live, snap);

      final File staleWal = File('${live.path}-wal');
      final File staleShm = File('${live.path}-shm');
      staleWal.writeAsStringSync('stale-wal-content');
      staleShm.writeAsStringSync('stale-shm-content');
      expect(staleWal.existsSync(), isTrue);
      expect(staleShm.existsSync(), isTrue);

      final RestoreInfo info = await restoreDatabaseSnapshot(snap, live);

      expect(info.sidecarsRemoved, isTrue);
      expect(staleWal.existsSync(), isFalse);
      expect(staleShm.existsSync(), isFalse);
      expect(_readSettings(live.path).length, 3);
    });

    test('T9a 截断快照不会谎报 ok，restore 拒绝且不动 live', () async {
      final File live = _fileIn(tempDir, 'live.db');
      final File snap = _fileIn(tempDir, 'snap.db');
      final File truncated = _fileIn(tempDir, 'truncated.db');
      await _seedLive(live);
      await createDatabaseSnapshot(live, snap);

      final List<int> full = snap.readAsBytesSync();
      truncated.writeAsBytesSync(full.sublist(0, 100), flush: true);
      final List<int> liveBefore = live.readAsBytesSync();

      SnapshotInfo? info;
      String? inspectFailure;
      try {
        info = await inspectSnapshot(truncated);
      } on SnapshotException catch (error) {
        inspectFailure = error.message;
      } on Object catch (error) {
        fail('inspectSnapshot 漏出非 SnapshotException：$error');
      }
      expect(inspectFailure, isNotNull);
      expect(inspectFailure, contains('inspect failed'));
      expect(info, isNull);

      Object? restoreFailure;
      try {
        await restoreDatabaseSnapshot(truncated, live);
      } on Object catch (error) {
        restoreFailure = error;
      }
      expect(restoreFailure, isA<SnapshotException>());
      expect(
        (restoreFailure! as SnapshotException).message,
        contains('snapshot integrity check failed'),
      );
      expect(live.readAsBytesSync(), liveBefore);
      expect(_readSettings(live.path).length, 3);
    });

    test('T12 live 库原本不存在 ⇒ backupPath == null 且文件被建出来', () async {
      final File source = _fileIn(tempDir, 'source.db');
      final File snap = _fileIn(tempDir, 'snap.db');
      final File live = _fileIn(tempDir, 'fresh-live.db');
      await _seedLive(source);
      await createDatabaseSnapshot(source, snap);

      expect(live.existsSync(), isFalse);
      final RestoreInfo info = await restoreDatabaseSnapshot(snap, live);

      expect(info.backupPath, isNull);
      expect(info.restored, isTrue);
      expect(live.existsSync(), isTrue);
      expect(_readSettings(live.path).length, 3);
    });

    test('T13 恢复产物能被 openFluxLogDatabase 正常打开并读回数据', () async {
      final File live = _fileIn(tempDir, 'live.db');
      final File snap = _fileIn(tempDir, 'snap.db');
      await _seedLive(live);
      await createDatabaseSnapshot(live, snap);
      await _clearSettings(live);
      await restoreDatabaseSnapshot(snap, live);

      expect(_userVersionOf(live.path), currentSchemaVersion);

      final FluxLogDatabase db = openFluxLogDatabase(live);
      try {
        final result = await db
            .customSelect('SELECT key FROM settings ORDER BY key;')
            .get();
        expect(result.length, 3);
        expect(result.first.data['key'], 'key_1');
      } finally {
        await db.close();
      }
    });
  });

  group('负控', () {
    test('T8 源库不存在 ⇒ SnapshotException，且不留半成品快照', () async {
      final File missing = _fileIn(tempDir, 'missing.db');
      final File snap = _fileIn(tempDir, 'snap.db');

      Object? failure;
      try {
        await createDatabaseSnapshot(missing, snap);
      } on Object catch (error) {
        failure = error;
      }

      expect(failure, isA<SnapshotException>());
      expect(
        (failure! as SnapshotException).message,
        contains('source database not found'),
      );
      expect(snap.existsSync(), isFalse);
    });

    test(
      'T9b 非 SQLite 文件 ⇒ inspect 抛 SnapshotException，不漏 SqliteException',
      () async {
        final File bogus = _fileIn(tempDir, 'bogus.db');
        bogus.writeAsStringSync('definitely not an sqlite database. ' * 200);
        expect(bogus.existsSync(), isTrue);

        Object? failure;
        try {
          await inspectSnapshot(bogus);
        } on Object catch (error) {
          failure = error;
        }

        expect(failure, isA<SnapshotException>());
        expect(
          (failure! as SnapshotException).message,
          contains('inspect failed'),
        );
      },
    );

    test('T9c 头部合法但结构坏（rootpage 非法）⇒ inspect 抛 SnapshotException，restore 拒绝', () async {
      final File live = _fileIn(tempDir, 'live.db');
      final File snap = _fileIn(tempDir, 'snap.db');
      await _seedLive(live);
      await createDatabaseSnapshot(live, snap);

      // 把 settings 的 rootpage 指到不存在的页：文件头仍然合法、能打开，
      // 但 SQLite 在读 schema 时就会报 malformed（实测走 prepare 阶段报错，
      // 而不是 integrity_check 返回非 ok 文本）。
      final Database db = sqlite3.open(snap.path);
      try {
        db.execute('PRAGMA writable_schema = ON;');
        db.execute(
          "UPDATE sqlite_master SET rootpage = 99999 WHERE name = 'settings';",
        );
      } finally {
        db.close();
      }

      Object? inspectFailure;
      try {
        await inspectSnapshot(snap);
      } on Object catch (error) {
        inspectFailure = error;
      }
      expect(inspectFailure, isA<SnapshotException>());
      expect(
        (inspectFailure! as SnapshotException).message,
        contains('inspect failed'),
      );

      await expectLater(
        restoreDatabaseSnapshot(snap, live),
        throwsA(
          isA<SnapshotException>().having(
            (SnapshotException error) => error.message,
            'message',
            contains('snapshot integrity check failed'),
          ),
        ),
      );
      expect(_readSettings(live.path).length, 3);
    });

    test('T10 快照不存在 ⇒ inspect 抛 SnapshotException', () async {
      final File missing = _fileIn(tempDir, 'nope.db');

      await expectLater(
        inspectSnapshot(missing),
        throwsA(
          isA<SnapshotException>().having(
            (SnapshotException error) => error.message,
            'message',
            contains('snapshot not found'),
          ),
        ),
      );
    });

    test('T11 既有快照被覆盖；父目录不存在时自动创建', () async {
      final File live = _fileIn(tempDir, 'live.db');
      final File snap = _fileIn(tempDir, 'snap.db');
      await _seedLive(live);

      snap.writeAsStringSync('junk-not-a-snapshot');
      final SnapshotInfo info = await createDatabaseSnapshot(live, snap);
      expect(info.integrityOk, isTrue);
      expect(_readSettings(snap.path).length, 3);

      final File nested = File(
        '${tempDir.path}${Platform.pathSeparator}nested'
        '${Platform.pathSeparator}deep${Platform.pathSeparator}snap.db',
      );
      expect(nested.parent.existsSync(), isFalse);
      final SnapshotInfo nestedInfo = await createDatabaseSnapshot(
        live,
        nested,
      );
      expect(nestedInfo.integrityOk, isTrue);
      expect(_readSettings(nested.path).length, 3);
    });
  });

  group('listSnapshots', () {
    test('L1 目录不存在 / 该路径是文件 / 空目录', () async {
      final SnapshotListResult missing = await listSnapshots(
        _dirIn(tempDir, 'absent'),
      );
      expect(missing.directoryMissing, isTrue);
      expect(missing.snapshots, isEmpty);
      expect(missing.skippedPaths, isEmpty);

      // 路径存在但**不是目录**：按「目录不可用」处理，同样不抛。
      final File notADir = _fileIn(tempDir, 'not-a-dir.db');
      notADir.writeAsStringSync('definitely not a directory');
      final SnapshotListResult onFile = await listSnapshots(
        Directory(notADir.path),
      );
      expect(onFile.directoryMissing, isTrue);
      expect(onFile.snapshots, isEmpty);
      expect(onFile.skippedPaths, isEmpty);

      final Directory empty = _dirIn(tempDir, 'scan-empty')..createSync();
      final SnapshotListResult emptyResult = await listSnapshots(empty);
      expect(emptyResult.directoryMissing, isFalse);
      expect(emptyResult.snapshots, isEmpty);
      expect(emptyResult.skippedPaths, isEmpty);
    });

    test('L2 只扫顶层 .db（大小写不敏感）、不递归，字段与 inspectSnapshot 一致', () async {
      final Directory work = _dirIn(tempDir, 'work')..createSync();
      final File seed = await _seedSnapshot(work);

      final Directory scan = _dirIn(tempDir, 'scan-flat')..createSync();
      final File lower = _copyInto(scan, seed, 'a.db');
      _copyInto(scan, seed, 'B.DB');
      _copyInto(scan, seed, 'data.db.bak');
      _copyInto(scan, seed, '.db');
      _copyInto(scan, seed, 'notes.txt');
      final Directory nested = _dirIn(scan, 'nested')..createSync();
      _copyInto(nested, seed, 'deep.db');
      // 名字以 `.db` 结尾的**目录**不是文件，必须跳过。
      _dirIn(scan, 'dir.db').createSync();

      final SnapshotListResult result = await listSnapshots(scan);
      expect(result.directoryMissing, isFalse);
      expect(result.skippedPaths, isEmpty);

      final List<String> names = <String>[
        for (final SnapshotInfo info in result.snapshots)
          info.path.split(Platform.pathSeparator).last,
      ];
      expect(names.toSet(), <String>{'a.db', 'B.DB'});

      final SnapshotInfo actual = result.snapshots.firstWhere(
        (SnapshotInfo info) => info.path == lower.absolute.path,
      );
      final SnapshotInfo expected = await inspectSnapshot(lower);
      expect(actual.path, expected.path);
      expect(actual.byteLength, expected.byteLength);
      expect(actual.userVersion, expected.userVersion);
      expect(actual.integrityOk, expected.integrityOk);
      expect(actual.integrityOk, isTrue);
      // inspectSnapshot 不填 mtime，listSnapshots 必须填。
      expect(expected.modifiedAt, isNull);
      expect(actual.modifiedAt, isNotNull);
      expect(
        actual.modifiedAt!.isAtSameMomentAs(lower.lastModifiedSync()),
        isTrue,
      );
    });

    test('L3 读不成快照的文件进 skippedPaths（绝对路径），不打断整体扫描', () async {
      final Directory work = _dirIn(tempDir, 'work')..createSync();
      final File seed = await _seedSnapshot(work);
      final Directory scan = _dirIn(tempDir, 'scan-broken')..createSync();

      final File good = _copyInto(scan, seed, 'good.db');
      final File garbage = _fileIn(scan, 'garbage.db');
      garbage.writeAsStringSync('definitely not an sqlite database. ' * 200);
      final File truncated = _fileIn(scan, 'truncated.db');
      truncated.writeAsBytesSync(seed.readAsBytesSync().sublist(0, 100));

      final SnapshotListResult result = await listSnapshots(scan);
      expect(result.directoryMissing, isFalse);
      // 坏文件排在好文件之前也不会截断扫描：好文件仍然被收下。
      expect(
        result.snapshots.map((SnapshotInfo info) => info.path).toList(),
        <String>[good.absolute.path],
      );
      expect(result.skippedPaths.toSet(), <String>{
        garbage.absolute.path,
        truncated.absolute.path,
      });
    });

    test('L4 integrityOk == false 的快照保留在 snapshots，不进 skippedPaths', () async {
      final Directory work = _dirIn(tempDir, 'work')..createSync();
      final File seed = await _seedSnapshot(work);
      final Directory scan = _dirIn(tempDir, 'scan-corrupt')..createSync();
      final File corrupt = _appendUnusedPage(scan, seed, 'corrupt.db');

      // 前提：损坏之后 inspectSnapshot 仍能跑完，并判定不 ok。
      expect((await inspectSnapshot(corrupt)).integrityOk, isFalse);

      final SnapshotListResult result = await listSnapshots(scan);
      expect(result.directoryMissing, isFalse);
      expect(result.skippedPaths, isEmpty);
      expect(result.snapshots.length, 1);
      expect(result.snapshots.single.path, corrupt.absolute.path);
      expect(result.snapshots.single.integrityOk, isFalse);
      expect(result.snapshots.single.modifiedAt, isNotNull);
    });

    test('L5 按 mtime 倒序（新在前），modifiedAt 与磁盘一致', () async {
      final Directory work = _dirIn(tempDir, 'work')..createSync();
      final File seed = await _seedSnapshot(work);
      final Directory scan = _dirIn(tempDir, 'scan-sort')..createSync();

      final File oldFile = _copyInto(scan, seed, 'old.db');
      final File midFile = _copyInto(scan, seed, 'mid.db');
      final File newFile = _copyInto(scan, seed, 'new.db');
      final DateTime base = DateTime(2024, 1, 2, 3, 4, 5);
      oldFile.setLastModifiedSync(base.subtract(const Duration(hours: 2)));
      midFile.setLastModifiedSync(base.subtract(const Duration(hours: 1)));
      newFile.setLastModifiedSync(base);

      final SnapshotListResult result = await listSnapshots(scan);
      expect(
        result.snapshots.map((SnapshotInfo info) => info.path).toList(),
        <String>[
          newFile.absolute.path,
          midFile.absolute.path,
          oldFile.absolute.path,
        ],
      );
      expect(result.snapshots.first.modifiedAt!.isAtSameMomentAs(base), isTrue);
    });

    test('L6 同一 mtime 按路径升序兜底，结果可重复', () async {
      final Directory work = _dirIn(tempDir, 'work')..createSync();
      final File seed = await _seedSnapshot(work);
      final Directory scan = _dirIn(tempDir, 'scan-tie')..createSync();

      final File b = _copyInto(scan, seed, 'b.db');
      final File a = _copyInto(scan, seed, 'a.db');
      final DateTime same = DateTime(2024, 5, 6, 7, 8, 9);
      a.setLastModifiedSync(same);
      b.setLastModifiedSync(same);

      final SnapshotListResult result = await listSnapshots(scan);
      expect(
        result.snapshots.map((SnapshotInfo info) => info.path).toList(),
        <String>[a.absolute.path, b.absolute.path],
      );

      final SnapshotListResult again = await listSnapshots(scan);
      expect(
        again.snapshots.map((SnapshotInfo info) => info.path).toList(),
        result.snapshots.map((SnapshotInfo info) => info.path).toList(),
      );
    });

    test('L7 向后兼容：modifiedAt 可省略且为 null，create / inspect 不填', () async {
      const SnapshotInfo manual = SnapshotInfo(
        path: 'C:/x/snap.db',
        byteLength: 4096,
        integrityOk: true,
        userVersion: currentSchemaVersion,
      );
      expect(manual.modifiedAt, isNull);

      final Directory work = _dirIn(tempDir, 'work')..createSync();
      final File live = _fileIn(work, 'live.db');
      final File snap = _fileIn(work, 'snap.db');
      await _seedLive(live);

      final SnapshotInfo created = await createDatabaseSnapshot(live, snap);
      expect(created.modifiedAt, isNull);
      expect((await inspectSnapshot(snap)).modifiedAt, isNull);
    });
  });
}
