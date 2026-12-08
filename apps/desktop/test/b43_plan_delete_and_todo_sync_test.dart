// apps/desktop/test/b43_plan_delete_and_todo_sync_test.dart
//
// B43 · Worker C 的两条用户反馈（C5 / C3）的判别性用例。
//
// C5（反馈⑥）：时间轴上删掉一条计划，有两种手势，两种都必须落软删
// （`deleted_at` 非空，行不物理消失 —— R4）：
//   ① 点选 → `Delete` / `Backspace` → 二次确认 → 软删；
//   ② 拖出图表区边界 → 即时软删 + 右下角 notice「已删除」。
//
// C3（反馈④）：主区里「来源是待办」的计划行，勾选框管的是 `todo` 表
// （`markDone` / `markUndone`），**不代签** `plan_item.status`。
//
// 判别性：把 `day_grid.dart` 的 `_confirmDelete` / 拖出接线 / `_toggleSourceTodo`
// 任意一处撤掉，下面必有断言变红。
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/widgets/ledger_checkbox.dart';
import 'package:fluxlog/src/widgets/timeline/day_grid.dart';
import 'package:fluxlog/src/widgets/timeline/timeline_store.dart';

import 'l10n_harness.dart';

/// 固定「今天」= 被测日：既避开「未来日不可勾选」的拦截，也让四态是回填而非未来。
const String _today = '2026-11-09';

final class _Harness {
  _Harness._(this.container, this.repos, this.db);

  final ProviderContainer container;
  final FluxLogRepositories repos;
  final FluxLogDatabase db;

