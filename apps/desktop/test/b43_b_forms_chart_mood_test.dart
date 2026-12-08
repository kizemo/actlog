// apps/desktop/test/b43_b_forms_chart_mood_test.dart
//
// B43 · Worker B 回归。钉住四件事：
//   1. C2「添加习惯」入口表单的字段集 ⊇ 专页 `_HabitEditorDialog`
//      （名称/描述/频次单位/频次次数，另有排程/开始日期）；
//   2. C2「添加待办」入口表单有到期日期输入（待办池页新建表单同款）；
//   3. C4 图谱按习惯过滤：传 `habitId` 后只剩一条线，不传时口径不变；
//   4. C7 心态页是正式页：3+2 维度卡 + 汇总；B44 起去掉备注与旧均分曲线，
//      改为日组 / 周组两组维度折线（本文件只断言占位页消失与空态 key）。
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxlog/src/pages/mood_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:fluxlog/src/widgets/habit_quick_dialog.dart';
import 'package:fluxlog/src/widgets/habits/habit_completion_chart.dart';
import 'package:fluxlog/src/widgets/quick_todo_dialog.dart';

import 'l10n_harness.dart';

/// 固定的「今天」：2026-11-09 是周一。
const String _today = '2026-11-09';

/// 内存真库 + 真仓储 + 固定今天（与 `habit_quick_dialog_test.dart` 同一套装配）。
final class _Harness {
  _Harness._(this.container, this.db, this.repos);

