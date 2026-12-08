// apps/desktop/test/todo_pool_page_test.dart
//
// W3 装配的 #3 闭环：B1 验收记录第 5 节遗留「待办捞取入口缺失」。
//
// B39 之后本文件的钉子换成新表单口径（旧断言逐条登记在
// `reports/b39-w1-report.md`，只改口径、不放宽强度）：
//   1. 新建待办点**一次**就落库并排进计划（「加入主页计划」是唯一动作）；
//   2. 空标题 / 非法到期日都在行内报错，且不写库；
//   3. 表头六列 —— 最左「完成」是 B39 新增，其余五列仍是
//      标题 / 重要性 / 紧急性 / 到期；「领域」列不存在（`todo` 表没有 `domain`）。
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxlog/src/pages/todo_pool_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/widgets/shell/ledger_shell.dart';

import 'l10n_harness.dart';

const String _today = '2026-11-09';

const ValueKey<String> _kTitle = ValueKey<String>('todo-new-title');
const ValueKey<String> _kDue = ValueKey<String>('todo-new-due');
const ValueKey<String> _kSubmit = ValueKey<String>('todo-new-submit');
const ValueKey<String> _kEmpty = ValueKey<String>('todo-pool-empty');
const ValueKey<String> _kError = ValueKey<String>('todo-pool-error');

/// 内存真库 + 真仓储 + 固定今天/选中日。
final class _Harness {
  _Harness._(this.container, this.repos);

  final ProviderContainer container;
  final FluxLogRepositories repos;

  static _Harness create() {
    final db = openInMemoryFluxLogDatabase();
    final repos = FluxLogRepositories(db, deviceId: 'todo-pool-test');
    final container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
        selectedDateProvider.overrideWith((ref) => _today),
      ],
    );
    // LIFO ⇒ 先 dispose 容器、再 db.close。
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(container, repos);
  }

  /// 待办池是内容体，宿主由 [LedgerShell] 提供。
  Future<void> mount(WidgetTester tester) {
    return tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        // 池子页文案走 `AppLocalizations.of(context)`，缺 L10nScope 会抛错。
        child: l10nScope(
          const MaterialApp(
            home: LedgerShell(content: TodoPoolPage(), currentNavId: 'inbox'),
          ),
        ),
      ),
    );
  }
}

/// 撑高测试面：表单 + 表格在 800×600 下会被挤。
void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 等真库流回来。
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
}

