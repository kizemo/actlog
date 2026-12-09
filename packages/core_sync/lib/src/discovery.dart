import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'crypto.dart';
import 'protocol.dart';

/// Default number of milliseconds a probe waits for replies.
const int defaultDiscoveryTimeoutMs = 1500;

/// Address every probe is broadcast to.
const String broadcastAddress = '255.255.255.255';

/// Raised when the discovery socket cannot be created.
///
/// Ports get taken on Windows often enough that this must surface instead of
/// silently degrading: the caller can retry on a different port.
class DiscoveryException implements Exception {
  /// Creates an exception with a human readable [message].
  DiscoveryException(this.message, [this.cause]);

  /// Human readable description of what failed.
  final String message;

  /// Optional underlying error, kept for diagnosis.
  final Object? cause;

  @override
  String toString() {
    return 'DiscoveryException: $message';
  }
}

/// A peer found on the local network.
class DiscoveredDevice {
  /// Creates a discovered peer description.
  DiscoveredDevice({
    required this.deviceId,
    required this.machineCode,
    required this.displayName,
    required this.httpPort,
    required this.address,
    required this.protocolVersion,
  });

  /// Stable device identifier of the peer.
  final String deviceId;

  /// Stable machine code of the peer.
  final String machineCode;

  /// Human readable device name.
  final String displayName;

  /// TCP port the peer's sync server listens on.
  final int httpPort;

  /// Source address the reply came from, as a printable IP literal.
  final String address;

  /// Sync protocol version implemented by the peer.
  final int protocolVersion;

  @override
  String toString() {
    return 'DiscoveredDevice($deviceId at $address:$httpPort, '
        'machineCode: $machineCode, name: $displayName)';
  }
}

/// Answers UDP discovery probes for one device.
///
/// Binds [port] on all IPv4 interfaces, replies with a single unicast datagram
/// per valid probe, and ignores anything it cannot parse. A probe carrying a
/// different [protocolVersion] is ignored rather than answered.
class DiscoveryResponder {
  /// Creates a responder that advertises this device.
  DiscoveryResponder({
    required this.deviceId,
    required this.machineCode,
    required this.displayName,
    required this.httpPort,
    this.port = defaultDiscoveryPort,
  });

  /// Stable device identifier of this device.
  final String deviceId;

  /// Stable machine code of this device.
  final String machineCode;

  /// Human readable device name.
  final String displayName;

  /// TCP port the sync server listens on.
  final int httpPort;

  /// UDP port to bind; pass `0` to let the system pick one for tests.
  final int port;

  RawDatagramSocket? _socket;
  StreamSubscription<RawSocketEvent>? _subscription;

  /// The port actually bound, or `0` when not running.
  int get boundPort => _socket?.port ?? 0;

  /// Whether the responder is listening.
  bool get isRunning => _socket != null;

  /// Binds the discovery port and starts answering probes.
  ///
  /// Throws [DiscoveryException] when the port cannot be bound (already in
  /// use, or broadcast is disabled at the socket level).
  Future<void> start() async {
    if (_socket != null) {
      return;
    }
    RawDatagramSocket socket;
    try {
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, port);
    } on SocketException catch (error) {
      throw DiscoveryException(
        'could not bind discovery port $port: ${error.message}',
        error,
      );
    }
    _socket = socket;
    _subscription = socket.listen(
      (RawSocketEvent event) {
        if (event != RawSocketEvent.read) {
          return;
        }
        _drain(socket, (Datagram datagram) {
          _answerProbe(socket, datagram);
        });
      },
      onError: (Object error) {
        // A UDP socket can surface ICMP errors; probing must never crash.
      },
    );
  }

  /// Stops listening and releases the port.
  Future<void> stop() async {
    final StreamSubscription<RawSocketEvent>? subscription = _subscription;
    _subscription = null;
    final RawDatagramSocket? socket = _socket;
    _socket = null;
    if (subscription != null) {
      await subscription.cancel();
    }
    socket?.close();
  }

  void _answerProbe(RawDatagramSocket socket, Datagram datagram) {
    DiscoveryRequest request;
    try {
      final Object? decoded = jsonDecode(utf8.decode(datagram.data));
      if (decoded is! Map) {
        return;
      }
      request = DiscoveryRequest.fromJson(_stringKeyed(decoded));
    } on FormatException {
      return;
    }
    if (request.v != protocolVersion) {
      return;
    }
    final DiscoveryResponse response = DiscoveryResponse(
      deviceId: deviceId,
      machineCode: machineCode,
      displayName: displayName,
      httpPort: httpPort,
    );
    final Uint8List payload = Uint8List.fromList(
      utf8.encode(jsonEncode(response.toJson())),
    );
    socket.send(payload, datagram.address, datagram.port);
  }
}

