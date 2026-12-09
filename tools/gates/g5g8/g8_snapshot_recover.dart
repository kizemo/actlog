// G8 helper: real snapshot / restore judgement.
//
// This replaced the old G8 "capability scanner" (which failed the gate the
// moment the words VACUUM INTO / restoreSnapshot / createSnapshot
// / backupDatabase / DatabaseBackup appeared in packages/**, i.e. it judged
// capability presence instead of behaviour). The gate now does the same
// sequence the product does:
//
//   1. build a real FluxLog database on disk (real schema + learning seed),
//      insert >= 3 settings rows, close the drift handle;
//   2. snapshot it with createDatabaseSnapshot(), count rows in the snapshot;
//   3. reopen, destroy those rows, close;
//   4. restoreDatabaseSnapshot(), reopen, then verify what came back;
//   5. negative control: build one more database, destroy it the same way and
//      deliberately do NOT restore it, then feed it to the same validation
//      function used in step 4. That function MUST report a mismatch, otherwise
//      the criterion has no teeth;
//   6. tamper control: build one more database, snapshot, destroy, restore it
//      correctly, then overwrite the value of a single row (the row count stays
//      the same) and feed it to the same validation function again. A validator
//      that only compares row counts would accept that sample; it MUST report a
//      mismatch here too.
//
// The shared validation function compares the (key, value) content of the
// probe rows, not just their number: a database that has the right row count
// but wrong values is a mismatch. Both legs plus the tamper sample go through
// that one function, which is what gives the gate its teeth.
//
// Output contract (parsed line by line by tools/gates/g8_snapshot_recover.ps1):
//   G8_SNAPSHOT_CREATED=0|1
//   G8_SNAPSHOT_BYTES=<n>
//   G8_SOURCE_ROWS=<n>
//   G8_SNAPSHOT_ROWS=<n>
//   G8_AFTER_DESTROY_ROWS=<n>
//   G8_AFTER_RESTORE_ROWS=<n>
//   G8_RESTORE_MATCH=0|1
//   G8_NEGATIVE_CONTROL=0|1
//   G8_NEGATIVE_CONTROL_DETECTED=0|1
//   G8_VIOLATION=<detail>            (zero or more lines)
//   G8_VIOLATION_COUNT=<n>
//   G8_DART_FATAL=<detail>           (fatal path only)
//
// Additional diagnostics (free form; the ps1 gate does not parse them):
//   G8_TAMPER_CONTROL=0|1            tamper sample really built
//   G8_TAMPER_CONTROL_DETECTED=0|1   shared validator rejected it
//   G8_TAMPER_AFTER_ROWS=<n>         row count after the value was overwritten
//   G8_TAMPER_SOURCE_ROWS / G8_TAMPER_PRE_ROWS / G8_TAMPER_PRE_MATCH /
//   G8_TAMPER_MUTATED_ROWS / G8_TAMPER_VERDICT_ROWS / G8_ROWS_OPEN /
//   G8_COUNT_OPEN / G8_COUNT_ERROR[...] and the G8_SOURCE_* / G8_SNAPSHOT_PATH /
//   G8_RESTORE_* / G8_NEGATIVE_* lines emitted by the individual steps.
//
// Exit codes: 0 = no violations, 1 = violations, 2 = fatal.
//
// Usage: g8_snapshot_recover.dart <workDir> [--negative-only]
//   <workDir>        scratch root (always inside the project, never outside)
//   --negative-only  run the negative-control leg only and end with exit 1;
//                    used to demonstrate end to end that the criterion is red
//                    when the database really did lose its data.

import 'dart:io';

import 'package:core_db/core_db.dart';
import 'package:sqlite3/sqlite3.dart';

/// How many `settings` rows the probe writes into the live database.
const int kSeedRows = 3;

/// Device id stamped on every probe row written by this helper.
const String kProbeDeviceId = 'g8-probe-device';

/// Primary key of probe row [index] (1-based).
String _seedRowId(int index) => 'g8-setting-$index';

/// `settings.key` of probe row [index] (1-based).
String _seedRowKey(int index) => 'g8.probe.key.$index';

