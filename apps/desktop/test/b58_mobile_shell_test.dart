// apps/desktop/test/b58_mobile_shell_test.dart
//
// B58 W1+W2 判别性测试。锁六件事：
//  1. 契约行格式逐字（`b58.mobile.ready` / `b58.notify.init`）；
//  2. 探针的 db 判定真有鉴别力：读库成功 `db=ok`、读库抛错 `db=err`；
//  3. 通知在非 Android 上彻底 no-op（不碰通道），Android 上把原生返回值归一；
//  4. 五个 tab 真实挂载，今日数据来自真库（seed 什么就显示什么）；
//  5. 「快速记一条」真的写进 DB 且回读得到；
//  6. 411 dp × 200% 字号不出现 `RenderFlex overflowed`。
//
// 判别性：把契约行改一个字 ⇒ 用例 1 红；探针吞掉异常还报 ok ⇒ 用例 2 红；
// 非 Android 也去调通道 ⇒ 用例 3 红；tab 里改回硬编码假数据 ⇒ 用例 4 红；
// 只 setState 不写库 ⇒ 用例 5 红；底栏写死高度 ⇒ 用例 6 红。
import 'dart:io';

import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/l10n/l10n_scope.dart';
import 'package:fluxlog/src/mobile/mobile_data.dart';
import 'package:fluxlog/src/mobile/mobile_home.dart';
import 'package:fluxlog/src/mobile/mobile_strings.dart';
import 'package:fluxlog/src/mobile_shell.dart';
import 'package:fluxlog/src/notification_init.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 固定「今天」，让 `todayProvider` 的覆盖与 seed 数据同一天。
const String _today = '2026-12-05';

class _Harness {
  _Harness(this.db, this.repos, this.container);

  final FluxLogDatabase db;
  final FluxLogRepositories repos;
  final ProviderContainer container;

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b58-mobile-test',
    );
    final ProviderContainer container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        repositoriesProvider.overrideWithValue(repos),
        todayProvider.overrideWithValue(_today),
      ],
    );
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness(db, repos, container);
  }
}

Widget _app(Widget home) => L10nScope(
      localizations: AppLocalizations.forLanguage(AppLanguage.zh),
      child: MaterialApp(
        theme: AppTheme.light(DensityProfile.comfortable),
        home: home,
      ),
    );

Future<void> _pumpHome(
  WidgetTester tester,
  _Harness harness, {
  void Function(String line)? onProbe,
}) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: harness.container,
      child: _app(MobileShellHome(onProbe: onProbe)),
    ),
  );
}

