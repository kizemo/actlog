// ignore_for_file: public_member_api_docs

import 'dart:convert';

import 'package:core_db/core_db.dart';
import 'package:core_sync/core_sync.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

/// One in-memory database with the engine wired over it.
final class _Harness {
  _Harness() : db = openInMemoryFluxLogDatabase() {
    final OplogWriter writer = OplogWriter(db, deviceId: 'dev-a');
    engine = SyncEngine(
      db: db,
      oplogWriter: writer,
      peerStore: PeerStore(db, oplogWriter: writer),
    );
    addTearDown(db.close);
  }

  final FluxLogDatabase db;
  late final SyncEngine engine;
}

Future<void> _insertTodo(
  FluxLogDatabase db, {
  required String id,
  required String title,
  int updatedAt = 1000,
}) async {
  await db.into(db.todo).insert(
        TodoCompanion.insert(
          id: id,
          title: title,
          createdAt: updatedAt,
          updatedAt: updatedAt,
          originDeviceId: 'dev-a',
        ),
      );
}

Future<void> _insertOp(
  FluxLogDatabase db, {
  required String entityId,
  required int lamport,
  required int createdAt,
}) async {
  await db.into(db.oplog).insert(
        OplogCompanion.insert(
          entityTable: 'todo',
          entityId: entityId,
          op: 'upsert',
          payload: const Value<String?>('{}'),
          lamport: lamport,
          deviceId: 'dev-a',
          createdAt: createdAt,
          synced: const Value<int>(0),
        ),
      );
}

SyncOp _op({
  required String entityId,
  String op = 'upsert',
  Map<String, Object?> payload = const <String, Object?>{},
  required int lamport,
  required String deviceId,
  required int createdAt,
}) {
  return SyncOp(
    entityTable: 'todo',
    entityId: entityId,
    op: op,
    payload: payload,
    lamport: lamport,
    deviceId: deviceId,
    createdAt: createdAt,
  );
}

Future<Map<String, Object?>?> _todoRow(
  FluxLogDatabase db,
  String id,
) async {
  final List<QueryRow> rows = await db.customSelect(
    'SELECT id, title, updated_at, origin_device_id, deleted_at '
    'FROM todo WHERE id = ?1',
    variables: <Variable<Object>>[Variable<String>(id)],
  ).get();
  return rows.isEmpty ? null : rows.first.data;
}

void main() {
  test('T4 a stale remote write keeps the local value and parks a conflict',
      () async {
    final _Harness h = _Harness();
    await _insertTodo(h.db, id: 'todo-t4', title: 'local', updatedAt: 1000);
    await _insertOp(h.db, entityId: 'todo-t4', lamport: 10, createdAt: 1000);

    final RemoteApplyResult result = await h.engine.applyRemoteOps(
      peerId: 'dev-b',
      ops: <SyncOp>[
        _op(
          entityId: 'todo-t4',
          lamport: 3,
          deviceId: 'dev-b',
          createdAt: 3000,
          payload: <String, Object?>{'title': 'remote'},
        ),
      ],
    );

    expect(result.conflicts, 1);
    expect(result.applied, 0);
    final Map<String, Object?> row = (await _todoRow(h.db, 'todo-t4'))!;
    expect(row['title'], 'local');
    expect(row['origin_device_id'], 'dev-a');
    expect((await h.engine.listConflicts(peerId: 'dev-b')).length, 1);
  });

  test('T5 the conflict row records both sides field by field', () async {
    final _Harness h = _Harness();
    await _insertTodo(h.db, id: 'todo-t5', title: 'local', updatedAt: 1000);
    await _insertOp(h.db, entityId: 'todo-t5', lamport: 10, createdAt: 1000);

    await h.engine.applyRemoteOps(
      peerId: 'dev-b',
      ops: <SyncOp>[
        _op(
          entityId: 'todo-t5',
          lamport: 3,
          deviceId: 'dev-b',
          createdAt: 3000,
          payload: <String, Object?>{'title': 'remote'},
        ),
      ],
    );

    final SyncConflictRow conflict =
        (await h.engine.listConflicts(peerId: 'dev-b')).single;
    expect(conflict.entityTable, 'todo');
    expect(conflict.entityId, 'todo-t5');
    expect(conflict.fieldName, 'title');
    expect(jsonDecode(conflict.localValue!), 'local');
    expect(jsonDecode(conflict.remoteValue!), 'remote');
    expect(conflict.localUpdatedAt, 1000);
    expect(conflict.remoteUpdatedAt, 3000);
    expect(conflict.localDeviceId, 'dev-a');
    expect(conflict.remoteDeviceId, 'dev-b');
    expect(conflict.resolved, isFalse);
  });

  test('a stale remote delete never tombstones a newer local row', () async {
    final _Harness h = _Harness();
    await _insertTodo(h.db, id: 'todo-d1', title: 'live', updatedAt: 1000);
    await _insertOp(h.db, entityId: 'todo-d1', lamport: 10, createdAt: 1000);

    final RemoteApplyResult result = await h.engine.applyRemoteOps(
      peerId: 'dev-b',
      ops: <SyncOp>[
        _op(
          entityId: 'todo-d1',
          op: 'delete',
          lamport: 2,
          deviceId: 'dev-b',
          createdAt: 2000,
          payload: <String, Object?>{'deleted_at': 2000},
        ),
      ],
    );

    expect(result.conflicts, 1);
    expect(result.applied, 0);
    final Map<String, Object?> row = (await _todoRow(h.db, 'todo-d1'))!;
    expect(row['deleted_at'], isNull);

    final SyncConflictRow conflict =
        (await h.engine.listConflicts(peerId: 'dev-b')).single;
    expect(conflict.fieldName, 'deleted_at');
    expect(jsonDecode(conflict.localValue!), isNull);
    expect(jsonDecode(conflict.remoteValue!), 2000);
  });
}