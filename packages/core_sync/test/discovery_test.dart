// ignore_for_file: public_member_api_docs
//
// ==== 做什么 / 判据 ====
// 做什么：验证 UDP 局域网发现——responder 起在同机回环，client 广播/回环探测，
//         以及「没人在线」与「同一设备重复应答」两条负控。
// 判据：
//   红 = 有 responder 时发现不到设备 / 字段缺失 / 无 responder 时抛异常而不是
//        返回空列表 / 同一 deviceId 的三条应答没有按 deviceId 去重。
//   绿 = 发现 1 台以上且字段齐全；无 responder 返回空列表；重复应答收敛为 1 条。
// ==== 判据结束 ====

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:core_sync/core_sync.dart';
import 'package:test/test.dart';

void main() {
  DiscoveryResponder? responder;

  tearDown(() async {
    await responder?.stop();
    responder = null;
  });

  test('a running peer is discovered with every field filled in', () async {
    final String machineCode = generateMachineCode(
      'dev-discover',
      utf8.encode('salt'),
    );
    responder = DiscoveryResponder(
      deviceId: 'dev-discover',
      machineCode: machineCode,
      displayName: 'Workstation',
      httpPort: 41338,
      port: 0,
    );
    await responder!.start();

    final List<DiscoveredDevice> found = await discoverLanDevices(
      discoveryPort: responder!.boundPort,
      timeout: const Duration(milliseconds: 3000),
    );

    expect(found, isNotEmpty);
    final DiscoveredDevice device = found.firstWhere(
      (DiscoveredDevice entry) => entry.deviceId == 'dev-discover',
    );
    expect(device.machineCode, machineCode);
    expect(device.displayName, 'Workstation');
    expect(device.httpPort, 41338);
    expect(device.protocolVersion, protocolVersion);
    expect(device.address, isNotEmpty);
  });

  test('when no peer answers discovery returns an empty list', () async {
    responder = DiscoveryResponder(
      deviceId: 'dev-offline',
      machineCode: generateMachineCode('dev-offline', utf8.encode('salt')),
      displayName: 'Offline',
      httpPort: 41338,
      port: 0,
    );
    await responder!.start();
    final int port = responder!.boundPort;
    await responder!.stop();

    final List<DiscoveredDevice> found = await discoverLanDevices(
      discoveryPort: port,
      timeout: const Duration(milliseconds: 400),
    );

    expect(found, isEmpty);
  });

  test('repeated replies from one device collapse by deviceId', () async {
    // The fake peer binds anyIPv4, exactly like DiscoveryResponder does: on
    // Windows a UDP socket bound specifically to 127.0.0.1 receives nothing
    // from a sender bound to 0.0.0.0 (measured: 0 datagrams, vs 2 when bound
    // to anyIPv4). Binding anyIPv4 keeps the fake faithful to a real peer.
    final RawDatagramSocket fake = await RawDatagramSocket.bind(
      InternetAddress.anyIPv4,
      0,
    );
    int probes = 0;
    final StreamSubscription<RawSocketEvent> subscription = fake.listen(
      (RawSocketEvent event) {
        if (event != RawSocketEvent.read) {
          return;
        }
        // A read event coalesces queued datagrams, so drain until empty;
        // one receive() per event would under-count and answer only one probe.
        Datagram? datagram = fake.receive();
        while (datagram != null) {
          probes++;
          final List<Map<String, Object?>> replies = <Map<String, Object?>>[
            DiscoveryResponse(
              deviceId: 'dev-dup',
              machineCode: 'AAAA-BBBB-CCCC-DDDD',
              displayName: 'First answer',
              httpPort: 41338,
            ).toJson(),
            DiscoveryResponse(
              deviceId: 'dev-dup',
              machineCode: 'AAAA-BBBB-CCCC-DDDD',
              displayName: 'Second answer',
              httpPort: 41339,
            ).toJson(),
            DiscoveryResponse(
              deviceId: 'dev-other',
              machineCode: 'EEEE-FFFF-GGGG-HHHH',
              displayName: 'Other device',
              httpPort: 41340,
            ).toJson(),
          ];
          for (final Map<String, Object?> reply in replies) {
            fake.send(
              Uint8List.fromList(utf8.encode(jsonEncode(reply))),
              datagram.address,
              datagram.port,
            );
          }
          datagram = fake.receive();
        }
      },
    );

    try {
      final List<DiscoveredDevice> found = await discoverLanDevices(
        discoveryPort: fake.port,
        timeout: const Duration(milliseconds: 3000),
      );

      expect(probes, greaterThan(0), reason: 'the fake peer got no probe');
      expect(
        found.length,
        2,
        reason: 'three replies for two devices must collapse to two entries',
      );
      expect(
        found.where(
          (DiscoveredDevice entry) => entry.deviceId == 'dev-dup',
        ).length,
        1,
      );
    } finally {
      await subscription.cancel();
      fake.close();
    }
  });
}