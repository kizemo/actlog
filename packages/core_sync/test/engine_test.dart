// ignore_for_file: public_member_api_docs

import 'dart:convert';

import 'package:core_db/core_db.dart';
import 'package:core_sync/core_sync.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

/// One in-memory database plus the writer/store/engine wired over it.
final class _Harness {
  factory _Harness({String deviceId = 'dev-a', SyncClient? client}) {
    return _Harness._(openInMemoryFluxLogDatabase(), deviceId, client);
  }

  _Harness._(this.db, this.deviceId, SyncClient? client)
      : writer = OplogWriter(db, deviceId: deviceId) {
    store = PeerStore(db, oplogWriter: writer);
    engine = SyncEngine(
      db: db,
      oplogWriter: writer,
      peerStore: store,
      client: client,
    );
    addTearDown(db.close);
  }

  final FluxLogDatabase db;
  final String deviceId;
  final OplogWriter writer;

  late final PeerStore store;
  late final SyncEngine engine;
}

/// Client stub: every network call is answered from the configured result.
final class _FakeClient extends SyncClient {
  _FakeClient({this.pairResult});

  PairResult? pairResult;
  SyncResult? syncResult;

  @override
  Future<PairResult> pair({
    required String host,
    required int port,
    required String machineCode,
    required String password,
    required String deviceId,
    String displayName = '',
  }) async {
    return pairResult ?? PairResult.failure('no pair result configured');
  }

  @override
  Future<SyncResult> sync({
    required String host,
    required int port,
    required Uint8List sessionKey,
    SyncCursor cursor = SyncCursor.empty,
    List<SyncOp> ops = const <SyncOp>[],
    String? deviceId,
    String? nonce,
  }) async {
    return syncResult ??
        const SyncResult(
          ok: true,
          cursor: SyncCursor.empty,
          applied: 0,
          conflicts: 0,
          ops: <SyncOp>[],
        );
  }
}

Future<void> _insertTodo(
  FluxLogDatabase db, {
  required String id,
  required String title,
  int updatedAt = 1000,
  String originDeviceId = 'dev-a',
}) async {
  await db.into(db.todo).insert(
        TodoCompanion.insert(
          id: id,
          title: title,
          createdAt: updatedAt,
          updatedAt: updatedAt,
          originDeviceId: originDeviceId,
        ),
      );
}

Future<void> _insertOp(
  FluxLogDatabase db, {
  required String entityId,
  String entityTable = 'todo',
  String op = 'upsert',
  Map<String, Object?> payload = const <String, Object?>{},
  required int lamport,
  required String deviceId,
  required int createdAt,
  int synced = 0,
}) async {
  await db.into(db.oplog).insert(
        OplogCompanion.insert(
          entityTable: entityTable,
          entityId: entityId,
          op: op,
          payload: Value<String?>(jsonEncode(payload)),
          lamport: lamport,
          deviceId: deviceId,
          createdAt: createdAt,
          synced: Value<int>(synced),
        ),
      );
}

SyncOp _op({
  String entityTable = 'todo',
  required String entityId,
  String op = 'upsert',
  Map<String, Object?> payload = const <String, Object?>{},
  required int lamport,
  required String deviceId,
  required int createdAt,
}) {
  return SyncOp(
    entityTable: entityTable,
    entityId: entityId,
    op: op,
    payload: payload,
    lamport: lamport,
    deviceId: deviceId,
    createdAt: createdAt,
  );
}

SyncPeerRow _peer({
  required String id,
  required String host,
  required int port,
}) {
  final List<int> keyBytes = List<int>.generate(32, (int i) => (i * 11) % 256);
  return SyncPeerRow(
    id: id,
    displayName: 'peer',
    machineCode: 'AAAA-BBBB-CCCC-DDDD',
    secretHash: base64Encode(keyBytes),
    secretSalt: base64Encode(<int>[1, 2, 3, 4]),
    transport: 'lan',
    lastHost: host,
    lastPort: port,
    cursorLamport: 0,
    cursorDeviceId: '',
    lastSyncAt: 0,
    createdAt: 1000,
    updatedAt: 1000,
    deletedAt: null,
    originDeviceId: 'dev-a',
    rev: 1,
  );
}

