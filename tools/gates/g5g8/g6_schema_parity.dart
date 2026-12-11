// tools/gates/g5g8/g6_schema_parity.dart
// G6 helper: compares the schema of a v9 fixture that was upgraded to the
// current schema version against a freshly created database of that same
// version, table by table and column by column.
//
// Called by tools/gates/g6_schema_parity.ps1 with argv[0] = scratch work dir.
// It only calls the public core_db / drift API; it does not modify any package.
//
// Scratch .db files are created inside <repo>\tools\gates\g5g8\_work, which is
// covered by the repo ignore rules for *.db / *.db-wal / *.db-shm (.gitignore
// lines 40-42). No file is written outside the project tree (AGENTS.md R7).
//
// ASCII only.

import 'dart:io';

import 'package:core_db/core_db.dart';
import 'package:drift/native.dart';

int _violations = 0;

void _out(String line) => stdout.writeln(line);

void _violation(String detail) {
  _violations++;
  _out('G6_VIOLATION=$detail');
}

Future<void> _open(FluxLogDatabase db) async {
  // Any query forces drift to create the schema or to run the upgrade.
  await db.customSelect('SELECT 1 AS one').get();
}

Future<int> _userVersion(FluxLogDatabase db) async {
  final row = await db.customSelect('PRAGMA user_version').getSingle();
  return (row.data['user_version'] as int?) ?? -1;
}

Future<List<String>> _tableNames(FluxLogDatabase db) async {
  final rows = await db.customSelect(
    "SELECT name FROM sqlite_master WHERE type = 'table' "
    "AND substr(name, 1, 7) <> 'sqlite_' ORDER BY name",
  ).get();
  return rows.map((r) => r.data['name'] as String).toList();
}

Future<List<String>> _columns(FluxLogDatabase db, String table) async {
  final rows = await db.customSelect('PRAGMA table_info("$table")').get();
  final out = <String>[];
  for (final r in rows) {
    final dflt = r.data['dflt_value'];
    out.add(<String>[
      'cid=${r.data['cid']}',
      'name=${r.data['name']}',
      'type=${r.data['type']}',
      'notnull=${r.data['notnull']}',
      'dflt=${dflt == null ? '<null>' : dflt.toString()}',
      'pk=${r.data['pk']}',
    ].join('|'));
  }
  return out;
}

Future<List<String>> _indexes(FluxLogDatabase db, String table) async {
  final list = await db.customSelect('PRAGMA index_list("$table")').get();
  final byName = <String, Map<String, dynamic>>{};
  for (final r in list) {
    byName[r.data['name'] as String] = r.data;
  }
  final names = byName.keys.toList()..sort();
  final out = <String>[];
  for (final name in names) {
    final meta = byName[name]!;
    final info = await db.customSelect('PRAGMA index_info("$name")').get();
    final pairs = <MapEntry<int, String>>[];
    for (final r in info) {
      final seqno = (r.data['seqno'] as int?) ?? 0;
      final col = r.data['name'];
      pairs.add(MapEntry(seqno, col == null ? '<expr>' : col as String));
    }
    pairs.sort((a, b) => a.key.compareTo(b.key));
    final cols = pairs.map((e) => e.value).toList();
    out.add(
      '$name|unique=${meta['unique']}|origin=${meta['origin']}'
      '|partial=${meta['partial']}|cols=${cols.join(",")}',
    );
  }
  return out;
}