/// Probes the local network for running FluxLog peers.
///
/// Sends one broadcast probe (plus, by default, one loopback probe, because
/// Windows does not reliably loop a `255.255.255.255` broadcast back to a
/// socket bound on the same host) and collects every reply seen within
/// [timeout], de-duplicated by device identifier. When broadcast is blocked the
/// call still returns an empty list instead of throwing: the UI decides whether
/// to fall back to manual machine-code entry.
Future<List<DiscoveredDevice>> discoverLanDevices({
  Duration timeout = const Duration(milliseconds: defaultDiscoveryTimeoutMs),
  int discoveryPort = defaultDiscoveryPort,
  String? selfDeviceId,
  bool probeLoopback = true,
}) async {
  RawDatagramSocket socket;
  try {
    socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
  } on SocketException catch (error) {
    throw DiscoveryException(
      'could not bind discovery socket: ${error.message}',
      error,
    );
  }
  try {
    socket.broadcastEnabled = true;
  } on SocketException {
    // Broadcast disabled: keep going, the loopback probe may still answer.
  }
  final Map<String, DiscoveredDevice> found = <String, DiscoveredDevice>{};
  final StreamSubscription<RawSocketEvent> subscription = socket.listen(
    (RawSocketEvent event) {
      if (event != RawSocketEvent.read) {
        return;
      }
      _drain(socket, (Datagram datagram) {
        final DiscoveredDevice? device = _parseReply(datagram);
        if (device == null) {
          return;
        }
        if (selfDeviceId != null && device.deviceId == selfDeviceId) {
          return;
        }
        found.putIfAbsent(device.deviceId, () => device);
      });
    },
    onError: (Object error) {
      // ICMP unreachable replies must not turn discovery into a failure.
    },
  );
  final Uint8List probe = Uint8List.fromList(
    utf8.encode(
      jsonEncode(DiscoveryRequest(nonce: randomNonceHex()).toJson()),
    ),
  );
  try {
    _sendProbe(socket, probe, InternetAddress(broadcastAddress), discoveryPort);
    if (probeLoopback) {
      _sendProbe(socket, probe, InternetAddress.loopbackIPv4, discoveryPort);
    }
    await Future<void>.delayed(timeout);
  } finally {
    await subscription.cancel();
    socket.close();
  }
  return found.values.toList(growable: false);
}

/// Empties every datagram already queued on [socket].
///
/// A `RawDatagramSocket` may coalesce several datagrams into a single `read`
/// event, so calling `receive()` once per event silently drops replies. Measured
/// on Windows: three replies sent back to back arrive as one event, so one
/// `receive()` per event loses two of them.
void _drain(RawDatagramSocket socket, void Function(Datagram) onDatagram) {
  Datagram? datagram;
  try {
    datagram = socket.receive();
  } on SocketException {
    return;
  }
  while (datagram != null) {
    onDatagram(datagram);
    try {
      datagram = socket.receive();
    } on SocketException {
      return;
    }
  }
}

void _sendProbe(
  RawDatagramSocket socket,
  Uint8List probe,
  InternetAddress target,
  int port,
) {
  try {
    socket.send(probe, target, port);
  } on SocketException {
    // Broadcast may be forbidden on this interface; the timeout still applies.
  }
}

DiscoveredDevice? _parseReply(Datagram datagram) {
  DiscoveryResponse response;
  try {
    final Object? decoded = jsonDecode(utf8.decode(datagram.data));
    if (decoded is! Map) {
      return null;
    }
    response = DiscoveryResponse.fromJson(_stringKeyed(decoded));
  } on FormatException {
    return null;
  }
  if (response.deviceId.isEmpty) {
    return null;
  }
  if (response.protocolVersion != protocolVersion) {
    return null;
  }
  return DiscoveredDevice(
    deviceId: response.deviceId,
    machineCode: response.machineCode,
    displayName: response.displayName,
    httpPort: response.httpPort,
    address: datagram.address.address,
    protocolVersion: response.protocolVersion,
  );
}

Map<String, Object?> _stringKeyed(Map<Object?, Object?> source) {
  return source.map(
    (Object? key, Object? value) =>
        MapEntry<String, Object?>(key.toString(), value),
  );
}