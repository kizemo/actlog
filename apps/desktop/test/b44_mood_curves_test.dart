// apps/desktop/test/b44_mood_curves_test.dart
//
// B44 · 用户意见 1 回归。钉住四件事：
//   1. 「备注」与「近 30 天均分曲线」两个模块不再渲染（key 0 命中）；
//   2. 日组折线 = 3 条，顺序 [fulfillment, efficiency, positiveMind]；
//   3. 周组折线 = 2 条，顺序 [selfEfficacy, contribution]；
//   4. 缺评分处断线（`null`，不补 0），空态 / 图例 / 坐标轴可见。
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxlog/src/pages/mood_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';

import 'l10n_harness.dart';

/// 固定的「今天」：2026-11-09 是周一。
const String _today = '2026-11-09';

/// 内存真库 + 真仓储 + 固定今天（与 `b43_b_forms_chart_mood_test.dart` 同一套装配）。
final class _Harness {
  _Harness._(this.container, this.db, this.repos);

  final ProviderContainer container;
  final FluxLogDatabase db;
  final FluxLogRepositories repos;

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b44-mood-curves-test',
    );
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
      ],
    );
    // `addTearDown` 按 LIFO 执行 ⇒ 先 dispose 容器、再 db.close。
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(container, db, repos);
  }
}

/// 撑高测试面：两组折线 + 5 张维度卡，默认 800×600 会先被外层挤爆。
void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 等真库流回来（禁用 `pumpAndSettle`：drift 流会挂到超时）。
Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 120)),
  );
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
}

/// 收尾：卸掉界面放掉 drift 流订阅。
Future<void> _flushTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1));
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await tester.pump();
}

/// 直接走仓储写一天的心态分（写入面 `MoodSection` 用的是同一条路径）。
Future<void> _rate(
  _Harness h,
  String date,
  Map<MoodDimension, int> scores,
) async {
  final DayLogData row = await h.repos.dayLog.ensureByDate(date);
  await h.repos.dayLog.saveMood(
    row.id,
    MoodRules.summarize(scores: scores, requestedFailed: false),
  );
}

Future<void> _mount(WidgetTester tester, _Harness h) async {
  await tester.pumpWidget(
    l10nScope(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: AppTheme.light(DensityProfile.comfortable),
          home: const MoodPage(),
        ),
      ),
    ),
  );
  await tester.pump();
  await _settle(tester);
}

/// 取某张折线画布的画笔（线数 / 维度顺序 / 断点都从这里断言）。
MoodCurvesPainter _painterOf(WidgetTester tester, String curveKey) {
  final CustomPaint paint = tester.widget<CustomPaint>(
    find.byKey(ValueKey<String>(curveKey)),
  );
  return paint.painter! as MoodCurvesPainter;
}