Future<Map<String, Object?>?> _todoRow(
  FluxLogDatabase db,
  String id,
) async {
  final List<QueryRow> rows = await db.customSelect(
    'SELECT id, title, updated_at, origin_device_id, deleted_at, rev '
    'FROM todo WHERE id = ?1',
    variables: <Variable<Object>>[Variable<String>(id)],
    readsFrom: <ResultSetImplementation>{db.todo},
  ).get();
  return rows.isEmpty ? null : rows.first.data;
}

Future<List<Map<String, Object?>>> _allTodoRows(FluxLogDatabase db) async {
  final List<QueryRow> rows = await db.customSelect(
    'SELECT id, title, updated_at, origin_device_id, deleted_at '
    'FROM todo ORDER BY id ASC',
    readsFrom: <ResultSetImplementation>{db.todo},
  ).get();
  return rows.map((QueryRow row) => row.data).toList(growable: false);
}

void main() {
  test('T1 readLocalOps returns only ops strictly after the cursor', () async {
    final _Harness h = _Harness();
    await _insertOp(
      h.db,
      entityId: 'todo-1',
      lamport: 1,
      deviceId: 'dev-a',
      createdAt: 1000,
    );
    await _insertOp(
      h.db,
      entityId: 'todo-2',
      lamport: 2,
      deviceId: 'dev-a',
      createdAt: 2000,
    );
    await _insertOp(
      h.db,
      entityId: 'todo-3',
      lamport: 3,
      deviceId: 'dev-a',
      createdAt: 3000,
    );

    final List<SyncOp> afterFirst = await h.engine.readLocalOps(
      const SyncCursor(lamport: 1, deviceId: 'dev-a'),
    );
    expect(
      afterFirst.map((SyncOp op) => op.entityId).toList(growable: false),
      <String>['todo-2', 'todo-3'],
    );

    final List<SyncOp> afterMax = await h.engine.readLocalOps(
      const SyncCursor(lamport: 3, deviceId: 'dev-a'),
    );
    expect(afterMax, isEmpty);
  });

  test('T2 applying the same remote op twice changes nothing', () async {
    final _Harness h = _Harness();
    final SyncOp op = _op(
      entityId: 'todo-t2',
      lamport: 5,
      deviceId: 'dev-b',
      createdAt: 2000,
      payload: <String, Object?>{'title': 'from peer'},
    );

    final RemoteApplyResult first = await h.engine.applyRemoteOps(
      peerId: 'dev-b',
      ops: <SyncOp>[op],
    );
    expect(first.applied, 1);
    expect(first.conflicts, 0);

    final RemoteApplyResult second = await h.engine.applyRemoteOps(
      peerId: 'dev-b',
      ops: <SyncOp>[op],
    );
    expect(second.applied, 0);
    expect(second.conflicts, 0);
    expect(second.skipped, 0);
    expect((await _allTodoRows(h.db)).length, 1);
  });

  test('T3 a newer remote write wins the field', () async {
    final _Harness h = _Harness();
    await _insertTodo(h.db, id: 'todo-t3', title: 'local', updatedAt: 1000);
    final SyncOp op = _op(
      entityId: 'todo-t3',
      lamport: 6,
      deviceId: 'dev-b',
      createdAt: 2000,
      payload: <String, Object?>{'title': 'remote'},
    );

    final RemoteApplyResult result = await h.engine.applyRemoteOps(
      peerId: 'dev-b',
      ops: <SyncOp>[op],
    );
    expect(result.applied, 1);
    expect(result.conflicts, 0);

    final Map<String, Object?> row = (await _todoRow(h.db, 'todo-t3'))!;
    expect(row['title'], 'remote');
    expect(row['updated_at'], 2000);
    expect(row['origin_device_id'], 'dev-b');
  });

  test('T6 a remote delete writes a tombstone, never a physical delete',
      () async {
    final _Harness h = _Harness();
    await _insertTodo(h.db, id: 'todo-t6', title: 'gone', updatedAt: 1000);
    final SyncOp op = _op(
      entityId: 'todo-t6',
      op: 'delete',
      lamport: 7,
      deviceId: 'dev-b',
      createdAt: 3000,
      payload: <String, Object?>{'deleted_at': 3000},
    );

    final RemoteApplyResult result = await h.engine.applyRemoteOps(
      peerId: 'dev-b',
      ops: <SyncOp>[op],
    );
    expect(result.applied, 1);

    final Map<String, Object?> row = (await _todoRow(h.db, 'todo-t6'))!;
    expect(row['deleted_at'], 3000);
    expect(row['title'], 'gone');
  });

  test('T7 a remote insert works, a payload missing a required column parks',
      () async {
    final _Harness h = _Harness();
    final SyncOp good = _op(
      entityId: 'todo-t7-ok',
      lamport: 10,
      deviceId: 'dev-b',
      createdAt: 4000,
      payload: <String, Object?>{'title': 'inserted'},
    );
    final RemoteApplyResult inserted = await h.engine.applyRemoteOps(
      peerId: 'dev-b',
      ops: <SyncOp>[good],
    );
    expect(inserted.applied, 1);
    expect(inserted.conflicts, 0);
    expect(await _todoRow(h.db, 'todo-t7-ok'), isNotNull);

    final SyncOp broken = _op(
      entityId: 'todo-t7-bad',
      lamport: 11,
      deviceId: 'dev-b',
      createdAt: 5000,
      payload: <String, Object?>{'status': 'open'},
    );
    final RemoteApplyResult parked = await h.engine.applyRemoteOps(
      peerId: 'dev-b',
      ops: <SyncOp>[broken],
    );
    expect(parked.conflicts, 1);
    expect(parked.applied, 0);
    expect(parked.skipped, 1);
    expect(await _todoRow(h.db, 'todo-t7-bad'), isNull);

    final List<SyncConflictRow> conflicts =
        await h.engine.listConflicts(peerId: 'dev-b');
    expect(conflicts.length, 1);
    expect(conflicts.single.fieldName, missingColumnsFieldName);
    expect(conflicts.single.remoteValue, 'null');
    expect(
      jsonDecode(conflicts.single.localValue!),
      <String>['title'],
    );
  });

  test('T10 a paired peer is synced through the stored row', () async {
    final List<int> keyBytes = List<int>.generate(32, (int i) => i);
    final _FakeClient client = _FakeClient(
      pairResult: PairResult.ok(
        deviceId: 'dev-b',
        machineCode: 'AAAA-BBBB-CCCC-DDDD',
        salt: base64Encode(<int>[9, 8, 7, 6]),
        sessionKey: Uint8List.fromList(keyBytes),
      ),
    );
    final _Harness h = _Harness(client: client);
    final PairingService pairing = PairingService(
      db: h.db,
      oplogWriter: h.writer,
      peerStore: h.store,
      client: client,
    );

    final PairOutcome outcome = await pairing.pairWithPeer(
      host: '127.0.0.1',
      port: 8123,
      machineCode: 'AAAA-BBBB-CCCC-DDDD',
      password: 'pw',
      displayName: 'Peer B',
    );
    expect(outcome.peer.id, 'dev-b');

    final SyncPeerRow peer = (await h.store.findById('dev-b'))!;
    final SyncRunResult result = await h.engine.syncWithPeer(peer);
    expect(result.pushed, 0);
    expect(result.pulled, 0);

    final SyncPeerRow after = (await h.store.findById(peer.id))!;
    expect(after.lastSyncAt, greaterThan(0));
    expect(after.lastHost, '127.0.0.1');
    expect(after.lastPort, 8123);
  });

  test('T11 the pull cursor becomes the newest op received', () async {
    final _FakeClient client = _FakeClient();
    final _Harness h = _Harness(client: client);
    await h.store.upsertPeer(_peer(id: 'dev-b', host: '127.0.0.1', port: 8123));
    client.syncResult = SyncResult(
      ok: true,
      cursor: const SyncCursor(lamport: 0, deviceId: ''),
      applied: 2,
      conflicts: 0,
      ops: <SyncOp>[
        _op(
          entityId: 'todo-t11a',
          lamport: 7,
          deviceId: 'dev-b',
          createdAt: 7000,
          payload: <String, Object?>{'title': 'a'},
        ),
        _op(
          entityId: 'todo-t11b',
          lamport: 9,
          deviceId: 'dev-b',
          createdAt: 9000,
          payload: <String, Object?>{'title': 'b'},
        ),
      ],
    );

    final SyncPeerRow peer = (await h.store.findById('dev-b'))!;
    final SyncRunResult result = await h.engine.syncWithPeer(peer);
    expect(result.pulled, 2);

    final SyncPeerRow after = (await h.store.findById('dev-b'))!;
    expect(after.cursorLamport, 9);
    expect(after.cursorDeviceId, 'dev-b');
  });

  test('T12 acknowledged local ops are not offered again', () async {
    final _FakeClient client = _FakeClient();
    final _Harness h = _Harness(client: client);
    await _insertOp(
      h.db,
      entityId: 'todo-t12',
      lamport: 4,
      deviceId: 'dev-a',
      createdAt: 4000,
    );
    expect((await h.engine.collectUnsentOps()).length, 1);

    await h.store.upsertPeer(_peer(id: 'dev-b', host: '127.0.0.1', port: 8123));
    client.syncResult = const SyncResult(
      ok: true,
      cursor: SyncCursor(lamport: 4, deviceId: 'dev-a'),
      applied: 1,
      conflicts: 0,
      ops: <SyncOp>[],
    );

    final SyncPeerRow peer = (await h.store.findById('dev-b'))!;
    await h.engine.syncWithPeer(peer);

    expect(await h.engine.collectUnsentOps(), isEmpty);
  });

  test('T13 two databases converge after exchanging their ops', () async {
    final _Harness a = _Harness(deviceId: 'dev-a');
    final _Harness b = _Harness(deviceId: 'dev-b');

    await _insertTodo(
      a.db,
      id: 'a-1',
      title: 'from a',
      updatedAt: 1000,
      originDeviceId: 'dev-a',
    );
    await _insertOp(
      a.db,
      entityId: 'a-1',
      lamport: 1,
      deviceId: 'dev-a',
      createdAt: 1000,
      payload: <String, Object?>{'title': 'from a'},
    );
    await _insertTodo(
      b.db,
      id: 'b-1',
      title: 'from b',
      updatedAt: 2000,
      originDeviceId: 'dev-b',
    );
    await _insertOp(
      b.db,
      entityId: 'b-1',
      lamport: 1,
      deviceId: 'dev-b',
      createdAt: 2000,
      payload: <String, Object?>{'title': 'from b'},
    );

    final List<SyncOp> fromB = await b.engine.readLocalOps(SyncCursor.empty);
    final SyncResponse reply = await a.engine.handleIncoming(
      SyncRequest(cursor: SyncCursor.empty, ops: fromB),
      callerDeviceId: 'dev-b',
    );
    await b.engine.applyRemoteOps(peerId: 'dev-a', ops: reply.ops);

    final List<Map<String, Object?>> rowsA = await _allTodoRows(a.db);
    final List<Map<String, Object?>> rowsB = await _allTodoRows(b.db);
    expect(rowsA.length, 2);
    expect(rowsB, rowsA);
  });

  test('T14 a received high lamport raises the local counter', () async {
    final _Harness h = _Harness();
    final SyncOp op = _op(
      entityId: 'todo-t14',
      lamport: 99,
      deviceId: 'dev-b',
      createdAt: 9000,
      payload: <String, Object?>{'title': 'high'},
    );

    await h.engine.applyRemoteOps(peerId: 'dev-b', ops: <SyncOp>[op]);
    expect(await h.writer.nextLamport(), greaterThan(99));
  });

  test('R1 replaying an applied batch is a silent no-op', () async {
    final _Harness h = _Harness();
    final List<SyncOp> batch = <SyncOp>[
      _op(
        entityId: 'todo-r1',
        lamport: 1,
        deviceId: 'dev-b',
        createdAt: 1000,
        payload: <String, Object?>{'title': 'v1'},
      ),
      _op(
        entityId: 'todo-r1',
        lamport: 2,
        deviceId: 'dev-b',
        createdAt: 2000,
        payload: <String, Object?>{'title': 'v2'},
      ),
    ];

    final RemoteApplyResult first = await h.engine.applyRemoteOps(
      peerId: 'dev-b',
      ops: batch,
    );
    expect(first.applied, 2);
    expect(first.conflicts, 0);
    expect(first.skipped, 0);
    final List<Map<String, Object?>> snapshot1 = await _allTodoRows(h.db);

    final RemoteApplyResult second = await h.engine.applyRemoteOps(
      peerId: 'dev-b',
      ops: batch,
    );
    expect(second.applied, 0);
    expect(second.conflicts, first.conflicts);
    expect(second.skipped, first.skipped);
    expect(await _allTodoRows(h.db), snapshot1);
    expect(await h.engine.listConflicts(peerId: 'dev-b'), isEmpty);
  });

  test('R2 a reversed batch converges to the same rows', () async {
    final List<SyncOp> batch = <SyncOp>[
      _op(
        entityId: 'todo-r2',
        lamport: 1,
        deviceId: 'dev-b',
        createdAt: 1000,
        payload: <String, Object?>{'title': 'v1'},
      ),
      _op(
        entityId: 'todo-r2',
        lamport: 2,
        deviceId: 'dev-b',
        createdAt: 2000,
        payload: <String, Object?>{'title': 'v2'},
      ),
    ];

    final _Harness forward = _Harness();
    final _Harness backward = _Harness();
    await forward.engine.applyRemoteOps(peerId: 'dev-b', ops: batch);
    await backward.engine
        .applyRemoteOps(peerId: 'dev-b', ops: batch.reversed.toList());

    final List<Map<String, Object?>> rowsForward =
        await _allTodoRows(forward.db);
    final List<Map<String, Object?>> rowsBackward =
        await _allTodoRows(backward.db);
    expect(rowsBackward, rowsForward);
    expect(rowsForward.single['title'], 'v2');
  });

  test('R3 engine-owned fields never enter the conflict box', () async {
    final _Harness h = _Harness();
    await _insertTodo(h.db, id: 'todo-r3', title: 'local', updatedAt: 5000);
    await _insertOp(
      h.db,
      entityId: 'todo-r3',
      lamport: 10,
      deviceId: 'dev-a',
      createdAt: 5000,
    );

    final RemoteApplyResult result = await h.engine.applyRemoteOps(
      peerId: 'dev-b',
      ops: <SyncOp>[
        _op(
          entityId: 'todo-r3',
          lamport: 3,
          deviceId: 'dev-b',
          createdAt: 3000,
          payload: <String, Object?>{
            'id': 'hijacked',
            'created_at': 3000,
            'updated_at': 3000,
            'origin_device_id': 'dev-b',
            'rev': 9,
            'title': 'remote',
          },
        ),
      ],
    );

    expect(result.conflicts, 1);
    final List<SyncConflictRow> rows =
        await h.engine.listConflicts(peerId: 'dev-b');
    expect(rows.length, 1);
    expect(rows.single.fieldName, 'title');
    final Map<String, Object?> row = (await _todoRow(h.db, 'todo-r3'))!;
    expect(row['title'], 'local');
    expect(row['origin_device_id'], 'dev-a');
  });
}