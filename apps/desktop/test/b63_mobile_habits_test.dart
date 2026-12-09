// apps/desktop/test/b63_mobile_habits_test.dart
//
// B63 W3 判别性测试：底栏改版 + 习惯页。
//
// 锁五件事：
//  1. 底栏恰好是 today / habits / learning / todo / more 五项，且水平顺序与
//     `kMobileTabIds` 逐字一致（records / capture 已退出底栏，键必须消失）；
//  2. 习惯页勾选真写库：勾选 ⇒ `done` + `value 1`；再点 ⇒ **计数减到 0**
//     （`decrementCheckinAndBackfill`，PC 的取消口径；B63 W4b 起不再写 `skip`，
//     `skip` 的语义是「今天不做、不断连击」，与取消勾选不是一回事）；
//  3. 「管理习惯」打开的是 B61 的同一个 `MobileHabitManagerSheet`，不复制表单；
//  4. 没有今日排程习惯时显示仓储空提示，不留白屏；
//  5. 411 dp × 200% 字号下切到习惯页不出 `RenderFlex overflowed`。
//
// 判别性（把判据反向实现，对应用例必红）：
//  * 底栏顺序与 `kMobileTabIds` 不一致 ⇒ 用例 1 红；
//  * 打卡只 setState 不写库 ⇒ 用例 2 红；
//  * 管理入口换成自建表单 ⇒ 用例 3 红；
//  * 空态留白 ⇒ 用例 4 红；写死高度 ⇒ 用例 5 红。
//
// 夹具照抄 b59 / b60 / b61：内存 drift 库 + ProviderContainer 覆盖 + 真仓储；
// 禁用 `pumpAndSettle`（drift 活流会挂到超时），统一用 `_settle`。
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/l10n/l10n_scope.dart';
import 'package:fluxlog/src/mobile/mobile_data.dart';
import 'package:fluxlog/src/mobile/mobile_home.dart';
import 'package:fluxlog/src/mobile/mobile_strings.dart';
import 'package:fluxlog/src/mobile_shell.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// 固定「今天」，与 `todayProvider` 的覆盖同一天。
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
      deviceId: 'b63-mobile-habits-test',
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

Future<void> _pumpHome(WidgetTester tester, _Harness harness) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: harness.container,
      child: _app(const MobileShellHome()),
    ),
  );
}

/// 等真库流回来（禁用 `pumpAndSettle`：drift 的活流会把它挂到超时）。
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

Finder _key(String value) => find.byKey(ValueKey<String>(value));

/// 点一个可能在滚动容器里、当前不在可视区的控件。
Future<void> _tapKey(WidgetTester tester, String key) async {
  final Finder finder = _key(key);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
}

/// 等一个模态路由（bottom sheet / dialog）的过场动画走完。
Future<void> _settleRoute(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

/// 造一条真库习惯（起算日 = 今天 ⇒ 今日排程里有它），返回 id。
Future<String> _seedHabit(WidgetTester tester, _Harness harness) async {
  await tester.runAsync(() async {
    await harness.repos.habit.create(name: 'B63 习惯', startDate: _today);
  });
  final List<HabitData> habits = await tester.runAsync(
        () => harness.repos.habit.listScheduledFor(_today),
      ) ??
      <HabitData>[];
  return habits.single.id;
}

void main() {
  group('B63 W3 底栏改版', () {
    testWidgets('六 tab 键集合 + 水平顺序 = kMobileTabIds；记录/记一条已退出', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      await _pumpHome(tester, harness);
      await _settle(tester);

      expect(
        kMobileTabIds,
        <String>['today', 'habits', 'learning', 'todo', 'sync', 'more'],
      );

      double lastX = -1;
      for (final String id in kMobileTabIds) {
        final Finder tab = _key('mobile-tab-$id');
        expect(tab, findsOneWidget, reason: '底栏缺 $id');
        final double x = tester.getTopLeft(tab).dx;
        expect(x, greaterThan(lastX), reason: '$id 的水平位置不符合顺序');
        lastX = x;
      }

      // 退出底栏的两个键必须真的消失（防「只加不减」）。
      expect(_key('mobile-tab-records'), findsNothing);
      expect(_key('mobile-tab-capture'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('没有今日排程习惯时显示空提示', (WidgetTester tester) async {
      final _Harness harness = _Harness.create();
      final AppLocalizations t = AppLocalizations.forLanguage(AppLanguage.zh);
      await _pumpHome(tester, harness);
      await _settle(tester);

      await _tapKey(tester, 'mobile-tab-habits');
      await _settle(tester);

      expect(find.text(t.mobileHabitEmpty), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('B63 W3 习惯页', () {
    testWidgets('勾选写库 done/value 1，再点计数减到 0（decrement 口径）', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      final String habitId = await _seedHabit(tester, harness);

      await _pumpHome(tester, harness);
      await _settle(tester);
      await _tapKey(tester, 'mobile-tab-habits');
      await _settle(tester);

      expect(find.text('B63 习惯'), findsWidgets);
      final String checkboxKey = 'mobile-habits-checkin-$habitId';
      expect(tester.widget<Checkbox>(_key(checkboxKey)).value, isFalse);

      await _tapKey(tester, checkboxKey);
      await _settle(tester);

      final HabitCheckinData? doneRow = await tester.runAsync<HabitCheckinData?>(
        () => harness.repos.habit.findCheckin(habitId, _today),
      );
      expect(doneRow, isNotNull);
      expect(doneRow!.status, CheckinStatus.done.code);
      expect(doneRow.value, 1);
      expect(tester.widget<Checkbox>(_key(checkboxKey)).value, isTrue);

      // 再点一次：走 `decrementCheckinAndBackfill`（计数减一），不是写 `skip`。
      // 仓储保留那一行、`status` 不变（`value` 归零，`status` 仍是 `done`）。
      await _tapKey(tester, checkboxKey);
      await _settle(tester);

      final HabitCheckinData? zeroRow = await tester.runAsync<HabitCheckinData?>(
        () => harness.repos.habit.findCheckin(habitId, _today),
      );
      expect(zeroRow, isNotNull);
      expect(zeroRow!.status, CheckinStatus.done.code);
      expect(zeroRow.value, 0);
      expect(tester.widget<Checkbox>(_key(checkboxKey)).value, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('管理入口打开 MobileHabitManagerSheet', (WidgetTester tester) async {
      final _Harness harness = _Harness.create();
      await _seedHabit(tester, harness);

      await _pumpHome(tester, harness);
      await _settle(tester);
      await _tapKey(tester, 'mobile-tab-habits');
      await _settle(tester);

      await _tapKey(tester, 'mobile-habits-manage');
      await _settleRoute(tester);
      await _settle(tester);

      expect(find.byType(MobileHabitManagerSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('411 dp × 200% 字号切到习惯页不溢出', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      await _seedHabit(tester, harness);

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

      await tester.tap(_key('mobile-tab-habits'));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });
}
