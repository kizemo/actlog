// =============================================================================
// B23 · W3：方格时间轴的悬停 / 点选 / 拖边界改起止 + 右栏截止日期
// =============================================================================
// 判据分组（契约 §4）：
//   ① 悬停变色，且 `fillOfSlot` 默认参数下配色逐字不变（护栏）；
//   ② 单击选中 ⇒ 高亮环 + 上下把手；续段不挂把手；
//   ③ 已选中再次单击 ⇒ 开详情（不是取消选中）；
//   ④ 点空白取消选中 / 点另一块改选；
//   ⑤ 拖上边界改 `planned_start`（拖动中不落库、越界夹取）；
//   ⑥ 拖下边界改 `planned_end`（越界夹取 `start + 15`）；
//   ⑦ 右栏条目显示自己的 `due_date`，空日期不占位、条目一条不丢；
//   ⑧ 右栏按 `due_date` 升序、空日期排最后、同键保持原序。
//
// 为什么全部走真库：`DayGrid` 的上层每个 provider 都是 drift 流，只有真仓储
// 才能证明「拖完真有字节写进去」。等待口径照抄既有测试 —— `runAsync` 让真
// 异步跑完，再定量 `pump`；**禁用** `pumpAndSettle`（drift 流会让它挂到超时）。
// =============================================================================

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_tokens.dart';
import 'package:fluxlog/src/widgets/timeline/day_grid.dart';
import 'package:fluxlog/src/widgets/timeline/slot_layout.dart';
import 'package:fluxlog/src/widgets/timeline/slot_state.dart';
import 'package:fluxlog/src/widgets/timeline/timeline_store.dart';
import 'package:fluxlog/src/widgets/timeline/todo_rail_panel.dart';

import 'l10n_harness.dart';

/// 固定「今天」：拖动用例要的是「时段在可见窗口内」，与真实时钟无关。
const String _today = '2026-11-09';

/// 内存真库 + 真仓储 + 固定今天 / 选中日。
final class _Harness {
  _Harness._(this.container, this.repos);

  final ProviderContainer container;
  final FluxLogRepositories repos;

  static _Harness create() {
    final db = openInMemoryFluxLogDatabase();
    final repos = FluxLogRepositories(db, deviceId: 'b23-timeline-test');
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
    return _Harness._(container, repos);
  }

  /// 网格 + 右栏。右栏不是装饰：`todoPoolProvider` 只有被 watch 过才是
  /// `asData`，否则网格里的「待办携带」分支会拿到空列表（与既有测试同口径）。
  Future<void> mount(WidgetTester tester) {
    return tester.pumpWidget(
      l10nScope(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: DayGrid(date: _today)),
                  SizedBox(width: 240, child: TodoRailPanel()),
                ],
              ),
            ),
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

/// 等真库流回来（禁用 `pumpAndSettle`）。480ms 的假时钟也顺手把条目上那个
/// `onDoubleTap` 的竞技场超时推过去 —— 单击因此一定能被 `InkWell` 结算。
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

Finder _entryOf(String planItemId) =>
    find.byKey(ValueKey<String>('day-grid-entry-$planItemId'));

Finder _continuationOf(String planItemId, int row) =>
    find.byKey(ValueKey<String>('day-grid-entry-$planItemId-seg-$row'));

Finder _handleOf(String planItemId, {required bool startEdge}) => find.byKey(
  ValueKey<String>('day-grid-handle-${startEdge ? 'start' : 'end'}-$planItemId'),
);

Finder _ringOf(String planItemId) =>
    find.byKey(ValueKey<String>('day-grid-selected-ring-$planItemId'));

/// 布局层**正在渲染**的那份 `SlotLayout`（含行高与分段）。
///
/// 为什么从画笔里取：期望的分钟必须由「实际渲染用的那套几何」反算 —— 自己
/// 另算一份等于把实现抄一遍，实现错了测试跟着错。
SlotLayout _layoutOf(WidgetTester tester) {
  final CustomPaint slotPaint = tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .firstWhere(
        (CustomPaint p) =>
            p.painter != null &&
            p.painter!.runtimeType.toString() == '_SlotPainter',
      );
  final dynamic painter = slotPaint.painter;
  return painter.layout as SlotLayout;
}

