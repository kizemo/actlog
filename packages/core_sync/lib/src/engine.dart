import 'dart:convert';

import 'package:core_db/core_db.dart';
import 'package:drift/drift.dart';

import 'pairing.dart';
import 'peer_store.dart';
import 'protocol.dart';
import 'transport.dart';

/// SQL fragment listing the synced tables.
///
/// Built from the compiled-in [syncedTables] whitelist, never from user input,
/// so interpolating it into a statement cannot inject anything.
final String _syncedTableListSql =
    syncedTables.map((String table) => "'$table'").join(', ');

/// Payload keys the engine owns: they are derived from the op envelope
/// (`lamport`, `deviceId`, `createdAt`) or are pure bookkeeping, so a remote
/// value must never overwrite them field by field and they never take part in
/// conflict detection.
///
/// Keeping `created_at` here matters: a field level diff may repeat it, and
/// treating a repeated bookkeeping value as user data is how a replayed batch
/// fabricates conflicts that never happened.
const Set<String> _engineOwnedPayloadFields = <String>{
  'id',
  'created_at',
  'updated_at',
  'origin_device_id',
  'rev',
};

/// Prefix of the `sync_state` keys that record how far one row has been
/// consumed from the remote streams.
///
/// The watermark lives in a local table on purpose: recording a received op in
/// `oplog` would echo it back to the peer forever. It is what makes a replayed
/// batch a silent no-op instead of a wall of phantom conflicts.
const String _appliedVersionPrefix = 'sync_applied|';

/// Field name used when a remote insert lacks a required column.
///
/// The remote row cannot be inserted without inventing data, so the whole entry
/// is parked in the conflict box under this pseudo field name.
const String missingColumnsFieldName = '__missing_columns__';

/// Outcome of [SyncEngine.applyRemoteOps].
class RemoteApplyResult {
  /// Creates an apply result.
  const RemoteApplyResult({
    this.applied = 0,
    this.conflicts = 0,
    this.skipped = 0,
  });

  /// Number of writes performed: `1` per inserted row, plus one per field
  /// actually rewritten on a row that already existed.
  ///
  /// Field-level counting keeps the number honest for partial merges: a single
  /// changed field reports `1`, not a whole-row upsert.
  final int applied;

  /// Number of entries parked in the conflict box.
  final int conflicts;

  /// Number of entries ignored: unknown table, unknown op, empty entity id, or
  /// a delete for a row this device never had.
  final int skipped;

  @override
  String toString() =>
      'RemoteApplyResult(applied: $applied, conflicts: $conflicts, '
      'skipped: $skipped)';
}

/// One row of the conflict box, before it is written.
class SyncConflictEntry {
  /// Creates a conflict entry.
  const SyncConflictEntry({
    required this.peerId,
    required this.entityTable,
    required this.entityId,
    required this.fieldName,
    required this.localValue,
    required this.remoteValue,
    required this.localUpdatedAt,
    required this.remoteUpdatedAt,
    required this.localDeviceId,
    required this.remoteDeviceId,
  });

  /// Peer the losing value came from.
  final String peerId;

  /// Synced table the field belongs to.
  final String entityTable;

  /// Row identifier inside [entityTable].
  final String entityId;

  /// Column that disagreed.
  final String fieldName;

  /// Value kept locally.
  final Object? localValue;

  /// Value the peer sent.
  final Object? remoteValue;

  /// Local `updated_at` used for the comparison.
  final int localUpdatedAt;

  /// Remote `updated_at` used for the comparison.
  final int remoteUpdatedAt;

  /// Device that wrote the local value.
  final String localDeviceId;

  /// Device that wrote the remote value.
  final String remoteDeviceId;

  /// Deterministic primary key: one row per `(peer, table, row, field)`.
  String get id => '$peerId|$entityTable|$entityId|$fieldName';

  @override
  String toString() =>
      'SyncConflictEntry($entityTable/$entityId.$fieldName from "$peerId")';
}

