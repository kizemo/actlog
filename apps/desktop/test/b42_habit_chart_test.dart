// =============================================================================
// B42 · 第 2 组：习惯图谱「完成记录 → 习惯记录」+ 逐习惯分桶 + 达标两色
// =============================================================================
// 口径（`docs\b42-plan.md` C3）：
//   - 标题「习惯记录」，图例（习惯名 + 分桶单位）在**图的上方**；
//   - 桶宽逐习惯决：`frequencyUnit == week` ⇒ 7 天桶（周一起点）；
//     日频 / 月频 / 未设频次 ⇒ 1 天桶（`null` 与 `month` 退化为「日」）；
//   - 桶内把 `done` 打卡的次数求和，`>= frequencyTimes` 记达标；
//   - 达标 / 未达标用**既有 token** 两色区分（不新造色板）。
//
// 判别性：桶数、桶内累计、`met`、退化口径全部读 `buildHabitChartSeries`
// 的公开字段；图例位置读真实几何（`legend.bottom <= plot.top`），不是「控件在即过」。
// =============================================================================
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:fluxlog/src/theme/theme_tokens.dart';
import 'package:fluxlog/src/widgets/habits/habit_completion_chart.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const String _end = '2026-11-15'; // 周日，保证最后一个周桶是完整的 11-09..11-15
const int _rangeDays = 30; // 区间首日 2026-10-17

/// 一个习惯在折线序列里的定位结果。
HabitChartSeries _line(List<HabitChartSeries> series, String habitId) =>
    series.firstWhere(
      (HabitChartSeries line) => line.habitId == habitId,
      orElse: () => throw StateError('缺少习惯 $habitId 的折线'),
    );

/// 达标 / 未达标图例色块的实际颜色。
Color _swatch(WidgetTester tester, String legendId) {
  final Finder swatch = find.descendant(
    of: find.byKey(ValueKey<String>('habit-chart-legend-$legendId')),
    matching: find.byType(Container),
  );
  expect(swatch, findsOneWidget, reason: '$legendId 图例必须有色块');
  final Container box = tester.widget<Container>(swatch);
  return (box.decoration! as BoxDecoration).color!;
}

