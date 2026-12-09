import 'dart:convert';

import 'package:core_db/core_db.dart';
import 'package:drift/drift.dart';

import 'crypto.dart';
import 'peer_store.dart';
import 'protocol.dart';
import 'transport.dart';

/// `sync_state` key holding this device's pairing salt (base64).
///
/// The value is a local secret: it never leaves the device except in a pairing
/// reply, and it is never written to a synced table.
const String pairSaltStateKey = 'sync_pair_salt';

/// `sync_state` key holding this device's derived session key (base64).
///
/// This is a derived key, not a password hash: continuous association needs the
/// key itself to keep signing HMACs after a restart.
const String pairKeyStateKey = 'sync_pair_key';

/// Raised when pairing fails or stored credentials cannot be used.
///
/// [code] is one of the [SyncErrorCodes] values so callers can map it to a
/// message without matching on strings.
class PairingException implements Exception {
  /// Creates a pairing exception.
  PairingException(this.code, this.message);

  /// Machine readable reason, from [SyncErrorCodes].
  final String code;

  /// Human readable explanation. Never contains the password or the key.
  final String message;

  @override
  String toString() => 'PairingException($code): $message';
}

/// Result of a successful pairing.
class PairOutcome {
  /// Creates a pairing outcome.
  const PairOutcome({required this.peer, required this.sessionKey});

  /// Peer row as stored locally.
  final SyncPeerRow peer;

  /// Derived session key shared with [peer]. Never log this value.
  final Uint8List sessionKey;
}

/// This device's own pairing credential, as kept in `sync_state`.
class SyncLocalCredential {
  /// Creates a credential snapshot.
  const SyncLocalCredential({
    required this.saltBase64,
    required this.sessionKey,
  });

  /// Base64 salt peers derive their session key from.
  final String saltBase64;

  /// Derived session key. Never log this value.
  final Uint8List sessionKey;
}

/// Restores the session key stored for [peer].
///
/// `sync_peer.secret_hash` holds the base64 of the derived key, so a restart
/// can keep signing without ever asking the user for the password again.
Future<Uint8List> sessionKeyFromPeer(SyncPeerRow peer) async {
  final String encoded = peer.secretHash;
  if (encoded.isEmpty) {
    throw PairingException(
      SyncErrorCodes.badSignature,
      'no stored session key for peer "${peer.id}"; pair again',
    );
  }
  Uint8List key;
  try {
    key = base64Decode(encoded);
  } on FormatException {
    throw PairingException(
      SyncErrorCodes.badSignature,
      'stored session key for peer "${peer.id}" is not base64',
    );
  }
  if (key.length != sessionKeyLength) {
    throw PairingException(
      SyncErrorCodes.badSignature,
      'stored session key for peer "${peer.id}" has the wrong length',
    );
  }
  return key;
}

/// Pairs with a peer and keeps this device's own serving credential.
///
/// The clear-text password is only ever a function argument: it is used for one
/// PBKDF2 derivation and then discarded. Nothing in this class writes it to the
/// database, a log line or an exception message.
class PairingService {
  /// Creates the service.
  PairingService({
    required this.db,
    required this.oplogWriter,
    PeerStore? peerStore,
    SyncClient? client,
  })  : _injectedPeerStore = peerStore,
        _client = client ?? SyncClient();

  /// Database holding `sync_peer` and `sync_state`.
  final FluxLogDatabase db;

  /// Writer used to group local writes and to resolve this device's id.
  final OplogWriter oplogWriter;

  final PeerStore? _injectedPeerStore;
  final SyncClient _client;

  /// Store used for `sync_peer`; built on demand when not injected.
  late final PeerStore peerStore =
      _injectedPeerStore ?? PeerStore(db, oplogWriter: oplogWriter);