GridEntry _gridEntryOf(SlotLayout layout, String planItemId) => layout.segments
    .firstWhere((SlotSegment s) => s.entry.id == planItemId)
    .entry;

/// 条目外壳（`_chipShell` 的 `Container`）当前的底色。
Color _fillColorOf(WidgetTester tester, Finder entry) {
  final Container box = tester.widget<Container>(entry);
  return (box.decoration! as BoxDecoration).color!;
}

Border _borderOf(WidgetTester tester, Finder entry) {
  final Container box = tester.widget<Container>(entry);
  return (box.decoration! as BoxDecoration).border! as Border;
}

/// 起一只**鼠标**（触屏没有 `onEnter` / `onExit`，悬停判据必须用 mouse 指针）。
Future<TestGesture> _mouse(WidgetTester tester) async {
  final TestGesture gesture = await tester.createGesture(
    kind: PointerDeviceKind.mouse,
  );
  await gesture.addPointer(location: const Offset(1395, 5));
  addTearDown(gesture.removePointer);
  await tester.pump();
  return gesture;
}

Future<void> _tapEntry(WidgetTester tester, String planItemId) async {
  await tester.tap(_entryOf(planItemId));
  await _settle(tester);
}

Future<PlanItemData> _planById(
  WidgetTester tester,
  _Harness harness,
  String planItemId,
) async {
  final List<PlanItemData> plans = (await tester.runAsync(
    () => harness.repos.planItem.listByDate(_today),
  ))!;
  return plans.firstWhere((PlanItemData p) => p.id == planItemId);
}