void main() {
  testWidgets('空库：旧模块消失，两组折线各自走空态', (WidgetTester tester) async {
    _useTallSurface(tester);
    final _Harness h = _Harness.create();
    await _mount(tester, h);

    expect(find.byKey(const ValueKey<String>('mood-page')), findsOne);

    // AC1：备注与「近 30 天均分曲线」两个模块不再渲染。
    expect(find.byKey(const ValueKey<String>('mood-page-note')), findsNothing);
    expect(find.byKey(const ValueKey<String>('mood-page-curve')), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('mood-page-curve-empty')),
      findsNothing,
    );
    // 汇总行保留（不属本次移除范围）。
    expect(find.byKey(const ValueKey<String>('mood-page-average')), findsOne);

    // AC5：两组空态各自可见，且比「页面整体为空」的提示更具体。
    expect(
      find.byKey(const ValueKey<String>('mood-page-curve-daily-empty')),
      findsOne,
    );
    expect(
      find.byKey(const ValueKey<String>('mood-page-curve-weekly-empty')),
      findsOne,
    );
    expect(
      find.byKey(const ValueKey<String>('mood-page-curve-daily')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('mood-page-curve-weekly')),
      findsNothing,
    );

    await _flushTimers(tester);
  });

  testWidgets('有数据：日组 3 条线 + 周组 2 条线，缺评分处断线', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness h = _Harness.create();
    // 两天数据：今天（周一）+ 上周一；中间 5 天没记录 ⇒ 必须断线。
    await _rate(h, _today, <MoodDimension, int>{
      MoodDimension.keepPromise: 8, // fulfillment
      MoodDimension.diligent: 6, // efficiency
      MoodDimension.confident: 4, // selfEfficacy
    });
    await _rate(h, '2026-10-26', <MoodDimension, int>{
      MoodDimension.keepPromise: 5,
    });

    await _mount(tester, h);

    // AC1：旧 key 依然 0 命中。
    expect(find.byKey(const ValueKey<String>('mood-page-note')), findsNothing);
    expect(find.byKey(const ValueKey<String>('mood-page-curve')), findsNothing);

    // AC2：日组 3 条线，顺序即图例顺序。
    final MoodCurvesPainter daily = _painterOf(
      tester,
      'mood-page-curve-daily',
    );
    expect(
      daily.series.map((MoodCurveSeries s) => s.dimensionKey),
      <String>['fulfillment', 'efficiency', 'positiveMind'],
    );
    expect(daily.minValue, 0);
    expect(daily.maxValue, 10);

    // 30 天窗口 ⇒ 30 个日桶；今天这个桶 = 8 / 6 / null。
    final MoodCurveSeries dailyFulfillment = daily.series[0];
    final MoodCurveSeries dailyEfficiency = daily.series[1];
    final MoodCurveSeries dailyPositiveMind = daily.series[2];
    expect(dailyFulfillment.values.length, MoodPage.historyDays);
    expect(dailyFulfillment.values.last, 8);
    expect(dailyEfficiency.values.last, 6);
    expect(dailyPositiveMind.values.last, isNull);
    // 只有两天有「履约负责」分 ⇒ 其余 28 个桶是 null（断线，不补 0）。
    expect(
      dailyFulfillment.values.where((double? v) => v != null).length,
      2,
    );
    expect(dailyFulfillment.values.contains(null), isTrue);

    // AC3：周组 2 条线。
    final MoodCurvesPainter weekly = _painterOf(
      tester,
      'mood-page-curve-weekly',
    );
    expect(
      weekly.series.map((MoodCurveSeries s) => s.dimensionKey),
      <String>['selfEfficacy', 'contribution'],
    );
    // 今天这一周一自我效能 = 4；利他贡献整周未评 ⇒ null。
    expect(weekly.series[0].values.last, 4);
    expect(weekly.series[1].values.last, isNull);
    // 周桶数远少于日桶数（近 30 天跨 6 个 ISO 周）。
    expect(weekly.series[0].values.length, 6);

    // AC5：图例、纵轴刻度、横轴首末日期都渲染。
    for (final String key in <String>[
      'mood-page-legend-fulfillment',
      'mood-page-legend-efficiency',
      'mood-page-legend-positiveMind',
      'mood-page-legend-selfEfficacy',
      'mood-page-legend-contribution',
    ]) {
      expect(find.byKey(ValueKey<String>(key)), findsOne, reason: key);
    }
    for (final String key in <String>[
      'mood-page-curve-daily-yaxis',
      'mood-page-curve-daily-x-first',
      'mood-page-curve-daily-x-last',
      'mood-page-curve-weekly-yaxis',
      'mood-page-curve-weekly-x-first',
      'mood-page-curve-weekly-x-last',
    ]) {
      expect(find.byKey(ValueKey<String>(key)), findsOne, reason: key);
    }
    // 横轴起点 = 30 天窗口首日（含两端 ⇒ today - 29 天）。
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey<String>('mood-page-curve-daily-x-first')),
          )
          .data,
      '2026-10-11',
    );
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey<String>('mood-page-curve-daily-x-last')),
          )
          .data,
      _today,
    );

    await _flushTimers(tester);
  });
}