/// `settings.value` of probe row [index] (1-based).
String _seedRowValue(int index) => 'g8-probe-value-$index';

/// Value the tamper control writes over probe row [index] (1-based).
String _tamperedValue(int index) => '${_seedRowValue(index)}-tampered';

const String _insertSettingsSql = 'INSERT INTO "settings" '
    '("id", "key", "value", "created_at", "updated_at", "deleted_at", '
    '"origin_device_id", "rev") '
    'VALUES (?, ?, ?, ?, ?, ?, ?, ?)';

const String _countSettingsSql = 'SELECT COUNT(*) AS n FROM "settings";';

const String _selectSettingsRowsSql =
    'SELECT "key" AS "k", "value" AS "v" FROM "settings" ORDER BY "key";';

const String _countTablesSql =
    "SELECT COUNT(*) AS n FROM sqlite_master WHERE type = 'table';";

final List<String> _violations = <String>[];

/// Which open mode the row counter ended up using (readOnly first).
String _countOpenMode = 'none';

/// Which open mode the (key, value) row reader ended up using.
String _rowsOpenMode = 'none';

void _violate(String detail) {
  _violations.add(detail);
  stdout.writeln('G8_VIOLATION=$detail');
}

Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stdout.writeln('G8_DART_FATAL=missing_work_dir_argument');
    exit(2);
  }
  final bool negativeOnly = args.contains('--negative-only');
  try {
    final Directory root = Directory(args.first).absolute;
    root.createSync(recursive: true);
    final String stamp = _utcStamp(DateTime.now().toUtc());
    // Every run gets a fresh directory, so no stale database, -wal / -shm or
    // pre-restore backup from an earlier run can change the verdict.
    final Directory runDir = Directory('${root.path}/userdata/run-$stamp');
    runDir.createSync(recursive: true);
    stdout.writeln('G8_RUN_DIR=${runDir.path}');
    stdout.writeln('G8_NEGATIVE_ONLY=${negativeOnly ? 1 : 0}');
    if (negativeOnly) {
      await _runNegativeOnly(runDir);
    } else {
      await _runFull(runDir);
    }
  } on Object catch (error, stack) {
    stdout.writeln('G8_DART_FATAL=$error');
    stdout.writeln('G8_DART_FATAL_STACK=${stack.toString().split('\n').first}');
    exit(2);
  }
}

// ---------------------------------------------------------------------------
// Step 5 only: negative-control leg, red by construction.
// ---------------------------------------------------------------------------

Future<void> _runNegativeOnly(Directory runDir) async {
  final Directory negDir = Directory('${runDir.path}/negative');
  final _NegativeLeg neg = await _runNegativeLeg(negDir);

  // This mode deliberately runs the negative leg only, so no tamper sample is
  // built and the tamper diagnostics honestly report zero.
  _emitMetrics(
    snapshotCreated: neg.snapshotCreated,
    snapshotBytes: neg.snapshotBytes,
    sourceRows: neg.sourceRows,
    snapshotRows: neg.snapshotRows,
    afterDestroyRows: neg.afterDestroyRows,
    // Nothing is restored in this mode: the database stays destroyed.
    afterRestoreRows: neg.afterDestroyRows,
    restoreMatch: false,
    negativeControl: neg.constructed,
    negativeControlDetected: neg.detected,
    tamperControl: false,
    tamperControlDetected: false,
    tamperAfterRows: 0,
  );

  if (neg.detected) {
    // The validator rejected the destroyed sample: report it as the gate would
    // report a real data loss. This is the deliberate red demo.
    _violate(
      'negative_only_red_demo=after_destroy_rows=${neg.afterDestroyRows}'
      '(source_rows=${neg.sourceRows})',
    );
  }
  _finish();
}

// ---------------------------------------------------------------------------
// Steps 1-6: full judgement.
// ---------------------------------------------------------------------------