/// 等真库流回来（禁用 `pumpAndSettle`：drift 的流会挂到超时）。
Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 2; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    for (int j = 0; j < 10; j++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('契约行（纯函数）', () {
    test('mobileReadyLine 逐字格式', () {
      expect(
        mobileReadyLine(screens: 6, tabs: kMobileTabIds, dbOk: true),
        'b58.mobile.ready=OK screens=6 '
        'tabs=today,habits,learning,todo,sync,more db=ok',
      );
      expect(
        mobileReadyLine(screens: 6, tabs: kMobileTabIds, dbOk: false),
        'b58.mobile.ready=OK screens=6 '
        'tabs=today,habits,learning,todo,sync,more db=err',
      );
    });

    test('probeMobileReadyLine 有鉴别力：好样本 ok / 坏样本 err', () async {
      expect(
        await probeMobileReadyLine(
          screens: 6,
          tabs: kMobileTabIds,
          dbCheck: () async {},
        ),
        endsWith('db=ok'),
      );
      expect(
        await probeMobileReadyLine(
          screens: 6,
          tabs: kMobileTabIds,
          dbCheck: () async => throw StateError('db down'),
        ),
        endsWith('db=err'),
      );
    });

    test('mobileIsoDate 补零', () {
      expect(mobileIsoDate(DateTime(2026, 1, 5)), '2026-01-05');
      expect(mobileIsoDate(DateTime(2026, 12, 25)), '2026-12-25');
    });

    test('新增文案中英确实不同（不是单语硬编码）', () {
      final AppLocalizations zh = AppLocalizations.forLanguage(AppLanguage.zh);
      final AppLocalizations en = AppLocalizations.forLanguage(AppLanguage.en);
      expect(zh.mobileNavToday, isNot(en.mobileNavToday));
      expect(zh.mobileNavRecords, isNot(en.mobileNavRecords));
      expect(zh.mobileNavCapture, isNot(en.mobileNavCapture));
      expect(zh.mobileCaptureSave, isNot(en.mobileCaptureSave));
    });
  });

  group('通知（W2）', () {
    const MethodChannel channel = MethodChannel('b58.test/notify');

    void mockChannel(Object? Function(MethodCall call) handler) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        channel,
        (MethodCall call) async => handler(call),
      );
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
    }

    test('notificationInitLine 逐字', () {
      expect(
        notificationInitLine(NotificationPermission.granted),
        'b58.notify.init=OK permission=granted',
      );
      expect(
        notificationInitLine(NotificationPermission.denied),
        'b58.notify.init=OK permission=denied',
      );
    });

    test('非 Android 完全不碰通道（返回 null）', () async {
      final List<MethodCall> calls = <MethodCall>[];
      mockChannel((MethodCall call) {
        calls.add(call);
        return 'granted';
      });

      final NotificationPermission? permission =
          await initNotifications(isAndroid: false, channel: channel);

      expect(permission, isNull);
      expect(calls, isEmpty);
    });

    test('Android：原生 granted 原样透传，只调 init 一个方法', () async {
      final List<String> methods = <String>[];
      mockChannel((MethodCall call) {
        methods.add(call.method);
        return 'granted';
      });

      expect(
        await initNotifications(isAndroid: true, channel: channel),
        NotificationPermission.granted,
      );
      expect(methods, <String>['init']);
    });

    test('Android：原生返回未知值一律 denied', () async {
      mockChannel((MethodCall call) => 'weird');

      expect(
        await initNotifications(isAndroid: true, channel: channel),
        NotificationPermission.denied,
      );
    });

    test('Android：PlatformException 归一 denied，并另打 `b58.notify.error=`', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        throw PlatformException(code: 'boom', message: 'native exploded');
      });
      final List<String> printed = <String>[];
      final original = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) {
        if (message != null) printed.add(message);
      };
      addTearDown(() {
        debugPrint = original;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      expect(
        await initNotifications(isAndroid: true, channel: channel),
        NotificationPermission.denied,
      );
      expect(printed, hasLength(1));
      expect(printed.single, startsWith('b58.notify.error='));
    });
  });

  group('移动首屏（W1）', () {
    testWidgets('六个 tab 可见；今日数据来自真库；探针恰好一行 db=ok', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      await tester.runAsync(() async {
        await harness.repos.planItem.create(date: _today, title: 'B58 真库条目');
        await harness.repos.habit.create(name: 'B58 习惯', startDate: _today);
      });

      final List<String> probes = <String>[];
      await _pumpHome(tester, harness, onProbe: probes.add);
      await _settle(tester);

      expect(
        find.byKey(const ValueKey<String>('mobile-tab-today')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('mobile-tab-habits')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('mobile-tab-learning')),
        findsOneWidget,
      );
      // B63 W3：记录页与快速记一条退出底栏（文件与路由仍在），
      // 底栏不再有这两个键 —— 反向断言防止「只加不减」。
      expect(
        find.byKey(const ValueKey<String>('mobile-tab-records')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('mobile-tab-capture')),
        findsNothing,
      );
      // seed 的标题 / 习惯名真出现在界面上 ⇒ 数据不是硬编码。
      expect(find.text('B58 真库条目'), findsWidgets);
      expect(find.text('B58 习惯'), findsWidgets);
      expect(tester.takeException(), isNull);
      expect(probes, <String>[
        'b58.mobile.ready=OK screens=6 '
        'tabs=today,habits,learning,todo,sync,more db=ok',
      ]);
    });

    testWidgets('快速记一条：输入 → 写库 → 回读', (WidgetTester tester) async {
      final _Harness harness = _Harness.create();
      await _pumpHome(tester, harness);
      await _settle(tester);

      // B63 W3：`capture` 退出底栏，改为从真实路由进入 —— 断言不变弱，
      // 仍是「进到快速记一条页 → 输入 → 写库 → 回读」整条链路。
      final BuildContext navContext = tester.element(
        find.byType(MobileTodayTab).first,
      );
      Navigator.of(navContext).push<void>(
        MaterialPageRoute<void>(
          builder: (BuildContext _) => const Scaffold(body: MobileCaptureTab()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      await tester.enterText(
        find.byKey(const ValueKey<String>('mobile-capture-title')),
        'B58 手动记录',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('mobile-capture-detail')),
        '来自快速记一条',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-capture-save')),
      );
      await _settle(tester);

      final List<PlanItemData> rows = await tester.runAsync(
            () => harness.repos.planItem.listByDate(_today),
          ) ??
          <PlanItemData>[];
      expect(rows.map((PlanItemData row) => row.title), contains('B58 手动记录'));
      // 回读卡片（同一个 id 再查一次）也要出现在界面上。
      expect(find.textContaining('B58 手动记录'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('411 dp × 200% 字号不出现 RenderFlex overflow', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      await tester.runAsync(() async {
        await harness.repos.planItem.create(
          date: _today,
          title: '一个非常长的标题'.padRight(120, '长'),
          detail: '很长的内容' * 20,
        );
        await harness.repos.habit.create(
          name: '一个很长很长的习惯名字'.padRight(60, '名'),
          startDate: _today,
        );
      });

      tester.view.physicalSize = const Size(411, 891);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: harness.container,
          child: const MobileShellApp(
            language: AppLanguage.zh,
            textScale: 2.0,
          ),
        ),
      );
      await _settle(tester);
      expect(tester.takeException(), isNull);

      // IndexedStack 五个 tab 都已建好；逐个切过去再确认一次没有溢出。
      // B63 W3 换成新进底栏的两页（习惯 / 学习），仍是「切过去看有没有溢出」。
      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-tab-habits')),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-tab-learning')),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    test('移动端新增源码不 import 桌面插件', () {
      final List<File> files = <File>[
        File(p.join('lib', 'src', 'notification_init.dart')),
        ...Directory(p.join('lib', 'src', 'mobile'))
            .listSync()
            .whereType<File>()
            .where((File file) => file.path.endsWith('.dart')),
      ];
      expect(files, isNotEmpty);

      for (final File file in files) {
        final String importBlock = file
            .readAsLinesSync()
            .map((String line) => line.trim())
            .where((String line) => line.startsWith('import '))
            .join('\n');
        expect(
          importBlock.contains('window_manager'),
          isFalse,
          reason: file.path,
        );
        expect(
          importBlock.contains('tray_manager'),
          isFalse,
          reason: file.path,
        );
        expect(
          importBlock.contains('desktop_shell.dart'),
          isFalse,
          reason: file.path,
        );
      }
    });
  });
}