  static _Harness create() {
    final db = openInMemoryFluxLogDatabase();
    final repos = FluxLogRepositories(db, deviceId: 'b43-worker-c');
    final container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
        selectedDateProvider.overrideWith((ref) => _today),
      ],
    );
    // `addTearDown` 按 LIFO 执行 ⇒ 先 dispose 容器、再 db.close。
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(container, repos, db);
  }

  /// 落一条有时刻的计划条目（`createScheduled` 是唯一带 planned 窗口的入口）。
  Future<String> addScheduled(String title, {int start = 540, int end = 570}) {
    return repos.planItem.createScheduled(
      date: _today,
      title: title,
      plannedStart: start,
      plannedEnd: end,
    );
  }

  Future<void> mount(WidgetTester tester) {
    return tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: l10nScope(
          MaterialApp(home: Scaffold(body: DayGrid(date: _today))),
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

/// 等真库流回来（与 `task54_done_desaturate_test.dart` 同一口径）。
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

Key _chip(String id) => ValueKey<String>('day-grid-entry-$id');

/// 把焦点送到某一行：`Focus` 节点在 `_liveBody` 里以 `plan-row-focus-<id>` 挂出。
Future<void> _focusRow(WidgetTester tester, String id) async {
  final Focus focus = tester.widget<Focus>(
    find.byKey(ValueKey<String>('plan-row-focus-$id')),
  );
  focus.focusNode!.requestFocus();
  // 两帧：`requestFocus` 生效在 microtask，第二帧才轮到按键路由。
  await tester.pump();
  await tester.pump();
}

/// 库里那一行的墓碑时间（epoch ms）：行被物理删掉时返回 `null`。
Future<int?> _deletedAtOf(_Harness harness, String id) async {
  final rows = await harness.db.select(harness.db.planItem).get();
  for (final row in rows) {
    if (row.id == id) {
      return row.deletedAt;
    }
  }
  return null;
}

void main() {
  testWidgets('C5 ①：点选后 Delete → 二次确认 → 软删（行不消失）', (WidgetTester tester) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    final String id = await harness.addScheduled('写周报');
    await harness.mount(tester);
    await _settle(tester);

    expect(find.byKey(_chip(id)), findsOneWidget, reason: '先确认条目真的在网格里');

    // 点选 → 选中环出现。
    //
    // `tap` 之后必须把假时钟推过 ~480ms：首段外面挂着 `onDoubleTap`
    // （改起止时间），它会 hold 手势竞技场，内层 `InkWell.onTap` 要等竞技场
    // 超时才会被结算。这与 `b23_timeline_test.dart` 的 `_tapEntry` + `_settle`
    // 同一口径（那边注释已钉死这条因果）。
    await tester.tap(find.byKey(_chip(id)));
    await _settle(tester);
    expect(
      find.byKey(ValueKey<String>('day-grid-selected-ring-$id')),
      findsOneWidget,
      reason: '单击只负责选中',
    );

    await _focusRow(tester, id);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await _settle(tester);

    // 二次确认：不许一按就删。
    expect(
      find.byKey(const ValueKey<String>('confirm-dialog-confirm')),
      findsOneWidget,
      reason: '键盘删除必须先弹确认',
    );
    expect(
      await _deletedAtOf(harness, id),
      isNull,
      reason: '确认之前不许落墓碑',
    );

    await tester.tap(find.byKey(const ValueKey<String>('confirm-dialog-confirm')));
    await _settle(tester);

    expect(find.byKey(_chip(id)), findsNothing, reason: '删掉的条目不再渲染');
    expect(
      await _deletedAtOf(harness, id),
      isNotNull,
      reason: 'R4：软删不许物理删除行；墓碑必须写上',
    );

    await _flushTimers(tester);
  });

  testWidgets('C5 ①：Backspace 走同一路径，取消则完全不写库', (WidgetTester tester) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    final String id = await harness.addScheduled('改需求');
    await harness.mount(tester);
    await _settle(tester);

    await tester.tap(find.byKey(_chip(id)));
    await tester.pump();
    await _focusRow(tester, id);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await _settle(tester);

    expect(
      find.byKey(const ValueKey<String>('confirm-dialog-cancel')),
      findsOneWidget,
      reason: 'Backspace 也是删除入口',
    );
    await tester.tap(find.byKey(const ValueKey<String>('confirm-dialog-cancel')));
    await _settle(tester);

    expect(find.byKey(_chip(id)), findsOneWidget, reason: '取消后条目还在');
    expect(
      await _deletedAtOf(harness, id),
      isNull,
      reason: '取消不许写墓碑',
    );

    await _flushTimers(tester);
  });

  testWidgets('C5 ②：拖出图表区边界 → 即时软删 + notice「已删除」', (WidgetTester tester) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    final String id = await harness.addScheduled('倒水');
    await harness.mount(tester);
    await _settle(tester);

    expect(find.byKey(_chip(id)), findsOneWidget);

    // 往左拖出网格左边界（网格起点贴着窗口左缘，-600 必在外）。
    await tester.drag(find.byKey(_chip(id)), const Offset(-600, 0));
    await _settle(tester);

    expect(
      await _deletedAtOf(harness, id),
      isNotNull,
      reason: '拖出边界即软删，不弹确认',
    );
    expect(
      find.byKey(const ValueKey<String>('day-grid-deleted-notice')),
      findsOneWidget,
      reason: '删除后要给右下角 notice',
    );
    expect(
      find.text('已删除'),
      findsWidgets,
      reason: 'notice 文案取 B 的 planItemDeletedNotice',
    );

    await _flushTimers(tester);
  });

  testWidgets('C3：待办来源行勾选只写 todo 表，不代签 plan_item', (WidgetTester tester) async {
    _useTallSurface(tester);
    final harness = _Harness.create();

    final String todoId = await harness.repos.todo.create(title: '交材料');
    final String planId = await harness.repos.planItem.create(
      date: _today,
      title: '交材料',
      sourceType: 'todo',
      sourceTodoId: todoId,
    );
    // `create` 不带时刻，用时间轴自己的入口排到 09:00–09:30。
    await TimelineStore(harness.repos).reschedule(
      planItemId: planId,
      startMinute: 540,
      endMinute: 570,
    );

    await harness.mount(tester);
    await _settle(tester);

    final Finder box = find.descendant(
      of: find.byKey(_chip(planId)),
      matching: find.byType(LedgerCheckbox),
    );
    expect(tester.widget<LedgerCheckbox>(box).value, isFalse, reason: '起点未完成');

    final rowsBefore = await harness.db.select(harness.db.planItem).get();
    final String planStatusBefore = rowsBefore
        .firstWhere((row) => row.id == planId)
        .status;

    // 勾上。
    await tester.tap(box);
    await _settle(tester);

    expect(tester.widget<LedgerCheckbox>(box).value, isTrue, reason: '勾选后立即反映');
    expect(
      (await harness.repos.todo.listWithDone()).single.status,
      TodoStatus.done,
      reason: '勾选写的是 todo 表',
    );
    final rowsAfter = await harness.db.select(harness.db.planItem).get();
    expect(
      rowsAfter.firstWhere((row) => row.id == planId).status,
      planStatusBefore,
      reason: '待办勾选不代签 plan_item.status',
    );

    // 取消勾选：回 open。
    await tester.tap(box);
    await _settle(tester);

    expect(tester.widget<LedgerCheckbox>(box).value, isFalse);
    expect(
      (await harness.repos.todo.listWithDone()).single.status,
      TodoStatus.open,
      reason: '再点一次走 markUndone',
    );

    await _flushTimers(tester);
  });
}