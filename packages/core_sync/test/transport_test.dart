// ignore_for_file: public_member_api_docs
//
// ==== 做什么 / 判据 ====
// 做什么：在回环上真起 SyncServer / SyncClient，验证 hello、pair、sync 三端点，
//         封包/解包、HMAC 签名、nonce 防重放、超时与端口释放。
// 判据：
//   红 = hello 字段缺失 / 正确口令配不上 / 错误口令或错误机器码返回 ok=true /
//        未知路径不是 404 / 方法不匹配不是 405 / 密封 body 到服务端不是明文语义 /
//        签名错或 nonce 重放被接受 / 篡改 body 被接受 / 慢对端不抛超时 /
//        stop() 后端口无法立即重绑。
//   绿 = 上述每一条都按预期返回或抛异常。
// ==== 判据结束 ====

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:core_sync/core_sync.dart';
import 'package:test/test.dart';

const String _password = 'correct horse battery staple';
const String _serverDevice = 'dev-server';
const String _clientDevice = 'dev-client';
const String _loopback = '127.0.0.1';

Future<SyncServer> _startServer({SyncHandler? handler}) async {
  final SyncServer server = SyncServer(
    password: _password,
    deviceId: _serverDevice,
    displayName: 'Server Box',
    preferredPort: 0,
    handler: handler,
  );
  await server.start();
  return server;
}

Future<PairResult> _pair(
  SyncClient client,
  SyncServer server, {
  String password = _password,
}) {
  return client.pair(
    host: _loopback,
    port: server.port,
    machineCode: server.machineCode,
    password: password,
    deviceId: _clientDevice,
    displayName: 'Phone',
  );
}

Future<({int status, Map<String, Object?> json})> _raw({
  required String method,
  required int port,
  required String path,
  List<int>? body,
  Map<String, String> headers = const <String, String>{},
}) async {
  final HttpClient http = HttpClient();
  try {
    final HttpClientRequest request = await http.openUrl(
      method,
      Uri(scheme: 'http', host: _loopback, port: port, path: path),
    );
    for (final MapEntry<String, String> header in headers.entries) {
      request.headers.set(header.key, header.value);
    }
    if (body != null) {
      request.headers.contentType = ContentType(
        'application',
        'json',
        charset: 'utf-8',
      );
      request.add(body);
    }
    final HttpClientResponse response = await request.close();
    final String text = await utf8.decoder.bind(response).join();
    final Object? decoded = text.isEmpty ? null : jsonDecode(text);
    return (
      status: response.statusCode,
      json: decoded is Map
          ? decoded.map(
              (Object? key, Object? value) =>
                  MapEntry<String, Object?>(key.toString(), value),
            )
          : <String, Object?>{},
    );
  } finally {
    http.close(force: true);
  }
}

Uint8List _encodeSyncRequest(SyncRequest request) {
  return Uint8List.fromList(utf8.encode(jsonEncode(request.toJson())));
}