Future<void> _runFull(Directory runDir) async {
  final Directory liveDir = Directory('${runDir.path}/live');
  liveDir.createSync(recursive: true);
  final File live = File('${liveDir.path}/fluxlog.db');
  final File snapshot = File('${liveDir.path}/fluxlog.snapshot.db');

  bool snapshotCreated = false;
  int snapshotBytes = 0;
  int snapshotRows = 0;
  int afterDestroyRows = 0;
  int afterRestoreRows = 0;
  bool restoreMatch = false;

  // ---- Step 1: a real FluxLog database on disk, >= 3 settings rows. ----
  final _CountResult seeded = await _seedLiveDatabase(live);
  final int sourceRows = seeded.rows;
  final _CountResult tables = _selectInt(live, _countTablesSql);
  stdout.writeln('G8_SOURCE_TABLES=${tables.rows}');
  stdout.writeln('G8_SOURCE_ROWS_READABLE=${seeded.ok ? 1 : 0}');
  if (!seeded.ok) {
    _violate('source_rows_unreadable=${live.path}');
  }
  if (sourceRows < kSeedRows) {
    _violate('source_rows=$sourceRows(expected>=$kSeedRows)');
  }

  // ---- Step 2: snapshot, then count rows inside the snapshot. ----
  try {
    final SnapshotInfo info = await createDatabaseSnapshot(live, snapshot);
    snapshotCreated = true;
    snapshotBytes = info.byteLength;
    if (!info.integrityOk) {
      _violate('snapshot_integrity_not_ok=${info.path}');
    }
    if (info.userVersion <= 0) {
      _violate('snapshot_user_version=${info.userVersion}(expected>0)');
    }
    stdout.writeln('G8_SNAPSHOT_PATH=${info.path}');
    stdout.writeln('G8_SNAPSHOT_USER_VERSION=${info.userVersion}');
  } on SnapshotException catch (error) {
    _violate('snapshot_create_failed=${error.message}');
  }

  if (snapshotCreated) {
    snapshotRows = (await _countSettingsRows(snapshot)).rows;
    if (snapshotRows != sourceRows) {
      _violate('snapshot_rows=$snapshotRows(expected=$sourceRows)');
    }

    // ---- Step 3: destroy the very rows the snapshot holds. ----
    afterDestroyRows = await _destroySettingsRows(live);
    if (afterDestroyRows >= sourceRows) {
      _violate(
        'destroy_ineffective=rows=$afterDestroyRows(expected<$sourceRows)',
      );
    }

    // ---- Step 4: restore, then verify through the shared validator. ----
    try {
      final RestoreInfo restored =
          await restoreDatabaseSnapshot(snapshot, live);
      if (!restored.restored) {
        _violate('restore_reported_false=1');
      }
      if (restored.backupPath == null) {
        _violate('restore_backup_path_missing=1');
      } else if (!File(restored.backupPath!).existsSync()) {
        _violate('restore_backup_file_missing=${restored.backupPath}');
      }
      stdout.writeln('G8_RESTORE_BACKUP=${restored.backupPath ?? 'none'}');
      stdout.writeln('G8_RESTORE_SIDECARS_REMOVED=${restored.sidecarsRemoved ? 1 : 0}');
    } on SnapshotException catch (error) {
      _violate('restore_failed=${error.message}');
    }

    final _VerifyResult verdict = await _verifyRestoredRows(live, sourceRows);
    afterRestoreRows = verdict.rows;
    restoreMatch = verdict.match;
    if (!restoreMatch) {
      _violate(
        'restore_mismatch=after_restore_rows=$afterRestoreRows'
        '(source_rows=$sourceRows)',
      );
    }
  }

  // ---- Step 5: negative control, always really executed. ----
  final _NegativeLeg neg =
      await _runNegativeLeg(Directory('${runDir.path}/negative'));

  // ---- Step 6: tamper control, always really executed. ----
  final _TamperLeg tamper =
      await _runTamperLeg(Directory('${runDir.path}/tamper'));

  _emitMetrics(
    snapshotCreated: snapshotCreated,
    snapshotBytes: snapshotBytes,
    sourceRows: sourceRows,
    snapshotRows: snapshotRows,
    afterDestroyRows: afterDestroyRows,
    afterRestoreRows: afterRestoreRows,
    restoreMatch: restoreMatch,
    negativeControl: neg.constructed,
    negativeControlDetected: neg.detected,
    tamperControl: tamper.constructed,
    tamperControlDetected: tamper.detected,
    tamperAfterRows: tamper.afterRows,
  );
  _finish();
}