/// One row of the conflict box, as read back by [SyncEngine.listConflicts].
///
/// [localValue] and [remoteValue] stay JSON text, exactly as stored: `'null'`
/// means "the column was null", which is different from a missing value.
class SyncConflictRow {
  /// Creates a conflict row snapshot.
  const SyncConflictRow({
    required this.id,
    required this.peerId,
    required this.entityTable,
    required this.entityId,
    required this.fieldName,
    required this.localValue,
    required this.remoteValue,
    required this.localUpdatedAt,
    required this.remoteUpdatedAt,
    required this.localDeviceId,
    required this.remoteDeviceId,
    required this.resolved,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Reads one `sync_conflict` row out of a raw query result.
  factory SyncConflictRow.fromRow(Map<String, Object?> row) {
    return SyncConflictRow(
      id: _asString(row['id']),
      peerId: _asString(row['peer_id']),
      entityTable: _asString(row['entity_table']),
      entityId: _asString(row['entity_id']),
      fieldName: _asString(row['field_name']),
      localValue: row['local_value'] as String?,
      remoteValue: row['remote_value'] as String?,
      localUpdatedAt: _asInt(row['local_updated_at']),
      remoteUpdatedAt: _asInt(row['remote_updated_at']),
      localDeviceId: _asString(row['local_device_id']),
      remoteDeviceId: _asString(row['remote_device_id']),
      resolved: _asInt(row['resolved']) != 0,
      createdAt: _asInt(row['created_at']),
      updatedAt: _asInt(row['updated_at']),
    );
  }

  /// Deterministic primary key, see [SyncConflictEntry.id].
  final String id;

  /// Peer the losing value came from.
  final String peerId;

  /// Synced table the field belongs to.
  final String entityTable;

  /// Row identifier inside [entityTable].
  final String entityId;

  /// Column that disagreed.
  final String fieldName;

  /// Local value, JSON encoded.
  final String? localValue;

  /// Remote value, JSON encoded.
  final String? remoteValue;

  /// Local `updated_at` used for the comparison.
  final int localUpdatedAt;

  /// Remote `updated_at` used for the comparison.
  final int remoteUpdatedAt;

  /// Device that wrote the local value.
  final String localDeviceId;

  /// Device that wrote the remote value.
  final String remoteDeviceId;

  /// Whether the user already resolved this disagreement.
  final bool resolved;

  /// Unix milliseconds the row was created.
  final int createdAt;

  /// Unix milliseconds the row was last written.
  final int updatedAt;

  @override
  String toString() => 'SyncConflictRow($entityTable/$entityId.$fieldName '
      'from "$peerId")';
}

/// Outcome of a full [SyncEngine.syncWithPeer] round trip.
class SyncRunResult {
  /// Creates a run result.
  const SyncRunResult({
    required this.applied,
    required this.conflicts,
    required this.skipped,
    required this.pulled,
    required this.pushed,
    required this.cursor,
  });

  /// Field writes applied from the peer, see [RemoteApplyResult.applied].
  final int applied;

  /// Conflicts recorded while applying the peer's ops.
  final int conflicts;

  /// Entries ignored while applying the peer's ops.
  final int skipped;

  /// Number of ops received from the peer.
  final int pulled;

  /// Number of ops this device pushed.
  final int pushed;

  /// Cursor the peer reported it had consumed from this device.
  final SyncCursor cursor;

  @override
  String toString() =>
      'SyncRunResult(applied: $applied, conflicts: $conflicts, '
      'skipped: $skipped, pulled: $pulled, pushed: $pushed, cursor: $cursor)';
}

/// Raised when a sync round trip cannot run or the peer rejects the batch.
class SyncRunException implements Exception {
  /// Creates a sync run exception.
  SyncRunException(this.code, this.message);

  /// Machine readable reason, from [SyncErrorCodes] or [SyncErrorCodes.internalError].
  final String code;

  /// Human readable explanation. Never contains a key or a password.
  final String message;

  @override
  String toString() => 'SyncRunException($code): $message';
}

/// Field level, last-write-wins sync engine over `oplog` and the v10 tables.
///
/// The engine owns two directions:
///
/// * **pull** — [handleIncoming] applies the ops a peer pushed, advances the
///   `sync_peer` cursor for that peer, and returns this device's own backlog.
/// * **push** — [syncWithPeer] sends unsent `oplog` rows, applies the reply,
///   then marks the acknowledged rows as synced.
///
/// Remote ops are merged field by field (ruling C): a newer remote field wins
/// and is written; a newer local field is kept and the disagreement is parked in
/// `sync_conflict`. Nothing is ever physically deleted — deletes are tombstones
/// carried in the `deleted_at` column.
class SyncEngine {
  /// Creates an engine over [db].
  SyncEngine({
    required this.db,
    required this.oplogWriter,
    required this.peerStore,
    SyncClient? client,
  }) : _client = client ?? SyncClient();

  /// Database holding `oplog`, the synced tables and the v10 tables.
  final FluxLogDatabase db;

  /// Writer used for local-only writes (no oplog entry is produced).
  final OplogWriter oplogWriter;

  /// Store used for the `sync_peer` rows.
  final PeerStore peerStore;

  final SyncClient _client;
  final Map<String, _TableShape> _shapes = <String, _TableShape>{};

  /// This device's identifier, generated on first use.
  Future<String> localDeviceId() => oplogWriter.resolveDeviceId();

  /// Reads local ops strictly after [from], oldest first.
  ///
  /// The cursor comparison is `(lamport, device_id)`: lamport orders causally,
  /// and the device id breaks ties so two devices never skip each other's ops.
  /// Rows for local-only tables never reach this query — the whitelist is part
  /// of the SQL, not a post-filter.
  Future<List<SyncOp>> readLocalOps(
    SyncCursor from, {
    int limit = 500,
  }) async {
    final List<QueryRow> rows = await db
        .customSelect(
          'SELECT entity_table, entity_id, op, payload, lamport, device_id, '
          'created_at FROM oplog '
          "WHERE entity_table IN ($_syncedTableListSql) "
          'AND (lamport > ?1 OR (lamport = ?1 AND device_id > ?2)) '
          'ORDER BY lamport ASC, device_id ASC, id ASC LIMIT ?3',
          variables: <Variable<Object>>[
            Variable<int>(from.lamport),
            Variable<String>(from.deviceId),
            Variable<int>(limit),
          ],
          readsFrom: <ResultSetImplementation>{db.oplog},
        )
        .get();
    return rows.map(_opFromRow).toList(growable: false);
  }

  /// Collects local ops that no peer has acknowledged yet.
  ///
  /// `oplog.synced` is a single flag, not a per-peer bitmap: with several peers
  /// it means "at least one peer has this op", so a peer that was offline during
  /// a round trip catches up from its own `sync_peer` cursor instead. That
  /// boundary is documented in `reports/task69-a1-report.md`.
  Future<List<SyncOp>> collectUnsentOps({int limit = 500}) async {
    final List<QueryRow> rows = await db
        .customSelect(
          'SELECT entity_table, entity_id, op, payload, lamport, device_id, '
          'created_at FROM oplog '
          "WHERE synced = 0 AND entity_table IN ($_syncedTableListSql) "
          'ORDER BY lamport ASC, device_id ASC, id ASC LIMIT ?1',
          variables: <Variable<Object>>[Variable<int>(limit)],
          readsFrom: <ResultSetImplementation>{db.oplog},
        )
        .get();
    return rows.map(_opFromRow).toList(growable: false);
  }

  /// Applies [ops] received from [peerId], merging field by field.
  ///
  /// Two invariants make the result a function of the batch content only:
  ///
  /// * **Arrival order is irrelevant.** Ops are sorted by `(lamport,
  ///   device_id)` before they are applied, so a reversed or shuffled batch
  ///   converges to exactly the same rows. Without this, a field level diff
  ///   delivered before the create it belongs to finds no row, and the row is
  ///   only built later from the older payload.
  /// * **A replayed op is a silent no-op.** Each row remembers the highest
  ///   `(lamport, device_id)` already consumed in `sync_state`
  ///   ([_appliedVersionPrefix]); anything at or below that watermark has
  ///   already been folded in, is skipped, and — critically — never counts as
  ///   a conflict.
  ///
  /// The whole batch runs in one transaction: a failure leaves the database
  /// exactly as it was, so the cursor is never advanced past unapplied ops.
  /// Remote ops are written with [OplogWriter.writeLocal] on purpose — a
  /// received op must not be re-logged, otherwise two paired devices would
  /// echo the same change forever.
  Future<RemoteApplyResult> applyRemoteOps({
    required String peerId,
    required List<SyncOp> ops,
  }) {
    if (ops.isEmpty) {
      return Future<RemoteApplyResult>.value(const RemoteApplyResult());
    }
    final List<SyncOp> ordered = ops.toList(growable: false)
      ..sort(_compareOpOrder);
    return oplogWriter.writeLocal<RemoteApplyResult>(write: () async {
      int applied = 0;
      int conflicts = 0;
      int skipped = 0;
      int maxLamport = 0;

      for (final SyncOp op in ordered) {
        if (op.lamport > maxLamport) {
          maxLamport = op.lamport;
        }
        if (!isSyncedTable(op.entityTable) ||
            op.entityId.isEmpty ||
            (op.op != 'upsert' && op.op != 'delete')) {
          skipped++;
          continue;
        }

        final _Version remote = _Version(op.lamport, op.deviceId);
        final _Version? consumed = await _readAppliedVersion(
          op.entityTable,
          op.entityId,
        );
        if (consumed != null && remote.compareTo(consumed) <= 0) {
          // Already folded in by an earlier (or this same) batch: replaying it
          // must not touch the row and must not invent a conflict.
          continue;
        }

        final _TableShape shape = await _tableShape(op.entityTable);
        final Map<String, Object?>? local = await _selectRow(
          op.entityTable,
          op.entityId,
        );

        final _WriteOutcome outcome;
        if (local == null) {
          outcome = await _insertRemoteRow(
            shape: shape,
            op: op,
            peerId: peerId,
          );
        } else {
          final _Version localVersion = await _localVersion(
            op.entityTable,
            op.entityId,
          );
          final int order = remote.compareTo(localVersion);
          if (op.op == 'delete') {
            outcome = await _applyDelete(
              shape: shape,
              op: op,
              peerId: peerId,
              local: local,
              order: order,
            );
          } else {
            outcome = await _mergeUpsert(
              shape: shape,
              op: op,
              peerId: peerId,
              local: local,
              order: order,
            );
          }
        }

        applied += outcome.applied;
        conflicts += outcome.conflicts;
        skipped += outcome.skipped;

        // A skipped op changed nothing, so the watermark must stay where it
        // was: a later batch may still carry the create that makes it usable.
        if (outcome.skipped == 0) {
          await _writeAppliedVersion(op.entityTable, op.entityId, remote);
        }
      }

      if (maxLamport > 0) {
        await _raiseLamport(maxLamport);
      }
      return RemoteApplyResult(
        applied: applied,
        conflicts: conflicts,
        skipped: skipped,
      );
    });
  }

  /// Runs one full round trip with [peer]: push, apply, advance cursor, ack.
  ///
  /// The stored cursor and the `synced` flags move only after the peer accepted
  /// the batch; a transport failure throws [SyncRunException] and leaves the
  /// database untouched, so the next attempt retries the same window.
  Future<SyncRunResult> syncWithPeer(
    SyncPeerRow peer, {
    int limit = 500,
  }) async {
    final String host = peer.lastHost;
    final int port = peer.lastPort;
    if (host.isEmpty || port <= 0) {
      throw SyncRunException(
        SyncErrorCodes.badRequest,
        'peer "${peer.id}" has no known address; pair or rediscover first',
      );
    }
    final Uint8List sessionKey = await sessionKeyFromPeer(peer);
    final String deviceId = await localDeviceId();
    final List<SyncOp> outgoing = await collectUnsentOps(limit: limit);
    final SyncResult result;
    try {
      result = await _client.sync(
        host: host,
        port: port,
        sessionKey: sessionKey,
        cursor: peer.pullCursor,
        ops: outgoing,
        deviceId: deviceId,
      );
    } on SyncTransportException catch (error) {
      throw SyncRunException(
        SyncErrorCodes.internalError,
        'sync with peer "${peer.id}" failed: ${error.message}',
      );
    }
    if (!result.ok) {
      throw SyncRunException(
        result.error ?? SyncErrorCodes.internalError,
        'peer "${peer.id}" rejected the batch',
      );
    }

    final RemoteApplyResult applied = await applyRemoteOps(
      peerId: peer.id,
      ops: result.ops,
    );
    final SyncCursor pulled = _newestCursor(peer.pullCursor, result.ops);
    if (pulled.lamport != peer.pullCursor.lamport ||
        pulled.deviceId != peer.pullCursor.deviceId) {
      await peerStore.savePullCursor(peer.id, pulled);
    }
    await markSyncedUpTo(result.cursor);
    await peerStore.markSynced(
      peer.id,
      host: host,
      port: port,
      at: nowMillis(),
    );

    return SyncRunResult(
      applied: applied.applied,
      conflicts: applied.conflicts,
      skipped: applied.skipped,
      pulled: result.ops.length,
      pushed: outgoing.length,
      cursor: result.cursor,
    );
  }

  /// Serves one incoming sync request from [callerDeviceId].
  ///
  /// Pull side of the protocol: apply what the caller pushed, remember how far
  /// this device has consumed from it, and answer with our own backlog from
  /// `request.cursor` onwards.
  Future<SyncResponse> handleIncoming(
    SyncRequest request, {
    required String callerDeviceId,
    int limit = 500,
  }) async {
    final RemoteApplyResult applied = await applyRemoteOps(
      peerId: callerDeviceId,
      ops: request.ops,
    );

    SyncCursor consumed = _newestCursor(SyncCursor.empty, request.ops);
    if (callerDeviceId.isNotEmpty) {
      final SyncPeerRow? peer = await peerStore.findById(callerDeviceId);
      if (peer != null) {
        consumed = _newestCursor(peer.pullCursor, request.ops);
        if (consumed.lamport != peer.pullCursor.lamport ||
            consumed.deviceId != peer.pullCursor.deviceId) {
          await peerStore.savePullCursor(callerDeviceId, consumed);
        }
      }
    }

    final List<SyncOp> outgoing = await readLocalOps(
      request.cursor,
      limit: limit,
    );
    return SyncResponse(
      cursor: consumed,
      applied: applied.applied,
      conflicts: applied.conflicts,
      ops: outgoing,
    );
  }

  /// Adapts [handleIncoming] to the transport's [SyncHandler] signature.
  ///
  /// Handlers registered on [SyncServer] receive a [SyncRequestWithCaller], so
  /// the caller identity is read from the request itself.
  SyncHandler handlerForTransport() {
    return (SyncRequest request) => handleIncoming(
          request,
          callerDeviceId: callerDeviceIdOf(request),
        );
  }

  /// Marks local ops up to [cursor] as acknowledged by a peer.
  ///
  /// Only rows still flagged `synced = 0` are touched, and the comparison uses
  /// the same `(lamport, device_id)` order as [readLocalOps].
  Future<void> markSyncedUpTo(SyncCursor cursor) {
    if (cursor.lamport <= 0) {
      return Future<void>.value();
    }
    return oplogWriter.writeLocal<void>(write: () async {
      await db.customUpdate(
        'UPDATE oplog SET synced = 1 WHERE synced = 0 '
        'AND (lamport < ?1 OR (lamport = ?1 AND device_id <= ?2))',
        variables: <Variable<Object>>[
          Variable<int>(cursor.lamport),
          Variable<String>(cursor.deviceId),
        ],
        updates: <ResultSetImplementation>{db.oplog},
      );
    });
  }

  /// Records one field level disagreement in the conflict box.
  ///
  /// The whole write runs inside [OplogWriter.writeLocal]: `sync_conflict` is a
  /// local table, so parking a conflict never produces an oplog entry. Repeating
  /// the same `(peer, table, row, field)` updates that one row instead of
  /// inserting a duplicate.
  Future<void> recordConflict({
    required String peerId,
    required String entityTable,
    required String entityId,
    required String fieldName,
    required Object? localValue,
    required Object? remoteValue,
    required int localUpdatedAt,
    required int remoteUpdatedAt,
    required String localDeviceId,
    required String remoteDeviceId,
  }) {
    final SyncConflictEntry entry = SyncConflictEntry(
      peerId: peerId,
      entityTable: entityTable,
      entityId: entityId,
      fieldName: fieldName,
      localValue: localValue,
      remoteValue: remoteValue,
      localUpdatedAt: localUpdatedAt,
      remoteUpdatedAt: remoteUpdatedAt,
      localDeviceId: localDeviceId,
      remoteDeviceId: remoteDeviceId,
    );
    return oplogWriter.writeLocal<void>(
      write: () => _writeConflict(entry),
    );
  }

  /// Lists conflict box rows, newest last.
  ///
  /// [onlyUnresolved] defaults to `true` because a user normally only wants the
  /// disagreements still waiting for a decision.
  Future<List<SyncConflictRow>> listConflicts({
    String? peerId,
    bool onlyUnresolved = true,
  }) async {
    final List<String> clauses = <String>[];
    final List<Variable<Object>> variables = <Variable<Object>>[];
    if (peerId != null && peerId.isNotEmpty) {
      clauses.add('peer_id = ?${variables.length + 1}');
      variables.add(Variable<String>(peerId));
    }
    if (onlyUnresolved) {
      clauses.add('resolved = 0');
    }
    final String where =
        clauses.isEmpty ? '' : 'WHERE ${clauses.join(' AND ')} ';
    final List<QueryRow> rows = await db.customSelect(
      'SELECT id, peer_id, entity_table, entity_id, field_name, local_value, '
      'remote_value, local_updated_at, remote_updated_at, local_device_id, '
      'remote_device_id, resolved, created_at, updated_at, deleted_at, '
      'origin_device_id, rev FROM sync_conflict $where'
      'ORDER BY created_at ASC, id ASC',
      variables: variables,
      readsFrom: <ResultSetImplementation>{db.syncConflict},
    ).get();
    return rows
        .map((QueryRow row) => SyncConflictRow.fromRow(row.data))
        .toList(growable: false);
  }

  Future<void> _writeConflict(SyncConflictEntry entry) async {
    final SyncConflictData? existing = await (db.select(db.syncConflict)
          ..where((SyncConflict t) => t.id.equals(entry.id)))
        .getSingleOrNull();
    final int now = nowMillis();
    final String deviceId = await localDeviceId();
    await db.into(db.syncConflict).insertOnConflictUpdate(
          SyncConflictCompanion(
            id: Value<String>(entry.id),
            peerId: Value<String>(entry.peerId),
            entityTable: Value<String>(entry.entityTable),
            entityId: Value<String>(entry.entityId),
            fieldName: Value<String>(entry.fieldName),
            localValue: Value<String?>(_encodeValue(entry.localValue)),
            remoteValue: Value<String?>(_encodeValue(entry.remoteValue)),
            localUpdatedAt: Value<int>(entry.localUpdatedAt),
            remoteUpdatedAt: Value<int>(entry.remoteUpdatedAt),
            localDeviceId: Value<String>(entry.localDeviceId),
            remoteDeviceId: Value<String>(entry.remoteDeviceId),
            resolved: const Value<int>(0),
            createdAt: Value<int>(existing?.createdAt ?? now),
            updatedAt: Value<int>(now),
            deletedAt: const Value<int?>(null),
            originDeviceId: Value<String>(deviceId),
            rev: Value<int>((existing?.rev ?? 0) + 1),
          ),
        );
  }

  Future<_WriteOutcome> _mergeUpsert({
    required _TableShape shape,
    required SyncOp op,
    required String peerId,
    required Map<String, Object?> local,
    required int order,
  }) async {
    final int localUpdatedAt = _asInt(local['updated_at']);
    final String localDeviceId = _asString(local['origin_device_id']);
    final int remoteUpdatedAt = op.createdAt;

    final Map<String, Object?> changed = <String, Object?>{};
    int conflicts = 0;

    for (final MapEntry<String, Object?> field in op.payload.entries) {
      final String column = field.key;
      if (_engineOwnedPayloadFields.contains(column) ||
          !shape.hasColumn(column)) {
        continue;
      }
      final Object? remoteValue = field.value;
      final Object? localValue = local[column];
      if (_sameValue(localValue, remoteValue)) {
        continue;
      }
      if (order > 0) {
        changed[column] = remoteValue;
        continue;
      }
      if (order < 0) {
        await _writeConflict(
          SyncConflictEntry(
            peerId: peerId,
            entityTable: op.entityTable,
            entityId: op.entityId,
            fieldName: column,
            localValue: localValue,
            remoteValue: remoteValue,
            localUpdatedAt: localUpdatedAt,
            remoteUpdatedAt: remoteUpdatedAt,
            localDeviceId: localDeviceId,
            remoteDeviceId: op.deviceId,
          ),
        );
        conflicts++;
      }
    }

    if (changed.isEmpty) {
      return _WriteOutcome(conflicts: conflicts);
    }

    // The row's own clock only moves forward, and it always records who wrote
    // last, so a later tie-break compares a real device id.
    final int mergedUpdatedAt =
        remoteUpdatedAt > localUpdatedAt ? remoteUpdatedAt : localUpdatedAt;
    changed['updated_at'] = mergedUpdatedAt;
    changed['origin_device_id'] = op.deviceId;
    await _updateRow(shape, op.entityId, changed, bumpRevision: true);
    return _WriteOutcome(applied: changed.length - 2, conflicts: conflicts);
  }

  Future<_WriteOutcome> _applyDelete({
    required _TableShape shape,
    required SyncOp op,
    required String peerId,
    required Map<String, Object?> local,
    required int order,
  }) async {
    if (!shape.hasColumn('deleted_at')) {
      return const _WriteOutcome(skipped: 1);
    }
    final int remoteDeletedAt = _deletedAt(op);
    final Object? localDeletedAt = local['deleted_at'];
    if (localDeletedAt is int && localDeletedAt == remoteDeletedAt) {
      return const _WriteOutcome();
    }

    final int localUpdatedAt = _asInt(local['updated_at']);
    final String localDeviceId = _asString(local['origin_device_id']);
    if (order < 0) {
      await _writeConflict(
        SyncConflictEntry(
          peerId: peerId,
          entityTable: op.entityTable,
          entityId: op.entityId,
          fieldName: 'deleted_at',
          localValue: localDeletedAt,
          remoteValue: remoteDeletedAt,
          localUpdatedAt: localUpdatedAt,
          remoteUpdatedAt: remoteDeletedAt,
          localDeviceId: localDeviceId,
          remoteDeviceId: op.deviceId,
        ),
      );
      return const _WriteOutcome(conflicts: 1);
    }
    if (order == 0) {
      return const _WriteOutcome();
    }

    await _updateRow(
      shape,
      op.entityId,
      <String, Object?>{
        'deleted_at': remoteDeletedAt,
        'updated_at': remoteDeletedAt > localUpdatedAt
            ? remoteDeletedAt
            : localUpdatedAt,
        'origin_device_id': op.deviceId,
      },
      bumpRevision: true,
    );
    return const _WriteOutcome(applied: 1);
  }

  Future<_WriteOutcome> _insertRemoteRow({
    required _TableShape shape,
    required SyncOp op,
    required String peerId,
  }) async {
    final Map<String, Object?> values = <String, Object?>{};
    if (shape.hasColumn('id')) {
      values['id'] = op.entityId;
    }
    if (shape.hasColumn('created_at')) {
      values['created_at'] = op.createdAt;
    }
    if (shape.hasColumn('updated_at')) {
      values['updated_at'] = op.createdAt;
    }
    if (shape.hasColumn('origin_device_id')) {
      values['origin_device_id'] = op.deviceId;
    }
    if (shape.hasColumn('rev')) {
      values['rev'] = 1;
    }
    if (op.op == 'delete' && shape.hasColumn('deleted_at')) {
      values['deleted_at'] = _deletedAt(op);
    }
    for (final MapEntry<String, Object?> field in op.payload.entries) {
      if (_engineOwnedPayloadFields.contains(field.key) ||
          !shape.hasColumn(field.key)) {
        continue;
      }
      values[field.key] = field.value;
    }

    final List<String> missing = <String>[];
    for (final _TableColumn column in shape.columns) {
      if (values.containsKey(column.name)) {
        continue;
      }
      if (column.notNull && column.defaultValue == null) {
        missing.add(column.name);
      }
    }
    if (missing.isNotEmpty) {
      await _writeConflict(
        SyncConflictEntry(
          peerId: peerId,
          entityTable: op.entityTable,
          entityId: op.entityId,
          fieldName: missingColumnsFieldName,
          localValue: missing,
          remoteValue: null,
          localUpdatedAt: 0,
          remoteUpdatedAt: op.createdAt,
          localDeviceId: '',
          remoteDeviceId: op.deviceId,
        ),
      );
      return const _WriteOutcome(conflicts: 1, skipped: 1);
    }

    final List<String> columns = values.keys.toList(growable: false);
    final String placeholders = List<String>.generate(
      columns.length,
      (int index) => '?${index + 1}',
    ).join(', ');
    final String columnList = columns
        .map((String column) => '"$column"')
        .join(', ');
    final List<Variable<Object>> variables = columns
        .map((String column) => Variable<Object>(_bindValue(values[column])))
        .toList(growable: false);

    final int inserted = await db.customInsert(
      'INSERT INTO "${op.entityTable}" ($columnList) VALUES ($placeholders) '
      'ON CONFLICT(id) DO NOTHING',
      variables: variables,
      updates: <ResultSetImplementation>{_tableFor(op.entityTable)},
    );
    return inserted > 0
        ? const _WriteOutcome(applied: 1)
        : const _WriteOutcome(skipped: 1);
  }

  Future<void> _updateRow(
    _TableShape shape,
    String entityId,
    Map<String, Object?> values, {
    required bool bumpRevision,
  }) async {
    final List<String> columns = values.keys.toList(growable: false);
    final List<String> assignments = <String>[];
    final List<Variable<Object>> variables = <Variable<Object>>[];
    for (int index = 0; index < columns.length; index++) {
      assignments.add('"${columns[index]}" = ?${index + 1}');
      variables.add(Variable<Object>(_bindValue(values[columns[index]])));
    }
    if (bumpRevision && shape.hasColumn('rev')) {
      assignments.add('"rev" = "rev" + 1');
    }
    variables.add(Variable<String>(entityId));
    await db.customUpdate(
      'UPDATE "${shape.name}" SET ${assignments.join(', ')} '
      'WHERE "id" = ?${variables.length}',
      variables: variables,
      updates: <ResultSetImplementation>{_tableFor(shape.name)},
    );
  }

  /// Reads the newest remote version already folded into `table`/`id`.
  Future<_Version?> _readAppliedVersion(String table, String id) async {
    final String key = '$_appliedVersionPrefix$table|$id';
    final SyncStateData? row = await (db.select(db.syncState)
          ..where((SyncState t) => t.key.equals(key)))
        .getSingleOrNull();
    if (row == null || row.deletedAt != null) {
      return null;
    }
    return _Version.parse(row.value);
  }

  /// Records [version] as folded in, so a replayed op becomes a silent no-op.
  ///
  /// The watermark lives in the local-only `sync_state` table on purpose:
  /// writing it into `oplog` would push it straight back to the peer.
  Future<void> _writeAppliedVersion(
    String table,
    String id,
    _Version version,
  ) async {
    final String key = '$_appliedVersionPrefix$table|$id';
    final int now = nowMillis();
    final String deviceId = await localDeviceId();
    await db.into(db.syncState).insertOnConflictUpdate(
          SyncStateCompanion.insert(
            id: key,
            key: key,
            value: Value<String>(version.encode()),
            createdAt: now,
            updatedAt: now,
            originDeviceId: deviceId,
          ),
        );
  }

  /// Highest version the target row currently reflects.
  ///
  /// Remote ops never enter `oplog`, so the watermark alone cannot order two
  /// remote writes of the same row; the newest local `oplog` entry fills that
  /// gap for rows this device wrote itself.
  Future<_Version> _localVersion(String table, String id) async {
    _Version best = const _Version(0, '');
    final _Version? applied = await _readAppliedVersion(table, id);
    if (applied != null) {
      best = applied;
    }
    final List<QueryRow> rows = await db.customSelect(
      'SELECT "lamport", "device_id" FROM "oplog" '
      'WHERE "entity_table" = ?1 AND "entity_id" = ?2 '
      'ORDER BY "lamport" DESC, "device_id" DESC LIMIT 1',
      variables: <Variable<Object>>[
        Variable<String>(table),
        Variable<String>(id),
      ],
      readsFrom: <ResultSetImplementation>{db.oplog},
    ).get();
    if (rows.isNotEmpty) {
      final _Version latest = _Version(
        _asInt(rows.first.data['lamport']),
        _asString(rows.first.data['device_id']),
      );
      if (latest.compareTo(best) > 0) {
        best = latest;
      }
    }
    return best;
  }

  Future<void> _raiseLamport(int candidate) async {
    final SyncStateData? row = await (db.select(db.syncState)
          ..where((SyncState t) => t.key.equals(lamportStateKey)))
        .getSingleOrNull();
    final int current = int.tryParse(row?.value ?? '') ?? 0;
    if (candidate <= current) {
      return;
    }
    final int now = nowMillis();
    if (row == null) {
      final String deviceId = await localDeviceId();
      await db.into(db.syncState).insert(
            SyncStateCompanion.insert(
              id: lamportStateKey,
              key: lamportStateKey,
              value: Value<String>('$candidate'),
              createdAt: now,
              updatedAt: now,
              originDeviceId: deviceId,
            ),
          );
      return;
    }
    await (db.update(db.syncState)..where((SyncState t) => t.id.equals(row.id)))
        .write(
      SyncStateCompanion(
        value: Value<String>('$candidate'),
        updatedAt: Value<int>(now),
        rev: Value<int>(row.rev + 1),
      ),
    );
  }

  Future<Map<String, Object?>?> _selectRow(String table, String id) async {
    final List<QueryRow> rows = await db.customSelect(
      'SELECT * FROM "$table" WHERE "id" = ?1',
      variables: <Variable<Object>>[Variable<String>(id)],
      readsFrom: <ResultSetImplementation>{_tableFor(table)},
    ).get();
    return rows.isEmpty ? null : rows.first.data;
  }

  Future<_TableShape> _tableShape(String table) async {
    final _TableShape? cached = _shapes[table];
    if (cached != null) {
      return cached;
    }
    final List<QueryRow> rows =
        await db.customSelect('PRAGMA table_info("$table")').get();
    final List<_TableColumn> columns = <_TableColumn>[];
    for (final QueryRow row in rows) {
      final String name = _asString(row.data['name']);
      if (name.isEmpty) {
        continue;
      }
      columns.add(
        _TableColumn(
          name: name,
          type: _asString(row.data['type']).toUpperCase(),
          notNull: _asInt(row.data['notnull']) != 0,
          defaultValue: row.data['dflt_value'] as String?,
        ),
      );
    }
    final _TableShape shape = _TableShape(table, columns);
    _shapes[table] = shape;
    return shape;
  }

  TableInfo<Table, dynamic> _tableFor(String name) {
    for (final TableInfo<Table, dynamic> table in db.allTables) {
      if (table.actualTableName == name) {
        return table;
      }
    }
    return db.oplog;
  }
}

/// Sync cursor that is further along, comparing `(lamport, device_id)`.
SyncCursor _newestCursor(SyncCursor base, List<SyncOp> ops) {
  SyncCursor newest = base;
  for (final SyncOp op in ops) {
    if (op.lamport > newest.lamport ||
        (op.lamport == newest.lamport &&
            op.deviceId.compareTo(newest.deviceId) > 0)) {
      newest = SyncCursor(lamport: op.lamport, deviceId: op.deviceId);
    }
  }
  return newest;
}

/// A totally ordered version: the oplog `(lamport, deviceId)` pair.
///
/// Wall-clock timestamps are only per-device monotonic, so they cannot order
/// two devices' concurrent writes. The Lamport counter gives the causal order
/// and the device id breaks ties deterministically, which makes every peer
/// converge on the same winner regardless of the order ops arrive in.
class _Version implements Comparable<_Version> {
  const _Version(this.lamport, this.deviceId);

  /// Parses the `"<lamport>|<deviceId>"` form persisted in `sync_state`.
  static _Version? parse(Object? raw) {
    if (raw is! String) {
      return null;
    }
    final int separator = raw.indexOf('|');
    if (separator <= 0) {
      return null;
    }
    final int? lamport = int.tryParse(raw.substring(0, separator));
    if (lamport == null) {
      return null;
    }
    return _Version(lamport, raw.substring(separator + 1));
  }

  /// Lamport counter of the write that produced this version.
  final int lamport;

  /// Device that produced the write; the deterministic tie breaker.
  final String deviceId;

  /// The exact string written into `sync_state`.
  String encode() => '$lamport|$deviceId';

  @override
  int compareTo(_Version other) {
    if (lamport != other.lamport) {
      return lamport > other.lamport ? 1 : -1;
    }
    return deviceId.compareTo(other.deviceId);
  }

  @override
  String toString() => 'Version($lamport, $deviceId)';
}

/// Sorts a batch so an op is always visited after every op it supersedes.
int _compareOpOrder(SyncOp a, SyncOp b) {
  final int byLamport = a.lamport.compareTo(b.lamport);
  if (byLamport != 0) {
    return byLamport;
  }
  final int byDevice = a.deviceId.compareTo(b.deviceId);
  if (byDevice != 0) {
    return byDevice;
  }
  return a.createdAt.compareTo(b.createdAt);
}

/// Whether two column values are the same once written to SQLite.
bool _sameValue(Object? left, Object? right) {
  if (left == null || right == null) {
    return left == right;
  }
  if (left is num && right is num) {
    return left == right;
  }
  if (left is bool && right is num) {
    return (left ? 1 : 0) == right;
  }
  if (left is num && right is bool) {
    return left == (right ? 1 : 0);
  }
  return left == right;
}

/// Deletion timestamp carried by a delete op.
int _deletedAt(SyncOp op) {
  final Object? value = op.payload['deleted_at'];
  if (value is int) {
    return value;
  }
  if (value is String) {
    return int.tryParse(value) ?? op.createdAt;
  }
  return op.createdAt;
}

/// Converts a value into something SQLite can bind.
Object? _bindValue(Object? value) {
  if (value == null) {
    return null;
  }
  if (value is bool) {
    return value ? 1 : 0;
  }
  if (value is Map || value is List) {
    return jsonEncode(value);
  }
  return value;
}

/// Serializes a conflict value for the `local_value` / `remote_value` columns.
String _encodeValue(Object? value) {
  if (value == null) {
    return 'null';
  }
  if (value is num || value is String || value is bool) {
    return jsonEncode(value);
  }
  if (value is List || value is Map) {
    try {
      return jsonEncode(value);
    } on JsonUnsupportedObjectError {
      return value.toString();
    }
  }
  if (value is Uint8List) {
    return base64Encode(value);
  }
  return value.toString();
}

int _asInt(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value) ?? 0;
  }
  return 0;
}

