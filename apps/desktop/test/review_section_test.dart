// apps/desktop/test/review_section_test.dart
//
// B80 ④：「保存到当日」—— 把草稿**立即**冲刷进 `day_log`，且**不建**任何
// `project_increment`；成败都要有可见提示（文案 + 图标双通道）。
//
// 判别性：
//  1. 点一次就落库，同一份草稿不建项目增量（`day_log` 没有 `project_id` 列，
//     天然无项目归属 —— 这就是「只写当天日志」的口径）；
//  2. 成功 ⇒ `todayReviewSavedToDay` + `check_circle_outline`；
//  3. 没有 active 项目时「记到项目」整块不渲染，但「保存到当日」仍必须在
//     （它不依赖项目，放在 FutureBuilder 外面）；
//  4. 写库失败 ⇒ 把仓储给的原因原话显示出来 + `error_outline`，不许静默吞。
import 'dart:async';

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/widgets/review_section.dart';

import 'l10n_harness.dart';

const String _today = '2026-11-09';

final AppLocalizations _t = AppLocalizations.forLanguage(AppLanguage.zh);

const ValueKey<String> _kSaveToDay = ValueKey<String>('review-save-to-day');
const ValueKey<String> _kToProject = ValueKey<String>(
  'review-increment-to-project',
);
const ValueKey<String> _kNotice = ValueKey<String>('review-notice');

/// 撑高测试面：复盘区块是纵向三段输入框 + 两行动作。
void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 真库的异步读写要真事件循环：`runAsync` 放行 60ms，再推几帧收界面。
Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
  );
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
}

/// 收尾：卸掉界面放掉 drift 流订阅，并给 `dispose()` 里那次补写留出完成时间。
Future<void> _flushTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1));
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
  );
}

Future<void> _mount(WidgetTester tester, ProviderContainer container) {
  return tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: l10nScope(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: ReviewSection()),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('「保存到当日」点一次就落库，且一行 project_increment 都不建',
      (WidgetTester tester) async {
    _useTallSurface(tester);
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'review-test',
    );
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
        selectedDateProvider.overrideWith((ref) => _today),
        appLocalizationsProvider.overrideWithValue(_t),
      ],
    );
    // LIFO ⇒ 先 dispose 容器、再 db.close。
    addTearDown(db.close);
    addTearDown(container.dispose);

    await _mount(tester, container);
    await _settle(tester);

    // 库里没有任何项目 ⇒「记到项目」整块不渲染；「保存到当日」与项目无关，
    // 必须在（不许被 `_buildToProject` 的 FutureBuilder 一起藏掉）。
    expect(find.byKey(_kToProject), findsNothing);
    expect(find.byKey(_kSaveToDay), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(3));

    // 只填第一段（学到了什么）：三段各自可独立留白，不该阻断落库。
    await tester.enterText(find.byType(TextField).first, '今天学会了盯边界');
    await tester.pump();

    await tester.tap(find.byKey(_kSaveToDay));
    await _settle(tester);

    final DayLogData? log = await tester.runAsync<DayLogData?>(
      () => repos.dayLog.findByDate(_today),
    );
    expect(log, isNotNull);
    expect(log!.learning, '今天学会了盯边界');

    // 「保存到当日」只写 `day_log`：项目增量一行都不许建。
    final List<ProjectIncrementData> increments = (await tester.runAsync(
      () => db.select(db.projectIncrement).get(),
    ))!;
    expect(increments, isEmpty);

    // 成功提示：文案 + 图标双通道（不只靠一句字）。
    expect(find.byKey(_kNotice), findsOneWidget);
    expect(find.text(_t.todayReviewSavedToDay), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsNothing);

    await _flushTimers(tester);
  });

  testWidgets('写库失败时把仓储的原因原话显示出来，不许静默吞',
      (WidgetTester tester) async {
    _useTallSurface(tester);
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'review-test',
    );

    // 造一条「界面上有、库里已经没了」的日志：界面显示它，落库时必然报
    // `day_log <id> 不存在，先调用 ensureByDate`。
    final DayLogData stale = (await tester.runAsync(() async {
      await repos.dayLog.ensureByDate('2026-01-01');
      final DayLogData created = (await repos.dayLog.findByDate('2026-01-01'))!;
      await (db.delete(db.dayLog)
            ..where((row) => row.id.equals(created.id)))
          .go();
      return created;
    }))!;

    // 再留一条真行：测完把界面切到它，让 `dispose()` 里那次补写落到真行上
    // （否则那条 `unawaited` 会以未捕获异常收场）。
    final DayLogData good = (await tester.runAsync(() async {
      await repos.dayLog.ensureByDate('2026-01-02');
      return (await repos.dayLog.findByDate('2026-01-02'))!;
    }))!;

    final StreamController<DayLogData?> feed = StreamController<DayLogData?>();
    addTearDown(feed.close);
    feed.add(stale);

    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
        selectedDateProvider.overrideWith((ref) => _today),
        appLocalizationsProvider.overrideWithValue(_t),
        dayLogProvider.overrideWith((ref) => feed.stream),
      ],
    );
    addTearDown(db.close);
    addTearDown(container.dispose);

    await _mount(tester, container);
    await _settle(tester);
    expect(find.byType(TextField), findsNWidgets(3));

    await tester.tap(find.byKey(_kSaveToDay));
    await _settle(tester);

    // 失败可见：页面级提示条 + 仓储原话 + 错误图标。
    expect(find.byKey(_kNotice), findsOneWidget);
    expect(find.textContaining(stale.id), findsOneWidget);
    expect(find.textContaining('不存在'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline), findsNothing);

    feed.add(good);
    await _settle(tester);
    await _flushTimers(tester);
  });
}