// ---------------------------------------------------------------------------
// Negative control: destroyed and never restored must be detected as broken.
// ---------------------------------------------------------------------------

Future<_NegativeLeg> _runNegativeLeg(Directory dir) async {
  dir.createSync(recursive: true);
  final File live = File('${dir.path}/fluxlog.db');
  final File snapshot = File('${dir.path}/fluxlog.snapshot.db');

  final _CountResult seeded = await _seedLiveDatabase(live);
  final int sourceRows = seeded.rows;

  bool snapshotCreated = false;
  int snapshotBytes = 0;
  int snapshotRows = 0;
  try {
    final SnapshotInfo info = await createDatabaseSnapshot(live, snapshot);
    snapshotCreated = true;
    snapshotBytes = info.byteLength;
  } on SnapshotException catch (error) {
    _violate('negative_snapshot_create_failed=${error.message}');
  }
  if (snapshotCreated) {
    snapshotRows = (await _countSettingsRows(snapshot)).rows;
  }

  // Same destruction as step 3, and then no restore at all.
  final int afterDestroyRows = await _destroySettingsRows(live);
  final _VerifyResult verdict = await _verifyRestoredRows(live, sourceRows);

  final bool constructed = seeded.ok &&
      snapshotCreated &&
      sourceRows >= kSeedRows &&
      snapshotRows == sourceRows &&
      afterDestroyRows < sourceRows;
  // The broken sample must be rejected by the very validator used in step 4.
  final bool detected = !verdict.match;

  if (!constructed) {
    _violate(
      'negative_control_not_constructed=source_rows=$sourceRows'
      ',snapshot_rows=$snapshotRows,after_destroy_rows=$afterDestroyRows'
      ',snapshot_created=${snapshotCreated ? 1 : 0}',
    );
  }
  if (!detected) {
    // Reported "restored" for a database that was never restored: no teeth.
    _violate(
      'negative_control_not_detected=after_destroy_rows=$afterDestroyRows'
      '(source_rows=$sourceRows)',
    );
  }
  stdout.writeln('G8_NEGATIVE_SOURCE_ROWS=$sourceRows');
  stdout.writeln('G8_NEGATIVE_AFTER_DESTROY_ROWS=$afterDestroyRows');
  stdout.writeln('G8_NEGATIVE_VERDICT_ROWS=${verdict.rows}');

  return _NegativeLeg(
    constructed: constructed,
    detected: detected,
    sourceRows: sourceRows,
    snapshotRows: snapshotRows,
    afterDestroyRows: afterDestroyRows,
    snapshotCreated: snapshotCreated,
    snapshotBytes: snapshotBytes,
  );
}

// ---------------------------------------------------------------------------
// Tamper control: a correct restore whose content is then corrupted in place.
// The row count stays the same, so only a content comparison can catch it.
// ---------------------------------------------------------------------------

