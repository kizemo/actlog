// ignore_for_file: public_member_api_docs
//
// ==== 做什么 / 判据 ====
// 做什么：验证 core_sync 的加密原语——机器码生成、PBKDF2 口令派生、
//         AES-256-GCM 封装/解封、HMAC-SHA256 请求签名。
// 判据：
//   红 = 同一 deviceId+salt 的机器码不逐字相同 / 机器码不是 4 组 4 位 /
//        同一口令+同一 salt 派生不出同一密钥 / 中文与 emoji 往返丢字节 /
//        篡改密文被当成功返回 / 同一明文两次封装得到相同 nonce / HMAC 对同体不稳定。
//   绿 = 上述判据全部成立，且每条负控都按预期抛异常。
// ==== 判据结束 ====

import 'dart:convert';
import 'dart:typed_data';

import 'package:core_sync/core_sync.dart';
import 'package:test/test.dart';

void main() {
  group('machine code', () {
    test('same device and salt is stable, different salt diverges', () {
      final List<int> salt = utf8.encode('machine-salt');
      final String first = generateMachineCode('dev-a', salt);
      final String second = generateMachineCode('dev-a', salt);
      final String otherSalt = generateMachineCode(
        'dev-a',
        utf8.encode('machine-salt-2'),
      );
      final String otherDevice = generateMachineCode('dev-b', salt);

      expect(first, second, reason: 'the code must be stable per device');
      expect(first, isNot(otherSalt), reason: 'salt must change the code');
      expect(first, isNot(otherDevice), reason: 'deviceId must change the code');
    });

    test('format is four groups of four base32 characters', () {
      final String code = generateMachineCode('dev-a', utf8.encode('salt'));
      expect(code.length, 19);
      expect(RegExp(r'^[A-Z2-7]{4}(-[A-Z2-7]{4}){3}$').hasMatch(code), isTrue);
      expect(isValidMachineCode(code), isTrue);
      expect(isValidMachineCode('ABCD-EFGH'), isFalse);
    });
  });

  group('key derivation', () {
    test('same password and salt derive the same key', () async {
      final Uint8List left = await deriveKey('口令-abc', utf8.encode('salt-1'));
      final Uint8List right = await deriveKey('口令-abc', utf8.encode('salt-1'));
      final Uint8List otherSalt = await deriveKey(
        '口令-abc',
        utf8.encode('salt-2'),
      );

      expect(left, equals(right));
      expect(left, isNot(equals(otherSalt)));
      expect(left.length, sessionKeyLength);
      expect(pbkdf2Iterations, greaterThanOrEqualTo(100000));
    });
  });

  group('AES-256-GCM', () {
    test('sealed payload round-trips Chinese text and emoji', () async {
      final Uint8List key = await deriveKey('pw', utf8.encode('salt'));
      const String message = '局域网同步 🔒 笔记：买菜 ✅';
      final EncryptedPayload box = await seal(
        key,
        Uint8List.fromList(utf8.encode(message)),
      );
      final Uint8List clear = await open(key, box);

      expect(utf8.decode(clear), message);
      expect(box.nonce.length, gcmNonceLength);
    });

    test('tampered ciphertext is rejected instead of returning garbage', () async {
      final Uint8List key = await deriveKey('pw', utf8.encode('salt'));
      final EncryptedPayload box = await seal(
        key,
        Uint8List.fromList(utf8.encode('hello')),
      );
      final Uint8List tampered = Uint8List.fromList(box.cipherText);
      tampered[0] = tampered[0] ^ 0xFF;
      final EncryptedPayload broken = EncryptedPayload(
        nonce: box.nonce,
        cipherText: tampered,
        mac: box.mac,
      );

      await expectLater(
        open(key, broken),
        throwsA(isA<SyncCryptoException>()),
      );
      await expectLater(
        open(Uint8List(32), box),
        throwsA(isA<SyncCryptoException>()),
      );
    });

    test('two seals of one plaintext use different nonces', () async {
      final Uint8List key = await deriveKey('pw', utf8.encode('salt'));
      final Uint8List plain = Uint8List.fromList(utf8.encode('same body'));
      final EncryptedPayload first = await seal(key, plain);
      final EncryptedPayload second = await seal(key, plain);

      expect(bytesToHex(first.nonce), isNot(bytesToHex(second.nonce)));
      expect(bytesToHex(first.cipherText), isNot(bytesToHex(second.cipherText)));
    });
  });

  group('HMAC', () {
    test('signature is stable for one body and differs for another', () async {
      final Uint8List key = await deriveKey('pw', utf8.encode('salt'));
      final List<int> body = utf8.encode('{"a":1}');
      final String first = await signBody(key, body);
      final String second = await signBody(key, body);
      final String other = await signBody(key, utf8.encode('{"a":2}'));

      expect(first, second);
      expect(first, isNot(other));
      expect(first.length, 64);
      expect(await verifyBody(key, body, first), isTrue);
      expect(await verifyBody(key, utf8.encode('{"a":2}'), first), isFalse);
    });
  });
}