  /// Pairs with the peer at `host:port` and stores the resulting credentials.
  ///
  /// Nothing is written when the peer rejects the password, answers with a
  /// different machine code than the one asked for, or the request fails.
  Future<PairOutcome> pairWithPeer({
    required String host,
    required int port,
    required String machineCode,
    required String password,
    required String displayName,
  }) async {
    final String localDeviceId = await oplogWriter.resolveDeviceId();
    final PairResult result = await _client.pair(
      host: host,
      port: port,
      machineCode: machineCode,
      password: password,
      deviceId: localDeviceId,
      displayName: displayName,
    );
    if (!result.ok) {
      throw PairingException(
        result.error ?? SyncErrorCodes.badRequest,
        'peer at $host:$port rejected pairing',
      );
    }
    final String echoedCode = normalizeMachineCode(result.machineCode ?? '');
    final String wantedCode = normalizeMachineCode(machineCode);
    if (echoedCode.isEmpty ||
        !constantTimeEquals(echoedCode, wantedCode)) {
      throw PairingException(
        SyncErrorCodes.badMachineCode,
        'peer answered with machine code "$echoedCode", '
        'expected "$wantedCode"',
      );
    }
    final String peerId = result.deviceId ?? '';
    if (peerId.isEmpty) {
      throw PairingException(
        SyncErrorCodes.badRequest,
        'peer at $host:$port did not report its device id',
      );
    }
    if (peerId == localDeviceId) {
      throw PairingException(
        SyncErrorCodes.badRequest,
        'refusing to pair device "$localDeviceId" with itself',
      );
    }
    final String? salt = result.salt;
    final Uint8List? sessionKey = result.sessionKey;
    if (salt == null || salt.isEmpty || sessionKey == null) {
      throw PairingException(
        SyncErrorCodes.badRequest,
        'peer at $host:$port did not return usable credentials',
      );
    }

    final int now = nowMillis();
    final SyncPeerRow row = SyncPeerRow(
      id: peerId,
      displayName: displayName,
      machineCode: result.machineCode ?? machineCode,
      secretHash: base64Encode(sessionKey),
      secretSalt: salt,
      transport: 'lan',
      lastHost: host,
      lastPort: port,
      cursorLamport: 0,
      cursorDeviceId: '',
      lastSyncAt: 0,
      createdAt: now,
      updatedAt: now,
      deletedAt: null,
      originDeviceId: localDeviceId,
      rev: 1,
    );
    await peerStore.upsertPeer(row);
    return PairOutcome(peer: row, sessionKey: sessionKey);
  }

  /// Restores the session key stored for [peer].
  Future<Uint8List> sessionKeyFor(SyncPeerRow peer) => sessionKeyFromPeer(peer);

  /// Loads this device's serving credential, or `null` before the first pair.
  Future<SyncLocalCredential?> loadLocalCredential() async {
    final String? salt = await _readState(pairSaltStateKey);
    final String? key = await _readState(pairKeyStateKey);
    if (salt == null || salt.isEmpty || key == null || key.isEmpty) {
      return null;
    }
    Uint8List decoded;
    try {
      decoded = base64Decode(key);
    } on FormatException {
      return null;
    }
    if (decoded.length != sessionKeyLength) {
      return null;
    }
    return SyncLocalCredential(saltBase64: salt, sessionKey: decoded);
  }

  /// Returns this device's serving credential, creating it on first use.
  ///
  /// The salt is generated once and reused: regenerating it would silently
  /// invalidate every peer that already paired. The clear-text [password] is
  /// never stored — only the key derived from it.
  Future<SyncLocalCredential> ensureLocalCredential({
    required String password,
  }) async {
    if (password.isEmpty) {
      throw PairingException(
        SyncErrorCodes.badPassword,
        'a non-empty password is required to create a pairing credential',
      );
    }
    final SyncLocalCredential? existing = await loadLocalCredential();
    if (existing != null) {
      return existing;
    }
    final String saltBase64 = generateSaltBase64();
    final Uint8List key = await deriveKey(password, base64Decode(saltBase64));
    final String localDeviceId = await oplogWriter.resolveDeviceId();
    final int now = nowMillis();
    await oplogWriter.writeLocal<void>(write: () async {
      await _writeState(
        key: pairSaltStateKey,
        value: saltBase64,
        deviceId: localDeviceId,
        at: now,
      );
      await _writeState(
        key: pairKeyStateKey,
        value: base64Encode(key),
        deviceId: localDeviceId,
        at: now,
      );
    });
    return SyncLocalCredential(saltBase64: saltBase64, sessionKey: key);
  }

  Future<String?> _readState(String key) async {
    final SyncStateData? row = await (db.select(db.syncState)
          ..where((SyncState t) => t.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  Future<void> _writeState({
    required String key,
    required String value,
    required String deviceId,
    required int at,
  }) async {
    final SyncStateData? row = await (db.select(db.syncState)
          ..where((SyncState t) => t.key.equals(key)))
        .getSingleOrNull();
    if (row == null) {
      await db.into(db.syncState).insert(
            SyncStateCompanion.insert(
              id: key,
              key: key,
              value: Value<String>(value),
              createdAt: at,
              updatedAt: at,
              originDeviceId: deviceId,
            ),
          );
      return;
    }
    await (db.update(db.syncState)..where((SyncState t) => t.id.equals(row.id)))
        .write(
      SyncStateCompanion(
        value: Value<String>(value),
        updatedAt: Value<int>(at),
        rev: Value<int>(row.rev + 1),
      ),
    );
  }
}