Future<_TamperLeg> _runTamperLeg(Directory dir) async {
  dir.createSync(recursive: true);
  final File live = File('${dir.path}/fluxlog.db');
  final File snapshot = File('${dir.path}/fluxlog.snapshot.db');

  final _CountResult seeded = await _seedLiveDatabase(live);
  final int sourceRows = seeded.rows;

  bool snapshotCreated = false;
  bool restored = false;
  int preRows = 0;
  bool preMatch = false;
  int mutatedRows = 0;

  if (sourceRows >= kSeedRows) {
    try {
      await createDatabaseSnapshot(live, snapshot);
      snapshotCreated = true;
    } on SnapshotException catch (error) {
      _violate('tamper_snapshot_create_failed=${error.message}');
    }
  }

  if (snapshotCreated) {
    final int afterDestroyRows = await _destroySettingsRows(live);
    if (afterDestroyRows >= sourceRows) {
      _violate(
        'tamper_destroy_ineffective=rows=$afterDestroyRows'
        '(expected<$sourceRows)',
      );
    } else {
      try {
        final RestoreInfo info = await restoreDatabaseSnapshot(snapshot, live);
        restored = info.restored;
        if (!restored) {
          _violate('tamper_restore_reported_false=1');
        }
      } on SnapshotException catch (error) {
        _violate('tamper_restore_failed=${error.message}');
      }
    }
  }

  // The untouched restore must be accepted first, otherwise the tampered
  // sample below would not prove anything.
  if (restored) {
    final _VerifyResult pre = await _verifyRestoredRows(live, sourceRows);
    preRows = pre.rows;
    preMatch = pre.match;
    if (!preMatch) {
      _violate(
        'tamper_control_pre_restore_mismatch=rows=$preRows'
        '(expected=$sourceRows)',
      );
    }
  }

  if (restored && preMatch) {
    mutatedRows = _tamperOneValue(live, rowIndex: 1);
    if (mutatedRows != 1) {
      _violate('tamper_update_rows=$mutatedRows(expected=1)');
    }
  }

  // The very same validator used by steps 4 and 5 must reject the tampered
  // sample; a row-count-only comparison would accept it.
  final _VerifyResult verdict = await _verifyRestoredRows(live, sourceRows);
  final int afterRows = verdict.rows;
  final bool constructed = seeded.ok &&
      sourceRows >= kSeedRows &&
      snapshotCreated &&
      restored &&
      preMatch &&
      mutatedRows == 1;
  final bool detected = !verdict.match;

  if (!constructed) {
    _violate(
      'tamper_control_not_constructed=source_rows=$sourceRows'
      ',pre_rows=$preRows,pre_match=${preMatch ? 1 : 0}'
      ',mutated_rows=$mutatedRows,restored=${restored ? 1 : 0}',
    );
  }
  if (mutatedRows == 1 && !detected) {
    // The row value really changed while the row count stayed the same, yet
    // the validator still reported a match: the criterion has no teeth.
    _violate(
      'tamper_control_not_detected=after_rows=$afterRows'
      '(source_rows=$sourceRows)',
    );
  }
  if (mutatedRows == 1 && afterRows != sourceRows) {
    // The sample is only meaningful if the tamper left the row count intact.
    _violate(
      'tamper_row_count_changed=after_rows=$afterRows(expected=$sourceRows)',
    );
  }
  stdout.writeln('G8_TAMPER_SOURCE_ROWS=$sourceRows');
  stdout.writeln('G8_TAMPER_PRE_ROWS=$preRows');
  stdout.writeln('G8_TAMPER_PRE_MATCH=${preMatch ? 1 : 0}');
  stdout.writeln('G8_TAMPER_MUTATED_ROWS=$mutatedRows');
  stdout.writeln('G8_TAMPER_VERDICT_ROWS=${verdict.rows}');

  return _TamperLeg(
    constructed: constructed,
    detected: detected,
    sourceRows: sourceRows,
    afterRows: afterRows,
  );
}

// ---------------------------------------------------------------------------
// Shared validator: the only place that decides "this database holds the
// snapshot content". The good sample (step 4), the destroyed sample (step 5)
// and the tampered sample (step 6) all go through it, which is what gives the
// gate its teeth. Rows are compared as a (key, value) multiset, so a database
// with the right row count but a wrong value is rejected.
// ---------------------------------------------------------------------------

Future<_VerifyResult> _verifyRestoredRows(File dbFile, int expectedRows) async {
  final _SettingsRows actual = _readSettingsRows(dbFile);
  final int actualRows = actual.rows.length;
  if (!actual.ok || expectedRows <= 0 || actualRows != expectedRows) {
    return _VerifyResult(rows: actualRows, match: false);
  }
  final List<_SettingsRow> expected = <_SettingsRow>[
    for (int i = 1; i <= expectedRows; i++)
      _SettingsRow(key: _seedRowKey(i), value: _seedRowValue(i)),
  ];
  final List<_SettingsRow> sortedExpected = <_SettingsRow>[...expected]
    ..sort(_compareSettingsRows);
  final List<_SettingsRow> sortedActual = <_SettingsRow>[...actual.rows]
    ..sort(_compareSettingsRows);
  for (int i = 0; i < sortedExpected.length; i++) {
    final _SettingsRow want = sortedExpected[i];
    final _SettingsRow got = sortedActual[i];
    if (want.key != got.key || want.value != got.value) {
      return _VerifyResult(rows: actualRows, match: false);
    }
  }
  return _VerifyResult(rows: actualRows, match: true);
}

