// apps/desktop/test/b45_learning_hover_progress_test.dart
//
// B45 · D-45-b 判别性测试：学习行悬停显示「课程名 + 进度」。
//
// 用户诉求：悬停时间轴上的学习条，要能看到完整课程名与「第 x 节 / 共 y 节 ·
// 已完成 z 节」，而不是只有一个被截断的标题。
//
// 判据：
//   1. 学习行的浮窗里出现进度行（`slot-hover-card-progress`），文案与 l10n 一致；
//   2. 非学习行（普通待办）的浮窗**没有**这一行（不受影响）；
//   3. 进度取不到时（`progressLabel` 为 null）回落成「标题 + 原有各行」，
//      不显示半成品 / 0 值。
//
// 判别性：去掉 `progressLabel` 的传参 ⇒ 用例 1 红；把守卫写成「所有行都拼进度」
// ⇒ 用例 2 红；把 null 当空串也渲染一行 ⇒ 用例 3 红。
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:fluxlog/src/widgets/timeline/day_grid.dart';
import 'package:fluxlog/src/widgets/timeline/slot_hover_card.dart';
import 'package:fluxlog/src/widgets/timeline/timeline_store.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:drift/drift.dart' show QueryRow, Variable;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'l10n_harness.dart';

const String _today = '2026-11-09';
const String _materialId = 'lmat-seed-actlog-guide';
const String _sectionId = 'lsec-seed-fluxlog-2';
const String _title = '用日志帮助精进 —— FluxLog必读';
const String _progressText = '第2节 / 共5节 · 已完成1节';

const ValueKey<String> _progressKey = ValueKey<String>(
  'slot-hover-card-progress',
);
const ValueKey<String> _anchorKey = ValueKey<String>('b45-hover-anchor');
const ValueKey<String> _detailKey = ValueKey<String>('slot-hover-card-detail');
const String _detail = '详情一行';

final class _Harness {
  _Harness._(this.db, this.container);

  final FluxLogDatabase db;
  final ProviderContainer container;

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b45-hover-progress-test',
    );
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
        selectedDateProvider.overrideWith((ref) => _today),
      ],
    );
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(db, container);
  }

  Future<void> mount(WidgetTester tester) {
    return tester.pumpWidget(
      l10nScope(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light(DensityProfile.comfortable),
            home: Scaffold(body: DayGrid(date: _today)),
          ),
        ),
      ),
    );
  }
}

void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 3000);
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

/// 起一只鼠标并移到 [target] 上（触屏没有 `onEnter`，悬停必须用 mouse）。
Future<TestGesture> _mouse(WidgetTester tester) async {
  final TestGesture gesture = await tester.createGesture(
    kind: PointerDeviceKind.mouse,
  );
  await gesture.addPointer(location: const Offset(1395, 5));
  addTearDown(gesture.removePointer);
  await tester.pump();
  return gesture;
}

Future<void> _hover(WidgetTester tester, TestGesture gesture, Finder target) async {
  await gesture.moveTo(tester.getCenter(target));
  await tester.pump();
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  // 收起有 200ms 宽限期（`_kHideDelayMs`）：从这一条挪到另一条时，若不等过
  // 宽限期，上一条的浮窗还挂在 Overlay 上，会把「这条没有进度行」判成有。
  await tester.pump(const Duration(milliseconds: 260));
}

/// 详情行由 l10n 拼串渲染（`timelineHoverDetail`），不是裸正文串。
void _expectDetailLine(WidgetTester tester) {
  expect(
    tester.widget<Text>(find.byKey(_detailKey)).data,
    contains(_detail),
  );
}

