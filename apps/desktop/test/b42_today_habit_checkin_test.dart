// =============================================================================
// B42 · 第 3 组：日志页右栏打卡 + 主区「今日打卡」回写标记
// =============================================================================
// 口径（`docs\b42-plan.md` C1 / C2 / C4）：
//   - 右栏每行 = 进度文案 + 「打卡」+（已完成时）「撤销」，都走增量 API；
//   - 进度文案逐字 `N/M 日` / `N/M 周`（分子分母之间无空格，分母与单位一个空格）；
//   - 打卡按钮**不在** `Draggable` 里，`overview-habit-<id>` 的拖拽起点不被抢；
//   - 主区标记只读打卡流，右栏写完 → 主区立刻回显（同一数据源，非第二写入点）。
//
// 判别性：断言读**仓储回读计数**与 `Text.data` 原文，不靠「控件存在即通过」。
// =============================================================================
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/pages/habit_manager_page.dart';
import 'package:fluxlog/src/pages/today_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/providers_p1.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'l10n_harness.dart';

/// 固定「今天」= 2026-11-09（周一）。
const String _today = '2026-11-09';

final class _Harness {
  _Harness._(this.container, this.repos, this.db);

  final ProviderContainer container;
  final FluxLogRepositories repos;
  final FluxLogDatabase db;

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b42-b2-today-checkin-test',
    );
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
      ],
    );
    // 选中日直接推到「今天」，不依赖 `StateProvider` 的默认值。
    container.read(selectedDateProvider.notifier).state = _today;
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(container, repos, db);
  }

  /// 直接落一条习惯（无频次 ⇒ 日口径、目标 1）。
  Future<String> addHabit(String name) {
    return repos.habit.createHabit(name: name, startDate: '2026-11-01');
  }

  /// 挂右栏「习惯」面板（`app.dart` 的第二栏内容体，无参）。
  Future<void> mountRail(WidgetTester tester) {
    return tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: l10nScope(
          MaterialApp(
            theme: AppTheme.light(DensityProfile.comfortable),
            home: const Scaffold(
              body: SingleChildScrollView(child: HabitOverviewPanel()),
            ),
          ),
        ),
      ),
    );
  }

  /// 挂今日页正文（主区，含 `_TodayHabitMarks`）。
  Future<void> mountTodayPage(WidgetTester tester) {
    return tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: l10nScope(
          MaterialApp(
            theme: AppTheme.light(DensityProfile.comfortable),
            home: const Scaffold(body: TodayPage()),
          ),
        ),
      ),
    );
  }
}

void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1600, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
  );
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
}

Future<void> _flushTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1));
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await tester.pump();
}

Key _key(String value) => ValueKey<String>(value);

String? _textOf(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(_key(key))).data;

void main() {
  group('B42 日志页右栏打卡', () {
    testWidgets('打卡 +1、撤销 -1，进度文案逐字 N/M 日', (WidgetTester tester) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      final String habitId = await harness.addHabit('晨读');
      await harness.repos.dayLog.ensureByDate(_today);
      await harness.mountRail(tester);
      await _settle(tester);

      // 打卡按钮不在 Draggable 内：拖拽起点 key 仍然独立存在。
      expect(find.byKey(_key('overview-habit-$habitId')), findsOneWidget);
      expect(_textOf(tester, 'today-habit-progress-$habitId'), '0/1 日');
      expect(
        find.byKey(_key('today-habit-checkin-$habitId')),
        findsOneWidget,
      );
      expect(
        find.byKey(_key('today-habit-checkin-undo-$habitId')),
        findsNothing,
        reason: '没打卡时不该出现撤销',
      );

      await tester.tap(find.byKey(_key('today-habit-checkin-$habitId')));
      await _settle(tester);

      expect(
        await harness.repos.habit.checkinCount(habitId: habitId, date: _today),
        1,
      );
      expect(_textOf(tester, 'today-habit-progress-$habitId'), '1/1 日');
      expect(
        find.byKey(_key('today-habit-checkin-undo-$habitId')),
        findsOneWidget,
        reason: '已有计数时必须给出撤销入口',
      );

      await tester.tap(find.byKey(_key('today-habit-checkin-undo-$habitId')));
      await _settle(tester);

      expect(
        await harness.repos.habit.checkinCount(habitId: habitId, date: _today),
        0,
      );
      expect(_textOf(tester, 'today-habit-progress-$habitId'), '0/1 日');

      await _flushTimers(tester);
    });

    testWidgets('周频习惯的右栏进度按周口径 N/M 周', (WidgetTester tester) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      final String habitId = await harness.repos.habit.createHabit(
        name: '晨跑',
        frequencyUnit: HabitFrequencyUnit.week,
        frequencyTimes: 5,
        startDate: '2026-11-01',
      );
      await harness.repos.dayLog.ensureByDate(_today);
      // 本周（周一起）两笔：11-09 与 11-10。
      await harness.repos.habit.incrementCheckin(
        habitId: habitId,
        date: '2026-11-09',
      );
      await harness.repos.habit.incrementCheckin(
        habitId: habitId,
        date: '2026-11-10',
      );
      await harness.mountRail(tester);
      await _settle(tester);

      expect(_textOf(tester, 'today-habit-progress-$habitId'), '2/5 周');

      // 同一份口径在习惯管理页也成立（两页共用 `habitProgressLabel`）。
      expect(
        habitProgressLabel(
          AppLocalizations.zh,
          const HabitProgress(done: 2, total: 5, weekly: true),
        ),
        '2/5 周',
      );

      await _flushTimers(tester);
    });
  });

  group('B42 主区「今日打卡」回写标记', () {
    testWidgets('没有打卡时零高度，打卡后回显该习惯名', (WidgetTester tester) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      final String habitId = await harness.addHabit('晨读');
      await harness.repos.dayLog.ensureByDate(_today);
      await harness.mountTodayPage(tester);
      await _settle(tester);

      expect(
        find.byKey(_key('today-habit-marks')),
        findsNothing,
        reason: '当天没有已打卡习惯时不得占版面',
      );

      // 右栏 / Ctrl+D 的写入路径：增量写库 + 失效同一份打卡流。
      await harness.repos.habit.incrementCheckin(
        habitId: habitId,
        date: _today,
      );
      harness.container.invalidate(habitCheckinsProvider);
      await _settle(tester);

      expect(find.byKey(_key('today-habit-marks')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(_key('today-habit-mark-$habitId')),
          matching: find.text('晨读'),
        ),
        findsOneWidget,
        reason: '主区标记必须回显刚打卡的习惯名',
      );

      await _flushTimers(tester);
    });
  });
}