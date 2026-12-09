// apps/desktop/test/mobile_sync_tab_test.dart
//
// B69 W3-C2 判别性测试。锁八件事：
//  1. 空态：标题在、没有已配对设备提示、没有状态卡、`立即同步` 禁用；
//  2. 扫描命中 ⇒ 设备卡出现，点一下把机器码填进输入框；
//  3. 扫描为空 / 扫描抛错 各有独立文案（不把异常 toString 怼到界面）；
//  4. 机器码格式非法时不调用配对（本地先挡）；
//  5. 没选设备时提示「先选电脑」，也不调用配对；
//  6. 配对失败按 error code 分别成文案（口令错 / 机器码错 / 版本不兼容）；
//  7. 立即同步成功 ⇒ 状态行显示应用条数 + 上次同步；失败 ⇒ 失败文案、结构不变；
//  8. 411 dp × 200% 字号不 `RenderFlex overflowed`。
//
// 判别性（把判据反向实现，对应用例必红）：
//  * 扫描结果恒空 ⇒ 用例 2 红；
//  * 扫描异常走 `toString()` ⇒ 用例 3 红；
//  * 格式校验放到配对之后 ⇒ 用例 4 红；
//  * 配对失败统一成一条文案 ⇒ 用例 6 红；
//  * 同步只 setState 不落库/不调注入 ⇒ 用例 7 红；
//  * 页面里写死高度 ⇒ 用例 8 红。
//
// 全部四个外部依赖都由构造函数注入假实现 ⇒ 不真发 UDP 广播、不真连 41338、
// 不碰 drift（派工书 §7 硬要求）。
import 'dart:typed_data';

import 'package:core_sync/core_sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/l10n/l10n_scope.dart';
import 'package:fluxlog/src/mobile/mobile_sync_tab.dart';

// ---------------------------------------------------------------------------
// 夹具
// ---------------------------------------------------------------------------

const String _code = 'ABCDEFGHIJKLMNOP';
const String _badFormatText = '机器码应为 16 位字母或数字。';
const String _pickDeviceText = '请先从扫描结果里选一台电脑。';

DiscoveredDevice _device({
  String deviceId = 'dev-1',
  String machineCode = _code,
  String displayName = 'My PC',
  int httpPort = 41338,
  String address = '192.168.1.10',
}) =>
    DiscoveredDevice(
      deviceId: deviceId,
      machineCode: machineCode,
      displayName: displayName,
      httpPort: httpPort,
      address: address,
      protocolVersion: 1,
    );

SyncPeerRow _peer({
  String id = 'peer-1',
  String displayName = 'My PC',
  String machineCode = _code,
  int lastSyncAt = 0,
}) =>
    SyncPeerRow(
      id: id,
      displayName: displayName,
      machineCode: machineCode,
      secretHash: 'hash',
      secretSalt: 'salt',
      transport: 'lan',
      lastHost: '192.168.1.10',
      lastPort: 41338,
      cursorLamport: 0,
      cursorDeviceId: '',
      lastSyncAt: lastSyncAt,
      createdAt: 0,
      updatedAt: 0,
      deletedAt: null,
      originDeviceId: 'self',
      rev: 1,
    );

SyncRunResult _result({int applied = 3}) => SyncRunResult(
      applied: applied,
      conflicts: 0,
      skipped: 0,
      pulled: 0,
      pushed: 0,
      cursor: const SyncCursor(lamport: 0, deviceId: ''),
    );

Widget _app(
  Widget home, {
  AppLanguage language = AppLanguage.zh,
  double textScale = 1.0,
}) =>
    ProviderScope(
      child: L10nScope(
        localizations: AppLocalizations.forLanguage(language),
        child: MaterialApp(
          theme: ThemeData(useMaterial3: true),
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          // 生产里这个 tab 是 `Scaffold.body` 里 `IndexedStack` 的一个 child；
          // 直接挂 MaterialApp 下会缺 `Material` 祖先（TextField / Card 都要它）。
          home: Scaffold(body: home),
        ),
      ),
    );

