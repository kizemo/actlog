import 'package:core_db/core_db.dart';
import 'package:drift/drift.dart';

import 'protocol.dart';

/// Plain Dart snapshot of one `sync_peer` row.
///
/// The sync engine and the UI work with this value type instead of drift's
/// generated row class, so storage details never leak into their APIs.
class SyncPeerRow {
  /// Creates a peer snapshot.
  const SyncPeerRow({
    required this.id,
    required this.displayName,
    required this.machineCode,
    required this.secretHash,
    required this.secretSalt,
    required this.transport,
    required this.lastHost,
    required this.lastPort,
    required this.cursorLamport,
    required this.cursorDeviceId,
    required this.lastSyncAt,
    required this.createdAt,
    required this.updatedAt,
    required this.deletedAt,
    required this.originDeviceId,
    required this.rev,
  });

  /// Peer device identifier (the primary key, and the peer's own `device_id`).
  final String id;

  /// Human readable peer name; empty when the user never named it.
  final String displayName;

  /// Peer machine code, checked again on every pairing attempt.
  final String machineCode;

  /// Base64 of the derived session key — never a clear-text password.
  final String secretHash;

  /// Base64 of the salt the session key was derived from.
  final String secretSalt;

  /// Transport discriminator; always `'lan'` for this wave.
  final String transport;

  /// Host of the last successful connection; empty when never connected.
  final String lastHost;

  /// Port of the last successful connection; `0` when never connected.
  final int lastPort;

  /// Pull cursor: how far this device consumed the peer's oplog.
  final int cursorLamport;

  /// Device identifier owning [cursorLamport]; empty before the first sync.
  final String cursorDeviceId;

  /// Unix milliseconds of the last successful sync; `0` when never synced.
  final int lastSyncAt;

  /// Unix milliseconds the row was created.
  final int createdAt;

  /// Unix milliseconds the row was last written.
  final int updatedAt;

  /// Unix milliseconds of the tombstone, or `null` for a live row.
  final int? deletedAt;

  /// Device that wrote this row.
  final String originDeviceId;

  /// Local revision counter.
  final int rev;

  /// Cursor pair as the wire type expects it.
  SyncCursor get pullCursor =>
      SyncCursor(lamport: cursorLamport, deviceId: cursorDeviceId);

  /// Whether the row is a tombstone and should stay hidden from callers.
  bool get isDeleted => deletedAt != null;

  /// Returns a copy with the given fields replaced.
  SyncPeerRow copyWith({
    String? id,
    String? displayName,
    String? machineCode,
    String? secretHash,
    String? secretSalt,
    String? transport,
    String? lastHost,
    int? lastPort,
    int? cursorLamport,
    String? cursorDeviceId,
    int? lastSyncAt,
    int? createdAt,
    int? updatedAt,
    int? deletedAt,
    String? originDeviceId,
    int? rev,
  }) {
    return SyncPeerRow(
      id: id ?? this.id,
      displayName: displayName ?? this.displayName,
      machineCode: machineCode ?? this.machineCode,
      secretHash: secretHash ?? this.secretHash,
      secretSalt: secretSalt ?? this.secretSalt,
      transport: transport ?? this.transport,
      lastHost: lastHost ?? this.lastHost,
      lastPort: lastPort ?? this.lastPort,
      cursorLamport: cursorLamport ?? this.cursorLamport,
      cursorDeviceId: cursorDeviceId ?? this.cursorDeviceId,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      originDeviceId: originDeviceId ?? this.originDeviceId,
      rev: rev ?? this.rev,
    );
  }

  @override
  String toString() {
    return 'SyncPeerRow(id: "$id", machineCode: "$machineCode", '
        'last: "$lastHost:$lastPort", cursor: $pullCursor)';
  }
}

/// Reads and writes the `sync_peer` table.
///
/// `sync_peer` is a local table: it never travels through the oplog, so every
/// write goes through [OplogWriter.writeLocal] when a writer is supplied.
/// Deletion is a tombstone (`deleted_at`), never a physical `DELETE`.
class PeerStore {
  /// Creates a store over [db].
  PeerStore(this.db, {this.oplogWriter});

  /// Database holding the `sync_peer` table.
  final FluxLogDatabase db;

  /// Optional writer used to group local writes in one transaction.
  final OplogWriter? oplogWriter;

  /// Lists live peers, oldest first.
  Future<List<SyncPeerRow>> listPeers() async {
    final List<SyncPeerData> rows =
        await (db.select(db.syncPeer)..where(_isLive)).get();
    return _sorted(rows).map(_toRow).toList();
  }

  /// Finds a live peer by its device identifier.
  Future<SyncPeerRow?> findById(String peerId) async {
    final SyncPeerData? row = await _selectById(peerId);
    if (row == null || row.deletedAt != null) {
      return null;
    }
    return _toRow(row);
  }

  /// Finds a live peer by machine code, ignoring grouping dashes and case.
  Future<SyncPeerRow?> findByMachineCode(String machineCode) async {
    final String wanted = normalizeMachineCode(machineCode);
    final List<SyncPeerData> rows =
        await (db.select(db.syncPeer)..where(_isLive)).get();
    for (final SyncPeerData row in _sorted(rows)) {
      if (normalizeMachineCode(row.machineCode) == wanted) {
        return _toRow(row);
      }
    }
    return null;
  }