String _asString(Object? value) => value is String ? value : '';

SyncOp _opFromRow(QueryRow row) {
  final Object? rawPayload = row.data['payload'];
  Map<String, Object?> payload = const <String, Object?>{};
  if (rawPayload is String && rawPayload.isNotEmpty) {
    try {
      final Object? decoded = jsonDecode(rawPayload);
      if (decoded is Map) {
        payload = decoded.map(
          (Object? key, Object? value) =>
              MapEntry<String, Object?>(key.toString(), value),
        );
      }
    } on FormatException {
      payload = const <String, Object?>{};
    }
  }
  return SyncOp(
    entityTable: _asString(row.data['entity_table']),
    entityId: _asString(row.data['entity_id']),
    op: _asString(row.data['op']),
    payload: payload,
    lamport: _asInt(row.data['lamport']),
    deviceId: _asString(row.data['device_id']),
    createdAt: _asInt(row.data['created_at']),
  );
}

class _TableColumn {
  const _TableColumn({
    required this.name,
    required this.type,
    required this.notNull,
    required this.defaultValue,
  });

  final String name;
  final String type;
  final bool notNull;
  final String? defaultValue;
}

class _TableShape {
  _TableShape(this.name, this.columns);

  final String name;
  final List<_TableColumn> columns;

  bool hasColumn(String column) {
    for (final _TableColumn candidate in columns) {
      if (candidate.name == column) {
        return true;
      }
    }
    return false;
  }
}

class _WriteOutcome {
  const _WriteOutcome({
    this.applied = 0,
    this.conflicts = 0,
    this.skipped = 0,
  });

  final int applied;
  final int conflicts;
  final int skipped;
}