/// 不用 `pumpAndSettle`：只要页面里还有活流它会挂到超时。
/// 三次 pump 足够覆盖 `Future.microtask` + 一帧 setState。
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
  await tester.pump();
}

Finder _key(String value) => find.byKey(ValueKey<String>(value));

/// 整页是一个 ListView，默认 800×600 视口装不下页尾卡片（懒构建会直接不建）。
/// 要断言页尾元素时先把视口拉高；字号溢出用例自己设 411×844，别用这个。
void _tallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  group('纯函数', () {
    test('normalizeMobileMachineCode 去分组符 + 转大写', () {
      expect(normalizeMobileMachineCode('abcd-efgh ijkl_mnop'), 'ABCDEFGHIJKLMNOP');
      expect(normalizeMobileMachineCode('  ABCD EFGH IJKL MNOP  '), _code);
    });

    test('isValidMobileMachineCode 只认 16 位 base32', () {
      expect(isValidMobileMachineCode('ABCD-EFGH-IJKL-MNOP'), isTrue);
      expect(isValidMobileMachineCode('ABCDEFGHIJKLMNO'), isFalse); // 15 位
      expect(isValidMobileMachineCode('ABCDEFGHIJKLMNOPQ'), isFalse); // 17 位
      expect(isValidMobileMachineCode('ABCDEFGHIJKLMNO1'), isFalse); // 含 1
      expect(isValidMobileMachineCode(''), isFalse);
    });

    test('mobileSyncClock 补零成 HH:mm', () {
      expect(mobileSyncClock(DateTime(2026, 12, 8, 9, 5)), '09:05');
      expect(mobileSyncClock(DateTime(2026, 12, 8, 23, 59)), '23:59');
    });
  });

  group('空态', () {
    testWidgets('没有已配对设备：提示在、状态卡不在、立即同步禁用', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(MobileSyncTab(listPeers: () async => const <SyncPeerRow>[])),
      );
      await _settle(tester);

      expect(find.text('与电脑同步'), findsOneWidget);
      expect(_key('mobile-sync-peers-empty'), findsOneWidget);
      expect(_key('mobile-sync-status'), findsNothing);
      expect(_key('mobile-sync-error'), findsNothing);

      final FilledButton now = tester.widget<FilledButton>(_key('mobile-sync-now'));
      expect(now.onPressed, isNull, reason: '没有已配对设备时不能点立即同步');
    });
  });

  group('扫描', () {
    testWidgets('扫描命中：设备卡出现，点一下把机器码填进输入框', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          MobileSyncTab(
            listPeers: () async => const <SyncPeerRow>[],
            scan: ({Duration? timeout}) async => <DiscoveredDevice>[_device()],
          ),
        ),
      );
      await _settle(tester);
      await tester.tap(_key('mobile-sync-scan'));
      await _settle(tester);

      expect(_key('mobile-sync-device-dev-1'), findsOneWidget);
      expect(find.text('My PC'), findsOneWidget);

      await tester.tap(_key('mobile-sync-device-dev-1'));
      await _settle(tester);

      final TextField code =
          tester.widget<TextField>(_key('mobile-sync-machine-code'));
      expect(code.controller!.text, _code);
    });

    testWidgets('扫描为空：给「没发现电脑」文案', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          MobileSyncTab(
            listPeers: () async => const <SyncPeerRow>[],
            scan: ({Duration? timeout}) async => const <DiscoveredDevice>[],
          ),
        ),
      );
      await _settle(tester);
      await tester.tap(_key('mobile-sync-scan'));
      await _settle(tester);

      expect(_key('mobile-sync-empty'), findsOneWidget);
      expect(_key('mobile-sync-scan-error'), findsNothing);
    });

    testWidgets('扫描抛错：给失败文案，不出现异常字符串', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          MobileSyncTab(
            listPeers: () async => const <SyncPeerRow>[],
            scan: ({Duration? timeout}) async => throw StateError('socket closed'),
          ),
        ),
      );
      await _settle(tester);
      await tester.tap(_key('mobile-sync-scan'));
      await _settle(tester);

      expect(_key('mobile-sync-scan-error'), findsOneWidget);
      expect(find.textContaining('socket closed'), findsNothing);
      expect(_key('mobile-sync-empty'), findsNothing);
    });
  });

  group('配对', () {
    testWidgets('机器码格式非法：本地先挡，不调用配对', (WidgetTester tester) async {
      int pairCalls = 0;
      await tester.pumpWidget(
        _app(
          MobileSyncTab(
            listPeers: () async => const <SyncPeerRow>[],
            pair: ({
              required String host,
              required int port,
              required String machineCode,
              required String password,
              required String displayName,
            }) async {
              pairCalls++;
              return PairOutcome(peer: _peer(), sessionKey: Uint8List(0));
            },
          ),
        ),
      );
      await _settle(tester);
      await tester.enterText(_key('mobile-sync-machine-code'), 'ABC');
      await tester.tap(_key('mobile-sync-pair'));
      await _settle(tester);

      expect(pairCalls, 0);
      expect(find.text(_badFormatText), findsOneWidget);
    });

    testWidgets('没选设备：提示先选电脑，不调用配对', (WidgetTester tester) async {
      int pairCalls = 0;
      await tester.pumpWidget(
        _app(
          MobileSyncTab(
            listPeers: () async => const <SyncPeerRow>[],
            pair: ({
              required String host,
              required int port,
              required String machineCode,
              required String password,
              required String displayName,
            }) async {
              pairCalls++;
              return PairOutcome(peer: _peer(), sessionKey: Uint8List(0));
            },
          ),
        ),
      );
      await _settle(tester);
      await tester.enterText(_key('mobile-sync-machine-code'), _code);
      await tester.tap(_key('mobile-sync-pair'));
      await _settle(tester);

      expect(pairCalls, 0);
      expect(find.text(_pickDeviceText), findsOneWidget);
    });

    testWidgets('配对成功：已配对列表与状态卡出现，参数按规范化后的机器码传', (WidgetTester tester) async {
      _tallView(tester);
      final List<SyncPeerRow> peers = <SyncPeerRow>[];
      String? sentCode;
      String? sentHost;
      int? sentPort;
      await tester.pumpWidget(
        _app(
          MobileSyncTab(
            listPeers: () async => List<SyncPeerRow>.of(peers),
            scan: ({Duration? timeout}) async => <DiscoveredDevice>[_device()],
            pair: ({
              required String host,
              required int port,
              required String machineCode,
              required String password,
              required String displayName,
            }) async {
              sentHost = host;
              sentPort = port;
              sentCode = machineCode;
              final SyncPeerRow peer = _peer();
              peers.add(peer);
              return PairOutcome(peer: peer, sessionKey: Uint8List(0));
            },
          ),
        ),
      );
      await _settle(tester);

      await tester.tap(_key('mobile-sync-scan'));
      await _settle(tester);
      await tester.tap(_key('mobile-sync-device-dev-1'));
      await _settle(tester);
      await tester.enterText(_key('mobile-sync-password'), 'secret');
      await tester.tap(_key('mobile-sync-pair'));
      await _settle(tester);

      expect(_key('mobile-sync-pair-error'), findsNothing);
      expect(_key('mobile-sync-peer-peer-1'), findsOneWidget);
      expect(_key('mobile-sync-status'), findsOneWidget);
      expect(_key('mobile-sync-status-last'), findsOneWidget);
      expect(find.text('还没有同步过'), findsOneWidget);
      expect(sentCode, _code);
      expect(sentHost, '192.168.1.10');
      expect(sentPort, 41338);
    });

    testWidgets('配对失败：口令错 / 机器码错 / 版本不兼容 各自成文案', (WidgetTester tester) async {
      Future<void> run(String errorCode, String expected) async {
        await tester.pumpWidget(
          _app(
            MobileSyncTab(
              key: UniqueKey(),
              listPeers: () async => const <SyncPeerRow>[],
              scan: ({Duration? timeout}) async => <DiscoveredDevice>[_device()],
              pair: ({
                required String host,
                required int port,
                required String machineCode,
                required String password,
                required String displayName,
              }) async =>
                  throw PairingException(errorCode, 'boom'),
            ),
          ),
        );
        await _settle(tester);
        await tester.tap(_key('mobile-sync-scan'));
        await _settle(tester);
        await tester.tap(_key('mobile-sync-device-dev-1'));
        await _settle(tester);
        await tester.tap(_key('mobile-sync-pair'));
        await _settle(tester);

        expect(_key('mobile-sync-pair-error'), findsOneWidget, reason: errorCode);
        expect(find.text(expected), findsOneWidget, reason: errorCode);
        expect(find.textContaining('boom'), findsNothing, reason: errorCode);
      }

      await run(SyncErrorCodes.badPassword, '口令不正确。');
      await run(SyncErrorCodes.badMachineCode, '这台电脑不认这个机器码。');
      await run(SyncErrorCodes.badVersion, '两端版本不兼容，请都升级后再试。');
    });
  });

  group('立即同步', () {
    testWidgets('同步成功：状态行显示应用条数与上次同步，失败文案不出现', (WidgetTester tester) async {
      int runs = 0;
      _tallView(tester);
      await tester.pumpWidget(
        _app(
          MobileSyncTab(
            listPeers: () async => <SyncPeerRow>[_peer()],
            runSync: (SyncPeerRow peer) async {
              runs++;
              return _result(applied: 3);
            },
          ),
        ),
      );
      await _settle(tester);

      await tester.tap(_key('mobile-sync-now'));
      await _settle(tester);

      expect(runs, 1);
      expect(find.text('本次应用 3 条'), findsOneWidget);
      // 已配对卡的副标题也带「上次同步」，所以是 findsWidgets 而不是 findsOneWidget。
      expect(find.textContaining('上次同步'), findsWidgets);
      expect(_key('mobile-sync-error'), findsNothing);
    });

    testWidgets('同步失败：只有失败文案，页面结构不变', (WidgetTester tester) async {
      _tallView(tester);
      await tester.pumpWidget(
        _app(
          MobileSyncTab(
            listPeers: () async => <SyncPeerRow>[_peer()],
            runSync: (SyncPeerRow peer) async => throw StateError('peer offline'),
          ),
        ),
      );
      await _settle(tester);

      await tester.tap(_key('mobile-sync-now'));
      await _settle(tester);

      expect(_key('mobile-sync-error'), findsOneWidget);
      expect(find.textContaining('peer offline'), findsNothing);
      // 结构不变：状态卡与已配对卡仍然在。
      expect(_key('mobile-sync-status'), findsOneWidget);
      expect(_key('mobile-sync-peer-peer-1'), findsOneWidget);
    });
  });

  group('双语与字号', () {
    testWidgets('英文语种走英文文案', (WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          MobileSyncTab(listPeers: () async => const <SyncPeerRow>[]),
          language: AppLanguage.en,
        ),
      );
      await _settle(tester);

      expect(find.text('Sync with desktop'), findsOneWidget);
      expect(find.text('Scan'), findsOneWidget);
      expect(find.text('与电脑同步'), findsNothing);
    });

    testWidgets('411 dp × 200% 字号不溢出', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(411, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _app(
          MobileSyncTab(
            listPeers: () async => <SyncPeerRow>[_peer()],
            scan: ({Duration? timeout}) async => <DiscoveredDevice>[_device()],
          ),
          textScale: 2.0,
        ),
      );
      await _settle(tester);
      await tester.tap(_key('mobile-sync-scan'));
      await _settle(tester);

      // 页尾的卡片在 411 dp 下已滚出视口（ListView 懒构建），这里只判不溢出。
      expect(tester.takeException(), isNull);
    });
  });
}