  /// Inserts or updates [row], rebinding a machine code that moved to a new id.
  ///
  /// A peer may reinstall and come back with a fresh `device_id` while its
  /// machine code stays stable, so a plain insert would hit the
  /// `sync_peer_machine_code_unique` constraint. The existing row is rebound to
  /// the new identifier instead, keeping its history (cursors, last sync).
  Future<void> upsertPeer(SyncPeerRow row) {
    return _write<void>(() async {
      final SyncPeerData? byId = await _selectById(row.id);
      if (byId == null) {
        final SyncPeerData? byCode = await _selectByMachineCode(
          row.machineCode,
        );
        if (byCode != null && byCode.id != row.id) {
          await db.customUpdate(
            'UPDATE sync_peer SET id = ?1 WHERE id = ?2',
            variables: <Variable<Object>>[
              Variable<String>(row.id),
              Variable<String>(byCode.id),
            ],
            updates: <ResultSetImplementation<dynamic, dynamic>>{
              db.syncPeer,
            },
          );
        }
      }
      await db
          .into(db.syncPeer)
          .insertOnConflictUpdate(_companion(row));
    });
  }

  /// Stores the pull cursor reached for [peerId].
  Future<void> savePullCursor(String peerId, SyncCursor cursor) {
    return _write<void>(() async {
      await (db.update(db.syncPeer)..where((SyncPeer t) => t.id.equals(peerId)))
          .write(
        SyncPeerCompanion(
          cursorLamport: Value<int>(cursor.lamport),
          cursorDeviceId: Value<String>(cursor.deviceId),
          updatedAt: Value<int>(nowMillis()),
        ),
      );
    });
  }

  /// Records a successful round trip with [peerId].
  Future<void> markSynced(
    String peerId, {
    required String host,
    required int port,
    required int at,
  }) {
    return _write<void>(() async {
      await (db.update(db.syncPeer)..where((SyncPeer t) => t.id.equals(peerId)))
          .write(
        SyncPeerCompanion(
          lastHost: Value<String>(host),
          lastPort: Value<int>(port),
          lastSyncAt: Value<int>(at),
          updatedAt: Value<int>(nowMillis()),
        ),
      );
    });
  }

  /// Hides [peerId] behind a `deleted_at` tombstone.
  Future<void> removePeer(String peerId) {
    return _write<void>(() async {
      final int now = nowMillis();
      await (db.update(db.syncPeer)..where((SyncPeer t) => t.id.equals(peerId)))
          .write(
        SyncPeerCompanion(
          deletedAt: Value<int>(now),
          updatedAt: Value<int>(now),
        ),
      );
    });
  }

  Future<T> _write<T>(Future<T> Function() body) {
    final OplogWriter? writer = oplogWriter;
    if (writer == null) {
      return body();
    }
    return writer.writeLocal<T>(write: body);
  }

  Future<SyncPeerData?> _selectById(String peerId) {
    return (db.select(db.syncPeer)..where((SyncPeer t) => t.id.equals(peerId)))
        .getSingleOrNull();
  }

  Future<SyncPeerData?> _selectByMachineCode(String machineCode) {
    return (db.select(db.syncPeer)
          ..where((SyncPeer t) => t.machineCode.equals(machineCode)))
        .getSingleOrNull();
  }

  static Expression<bool> _isLive(SyncPeer t) => t.deletedAt.isNull();

  static List<SyncPeerData> _sorted(List<SyncPeerData> rows) {
    final List<SyncPeerData> copy = List<SyncPeerData>.of(rows);
    copy.sort((SyncPeerData a, SyncPeerData b) {
      final int byCreated = a.createdAt.compareTo(b.createdAt);
      return byCreated != 0 ? byCreated : a.id.compareTo(b.id);
    });
    return copy;
  }

  static SyncPeerRow _toRow(SyncPeerData row) {
    return SyncPeerRow(
      id: row.id,
      displayName: row.displayName,
      machineCode: row.machineCode,
      secretHash: row.secretHash,
      secretSalt: row.secretSalt,
      transport: row.transport,
      lastHost: row.lastHost,
      lastPort: row.lastPort,
      cursorLamport: row.cursorLamport,
      cursorDeviceId: row.cursorDeviceId,
      lastSyncAt: row.lastSyncAt,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      deletedAt: row.deletedAt,
      originDeviceId: row.originDeviceId,
      rev: row.rev,
    );
  }

  static SyncPeerCompanion _companion(SyncPeerRow row) {
    return SyncPeerCompanion(
      id: Value<String>(row.id),
      displayName: Value<String>(row.displayName),
      machineCode: Value<String>(row.machineCode),
      secretHash: Value<String>(row.secretHash),
      secretSalt: Value<String>(row.secretSalt),
      transport: Value<String>(row.transport),
      lastHost: Value<String>(row.lastHost),
      lastPort: Value<int>(row.lastPort),
      cursorLamport: Value<int>(row.cursorLamport),
      cursorDeviceId: Value<String>(row.cursorDeviceId),
      lastSyncAt: Value<int>(row.lastSyncAt),
      createdAt: Value<int>(row.createdAt),
      updatedAt: Value<int>(row.updatedAt),
      deletedAt: Value<int?>(row.deletedAt),
      originDeviceId: Value<String>(row.originDeviceId),
      rev: Value<int>(row.rev),
    );
  }
}