/// 裸 pump 一张浮窗（`SlotHoverCard` 不依赖 ProviderContainer）。
Future<void> _pumpCard(
  WidgetTester tester, {
  required String? progressLabel,
  String detail = _detail,
}) async {
  await tester.pumpWidget(
    l10nScope(
      MaterialApp(
        theme: AppTheme.light(DensityProfile.comfortable),
        home: Scaffold(
          body: Center(
            child: SlotHoverCard(
              title: _title,
              startMinute: 9 * 60,
              endMinute: 9 * 60 + 15,
              detail: detail,
              progressLabel: progressLabel,
              child: const SizedBox(key: _anchorKey, width: 140, height: 24),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('浮窗：给了进度串就多一行，文案逐字来自 l10n', (
    WidgetTester tester,
  ) async {
    await _pumpCard(tester, progressLabel: _progressText);
    final TestGesture gesture = await _mouse(tester);
    await _hover(tester, gesture, find.byKey(_anchorKey));

    expect(find.byKey(_progressKey), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(_progressKey)).data,
      _progressText,
    );
    // 课程名与详情行照旧都在（进度是「多一行」，不是「换一行」）。
    expect(find.text(_title), findsOneWidget);
    _expectDetailLine(tester);
  });

  testWidgets('浮窗：进度取不到时不留半成品，标题与详情仍完整', (
    WidgetTester tester,
  ) async {
    await _pumpCard(tester, progressLabel: null);
    final TestGesture gesture = await _mouse(tester);
    await _hover(tester, gesture, find.byKey(_anchorKey));

    expect(find.byKey(_progressKey), findsNothing);
    expect(find.text(_title), findsOneWidget);
    _expectDetailLine(tester);
  });

  testWidgets('时间轴：学习行悬停有进度行，普通任务行不受影响', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final FluxLogRepositories repos = harness.container.read(
      repositoriesProvider,
    );

    final List<String> ids = (await tester.runAsync(() async {
      await seedLearningModule(harness.db);
      await repos.planItem.createLearningBackfill(
        date: _today,
        materialId: _materialId,
        sectionId: _sectionId,
        title: _title,
        plannedStart: 9 * 60,
        plannedEnd: 9 * 60 + 15,
      );
      await TimelineStore(repos).createTodoWithSlot(
        date: _today,
        title: '写周报',
        startMinute: 10 * 60,
        endMinute: 10 * 60 + 15,
      );
      final QueryRow learning = await harness.db
          .customSelect(
            'SELECT id FROM plan_item WHERE date = ? AND origin_ref IS NOT NULL',
            variables: <Variable<Object>>[const Variable<String>(_today)],
          )
          .getSingle();
      final QueryRow manual = await harness.db
          .customSelect(
            'SELECT id FROM plan_item WHERE date = ? AND origin_ref IS NULL',
            variables: <Variable<Object>>[const Variable<String>(_today)],
          )
          .getSingle();
      return <String>[
        learning.read<String>('id'),
        manual.read<String>('id'),
      ];
    }))!;

    await harness.mount(tester);
    await _settle(tester);

    final Finder learningEntry = find.byKey(
      ValueKey<String>('day-grid-entry-${ids[0]}'),
    );
    final Finder manualEntry = find.byKey(
      ValueKey<String>('day-grid-entry-${ids[1]}'),
    );
    expect(learningEntry, findsOneWidget, reason: '学习条没渲染出来');
    expect(manualEntry, findsOneWidget, reason: '普通待办没渲染出来');

    final TestGesture gesture = await _mouse(tester);

    // 学习行：出现进度行，且是「第 x 节 / 共 5 节 · 已完成 z 节」这个形状。
    await _hover(tester, gesture, learningEntry);
    expect(
      find.byKey(_progressKey),
      findsOneWidget,
      reason: '学习行悬停没显示进度',
    );
    expect(
      tester.widget<Text>(find.byKey(_progressKey)).data,
      matches(RegExp(r'^第\d+节 / 共5节 · 已完成\d+节$')),
    );

    // 普通任务行：浮窗里没有进度行。
    await _hover(tester, gesture, manualEntry);
    expect(
      find.byKey(_progressKey),
      findsNothing,
      reason: '非学习行不该出现学习进度行',
    );
    expect(find.text('写周报'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}