void main() {
  late SyncServer server;
  late SyncClient client;

  setUp(() async {
    server = await _startServer();
    client = SyncClient();
  });

  tearDown(() async {
    client.close();
    await server.stop();
  });

  test('hello reports the peer identity', () async {
    final HelloResult hello = await client.hello(_loopback, server.port);

    expect(hello.ok, isTrue);
    expect(hello.deviceId, _serverDevice);
    expect(hello.machineCode, server.machineCode);
    expect(hello.protocolVersion, protocolVersion);
  });

  test('pairing accepts the shared password and rejects a wrong one', () async {
    final PairResult good = await _pair(client, server);

    expect(good.ok, isTrue);
    expect(good.deviceId, _serverDevice);
    expect(good.machineCode, server.machineCode);
    expect(good.salt, isNotNull);
    expect(good.salt, isNotEmpty);
    expect(good.sessionKey, isNotNull);
    expect(good.sessionKey!.length, sessionKeyLength);

    final PairResult bad = await _pair(client, server, password: 'nope');
    expect(bad.ok, isFalse);
    expect(bad.error, SyncErrorCodes.badPassword);
    expect(bad.sessionKey, isNull);
  });

  test('pairing rejects a foreign machine code', () async {
    final PairResult result = await client.pair(
      host: _loopback,
      port: server.port,
      machineCode: 'AAAA-BBBB-CCCC-DDDD',
      password: _password,
      deviceId: _clientDevice,
      displayName: 'Phone',
    );

    expect(result.ok, isFalse);
    expect(result.error, SyncErrorCodes.badMachineCode);
  });

  test('unknown paths answer 404 and wrong methods answer 405', () async {
    final ({int status, Map<String, Object?> json}) missing = await _raw(
      method: 'GET',
      port: server.port,
      path: '/fluxlog/unknown',
    );
    expect(missing.status, HttpStatus.notFound);
    expect(missing.json['error'], SyncErrorCodes.badRequest);

    final ({int status, Map<String, Object?> json}) wrongMethod = await _raw(
      method: 'GET',
      port: server.port,
      path: syncPath,
    );
    expect(wrongMethod.status, HttpStatus.methodNotAllowed);
  });

  test('a sealed batch reaches the handler as plaintext semantics', () async {
    SyncRequest? received;
    await server.stop();
    server = await _startServer(
      handler: (SyncRequest request) async {
        received = request;
        return SyncResponse(
          cursor: const SyncCursor(lamport: 12, deviceId: 'dev-a'),
          applied: request.ops.length,
          conflicts: 1,
        );
      },
    );
    final PairResult paired = await _pair(client, server);
    expect(paired.ok, isTrue);

    final SyncResult result = await client.sync(
      host: _loopback,
      port: server.port,
      sessionKey: paired.sessionKey!,
      ops: <SyncOp>[
        SyncOp(
          entityTable: 'todo',
          entityId: 't1',
          op: 'upsert',
          payload: <String, Object?>{'status': 'done', 'title': '整理笔记 ✅'},
          lamport: 12,
          deviceId: 'dev-a',
          createdAt: 1733000000000,
        ),
      ],
    );

    expect(result.ok, isTrue);
    expect(result.statusCode, HttpStatus.ok);
    expect(result.applied, 1);
    expect(result.conflicts, 1);
    expect(result.cursor.lamport, 12);
    expect(received, isNotNull);
    expect(received!.cursor.lamport, 0);
    expect(received!.ops.single.entityTable, 'todo');
    expect(received!.ops.single.entityId, 't1');
    expect(received!.ops.single.payload['title'], '整理笔记 ✅');
    expect(received!.ops.single.lamport, 12);
    expect(received!.ops.single.createdAt, 1733000000000);
  });

  test('a bad signature and a reused nonce are both rejected', () async {
    final PairResult paired = await _pair(client, server);
    expect(paired.ok, isTrue);
    final Uint8List key = paired.sessionKey!;

    final String nonce = randomNonceHex();
    final SyncResult first = await client.sync(
      host: _loopback,
      port: server.port,
      sessionKey: key,
      nonce: nonce,
    );
    expect(first.ok, isTrue, reason: 'the first use of a nonce must be accepted');

    final SyncResult replay = await client.sync(
      host: _loopback,
      port: server.port,
      sessionKey: key,
      nonce: nonce,
    );
    expect(replay.ok, isFalse);
    expect(replay.error, SyncErrorCodes.replayNonce);
    expect(replay.statusCode, HttpStatus.unauthorized);

    final EncryptedPayload box = await seal(
      key,
      _encodeSyncRequest(SyncRequest(cursor: SyncCursor.empty)),
    );
    final List<int> body = utf8.encode(box.encode());
    final String forgedSignature = await signBody(Uint8List(32), body);
    final ({int status, Map<String, Object?> json}) forged = await _raw(
      method: 'POST',
      port: server.port,
      path: syncPath,
      body: body,
      headers: <String, String>{
        nonceHeader: randomNonceHex(),
        signatureHeader: forgedSignature,
      },
    );

    expect(forged.status, HttpStatus.unauthorized);
    expect(forged.json['error'], SyncErrorCodes.badSignature);
  });

  test('a body that fails authentication is rejected', () async {
    final PairResult paired = await _pair(client, server);
    expect(paired.ok, isTrue);
    final Uint8List key = paired.sessionKey!;

    final EncryptedPayload box = await seal(
      key,
      _encodeSyncRequest(SyncRequest(cursor: SyncCursor.empty)),
    );
    final Uint8List tampered = Uint8List.fromList(box.cipherText);
    tampered[0] = tampered[0] ^ 0x01;
    final List<int> body = utf8.encode(
      jsonEncode(<String, Object?>{
        'iv': base64Encode(box.nonce),
        'ct': base64Encode(tampered),
        'mac': base64Encode(box.mac),
      }),
    );
    final String signature = await signBody(key, body);

    final ({int status, Map<String, Object?> json}) reply = await _raw(
      method: 'POST',
      port: server.port,
      path: syncPath,
      body: body,
      headers: <String, String>{
        nonceHeader: randomNonceHex(),
        signatureHeader: signature,
      },
    );

    expect(reply.status, HttpStatus.badRequest);
    expect(reply.json['error'], SyncErrorCodes.badRequest);
  });

  test('sync before pairing is rejected', () async {
    final SyncResult result = await client.sync(
      host: _loopback,
      port: server.port,
      sessionKey: Uint8List(32),
    );

    expect(result.ok, isFalse);
    expect(result.error, SyncErrorCodes.badSignature);
  });

  test('a slow peer produces an explicit timeout', () async {
    final ServerSocket silent = await ServerSocket.bind(
      InternetAddress.loopbackIPv4,
      0,
    );
    final List<Socket> held = <Socket>[];
    final StreamSubscription<Socket> subscription = silent.listen(held.add);
    final SyncClient slowClient = SyncClient(
      timeout: const Duration(milliseconds: 300),
    );

    try {
      await expectLater(
        slowClient.hello(_loopback, silent.port),
        throwsA(isA<SyncTimeoutException>()),
      );
    } finally {
      slowClient.close();
      await subscription.cancel();
      for (final Socket socket in held) {
        socket.destroy();
      }
      await silent.close();
    }
  });

  test('stop releases the port for immediate rebinding', () async {
    final int port = server.port;
    expect(port, greaterThan(0));

    await server.stop();

    final HttpServer rebound = await HttpServer.bind(
      InternetAddress.anyIPv4,
      port,
    );
    await rebound.close(force: true);
  });
}