// ---------------------------------------------------------------------------
// Database plumbing.
// ---------------------------------------------------------------------------

/// Open a real FluxLog database, insert [kSeedRows] settings rows, close it.
Future<_CountResult> _seedLiveDatabase(File live) async {
  final Directory parent = live.parent;
  if (!parent.existsSync()) {
    parent.createSync(recursive: true);
  }
  final int stampMs = DateTime.now().millisecondsSinceEpoch;
  final FluxLogDatabase db = openFluxLogDatabase(live);
  try {
    for (int i = 1; i <= kSeedRows; i++) {
      await db.customStatement(_insertSettingsSql, <Object?>[
        _seedRowId(i),
        _seedRowKey(i),
        _seedRowValue(i),
        stampMs,
        stampMs,
        null,
        kProbeDeviceId,
        1,
      ]);
    }
  } finally {
    await db.close();
  }
  return _countSettingsRows(live);
}

/// Reopen the live database, delete every settings row, close it.
Future<int> _destroySettingsRows(File live) async {
  final FluxLogDatabase db = openFluxLogDatabase(live);
  try {
    await db.customStatement('DELETE FROM "settings";');
  } finally {
    await db.close();
  }
  return (await _countSettingsRows(live)).rows;
}

/// Overwrite `settings.value` of probe row [rowIndex] through raw sqlite3.
///
/// The row itself stays in place, so the row count does not change and only
/// the content differs. Returns the number of rows the UPDATE hit.
int _tamperOneValue(File dbFile, {required int rowIndex}) {
  if (!dbFile.existsSync()) {
    return 0;
  }
  Database? handle;
  try {
    handle = sqlite3.open(dbFile.path);
    handle.execute('PRAGMA busy_timeout = 5000;');
    handle.execute(
      'UPDATE "settings" SET "value" = ? WHERE "id" = ?;',
      <Object?>[_tamperedValue(rowIndex), _seedRowId(rowIndex)],
    );
    return handle.updatedRows;
  } on Object catch (error) {
    stdout.writeln('G8_COUNT_ERROR[tamper_update]=$error');
    return 0;
  } finally {
    if (handle != null) {
      try {
        handle.close();
      } on Object {
        // Closing a probe handle is best effort; the update already ran.
      }
    }
  }
}

/// Count settings rows in [dbFile] through a raw sqlite3 connection.
///
/// A raw connection is required twice over: the snapshot must never be opened
/// through drift (opening it would run migrations and the learning seed on the
/// evidence file), and the row count must be readable even when the table was
/// dropped. Read-only is tried first; a WAL database without sidecars can
/// refuse a read-only open on Windows, so the counter falls back to read-write
/// and records which mode it used in `G8_COUNT_OPEN`.
Future<_CountResult> _countSettingsRows(File dbFile) async {
  if (!dbFile.existsSync()) {
    return const _CountResult(ok: false, rows: 0);
  }
  final _CountResult readOnly = _selectInt(dbFile, _countSettingsSql);
  if (readOnly.ok) {
    _countOpenMode = 'readOnly';
    return readOnly;
  }
  final _CountResult readWrite =
      _selectInt(dbFile, _countSettingsSql, readOnly: false);
  if (readWrite.ok) {
    _countOpenMode = 'readWrite';
    return readWrite;
  }
  return const _CountResult(ok: false, rows: 0);
}