void _compareList(String what, List<String> upgraded, List<String> fresh) {
  final upgradedSet = upgraded.toSet();
  final freshSet = fresh.toSet();
  for (final item in upgraded) {
    if (!freshSet.contains(item)) {
      _violation('$what|UPGRADED_ONLY|$item');
    }
  }
  for (final item in fresh) {
    if (!upgradedSet.contains(item)) {
      _violation('$what|FRESH_ONLY|$item');
    }
  }
}

Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    _out('G6_DART_FATAL=NO_WORK_DIR');
    exit(2);
  }
  final workDir = Directory(args.first);
  workDir.createSync(recursive: true);

  final upgradedFile = File('${workDir.path}\\g6_v9_upgraded.db');
  final freshFile = File('${workDir.path}\\g6_fresh.db');
  if (upgradedFile.existsSync()) {
    upgradedFile.writeAsBytesSync(<int>[]);
  }
  if (freshFile.existsSync()) {
    freshFile.writeAsBytesSync(<int>[]);
  }

  FluxLogDatabase? upgraded;
  FluxLogDatabase? fresh;
  try {
    // Step 1: build the current schema, then remove exactly what v10 added
    // so that the file is a genuine v9 fixture. Same recipe as
    // packages/core_db/test/b69_sync_schema_test.dart (read-only reference).
    final fixture = FluxLogDatabase(NativeDatabase(upgradedFile));
    await _open(fixture);
    final fixtureTables = await _tableNames(fixture);
    await fixture.customStatement('DROP TABLE IF EXISTS sync_conflict');
    await fixture.customStatement('DROP TABLE IF EXISTS sync_peer');
    await fixture.customStatement('PRAGMA user_version = 9');
    final fixtureVersion = await _userVersion(fixture);
    await fixture.close();
    _out('G6_FIXTURE_TABLES=${fixtureTables.length}');
    _out('G6_FIXTURE_USER_VERSION=$fixtureVersion');

    // Step 2: reopen. drift sees user_version 9 under currentSchemaVersion and
    // runs the real onUpgrade path (migrations.dart -> schemaV10EntityNames).
    upgraded = FluxLogDatabase(NativeDatabase(upgradedFile));
    await _open(upgraded);
    final upgradedVersion = await _userVersion(upgraded);

    // Step 3: a completely fresh database (onCreate path).
    fresh = FluxLogDatabase(NativeDatabase(freshFile));
    await _open(fresh);
    final freshVersion = await _userVersion(fresh);

    _out('G6_UPGRADED_USER_VERSION=$upgradedVersion');
    _out('G6_FRESH_USER_VERSION=$freshVersion');
    // Both sides are compared against the exported constant, never a literal:
    // a schema bump must not silently turn this gate red, and a stale number
    // must not keep it green either.
    if (upgradedVersion != currentSchemaVersion) {
      _violation('USER_VERSION|UPGRADED|expected=$currentSchemaVersion'
          '|actual=$upgradedVersion');
    }
    if (freshVersion != currentSchemaVersion) {
      _violation('USER_VERSION|FRESH|expected=$currentSchemaVersion'
          '|actual=$freshVersion');
    }

    final upgradedTables = await _tableNames(upgraded);
    final freshTables = await _tableNames(fresh);
    _out('G6_UPGRADED_TABLES=${upgradedTables.length}');
    _out('G6_FRESH_TABLES=${freshTables.length}');
    _compareList('TABLE', upgradedTables, freshTables);

    var columnCount = 0;
    var indexCount = 0;
    for (final table in freshTables) {
      final upgradedColumns = await _columns(upgraded, table);
      final freshColumns = await _columns(fresh, table);
      columnCount += freshColumns.length;
      _compareList('TABLE:$table:COLUMN', upgradedColumns, freshColumns);

      final upgradedIndexes = await _indexes(upgraded, table);
      final freshIndexes = await _indexes(fresh, table);
      indexCount += freshIndexes.length;
      _compareList('TABLE:$table:INDEX', upgradedIndexes, freshIndexes);
    }
    _out('G6_COMPARED_COLUMNS=$columnCount');
    _out('G6_COMPARED_INDEXES=$indexCount');
  } on Object catch (e) {
    _out('G6_DART_FATAL=${e.runtimeType}: $e');
    _violations++;
  } finally {
    try {
      if (upgraded != null) {
        await upgraded.close();
      }
    } on Object catch (_) {
      // best effort close
    }
    try {
      if (fresh != null) {
        await fresh.close();
      }
    } on Object catch (_) {
      // best effort close
    }
  }

  _out('G6_VIOLATION_COUNT=$_violations');
  exit(_violations == 0 ? 0 : 1);
}