void main() {
  // --------------------------------------------------------------- ① 悬停变色
  testWidgets('① 悬停才叠墨色；默认参数下底色仍逐字等于该态 token', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await TimelineStore(harness.repos).createTodoWithSlot(
      date: _today,
      title: '写周报',
      startMinute: 9 * 60,
      endMinute: 9 * 60 + 15,
    );
    await harness.mount(tester);
    await _settle(tester);

    final List<PlanItemData> plans = (await tester.runAsync(
      () => harness.repos.planItem.listByDate(_today),
    ))!;
    final String id = plans.single.id;
    final Finder entry = _entryOf(id);
    expect(entry, findsOneWidget);

    final GridEntry model = _gridEntryOf(_layoutOf(tester), id);
    const ThemeTokens tokens = ThemeTokens.light;
    // 护栏（D6-1）：两个开关都关时必须原样返回四态底色 —— 否则
    // `timeline_contrast_test` / `task54_done_desaturate_test` 的逐值断言会一起翻车。
    final Color base = fillOfSlot(model, tokens);
    expect(
      base,
      model.completed
          ? tokens.slotDone
          : colorOfSlotKind(model.kind, tokens),
      reason: '默认参数下底色被改写了',
    );
    final Color hovered = fillOfSlot(model, tokens, hovered: true);
    expect(hovered, isNot(base), reason: '悬停色没有变化，判据失去鉴别力');

    expect(_fillColorOf(tester, entry), base, reason: '没悬停就不许变色');

    final TestGesture mouse = await _mouse(tester);
    await mouse.moveTo(tester.getCenter(entry));
    await tester.pump();
    expect(
      _fillColorOf(tester, entry),
      hovered,
      reason: '悬停没有让条目变色',
    );

    // 移出：底色必须回落（`onExit` 的清空条件写错会卡在悬停态）。
    await mouse.moveTo(const Offset(1395, 2995));
    await tester.pump();
    expect(_fillColorOf(tester, entry), base, reason: '移出后底色没有回落');

    await _flushTimers(tester);
  });

  testWidgets('①b 悬停整条链：首段与跨行续段同时变色', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    // 09:50–10:20 横跨 10:00 整点 ⇒ 布局层切成首段 + 续段。
    await TimelineStore(harness.repos).createTodoWithSlot(
      date: _today,
      title: '跨小时',
      startMinute: 9 * 60 + 50,
      endMinute: 10 * 60 + 20,
    );
    await harness.mount(tester);
    await _settle(tester);

    final SlotLayout layout = _layoutOf(tester);
    final List<SlotSegment> segs = layout.segments
        .where((SlotSegment s) => s.entry.title == '跨小时')
        .toList();
    expect(segs, hasLength(2), reason: '场景前提：这条没有被切成两段');
    final String id = segs.first.entry.id;
    final int tailRow = segs.last.row;
    final Finder head = _entryOf(id);
    final Finder tail = _continuationOf(id, tailRow);
    expect(tail, findsOneWidget);

    const ThemeTokens tokens = ThemeTokens.light;
    final Color base = fillOfSlot(segs.first.entry, tokens);
    final Color hovered = fillOfSlot(segs.first.entry, tokens, hovered: true);

    final TestGesture mouse = await _mouse(tester);
    await mouse.moveTo(tester.getCenter(head));
    await tester.pump();
    expect(_fillColorOf(tester, head), hovered, reason: '悬停首段没变色');
    expect(
      _fillColorOf(tester, tail),
      hovered,
      reason: '悬停首段时续段没跟着变色（D6-1 要求同一计划行整条同步）',
    );

    // 反过来：鼠标压在续段上，首段也要亮 —— 用户看到的是同一条任务。
    await mouse.moveTo(const Offset(1395, 2995));
    await tester.pump();
    expect(_fillColorOf(tester, head), base, reason: '移出后没有回落');

    await mouse.moveTo(tester.getCenter(tail));
    await tester.pump();
    expect(_fillColorOf(tester, tail), hovered, reason: '悬停续段没变色');
    expect(
      _fillColorOf(tester, head),
      hovered,
      reason: '悬停续段时首段没跟着变色（D6-1 要求同一计划行整条同步）',
    );

    await _flushTimers(tester);
  });

  // --------------------------------------------------------- ② 选中：环 + 把手
  testWidgets('② 单击选中 ⇒ 高亮环 + 上下把手；续段不挂把手', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await TimelineStore(harness.repos).createTodoWithSlot(
      date: _today,
      title: '跨小时选中',
      startMinute: 9 * 60 + 50,
      endMinute: 10 * 60 + 20,
    );
    await harness.mount(tester);
    await _settle(tester);

    final SlotLayout layout = _layoutOf(tester);
    final SlotSegment headSeg = layout.segments.firstWhere(
      (SlotSegment s) => s.entry.title == '跨小时选中' && s.isHead,
    );
    final String id = headSeg.entry.id;
    final int tailRow = layout.segments
        .firstWhere(
          (SlotSegment s) =>
              s.entry.id == id && !s.isHead,
        )
        .row;
    final Finder head = _entryOf(id);

    // 未选中：没有环、没有把手。
    expect(_ringOf(id), findsNothing);
    expect(_handleOf(id, startEdge: true), findsNothing);
    expect(_handleOf(id, startEdge: false), findsNothing);

    await _tapEntry(tester, id);

    expect(_ringOf(id), findsOneWidget, reason: '选中后没有高亮环');
    // 把手是**逐条一条**：首段与续段各挂一个的话这里会命中两个。
    expect(
      _handleOf(id, startEdge: true),
      findsOneWidget,
      reason: '上把手不该出现在续段（同一条任务只该有一对边界）',
    );
    expect(_handleOf(id, startEdge: false), findsOneWidget);
    // 把手必须贴在**首段顶边**与**末段底边**（B28-1：上把手挂首段、下把手挂末段）。
    final Rect headRect = tester.getRect(head);
    final Rect upRect = tester.getRect(_handleOf(id, startEdge: true));
    final Rect downRect = tester.getRect(_handleOf(id, startEdge: false));
    expect(
      (upRect.center.dy - headRect.top).abs(),
      lessThanOrEqualTo(6),
      reason: '上把手没贴在首段顶边（等于没挂在首段上）',
    );
    final Rect tailRect = tester.getRect(_continuationOf(id, tailRow));
    expect(
      (downRect.center.dy - tailRect.bottom).abs(),
      lessThanOrEqualTo(6),
      reason: '下把手没贴在末段底边（B28-1：结束时间属于末段）',
    );

    // 选中态也是整条同步的底色；且高亮环不改外壳自身的边框。
    const ThemeTokens tokens = ThemeTokens.light;
    final Color selected = fillOfSlot(headSeg.entry, tokens, selected: true);
    expect(selected, isNot(fillOfSlot(headSeg.entry, tokens)));
    expect(_fillColorOf(tester, head), selected, reason: '首段没有选中色');
    expect(
      _fillColorOf(tester, _continuationOf(id, tailRow)),
      selected,
      reason: '续段没有跟着选中色',
    );
    final Border border = _borderOf(tester, head);
    expect(border.left.width, 2, reason: '高亮环改写了外壳的左边框');
    expect(border.top.color, tokens.hair);

    await _flushTimers(tester);
  });

  // -------------------------------------------------- ③ 再次单击 ⇒ 开详情窗
  testWidgets('③ 已选中再次单击 ⇒ 开详情窗（不是取消选中）', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await TimelineStore(harness.repos).createTodoWithSlot(
      date: _today,
      title: '再看一遍',
      startMinute: 9 * 60,
      endMinute: 9 * 60 + 15,
    );
    await harness.mount(tester);
    await _settle(tester);

    final List<PlanItemData> plans = (await tester.runAsync(
      () => harness.repos.planItem.listByDate(_today),
    ))!;
    final String id = plans.single.id;

    await _tapEntry(tester, id);
    expect(_ringOf(id), findsOneWidget);
    expect(
      find.text('任务详情'),
      findsNothing,
      reason: '第一次单击只该选中，不该开窗',
    );

    await _tapEntry(tester, id);
    expect(
      find.text('任务详情'),
      findsOneWidget,
      reason: '已选中再点一次必须开任务详情窗',
    );
    // 契约 §9.3：不实现「再次单击取消选中」—— 环仍在。
    expect(_ringOf(id), findsOneWidget);

    await _flushTimers(tester);
  });

  // ------------------------------------------- ④ 点空白取消 / 点另一块改选
  testWidgets('④ 点空白取消选中；点另一块改选', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await TimelineStore(harness.repos).createTodoWithSlot(
      date: _today,
      title: '甲',
      startMinute: 9 * 60,
      endMinute: 9 * 60 + 15,
    );
    await TimelineStore(harness.repos).createTodoWithSlot(
      date: _today,
      title: '乙',
      startMinute: 13 * 60,
      endMinute: 13 * 60 + 15,
    );
    await harness.mount(tester);
    await _settle(tester);

    final List<PlanItemData> plans = (await tester.runAsync(
      () => harness.repos.planItem.listByDate(_today),
    ))!;
    final String idA = plans.firstWhere((p) => p.title == '甲').id;
    final String idB = plans.firstWhere((p) => p.title == '乙').id;

    await _tapEntry(tester, idA);
    expect(_ringOf(idA), findsOneWidget);

    // 点空白：16:00 那一带没有任何条目。命中落在 `_SlotPainter` 覆盖的格线上。
    final Rect grid = tester.getRect(find.byKey(const ValueKey<String>('day-grid')));
    await tester.tapAt(
      Offset(grid.left + grid.width / 2, grid.top + 10 * 60 / 60 * 44 - 20),
    );
    await _settle(tester);
    expect(_ringOf(idA), findsNothing, reason: '点空白没有取消选中');
    expect(_ringOf(idB), findsNothing);
    expect(_handleOf(idA, startEdge: true), findsNothing);

    // 改选：选中甲之后再点乙 ⇒ 环从甲搬到乙，且**不**顺手开窗。
    await _tapEntry(tester, idA);
    expect(_ringOf(idA), findsOneWidget);
    await _tapEntry(tester, idB);
    expect(_ringOf(idA), findsNothing, reason: '改选后旧选中没有撤销');
    expect(_ringOf(idB), findsOneWidget, reason: '改选没有生效');
    expect(find.text('任务详情'), findsNothing, reason: '改选不该开详情窗');

    await _flushTimers(tester);
  });

  // ---------------------------------------------------- ⑤ 拖上边界改开始
  testWidgets('⑤ 拖上边界 ⇒ 只改 planned_start；拖动中不落库；越界夹取', (
    tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await TimelineStore(harness.repos).createTodoWithSlot(
      date: _today,
      title: '拖开始',
      startMinute: 9 * 60,
      endMinute: 10 * 60,
    );
    await harness.mount(tester);
    await _settle(tester);

    final String id = (await tester.runAsync(
      () => harness.repos.planItem.listByDate(_today),
    ))!.single.id;
    await _tapEntry(tester, id);

    final Finder startHandle = _handleOf(id, startEdge: true);
    expect(startHandle, findsOneWidget);

    // 期望值由**实际渲染的布局**反算：22px 落在一小时 = 44px 的行里 ⇒ +30 分钟。
    final SlotLayout layout = _layoutOf(tester);
    final int predicted = alignMinuteDown(
      layout.minuteAt(layout.yOfMinute(9 * 60) + 22),
    );
    expect(predicted, 9 * 60 + 30, reason: '场景前提：22px 必须是 30 分钟');

    final TestGesture drag = await tester.startGesture(
      tester.getCenter(startHandle),
    );
    await tester.pump();
    // 第一段 20px 只用来越过 `kTouchSlop`：`DragStartBehavior.start` 会把它
    // 折进起点、**不产生** onUpdate，所以真正进 `_resizeAccumDy` 的是后面 22px。
    await drag.moveBy(const Offset(0, 20));
    await tester.pump();
    await drag.moveBy(const Offset(0, 22));
    await tester.pump();
    // 拖动中：只改本地 state，一个字节都不许落库。
    expect(
      (await _planById(tester, harness, id)).plannedStart,
      9 * 60,
      reason: '拖动过程中就写了库',
    );
    await drag.up();
    await tester.pump();
    await _settle(tester);

    final PlanItemData moved = await _planById(tester, harness, id);
    expect(moved.plannedStart, predicted, reason: '拖上边界没把 planned_start 改对');
    expect(moved.plannedEnd, 10 * 60, reason: '拖上边界不许动 planned_end');

    // 继续往下越过「结束 - 1」⇒ 夹在 end - 1（C6：最短 1 分钟，start < end 恒成立）。
    final SlotLayout layout2 = _layoutOf(tester);
    final int raw = layout2.minuteAt(layout2.yOfMinute(moved.plannedStart!) + 220);
    expect(raw, greaterThan(10 * 60 - 15), reason: '场景前提：这一拖会越过下界');

    final TestGesture drag2 = await tester.startGesture(
      tester.getCenter(_handleOf(id, startEdge: true)),
    );
    await tester.pump();
    await drag2.moveBy(const Offset(0, 20));
    await tester.pump();
    await drag2.moveBy(const Offset(0, 220));
    await tester.pump();
    await drag2.up();
    await tester.pump();
    await _settle(tester);

    final PlanItemData clamped = await _planById(tester, harness, id);
    expect(clamped.plannedStart, 10 * 60 - 1, reason: 'C6：开始时间应夹在结束前 1 分钟');
    expect(clamped.plannedEnd, 10 * 60);

    await _flushTimers(tester);
  });

  // ---------------------------------------------------- ⑥ 拖下边界改结束
  testWidgets('⑥ 拖下边界 ⇒ 只改 planned_end；越界夹取 start + 1', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await TimelineStore(harness.repos).createTodoWithSlot(
      date: _today,
      title: '拖结束',
      startMinute: 9 * 60,
      endMinute: 10 * 60,
    );
    await harness.mount(tester);
    await _settle(tester);

    final String id = (await tester.runAsync(
      () => harness.repos.planItem.listByDate(_today),
    ))!.single.id;
    await _tapEntry(tester, id);

    final Finder endHandle = _handleOf(id, startEdge: false);
    expect(endHandle, findsOneWidget);

    // 往上拖 220px：越过 06:00 上边界（`minuteAt` 先夹 y）⇒ 夹在 start + 1。
    final SlotLayout layout = _layoutOf(tester);
    final int rawUp = layout.minuteAt(layout.yOfMinute(10 * 60) - 220);
    expect(rawUp, lessThan(9 * 60 + 1), reason: '场景前提：这一拖会越过上界');

    final TestGesture drag = await tester.startGesture(tester.getCenter(endHandle));
    await tester.pump();
    await drag.moveBy(const Offset(0, -20));
    await tester.pump();
    await drag.moveBy(const Offset(0, -220));
    await tester.pump();
    expect(
      (await _planById(tester, harness, id)).plannedEnd,
      10 * 60,
      reason: '拖动过程中就写了库',
    );
    await drag.up();
    await tester.pump();
    await _settle(tester);

    final PlanItemData clamped = await _planById(tester, harness, id);
    expect(clamped.plannedEnd, 9 * 60 + 1, reason: 'C6：结束时间应夹在开始后 1 分钟');
    expect(clamped.plannedStart, 9 * 60, reason: '拖下边界不许动 planned_start');

    // 再往回拖 22px（+30 分钟）⇒ 结束往后挪，同样只动这一头。
    //
    // B26 起最短持续是 1 分钟（C6），上一步夹出来的块只有 540–541、约 6px
    // 宽，下缘把手已经窄到点不准 —— 先把块恢复成一小时的正常形态再拖。
    await tester.runAsync(
      () => TimelineStore(harness.repos).reschedule(
        planItemId: id,
        startMinute: 9 * 60,
        endMinute: 10 * 60,
      ),
    );
    await _settle(tester);

    final SlotLayout layout2 = _layoutOf(tester);
    final int predicted = layout2.minuteAt(layout2.yOfMinute(10 * 60) + 22);
    expect(predicted, 10 * 60 + 30, reason: '场景前提：22px 在 44px/小时 上正好半小时');

    final TestGesture drag2 = await tester.startGesture(
      tester.getCenter(_handleOf(id, startEdge: false)),
    );
    await tester.pump();
    await drag2.moveBy(const Offset(0, 20));
    await tester.pump();
    await drag2.moveBy(const Offset(0, 22));
    await tester.pump();
    await drag2.up();
    await tester.pump();
    await _settle(tester);

    final PlanItemData moved = await _planById(tester, harness, id);
    expect(moved.plannedEnd, predicted, reason: '拖下边界没把 planned_end 改对');
    expect(moved.plannedStart, 9 * 60);

    await _flushTimers(tester);
  });

  // ------------------------------------------------- ⑦ 右栏显示自己的截止日
  testWidgets('⑦ 右栏条目显示自己的 due_date；空日期不占位、条目一条不丢', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await tester.runAsync(() async {
      await harness.repos.todo.create(title: '有日期', dueDate: '2026-11-20');
      await harness.repos.todo.create(title: '没日期');
    });
    await harness.mount(tester);
    await _settle(tester);

    expect(find.text('有日期'), findsOneWidget);
    expect(find.text('没日期'), findsOneWidget);
    expect(
      find.text('截止 2026-11-20'),
      findsOneWidget,
      reason: '右栏没有显示条目自己的 due_date',
    );
    expect(
      find.textContaining('截止'),
      findsOneWidget,
      reason: '空日期的条目不该渲染前缀（不占位、不留空档）',
    );

    await _flushTimers(tester);
  });

  // ------------------------------------------------ ⑧ 右栏按 due_date 排序
  testWidgets('⑧ 右栏按 due_date 升序、空日期排最后、同键保持原序', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    // 创建序 = 晚到期 → 早到期 → 无日期甲 → 无日期乙。
    // 排序必须是「早到期 → 晚到期 → 无日期甲 → 无日期乙」：
    // 前两位证明按日期翻面，后两位证明空日期一律垫底且彼此仍是原序（稳定）。
    await tester.runAsync(() async {
      await harness.repos.todo.create(title: '晚到期', dueDate: '2026-12-01');
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await harness.repos.todo.create(title: '早到期', dueDate: '2026-11-15');
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await harness.repos.todo.create(title: '无日期甲');
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await harness.repos.todo.create(title: '无日期乙');
    });
    await harness.mount(tester);
    await _settle(tester);

    double yOf(String title) => tester.getTopLeft(find.text(title)).dy;

    // 集合不变：四条都在，没有按日期过滤掉谁。
    for (final String title in <String>['晚到期', '早到期', '无日期甲', '无日期乙']) {
      expect(find.text(title), findsOneWidget, reason: '右栏丢了条目：$title');
    }

    expect(yOf('早到期'), lessThan(yOf('晚到期')), reason: '没有按 due_date 升序');
    expect(yOf('晚到期'), lessThan(yOf('无日期甲')), reason: '空日期没有排在有日期之后');
    expect(yOf('无日期甲'), lessThan(yOf('无日期乙')), reason: '同键没有保持原序（不稳定）');

    await _flushTimers(tester);
  });
}