// ignore_for_file: public_member_api_docs

import 'dart:convert';

import 'package:core_db/core_db.dart';
import 'package:core_sync/core_sync.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:test/test.dart';

/// One in-memory database plus the writer and pairing service over it.
final class _Harness {
  factory _Harness({required SyncClient client}) {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final OplogWriter writer = OplogWriter(db, deviceId: 'dev-a');
    return _Harness._(db, writer, client);
  }

  _Harness._(this.db, this.writer, SyncClient client)
      : pairing = PairingService(db: db, oplogWriter: writer, client: client) {
    addTearDown(db.close);
  }

  final FluxLogDatabase db;
  final OplogWriter writer;
  final PairingService pairing;
}

/// Client stub that returns the canned pairing reply.
final class _PairingClient extends SyncClient {
  _PairingClient(this.result);

  final PairResult result;

  @override
  Future<PairResult> pair({
    required String host,
    required int port,
    required String machineCode,
    required String password,
    required String deviceId,
    String displayName = '',
  }) async {
    return result;
  }
}

Future<List<Map<String, Object?>>> _peerRows(FluxLogDatabase db) async {
  final List<QueryRow> rows =
      await db.customSelect('SELECT * FROM sync_peer').get();
  return rows.map((QueryRow row) => row.data).toList(growable: false);
}

void main() {
  test('T8 the stored secret is the derived key, never the password',
      () async {
    final List<int> keyBytes =
        List<int>.generate(32, (int i) => (i * 7) % 256);
    const String password = 'correct-horse-battery-staple';
    final _Harness h = _Harness(
      client: _PairingClient(
        PairResult.ok(
          deviceId: 'dev-b',
          machineCode: 'AAAA-BBBB-CCCC-DDDD',
          salt: base64Encode(<int>[
            1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16,
          ]),
          sessionKey: Uint8List.fromList(keyBytes),
        ),
      ),
    );

    final PairOutcome outcome = await h.pairing.pairWithPeer(
      host: '127.0.0.1',
      port: 8123,
      machineCode: 'AAAA-BBBB-CCCC-DDDD',
      password: password,
      displayName: 'Peer B',
    );

    expect(outcome.peer.id, 'dev-b');
    expect(outcome.peer.secretHash, base64Encode(keyBytes));
    expect(outcome.peer.secretHash, isNot(password));

    final List<Map<String, Object?>> rows = await _peerRows(h.db);
    expect(rows.length, 1);
    expect(jsonEncode(rows.single).contains(password), isFalse);
  });

  test('T9 a mismatched machine code is rejected before any write', () async {
    const String password = 'a-very-secret-passphrase';
    final _Harness h = _Harness(
      client: _PairingClient(
        PairResult.ok(
          deviceId: 'dev-b',
          machineCode: 'ZZZZ-ZZZZ-ZZZZ-ZZZZ',
          salt: base64Encode(<int>[1, 2, 3, 4]),
          sessionKey: Uint8List.fromList(List<int>.filled(32, 1)),
        ),
      ),
    );

    await expectLater(
      h.pairing.pairWithPeer(
        host: '127.0.0.1',
        port: 8123,
        machineCode: 'AAAA-BBBB-CCCC-DDDD',
        password: password,
        displayName: 'Peer B',
      ),
      throwsA(isA<PairingException>()),
    );

    expect(await _peerRows(h.db), isEmpty);
  });
}