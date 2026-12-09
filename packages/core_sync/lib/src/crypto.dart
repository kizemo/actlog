// Cryptography primitives for FluxLog LAN sync.
//
// Security rules enforced here (see AGENTS.md and the B69 dispatch brief):
//   * the pairing password is never logged, never embedded in an exception
//     message and never stored by this package;
//   * derived keys are returned to the caller but never printed;
//   * AES-GCM authentication tags are always verified by the cipher itself.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as hashes;
import 'package:cryptography/cryptography.dart';

/// PBKDF2 iteration count used by [deriveKey].
///
/// Chosen at the floor required by the B69 dispatch brief. Raising it only
/// costs pairing latency, never wire compatibility.
const int pbkdf2Iterations = 100000;

/// Length in bytes of the AES-256-GCM secret key produced by [deriveKey].
const int sessionKeyLength = 32;

/// Length in bytes of the random AES-GCM nonce ("iv") used by [seal].
const int gcmNonceLength = 12;

/// Length in bytes of the per-pairing key derivation salt.
const int keySaltLength = 16;

/// Number of machine-code groups (4 groups of 4 characters).
const int machineCodeGroupCount = 4;

/// Thrown when a sealed payload cannot be authenticated or decrypted.
class SyncCryptoException implements Exception {
  /// Creates an exception with a human readable [message].
  SyncCryptoException(this.message, [this.cause]);

  /// Human readable description (never contains key material).
  final String message;

  /// Optional underlying error, kept for diagnosis.
  final Object? cause;

  @override
  String toString() {
    if (cause == null) {
      return 'SyncCryptoException: $message';
    }
    return 'SyncCryptoException: $message';
  }
}

/// AES-GCM sealed payload: random nonce, ciphertext and authentication tag.
///
/// The wire form is `{"iv": <b64>, "ct": <b64>, "mac": <b64>}`.
class EncryptedPayload {
  /// Creates a sealed payload from raw parts.
  EncryptedPayload({
    required this.nonce,
    required this.cipherText,
    required this.mac,
  });

  /// Reads a sealed payload from decoded JSON.
  factory EncryptedPayload.fromJson(Map<String, Object?> json) {
    return EncryptedPayload(
      nonce: _decodeBase64(json['iv']),
      cipherText: _decodeBase64(json['ct']),
      mac: _decodeBase64(json['mac']),
    );
  }

  /// Decodes a sealed payload from its JSON string form.
  factory EncryptedPayload.decode(String source) {
    final Object? decoded = jsonDecode(source);
    if (decoded is! Map) {
      throw SyncCryptoException('sealed payload must be a JSON object');
    }
    return EncryptedPayload.fromJson(
      decoded.map(
        (Object? key, Object? value) =>
            MapEntry<String, Object?>(key.toString(), value),
      ),
    );
  }

  /// Random 12-byte GCM nonce.
  final Uint8List nonce;

  /// Ciphertext bytes.
  final Uint8List cipherText;

  /// 16-byte GCM authentication tag.
  final Uint8List mac;

  /// Serializes to the wire JSON object.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'iv': base64Encode(nonce),
      'ct': base64Encode(cipherText),
      'mac': base64Encode(mac),
    };
  }

  /// Encodes to the wire JSON string.
  String encode() {
    return jsonEncode(toJson());
  }
}

/// Generates the stable machine code of this device.
///
/// `sha256(deviceId + machineSalt)` truncated to 10 bytes (80 bits) and encoded
/// as RFC 4648 base32 gives exactly 16 characters, rendered as
/// `ABCD-EFGH-IJKL-MNOP`. The same device plus the same salt always yields the
/// same code, which is what makes long lived peer association possible.
String generateMachineCode(String deviceId, List<int> machineSalt) {
  final List<int> input = <int>[
    ...utf8.encode(deviceId),
    ...machineSalt,
  ];
  final hashes.Digest digest = hashes.sha256.convert(input);
  final String encoded = base32Encode(
    digest.bytes.take(10).toList(growable: false),
  );
  final List<String> groups = <String>[];
  for (int i = 0; i < encoded.length; i += machineCodeGroupCount) {
    final int end = i + machineCodeGroupCount > encoded.length
        ? encoded.length
        : i + machineCodeGroupCount;
    groups.add(encoded.substring(i, end));
  }
  return groups.join('-');
}