_CountResult _selectInt(
  File dbFile,
  String sql, {
  bool readOnly = true,
}) {
  if (!dbFile.existsSync()) {
    return const _CountResult(ok: false, rows: 0);
  }
  Database? handle;
  try {
    handle = readOnly
        ? sqlite3.open(dbFile.path, mode: OpenMode.readOnly)
        : sqlite3.open(dbFile.path);
    handle.execute('PRAGMA busy_timeout = 5000;');
    final ResultSet result = handle.select(sql);
    if (result.isEmpty) {
      return const _CountResult(ok: false, rows: 0);
    }
    final Object? raw = result.first.values.first;
    final int? value = raw is int ? raw : int.tryParse('$raw');
    if (value == null) {
      return const _CountResult(ok: false, rows: 0);
    }
    return _CountResult(ok: true, rows: value);
  } on Object catch (error) {
    stdout.writeln('G8_COUNT_ERROR[read_only=$readOnly]=$error');
    return const _CountResult(ok: false, rows: 0);
  } finally {
    if (handle != null) {
      try {
        handle.close();
      } on Object {
        // Closing a probe handle is best effort; the count already happened.
      }
    }
  }
}

/// Read every settings `(key, value)` pair from [dbFile] through raw sqlite3.
///
/// Same rationale and fallback as [_countSettingsRows]: the evidence file must
/// never be opened through drift, and a WAL database without sidecars can
/// refuse a read-only open on Windows. The mode that actually worked is
/// recorded in `G8_ROWS_OPEN`.
_SettingsRows _readSettingsRows(File dbFile) {
  if (!dbFile.existsSync()) {
    _rowsOpenMode = 'none';
    return const _SettingsRows(ok: false, rows: <_SettingsRow>[]);
  }
  final _SettingsRows readOnly = _selectSettingsRows(dbFile);
  if (readOnly.ok) {
    _rowsOpenMode = 'readOnly';
    return readOnly;
  }
  final _SettingsRows readWrite = _selectSettingsRows(dbFile, readOnly: false);
  if (readWrite.ok) {
    _rowsOpenMode = 'readWrite';
    return readWrite;
  }
  _rowsOpenMode = 'none';
  return const _SettingsRows(ok: false, rows: <_SettingsRow>[]);
}

_SettingsRows _selectSettingsRows(File dbFile, {bool readOnly = true}) {
  Database? handle;
  try {
    handle = readOnly
        ? sqlite3.open(dbFile.path, mode: OpenMode.readOnly)
        : sqlite3.open(dbFile.path);
    handle.execute('PRAGMA busy_timeout = 5000;');
    final ResultSet result = handle.select(_selectSettingsRowsSql);
    final List<_SettingsRow> rows = <_SettingsRow>[
      for (final Row row in result)
        _SettingsRow(
          key: '${row['k']}',
          value: row['v'] == null ? null : '${row['v']}',
        ),
    ];
    return _SettingsRows(ok: true, rows: rows);
  } on Object catch (error) {
    stdout.writeln(
      'G8_COUNT_ERROR[select=settings_rows,read_only=$readOnly]=$error',
    );
    return const _SettingsRows(ok: false, rows: <_SettingsRow>[]);
  } finally {
    if (handle != null) {
      try {
        handle.close();
      } on Object {
        // Closing a probe handle is best effort; the select already happened.
      }
    }
  }
}

/// Total order over probe rows: by key, then by value (null sorts first).
int _compareSettingsRows(_SettingsRow a, _SettingsRow b) {
  final int byKey = a.key.compareTo(b.key);
  if (byKey != 0) {
    return byKey;
  }
  return (a.value ?? '').compareTo(b.value ?? '');
}

// ---------------------------------------------------------------------------
// Output.
// ---------------------------------------------------------------------------