  final ProviderContainer container;
  final FluxLogDatabase db;
  final FluxLogRepositories repos;

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b43-worker-b-test',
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

/// 撑高测试面：面板字段多，默认 800×600 容易先被外层挤爆。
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

/// 把一个 `showDialog` 入口挂到极简页面上（与真机同路径）。
Future<void> _mountWithOpener(
  WidgetTester tester,
  _Harness h, {
  required ValueKey<String> openKey,
  required void Function(BuildContext) onOpen,
}) async {
  await tester.pumpWidget(
    l10nScope(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: AppTheme.light(DensityProfile.comfortable),
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) => Center(
                child: TextButton(
                  key: openKey,
                  onPressed: () => onOpen(context),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('C2 习惯入口表单含频次单位/次数（不少于专页字段集）', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness h = _Harness.create();
    await _mountWithOpener(
      tester,
      h,
      openKey: const ValueKey<String>('test-open-habit'),
      onOpen: (BuildContext context) {
        showHabitQuickDialog(context);
      },
    );
    await tester.tap(find.byKey(const ValueKey<String>('test-open-habit')));
    await tester.pump();
    await _settle(tester);

    // 名称 / 描述 / 排程 / 开始日期（既有）＋ 频次单位（本轮补齐）
    expect(find.byKey(const ValueKey<String>('habit-dialog-name')), findsOne);
    expect(
      find.byKey(const ValueKey<String>('habit-dialog-description')),
      findsOne,
    );
    expect(
      find.byKey(const ValueKey<String>('habit-dialog-schedule')),
      findsOne,
    );
    expect(
      find.byKey(const ValueKey<String>('habit-dialog-start-date')),
      findsOne,
    );
    // 专页 `_HabitEditorDialog` 的「日 / 周 / 月」四枚芯片，日志页入口同样要有。
    expect(
      find.byKey(const ValueKey<String>('habit-dialog-frequency-none')),
      findsOne,
    );
    expect(
      find.byKey(const ValueKey<String>('habit-dialog-frequency-day')),
      findsOne,
    );
    expect(
      find.byKey(const ValueKey<String>('habit-dialog-frequency-week')),
      findsOne,
    );
    expect(
      find.byKey(const ValueKey<String>('habit-dialog-frequency-month')),
      findsOne,
    );

    // 选中「每周」后出现次数步进器。
    await tester.tap(
      find.byKey(const ValueKey<String>('habit-dialog-frequency-week')),
    );
    await tester.pump();
    expect(
      find.byKey(const ValueKey<String>('habit-dialog-frequency-times')),
      findsOne,
    );

    await _flushTimers(tester);
  });

  testWidgets('C2 待办入口表单含到期日期输入', (WidgetTester tester) async {
    _useTallSurface(tester);
    final _Harness h = _Harness.create();
    await _mountWithOpener(
      tester,
      h,
      openKey: const ValueKey<String>('test-open-todo'),
      onOpen: (BuildContext context) {
        showQuickTodoDialog(context);
      },
    );
    await tester.tap(find.byKey(const ValueKey<String>('test-open-todo')));
    await tester.pump();
    await _settle(tester);

    // 标题 / 估时 / 象限（既有）＋ 到期日期（本轮补齐，与待办池页同款）。
    expect(find.byKey(const ValueKey<String>('quick-todo-due')), findsOne);
    await tester.enterText(
      find.byKey(const ValueKey<String>('quick-todo-due')),
      '2026-11-12',
    );
    await tester.pump();
    expect(find.text('2026-11-12'), findsWidgets);

    await _flushTimers(tester);
  });

  testWidgets('C4 图谱按习惯过滤：传 habitId 只剩一条线，不传口径不变', (
    WidgetTester tester,
  ) async {
    final _Harness h = _Harness.create();
    final String? a = await tester.runAsync(() => h.repos.habit.create(
          name: '阅读',
        ));
    final String? b = await tester.runAsync(() => h.repos.habit.create(
          name: '跑步',
        ));
    expect(a, isNotNull);
    expect(b, isNotNull);

    final List<HabitData>? habits = await tester.runAsync(
      () => h.repos.habit.listActive(),
    );
    expect(habits, isNotNull);
    final List<HabitData> rows = habits ?? const <HabitData>[];

    final List<Color> palette = <Color>[Colors.blue, Colors.orange];

    final List<HabitChartSeries> all = buildHabitChartSeries(
      habits: rows,
      checkins: const <HabitCheckinData>[],
      rangeDays: 7,
      endDate: _today,
      palette: palette,
    );
    expect(all.length, rows.length);

    final List<HabitChartSeries> one = buildHabitChartSeries(
      habits: rows,
      checkins: const <HabitCheckinData>[],
      rangeDays: 7,
      endDate: _today,
      palette: palette,
      habitId: a,
    );
    expect(one.length, 1);
    expect(one.single.habitId, a);
  });

  testWidgets('C7 心态页是正式页：3+2 维度卡 + 汇总 + 备注 + 曲线', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness h = _Harness.create();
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

    expect(find.byKey(const ValueKey<String>('mood-page')), findsOne);
    // 占位页必须已经没有了。
    expect(
      find.byKey(const ValueKey<String>('mood-page-placeholder')),
      findsNothing,
    );
    // 3 个日维度 + 2 个周维度。
    for (final String key in <String>[
      'mood-page-dim-fulfillment',
      'mood-page-dim-efficiency',
      'mood-page-dim-positiveMind',
      'mood-page-dim-selfEfficacy',
      'mood-page-dim-contribution',
    ]) {
      expect(find.byKey(ValueKey<String>(key)), findsOne, reason: key);
    }
    expect(
      find.byKey(const ValueKey<String>('mood-page-average')),
      findsOne,
    );
    // B44 / 意见 1：备注模块已移除。
    expect(find.byKey(const ValueKey<String>('mood-page-note')), findsNothing);
    // B44：旧的「近 30 天均分曲线」已拆成日组 / 周组两组维度折线，
    // 无数据时两组各自走空态，而不是画一条 0 线。
    expect(
      find.byKey(const ValueKey<String>('mood-page-curve-empty')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('mood-page-curve-daily-empty')),
      findsOne,
    );
    expect(
      find.byKey(const ValueKey<String>('mood-page-curve-weekly-empty')),
      findsOne,
    );

    await _flushTimers(tester);
  });
}