/// Encodes [bytes] as upper-case RFC 4648 base32 without padding.
String base32Encode(List<int> bytes) {
  const String alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
  final StringBuffer buffer = StringBuffer();
  int accumulator = 0;
  int bits = 0;
  for (final int byte in bytes) {
    accumulator = (accumulator << 8) | (byte & 0xFF);
    bits += 8;
    while (bits >= 5) {
      bits -= 5;
      buffer.write(alphabet[(accumulator >> bits) & 0x1F]);
    }
  }
  if (bits > 0) {
    buffer.write(alphabet[(accumulator << (5 - bits)) & 0x1F]);
  }
  return buffer.toString();
}

/// Derives the 32-byte session key from [password] and [salt].
///
/// PBKDF2-HMAC-SHA256 with [pbkdf2Iterations] iterations. Both sides that feed
/// the same password and salt end up with byte-identical keys.
Future<Uint8List> deriveKey(String password, List<int> salt) async {
  final Pbkdf2 derivator = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: pbkdf2Iterations,
    bits: sessionKeyLength * 8,
  );
  final SecretKey secret = await derivator.deriveKey(
    secretKey: SecretKey(utf8.encode(password)),
    nonce: salt,
  );
  final List<int> bytes = await secret.extractBytes();
  return Uint8List.fromList(bytes);
}

/// Seals [plaintext] with AES-256-GCM under [key] and a fresh random nonce.
Future<EncryptedPayload> seal(Uint8List key, Uint8List plaintext) async {
  final Uint8List nonce = randomBytes(gcmNonceLength);
  final SecretBox box = await AesGcm.with256bits().encrypt(
    plaintext,
    secretKey: SecretKey(key),
    nonce: nonce,
  );
  return EncryptedPayload(
    nonce: Uint8List.fromList(box.nonce),
    cipherText: Uint8List.fromList(box.cipherText),
    mac: Uint8List.fromList(box.mac.bytes),
  );
}

/// Opens a sealed [payload] with [key].
///
/// Throws [SyncCryptoException] when the authentication tag does not match
/// (tampered ciphertext, tampered tag, wrong key). The ciphertext is never
/// returned on failure.
Future<Uint8List> open(Uint8List key, EncryptedPayload payload) async {
  final SecretBox box = SecretBox(
    payload.cipherText,
    nonce: payload.nonce,
    mac: Mac(payload.mac),
  );
  try {
    final List<int> clear = await AesGcm.with256bits().decrypt(
      box,
      secretKey: SecretKey(key),
    );
    return Uint8List.fromList(clear);
  } on SecretBoxAuthenticationError catch (error) {
    throw SyncCryptoException('sealed payload failed authentication', error);
  }
}

/// Computes HMAC-SHA256 of [bodyBytes] under [key] as lower-case hex.
Future<String> signBody(Uint8List key, List<int> bodyBytes) async {
  final Mac mac = await Hmac.sha256().calculateMac(
    bodyBytes,
    secretKey: SecretKey(key),
  );
  return bytesToHex(mac.bytes);
}

/// Verifies a [signatureHex] produced by [signBody] in constant time.
Future<bool> verifyBody(
  Uint8List key,
  List<int> bodyBytes,
  String signatureHex,
) async {
  final String expected = await signBody(key, bodyBytes);
  return constantTimeEquals(expected, signatureHex.toLowerCase());
}

/// Compares two strings without early exit on the first differing character.
bool constantTimeEquals(String left, String right) {
  final int length = left.length > right.length ? left.length : right.length;
  int diff = left.length ^ right.length;
  for (int i = 0; i < length; i++) {
    final int leftCode = i < left.length ? left.codeUnitAt(i) : 0;
    final int rightCode = i < right.length ? right.codeUnitAt(i) : 0;
    diff |= leftCode ^ rightCode;
  }
  return diff == 0;
}

/// Encodes [bytes] as lower-case hex.
String bytesToHex(List<int> bytes) {
  final StringBuffer buffer = StringBuffer();
  for (final int byte in bytes) {
    buffer.write(byte.toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

/// Returns [length] cryptographically secure random bytes.
Uint8List randomBytes(int length) {
  final Random random = Random.secure();
  final Uint8List bytes = Uint8List(length);
  for (int i = 0; i < length; i++) {
    bytes[i] = random.nextInt(256);
  }
  return bytes;
}

/// Returns a random 32-character lower-case hex nonce (`16` random bytes).
String randomNonceHex() {
  return bytesToHex(randomBytes(16));
}

/// Returns a fresh base64 encoded key derivation salt.
String generateSaltBase64() {
  return base64Encode(randomBytes(keySaltLength));
}

Uint8List _decodeBase64(Object? value) {
  if (value is! String) {
    throw SyncCryptoException('sealed payload field must be base64 text');
  }
  try {
    return base64Decode(value);
  } on FormatException catch (error) {
    throw SyncCryptoException('sealed payload field is not valid base64', error);
  }
}