void main() {
  testWidgets('新建待办一次点击 ⇒ 池子出现该行 + 当天计划立刻 +1', (tester) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    await harness.mount(tester);
    await _settle(tester);

    // 空态：池子还没东西。
    expect(find.byKey(_kEmpty), findsOneWidget);

    await tester.enterText(find.byKey(_kTitle), '把周报写完');
    // 两条轴都点成「是」⇒ Q1（重要且紧急）。
    await tester.tap(find.byKey(const ValueKey<String>('todo-new-urgent-urgent')));
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey<String>('todo-new-important-important')),
    );
    await tester.pump();
    await tester.tap(find.byKey(_kSubmit));
    await _settle(tester);

    // 池子出现这一行，空态消失。
    expect(find.byKey(_kEmpty), findsNothing);
    expect(find.text('把周报写完'), findsOneWidget);
    expect(find.byKey(_kError), findsNothing);

    // 字段口径：象限 Q1 落了库；预估 / ABC 已不在表单里，故为 NULL。
    final open = await tester.runAsync(() => harness.repos.todo.listOpen());
    expect(open, hasLength(1));
    final todo = open!.single;
    expect(todo.title, '把周报写完');
    expect(todo.quadrant, Quadrant.q1);
    expect(todo.priorityAbc, isNull);
    expect(todo.estMinutes, isNull);

    // 唯一动作顺带排期：当天计划已经 +1，且快照没有预估 / ABC。
    final plans = await tester.runAsync(
      () => harness.repos.planItem.listByDate(_today),
    );
    expect(plans, hasLength(1));
    expect(plans!.single.title, '把周报写完');
    expect(plans.single.sourceTodoId, todo.id);
    expect(plans.single.priorityAbc, isNull);
    expect(plans.single.estMinutes, isNull);

    // 加入计划**不改完成状态** ⇒ 这一行仍留在池子，空态不许回来。
    expect(find.byKey(_kEmpty), findsNothing);
    final stillOpen =
        (await tester.runAsync(() => harness.repos.todo.listOpen()))!;
    expect(stillOpen, hasLength(1));
    expect(stillOpen.single.id, todo.id);

    // 同一天再点「加入主页计划」⇒ 幂等守卫报错，计划仍只有 1 行。
    // B40 C11：「捞入」退场后，这条守卫改由行内「加入主页计划」验证。
    await tester.tap(find.byKey(ValueKey<String>('todo-plan-${todo.id}')));
    await _settle(tester);
    expect(find.byKey(_kError), findsOneWidget);
    expect(
      await tester.runAsync(() => harness.repos.planItem.listByDate(_today)),
      hasLength(1),
    );

    await _flushTimers(tester);
  });

  testWidgets('空标题与非法到期日都在行内报错，且不写库', (tester) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    await harness.mount(tester);
    await _settle(tester);

    await tester.tap(find.byKey(_kSubmit));
    await _settle(tester);
    expect(find.byKey(_kError), findsOneWidget);
    expect(find.text('标题不能为空'), findsOneWidget);

    await tester.enterText(find.byKey(_kTitle), '有标题');
    await tester.enterText(find.byKey(_kDue), '2026-02-30');
    await tester.tap(find.byKey(_kSubmit));
    await _settle(tester);
    expect(find.byKey(_kError), findsOneWidget);
    // 逐字复用仓储层的日历日校验消息（repositories.dart:55），
    // 证明这次报错真的来自日期而不是标题——标题空报错必须在重试时被清掉。
    expect(find.text('必须是合法的 YYYY-MM-DD 日历日'), findsOneWidget);
    expect(find.text('标题不能为空'), findsNothing);

    expect(await tester.runAsync(() => harness.repos.todo.listOpen()), isEmpty);
    expect(
      await tester.runAsync(() => harness.repos.planItem.listByDate(_today)),
      isEmpty,
    );

    await _flushTimers(tester);
  });

  testWidgets('表头六列：完成 / 标题 / 重要性 / 紧急性 / 到期 / 动作，没有「领域」列',
      (tester) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    final String todoId = (await tester.runAsync(
      () => harness.repos.todo.create(
        title: '已存在的待办',
        quadrant: 'Q1',
        priorityAbc: 'B',
        dueDate: '2026-11-20',
      ),
    ))!;
    await harness.mount(tester);
    await _settle(tester);

    // B40 C9：列换成 完成 / 标题 / 重要性 / 紧急性 / 到期 / 动作。
    for (final head in <String>['标题', '重要性', '紧急性', '到期']) {
      expect(find.text(head), findsOneWidget, reason: '表头缺列：$head');
    }
    // 「完成」是本批新增的最左列：只断言池子页内部出现一次，
    // 不与壳层（导航 / 其它面板）的同名文案混淆。
    expect(
      find.descendant(
        of: find.byType(TodoPoolPage),
        matching: find.text('完成'),
      ),
      findsOneWidget,
    );
    expect(find.text('领域'), findsNothing, reason: '修订 G 已删除「领域」列');

    // 缺值一律 `—`，不编造。
    expect(find.text('已存在的待办'), findsOneWidget);
    // B40 C10：重要性 / 紧急性由 quadrant='Q1' 推导，两格都是肯定态。
    expect(find.text('重要'), findsWidgets);
    expect(find.text('紧急'), findsWidgets);
    expect(find.text('2026-11-20'), findsOneWidget);
    // 「完成」列真的装着一枚可点的勾选框。
    expect(
      find.byKey(ValueKey<String>('todo-done-$todoId')),
      findsOneWidget,
    );

    await _flushTimers(tester);
  });
}