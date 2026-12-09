// tools/gates/g5g8/g5_sync_idempotent.dart
// G5 helper: applying the same remote op batch twice must be a no-op the second
// time (applied == 0), leave business rows byte-identical and add no conflicts.
// A reversed batch must also converge to the same business content.
//
// Uses only the public core_db / core_data / core_sync API. No package file is
// touched. Scratch data lives in memory only.
//
// Called by tools/gates/g5_sync_idempotent.ps1.
//
// Output contract:
//   G5_BATCH_OPS=<n>
//   G5_APPLIED_1=<n> / G5_CONFLICTS_1=<n> / G5_SKIPPED_1=<n>
//   G5_APPLIED_2=<n> / G5_CONFLICTS_2=<n> / G5_SKIPPED_2=<n>
//   G5_BIZ_ROWS=<table:count,...>
//   G5_OPLOG_B=<n>
//   G5_ORDER_SAME=0|1
//   G5_VIOLATION=<detail> (zero or more)
//   G5_VIOLATION_COUNT=<n>
//   G5_DART_FATAL=<detail> (fatal path only)
//
// Exit codes: 0 = no violations, 1 = violations, 2 = fatal.

import 'dart:convert';
import 'dart:io';

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_sync/core_sync.dart';

final List<String> _violations = <String>[];

void _violate(String detail) {
  _violations.add(detail);
  stdout.writeln('G5_VIOLATION=$detail');
}

void _expect(String label, Object? actual, Object? expected) {
  if ('$actual' != '$expected') {
    _violate('$label|actual=$actual|expected=$expected');
  }
}

Future<String> _snapshot(FluxLogDatabase db, List<String> tables) async {
  final buffer = StringBuffer();
  for (final String table in tables) {
    final rows = await db
        .customSelect('SELECT * FROM "$table" ORDER BY id')
        .get();
    buffer.writeln('#$table:${rows.length}');
    for (final row in rows) {
      final List<String> keys = row.data.keys.toList()..sort();
      buffer.writeln(
        keys.map((String k) => '$k=${row.data[k]}').join('|'),
      );
    }
  }
  return buffer.toString();
}

Future<int> _count(FluxLogDatabase db, String table) async {
  final row =
      await db.customSelect('SELECT COUNT(*) AS n FROM "$table"').getSingle();
  return (row.data['n'] as int?) ?? -1;
}

Future<int> _oplogCount(FluxLogDatabase db) async {
  return (await db.select(db.oplog).get()).length;
}

Future<List<SyncOp>> _readOps(FluxLogDatabase db) async {
  final rows = await db
      .customSelect(
        'SELECT entity_table, entity_id, op, payload, lamport, device_id, '
        'created_at FROM oplog ORDER BY id',
      )
      .get();
  final List<SyncOp> ops = <SyncOp>[];
  for (final row in rows) {
    final Map<String, Object?> data = row.data;
    final String? rawPayload = data['payload'] as String?;
    final Object? decoded = rawPayload == null ? null : jsonDecode(rawPayload);
    ops.add(
      SyncOp(
        entityTable: data['entity_table'] as String,
        entityId: data['entity_id'] as String,
        op: data['op'] as String,
        payload: decoded is Map<String, Object?> ? decoded : <String, Object?>{},
        lamport: data['lamport'] as int,
        deviceId: data['device_id'] as String,
        createdAt: data['created_at'] as int,
      ),
    );
  }
  return ops;
}