void _emitMetrics({
  required bool snapshotCreated,
  required int snapshotBytes,
  required int sourceRows,
  required int snapshotRows,
  required int afterDestroyRows,
  required int afterRestoreRows,
  required bool restoreMatch,
  required bool negativeControl,
  required bool negativeControlDetected,
  required bool tamperControl,
  required bool tamperControlDetected,
  required int tamperAfterRows,
}) {
  stdout.writeln('G8_SNAPSHOT_CREATED=${snapshotCreated ? 1 : 0}');
  stdout.writeln('G8_SNAPSHOT_BYTES=$snapshotBytes');
  stdout.writeln('G8_SOURCE_ROWS=$sourceRows');
  stdout.writeln('G8_SNAPSHOT_ROWS=$snapshotRows');
  stdout.writeln('G8_AFTER_DESTROY_ROWS=$afterDestroyRows');
  stdout.writeln('G8_AFTER_RESTORE_ROWS=$afterRestoreRows');
  stdout.writeln('G8_RESTORE_MATCH=${restoreMatch ? 1 : 0}');
  stdout.writeln('G8_NEGATIVE_CONTROL=${negativeControl ? 1 : 0}');
  stdout.writeln(
    'G8_NEGATIVE_CONTROL_DETECTED=${negativeControlDetected ? 1 : 0}',
  );
  stdout.writeln('G8_TAMPER_CONTROL=${tamperControl ? 1 : 0}');
  stdout.writeln(
    'G8_TAMPER_CONTROL_DETECTED=${tamperControlDetected ? 1 : 0}',
  );
  stdout.writeln('G8_TAMPER_AFTER_ROWS=$tamperAfterRows');
}

void _finish() {
  stdout.writeln('G8_VIOLATION_COUNT=${_violations.length}');
  stdout.writeln('G8_COUNT_OPEN=$_countOpenMode');
  stdout.writeln('G8_ROWS_OPEN=$_rowsOpenMode');
  exit(_violations.isEmpty ? 0 : 1);
}

/// Compact, filename-safe UTC stamp (`2026-12-09T02-20-30-123Z`).
String _utcStamp(DateTime utc) {
  return utc.toIso8601String().replaceAll(':', '-').replaceAll('.', '-');
}

// ---------------------------------------------------------------------------
// Value objects.
// ---------------------------------------------------------------------------

/// Result of one integer SELECT.
class _CountResult {
  const _CountResult({required this.ok, required this.rows});

  /// Whether the query ran and returned an integer.
  final bool ok;

  /// The integer the query returned (0 when [ok] is false).
  final int rows;
}

/// One `(key, value)` pair read from `settings`.
class _SettingsRow {
  const _SettingsRow({required this.key, required this.value});

  /// `settings.key` of the row.
  final String key;

  /// `settings.value` of the row (null when SQLite returned NULL).
  final String? value;
}

/// Result of reading the settings rows from one database file.
class _SettingsRows {
  const _SettingsRows({required this.ok, required this.rows});

  /// Whether the query ran (false when the file or the table was unreadable).
  final bool ok;

  /// The rows the query returned (empty when [ok] is false).
  final List<_SettingsRow> rows;
}

/// Result of the shared "does this database hold the snapshot content" check.
class _VerifyResult {
  const _VerifyResult({required this.rows, required this.match});

  /// Settings rows actually read back.
  final int rows;

  /// Whether those rows equal the expected (key, value) multiset.
  final bool match;
}

/// Outcome of the negative-control leg.
class _NegativeLeg {
  const _NegativeLeg({
    required this.constructed,
    required this.detected,
    required this.sourceRows,
    required this.snapshotRows,
    required this.afterDestroyRows,
    required this.snapshotCreated,
    required this.snapshotBytes,
  });

  /// The broken sample really was built (seeded, snapshotted, destroyed).
  final bool constructed;

  /// The shared validator rejected the broken sample.
  final bool detected;

  /// Settings rows written before destruction.
  final int sourceRows;

  /// Settings rows inside the negative sample's snapshot.
  final int snapshotRows;

  /// Settings rows left after destruction and no restore.
  final int afterDestroyRows;

  /// Whether the negative sample's snapshot was created.
  final bool snapshotCreated;

  /// Byte length of the negative sample's snapshot.
  final int snapshotBytes;
}

/// Outcome of the tamper-control leg.
class _TamperLeg {
  const _TamperLeg({
    required this.constructed,
    required this.detected,
    required this.sourceRows,
    required this.afterRows,
  });

  /// The tampered sample really was built (seeded, snapshotted, destroyed,
  /// restored, then one value overwritten).
  final bool constructed;

  /// The shared validator rejected the tampered sample.
  final bool detected;

  /// Settings rows written before the snapshot.
  final int sourceRows;

  /// Settings rows read back after the tamper (must equal [sourceRows]).
  final int afterRows;
}