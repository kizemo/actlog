// apps/desktop/test/nav_shortcut_test.dart
//
// Task 20（裁定 K7 / K8）+ B2（2026-11-12 T10）+ Task 56 守切页快捷键：
//  - `Ctrl+1…7` 自 B17 起的绑定不变（B42 导航已 9 项，序号与 Ctrl 数字不再 1:1）：
//    `Ctrl+1` 日志 / `Ctrl+2` 待办 / `Ctrl+3` 蓝图 / `Ctrl+4` 目标 /
//    `Ctrl+5` 项目 / `Ctrl+6` 学习页（`LearningPage`）/ `Ctrl+7` 日历；
//    B41 新增 `Ctrl+8` ⇒ 习惯管理页（`HabitManagerPage`）；
//    B42 新增 `Ctrl+9` ⇒ 心态占位页（`MoodPage`）；
//  - `Ctrl+1` / `Ctrl+2` 的语义自 Task 20 起从未变过（A10 仍依赖 `Ctrl+1` 回今日）；
//  - 在待办池页按 `Ctrl+1` 回到今日页（A10）。
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxlog/src/app.dart';
import 'package:fluxlog/src/pages/calendar_page.dart';
import 'package:fluxlog/src/pages/goals_blueprint_page.dart';
import 'package:fluxlog/src/pages/goals_page.dart';
import 'package:fluxlog/src/pages/habit_manager_page.dart';
import 'package:fluxlog/src/pages/habits_page.dart';
import 'package:fluxlog/src/pages/learning_page.dart';
import 'package:fluxlog/src/pages/mood_page.dart';
import 'package:fluxlog/src/pages/projects_page.dart';
import 'package:fluxlog/src/pages/today_page.dart';
import 'package:fluxlog/src/pages/todo_pool_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/widgets/shell/ledger_shell.dart';

import 'l10n_harness.dart';

const String _today = '2026-11-09';

/// 内存真库 + 真仓储 + 固定今天。
final class _Harness {
  _Harness._(this.container, this.repos);

  final ProviderContainer container;
  final FluxLogRepositories repos;

  static _Harness create() {
    final db = openInMemoryFluxLogDatabase();
    final repos = FluxLogRepositories(db, deviceId: 'nav-shortcut-test');
    final container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
      ],
    );
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(container, repos);
  }

  /// 挂完整壳宿主（导航与快捷键都在壳里）。
  Future<void> mountHost(WidgetTester tester) {
    return tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: l10nScope(const MaterialApp(home: ShellHost())),
      ),
    );
  }
}

/// 撑高测试面：三个页面都比默认视口高。
void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 等真库流回来（禁用 `pumpAndSettle`：drift 流会挂到超时）。
Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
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

/// 壳自己的焦点节点（`Shortcuts` 靠焦点节点收键）。
FocusNode _shellFocusNode(WidgetTester tester) {
  final List<Focus> ancestors = tester
      .widgetList<Focus>(
        find.ancestor(
          of: find.byType(LedgerShell),
          matching: find.byType(Focus),
        ),
      )
      .toList(growable: false);
  final Focus shell = ancestors.firstWhere(
    (Focus focus) => focus.canRequestFocus,
    orElse: () => throw StateError('壳宿主必须自带一个可请求焦点的节点'),
  );
  return shell.focusNode!;
}

/// 模拟 `Ctrl+<key>`：按下 Ctrl → 敲键 → 松开 Ctrl。
Future<void> _sendCtrl(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
  await _settle(tester);
}