Future<void> main(List<String> args) async {
  const List<String> tables = <String>['day_log', 'plan_item', 'todo'];
  FluxLogDatabase? dbA;
  FluxLogDatabase? dbB;
  FluxLogDatabase? dbC;
  try {
    // ---- Source database A: three synced tables, four oplog entries. ----
    dbA = openInMemoryFluxLogDatabase();
    final FluxLogRepositories reposA =
        FluxLogRepositories(dbA, deviceId: 'g5-device-a');
    final DayLogData day = await reposA.dayLog.ensureByDate('2026-12-10');
    await reposA.dayLog.setMode(day.id, 'minimal');
    await reposA.planItem.create(
      date: '2026-12-10',
      title: 'G5 idempotency plan item',
    );
    final String todoId =
        await reposA.todo.create(title: 'G5 idempotency todo');
    await reposA.todo.markDone(todoId);

    final List<SyncOp> ops = await _readOps(dbA);
    stdout.writeln('G5_BATCH_OPS=${ops.length}');
    if (ops.length < 3) {
      _violate('batch_too_small=${ops.length}');
    }

    // ---- Receiver B: first apply. ----
    dbB = openInMemoryFluxLogDatabase();
    final OplogWriter writerB = OplogWriter(dbB, deviceId: 'g5-device-b');
    final SyncEngine engineB = SyncEngine(
      db: dbB,
      oplogWriter: writerB,
      peerStore: PeerStore(dbB, oplogWriter: writerB),
    );
    final RemoteApplyResult first = await engineB.applyRemoteOps(
      peerId: 'g5-device-a',
      ops: ops,
    );
    stdout.writeln('G5_APPLIED_1=${first.applied}');
    stdout.writeln('G5_CONFLICTS_1=${first.conflicts}');
    stdout.writeln('G5_SKIPPED_1=${first.skipped}');

    final String afterFirst = await _snapshot(dbB, tables);
    final int conflictRowsFirst = await _count(dbB, 'sync_conflict');
    final int oplogFirst = await _oplogCount(dbB);
    final List<String> bizRows = <String>[];
    for (final String table in tables) {
      bizRows.add('$table:${await _count(dbB, table)}');
    }
    stdout.writeln('G5_BIZ_ROWS=${bizRows.join(',')}');
    stdout.writeln('G5_CONFLICT_ROWS_1=$conflictRowsFirst');
    stdout.writeln('G5_OPLOG_B=$oplogFirst');

    if (first.applied <= 0) {
      _violate('first_apply_applied=${first.applied}');
    }
    _expect('first_apply_skipped', first.skipped, 0);
    _expect('first_apply_conflicts', first.conflicts, 0);
    for (final String table in tables) {
      _expect('biz_rows[$table]', await _count(dbB, table), 1);
    }
    _expect('remote_apply_must_not_write_oplog', oplogFirst, 0);

    // ---- Receiver B: identical batch a second time. ----
    final RemoteApplyResult second = await engineB.applyRemoteOps(
      peerId: 'g5-device-a',
      ops: ops,
    );
    stdout.writeln('G5_APPLIED_2=${second.applied}');
    stdout.writeln('G5_CONFLICTS_2=${second.conflicts}');
    stdout.writeln('G5_SKIPPED_2=${second.skipped}');

    final String afterSecond = await _snapshot(dbB, tables);
    final int conflictRowsSecond = await _count(dbB, 'sync_conflict');
    stdout.writeln('G5_CONFLICT_ROWS_2=$conflictRowsSecond');
    stdout.writeln('G5_OPLOG_B_2=${await _oplogCount(dbB)}');

    _expect('second_apply_applied', second.applied, 0);
    _expect('second_apply_conflicts', second.conflicts, first.conflicts);
    _expect('second_apply_skipped', second.skipped, first.skipped);
    _expect('conflict_rows_unchanged', conflictRowsSecond, conflictRowsFirst);
    _expect('oplog_unchanged', await _oplogCount(dbB), oplogFirst);
    if (afterSecond != afterFirst) {
      _violate('business_content_changed_on_reapply');
    }

    // ---- Receiver C: same batch in reverse order converges to the same data. ----
    dbC = openInMemoryFluxLogDatabase();
    final OplogWriter writerC = OplogWriter(dbC, deviceId: 'g5-device-c');
    final SyncEngine engineC = SyncEngine(
      db: dbC,
      oplogWriter: writerC,
      peerStore: PeerStore(dbC, oplogWriter: writerC),
    );
    await engineC.applyRemoteOps(
      peerId: 'g5-device-a',
      ops: ops.reversed.toList(),
    );
    final String afterReversed = await _snapshot(dbC, tables);
    final bool orderSame = afterReversed == afterFirst;
    stdout.writeln('G5_ORDER_SAME=${orderSame ? 1 : 0}');
    if (!orderSame) {
      _violate('reversed_batch_diverged_from_ordered');
      stdout.writeln('G5_SNAPSHOT_ORDERED_BASE64=${base64Encode(utf8.encode(afterFirst))}');
      stdout.writeln('G5_SNAPSHOT_REVERSED_BASE64=${base64Encode(utf8.encode(afterReversed))}');
    }
  } on Object catch (error, stack) {
    stdout.writeln('G5_DART_FATAL=${error.runtimeType}: $error');
    stdout.writeln('G5_DART_FATAL_STACK=${stack.toString().split('\n').first}');
    _violations.add('fatal');
  } finally {
    for (final FluxLogDatabase? db in <FluxLogDatabase?>[dbA, dbB, dbC]) {
      try {
        await db?.close();
      } on Object {
        // best effort close
      }
    }
  }

  stdout.writeln('G5_VIOLATION_COUNT=${_violations.length}');
  exit(_violations.isEmpty ? 0 : 1);
}