void main() {
  group('B42 折线序列口径（逐习惯分桶）', () {
    test('周频按 7 天桶、日频/月频/无频次退化为日桶，且达标按 frequencyTimes 判', () async {
      final FluxLogDatabase db = openInMemoryFluxLogDatabase();
      addTearDown(db.close);
      final FluxLogRepositories repos = FluxLogRepositories(
        db,
        deviceId: 'b42-b2-chart-test',
      );

      // 周频 3 次：本周内 3 天各 1 次 ⇒ 该周桶达标。
      final String weeklyMet = await repos.habit.createHabit(
        name: '晨跑',
        frequencyUnit: HabitFrequencyUnit.week,
        frequencyTimes: 3,
        startDate: '2026-10-01',
      );
      // 周频 5 次：本周只 1 次 ⇒ 未达标。
      final String weeklyUnmet = await repos.habit.createHabit(
        name: '读书',
        frequencyUnit: HabitFrequencyUnit.week,
        frequencyTimes: 5,
        startDate: '2026-10-01',
      );
      // 无频次 ⇒ 退化为日口径，目标 1。
      final String noFrequency = await repos.habit.createHabit(
        name: '喝水',
        startDate: '2026-10-01',
      );
      // 月频 ⇒ 同样退化为日口径，目标 2。
      final String monthly = await repos.habit.createHabit(
        name: '复盘',
        frequencyUnit: HabitFrequencyUnit.month,
        frequencyTimes: 2,
        startDate: '2026-10-01',
      );

      for (final String date in <String>[
        '2026-11-09',
        '2026-11-10',
        '2026-11-11',
      ]) {
        await repos.habit.incrementCheckin(habitId: weeklyMet, date: date);
      }
      await repos.habit.incrementCheckin(
        habitId: weeklyUnmet,
        date: '2026-11-10',
      );
      await repos.habit.incrementCheckin(
        habitId: noFrequency,
        date: '2026-11-12',
      );
      // `skip` 不是完成：同一习惯次日跳过，那一天的桶必须仍是 0。
      await repos.habit.upsertCheckin(
        habitId: noFrequency,
        date: '2026-11-13',
        status: CheckinStatus.skip,
      );

      final List<HabitData> habits = await repos.habit.listActive();
      final List<HabitCheckinData> checkins = await repos.habit
          .listCheckinsRange('2026-10-17', _end);
      final List<HabitChartSeries> series = buildHabitChartSeries(
        habits: habits,
        checkins: checkins,
        rangeDays: _rangeDays,
        endDate: _end,
        palette: const <Color>[Color(0xFF8C5A2B), Color(0xFF4A4036)],
      );

      // ① 周频：桶宽 7、5 个周桶、末桶 = 11-09..11-15。
      final HabitChartSeries met = _line(series, weeklyMet);
      expect(met.bucketDays, 7);
      expect(met.weekly, isTrue);
      expect(met.target, 3);
      expect(met.values, hasLength(5));
      expect(met.positions, hasLength(5));
      expect(met.met, hasLength(5));
      expect(met.values.last, 3, reason: '11-09/10/11 三次都落进同一周桶');
      expect(met.met.last, isTrue, reason: '3 >= 目标 3 ⇒ 达标');
      expect(met.anyMet, isTrue);
      expect(
        met.met.where((bool value) => value).length,
        1,
        reason: '只有最后一个周桶达标',
      );

      final HabitChartSeries unmet = _line(series, weeklyUnmet);
      expect(unmet.bucketDays, 7);
      expect(unmet.target, 5);
      expect(unmet.values.last, 1);
      expect(unmet.met.last, isFalse, reason: '1 < 目标 5 ⇒ 未达标');

      // ② 无频次 ⇒ 日桶、目标 1、30 个点。
      final HabitChartSeries daily = _line(series, noFrequency);
      expect(daily.bucketDays, 1);
      expect(daily.weekly, isFalse);
      expect(daily.target, 1);
      expect(daily.values, hasLength(_rangeDays));
      // 区间首日 10-17 ⇒ 11-12 是第 27 个点（下标 26）。
      expect(daily.values[26], 1, reason: '11-12 有 1 次打卡');
      expect(daily.met[26], isTrue);
      expect(daily.positions[26], closeTo(26 / 29, 1e-9));
      expect(daily.values[27], 0, reason: 'skip 不算完成');
      expect(daily.met[27], isFalse);

      // ③ 月频退化为日桶，但目标仍取 frequencyTimes。
      final HabitChartSeries month = _line(series, monthly);
      expect(month.bucketDays, 1);
      expect(month.target, 2);
      expect(month.values, hasLength(_rangeDays));
      expect(month.values.every((double value) => value == 0), isTrue);
      expect(month.anyMet, isFalse);

      // ④ 一条折线一个习惯，色板按序取色。
      expect(series, hasLength(4));
    });

    test('区间为空时返回空序列', () {
      expect(
        buildHabitChartSeries(
          habits: const <HabitData>[],
          checkins: const <HabitCheckinData>[],
          rangeDays: _rangeDays,
          endDate: _end,
          palette: const <Color>[Color(0xFF8C5A2B)],
        ),
        isEmpty,
      );
    });
  });

  group('B42 折线图渲染', () {
    testWidgets('图例在图上方：习惯名 + 分桶单位 + 达标/未达标两色', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(900, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final ThemeData theme = AppTheme.light(DensityProfile.comfortable);
      final ThemeTokens tokens = theme.extension<ThemeTokens>()!;
      const AppLocalizations l10n = AppLocalizations.zh;

      final List<HabitChartSeries> series = <HabitChartSeries>[
        HabitChartSeries(
          habitId: 'h-week',
          label: '晨跑',
          color: tokens.slotHabit,
          dashed: false,
          values: const <double>[0, 0, 3],
          positions: const <double>[0.17, 0.5, 0.83],
          met: const <bool>[false, false, true],
          bucketDays: 7,
          target: 3,
        ),
        HabitChartSeries(
          habitId: 'h-day',
          label: '喝水',
          color: tokens.slotPlan,
          dashed: true,
          values: const <double>[1, 0, 0],
          positions: const <double>[0.17, 0.5, 0.83],
          met: const <bool>[true, false, false],
          bucketDays: 1,
          target: 1,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: HabitCompletionChart(
              series: series,
              startDate: '2026-10-17',
              endDate: _end,
              l10n: l10n,
            ),
          ),
        ),
      );
      await tester.pump();

      final Finder legend = find.byKey(
        const ValueKey<String>('habit-chart-legend'),
      );
      final Finder plot = find.byKey(const ValueKey<String>('habit-chart-plot'));
      expect(legend, findsOneWidget);
      expect(plot, findsOneWidget);
      // C3 的「标题/图例在图上方」是可测几何：图例底边不得低于图顶边。
      expect(
        tester.getRect(legend).bottom,
        lessThanOrEqualTo(tester.getRect(plot).top),
        reason: '图例必须在折线图的上方',
      );

      // 每个习惯名 + 它自己的分桶单位。
      expect(find.text('晨跑'), findsOneWidget);
      expect(find.text('喝水'), findsOneWidget);
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('habit-chart-legend-unit-h-week')),
            )
            .data,
        l10n.habitManagerChartUnitWeek,
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('habit-chart-legend-unit-h-day')),
            )
            .data,
        l10n.habitManagerChartUnitDay,
      );

      // 达标 / 未达标两色必须是**既有 token**，不能新造色板。
      expect(_swatch(tester, 'met'), tokens.accent);
      expect(_swatch(tester, 'unmet'), tokens.faint);
      expect(
        find.byKey(const ValueKey<String>('habit-chart-legend-met')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('habit-chart-legend-unmet')),
        findsOneWidget,
      );
      expect(find.text(l10n.habitManagerChartMet), findsOneWidget);
      expect(find.text(l10n.habitManagerChartUnmet), findsOneWidget);

      // 横轴两端只留月日。
      expect(find.text('10-17'), findsOneWidget);
      expect(find.text('11-15'), findsOneWidget);
    });

    testWidgets('空序列渲染空态，不画空图', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(DensityProfile.comfortable),
          home: Scaffold(
            body: HabitCompletionChart(
              series: const <HabitChartSeries>[],
              startDate: '2026-10-17',
              endDate: _end,
              l10n: AppLocalizations.zh,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(
        find.byKey(const ValueKey<String>('habit-chart-empty')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey<String>('habit-chart')), findsNothing);
    });
  });
}