void main() {
  testWidgets('A8：Ctrl+1 / Ctrl+2 / Ctrl+3 / Ctrl+4 分别切日志 / 待办池 / 蓝图 / 目标', (
    tester,
  ) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    await harness.mountHost(tester);
    await _settle(tester);

    expect(find.byType(TodayPage), findsOneWidget);

    _shellFocusNode(tester).requestFocus();
    await tester.pump();

    await _sendCtrl(tester, LogicalKeyboardKey.digit2);
    expect(find.byType(TodoPoolPage), findsOneWidget);
    expect(find.byType(TodayPage), findsNothing);

    await _sendCtrl(tester, LogicalKeyboardKey.digit3);
    expect(find.byType(GoalsBlueprintPage), findsOneWidget);
    expect(find.byType(HabitsPage), findsNothing);
    expect(find.byType(TodoPoolPage), findsNothing);

    // B17 起 `Ctrl+4` 跟着导航序位落到「目标」。
    await _sendCtrl(tester, LogicalKeyboardKey.digit4);
    expect(find.byType(GoalsPage), findsOneWidget);
    expect(find.byType(GoalsBlueprintPage), findsNothing);
    expect(find.byType(CalendarPage), findsNothing);

    await _sendCtrl(tester, LogicalKeyboardKey.digit1);
    expect(find.byType(TodayPage), findsOneWidget);
    expect(find.byType(GoalsPage), findsNothing);

    await _flushTimers(tester);
  });

  testWidgets('A9：Ctrl+5 切项目页；Ctrl+6 切学习管理页；Ctrl+7 切日历；Ctrl+8 切习惯管理页', (
    tester,
  ) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    await harness.mountHost(tester);
    await _settle(tester);

    _shellFocusNode(tester).requestFocus();
    await tester.pump();

    // B17 导航序位 05 = 项目 ⇒ `Ctrl+5` 切到项目页。
    await _sendCtrl(tester, LogicalKeyboardKey.digit5);
    expect(find.byType(ProjectsPage), findsOneWidget);
    expect(find.byType(TodayPage), findsNothing);
    expect(find.byType(TodoPoolPage), findsNothing);
    expect(find.byType(HabitsPage), findsNothing);
    expect(find.byType(GoalsPage), findsNothing);
    expect(find.byType(CalendarPage), findsNothing);
    expect(tester.takeException(), isNull, reason: 'Ctrl+5 不许抛异常');

    // 导航序位 06 = 学习管理（`LearningPage` 真页面）⇒ `Ctrl+6` 落到学习管理页。
    // 注意：不能断 `find.text('学习管理')`，左导航同名项会撞成两个。
    await _sendCtrl(tester, LogicalKeyboardKey.digit6);
    expect(find.byType(LearningPage), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('learning-page-root')),
      findsOneWidget,
    );
    expect(find.byType(ProjectsPage), findsNothing);
    expect(find.byType(GoalsPage), findsNothing);
    expect(find.byType(TodoPoolPage), findsNothing);
    expect(find.byType(HabitsPage), findsNothing);
    expect(find.byType(GoalsBlueprintPage), findsNothing);
    expect(find.byType(CalendarPage), findsNothing);
    expect(tester.takeException(), isNull, reason: 'Ctrl+6 不许抛异常');

    // 导航序位 07 = 日历 ⇒ `Ctrl+7` 切到日历页。
    await _sendCtrl(tester, LogicalKeyboardKey.digit7);
    expect(find.byType(CalendarPage), findsOneWidget);
    expect(find.byType(LearningPage), findsNothing);
    expect(find.byType(ProjectsPage), findsNothing);
    expect(find.byType(GoalsPage), findsNothing);
    expect(find.byType(HabitsPage), findsNothing);
    expect(find.byType(GoalsBlueprintPage), findsNothing);
    expect(tester.takeException(), isNull, reason: 'Ctrl+7 不许抛异常');

    // B41：`Ctrl+8` 新增绑定 ⇒ 落到习惯管理页，不抛异常。
    await _sendCtrl(tester, LogicalKeyboardKey.digit8);
    expect(find.byType(HabitManagerPage), findsOneWidget);
    expect(find.byType(CalendarPage), findsNothing);
    expect(find.byType(TodayPage), findsNothing);
    expect(find.byType(LearningPage), findsNothing);
    expect(
      tester.takeException(),
      isNull,
      reason: 'Ctrl+8 只许切到习惯管理页、不许抛异常',
    );

    await _flushTimers(tester);
  });

  testWidgets('B42 · B1：Ctrl+9 切心态页（B43 起为正式页），不抛异常', (tester) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    await harness.mountHost(tester);
    await _settle(tester);

    _shellFocusNode(tester).requestFocus();
    await tester.pump();

    expect(find.byType(MoodPage), findsNothing);
    await _sendCtrl(tester, LogicalKeyboardKey.digit9);
    // 心态页正文来自 drift 流：导航后要等它落一帧 data，否则仍停在 loading，
    // 空态 key 还没挂出来（本文件 `_settle` 已是等流的标准口径）。
    await _settle(tester);
    expect(find.byType(MoodPage), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('mood-page')), findsOneWidget);
    // B43 · C7：占位页已被正式心态页替换 —— 占位 key 不许再出现，
    // 空数据（本 harness 没有当天日志）下渲染的是正式页的空态。
    expect(
      find.byKey(const ValueKey<String>('mood-page-placeholder')),
      findsNothing,
      reason: 'B43 起心态页是正式页，占位 key 必须消失',
    );
    // 正式页内容 key 至少命中一个：空态（当日无日志）或维度卡片/均分/备注。
    // 占位页一个都不会有 ⇒ 判据对「退回占位页」仍然有鉴别力。
    expect(
      find.byWidgetPredicate((Widget widget) {
        final Key? key = widget.key;
        if (key is! ValueKey<String>) {
          return false;
        }
        final String value = key.value;
        return value == 'mood-page-empty' ||
            value == 'mood-page-average' ||
            value == 'mood-page-note' ||
            value.startsWith('mood-page-dim-');
      }),
      findsWidgets,
      reason: '正式心态页必须挂出至少一个内容 key（空态或维度卡片）',
    );
    expect(tester.takeException(), isNull, reason: 'Ctrl+9 不许抛异常');

    await _flushTimers(tester);
  });

  testWidgets('A10：在待办池页按 Ctrl+1 回到今日页', (tester) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    await harness.mountHost(tester);
    await _settle(tester);

    _shellFocusNode(tester).requestFocus();
    await tester.pump();

    await _sendCtrl(tester, LogicalKeyboardKey.digit2);
    expect(find.byType(TodoPoolPage), findsOneWidget);

    // 切页后不再手工聚焦：壳自己把焦点收回壳节点，快捷键必须仍然可用。
    await _sendCtrl(tester, LogicalKeyboardKey.digit1);
    expect(find.byType(TodayPage), findsOneWidget);
    expect(find.byType(TodoPoolPage), findsNothing);

    await _flushTimers(tester);
  });
}
