// =============================================================================
// B28：下边界把手必须落在末段 + 左右把手必须能纵向跨小时拖动
// =============================================================================
// 对应 `docs/b28-plan.md` §2 与 §3 T1–T7。两个缺陷各有**独立**的可观测形态：
//
//   缺陷 1（B28-1，下边界落在首段）：上下把手原来「只挂首段、且首段挂一对」，
//     跨小时条目的下边界把手因此落在**首段的底** —— 那里正是整点的行界，往下
//     拖一点就被夹回、往上拖一下又回到整点。用户报的「无法把结束时间跨小时
//     减小」就是这么来的。T1 直接判「`day-grid-handle-end-*` 的 y 落在末段
//     行带、且不在首行行带」；T2 判「从末段下边界上拖一行 ⇒ end 减 60」。
//
//   缺陷 2（B28-2，左右把手只能横拖）：那两个把手原来只有横向识别器，纯纵向
//     位移谁都认领不了 ⇒ 抓边界上下拖毫无反应。T4a / T4b 判「纵拖一行 ⇒
//     边界分钟 ±60」。
//
// 断言的鉴别力来源：场景起点一律**不在整点**（:50 / :30），`yOfMinute` 与段
// 渲染上缘因此差几十像素，任何一处回退（位置算错、基准漂移）都会当场判红。
//
// 几何口径与 b25 / b26 / b27 同源：`SlotLayout` 的像素是 `_SlotPainter` 那个
// `CustomPaint` 的**局部**坐标，而 `tester.getRect` 给的是**全局**坐标 —— 两者
// 差 `_Geom.origin`。行高一律从 `layout.rowHeights[row]` 取，不写死 44。
// =============================================================================

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:fluxlog/src/widgets/timeline/day_grid.dart';
import 'package:fluxlog/src/widgets/timeline/slot_layout.dart';
import 'package:fluxlog/src/widgets/timeline/slot_state.dart';
import 'package:fluxlog/src/widgets/timeline/timeline_store.dart';

import 'l10n_harness.dart';

const String _today = '2026-11-09';

/// 吃掉 `kTouchSlop`（18）的首段位移。`DragStartBehavior.start` 不把这一段投给
/// `on*DragUpdate`（b25 / b26 / b27 实证），所以它只负责让识别器认领手势，
/// 不计入业务位移。
const double _kSlop = 20;

final class _Harness {
  _Harness._(this.db, this.container, this.repos);

  final FluxLogDatabase db;
  final ProviderContainer container;
  final FluxLogRepositories repos;

  static _Harness create({DayWindow? window}) {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b28-edge-cross-hour',
    );
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
        selectedDateProvider.overrideWith((ref) => _today),
        if (window != null) dayWindowProvider.overrideWithValue(window),
      ],
    );
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(db, container, repos);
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

/// 段的绘制坐标系 → 全局坐标。`origin` 就是网格 `Stack` 的原点。
final class _Geom {
  const _Geom({
    required this.layout,
    required this.origin,
    required this.gridWidth,
  });

  final SlotLayout layout;
  final Offset origin;
  final double gridWidth;

  List<SlotSegment> segmentsOf(String id) => layout.segments
      .where((SlotSegment s) => s.entry.id == id)
      .toList(growable: false);

  /// 某条目**首段**渲染出来的矩形（`Draggable` 只挂在首段，与段条目同尺寸）。
  Rect renderedRectOf(WidgetTester tester, String id) {
    final Finder draggable = find.byWidgetPredicate(
      (Widget w) => w is Draggable<String> && w.data == 'plan:$id',
      description: '段上的 Draggable（plan:$id）',
    );
    return tester.getRect(draggable);
  }
}

void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 等库写入 / 流刷新落地。`pumpAndSettle` 会被 drift 的常驻微任务挂到超时
/// （b23–b27 同款口径）。
Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
  );
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
}

_Geom _geomOf(WidgetTester tester) {
  final CustomPaint paint = tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .firstWhere(
        (CustomPaint p) =>
            p.painter != null &&
            p.painter!.runtimeType.toString() == '_SlotPainter',
        orElse: () => throw StateError('找不到 _SlotPainter：网格还没建起来'),
      );
  final dynamic painter = paint.painter;
  final SlotLayout layout = painter.layout as SlotLayout;
  final Rect rect = tester.getRect(find.byWidget(paint));
  return _Geom(layout: layout, origin: rect.topLeft, gridWidth: rect.width);
}

/// 左右边界把手的 key（B25 起就有，B28 只给它补了纵向回调）。
Finder _edgeHandle(String edge, String id) =>
    find.byKey(ValueKey<String>('day-grid-edge-handle-$edge-$id'));

/// 上下边界把手的 key（B23 起就有，B28 改的是它挂在哪一段）。
Finder _verticalHandle(String edge, String id) =>
    find.byKey(ValueKey<String>('day-grid-handle-$edge-$id'));

/// 把鼠标移到 [at] 并停住 —— 触发 `MouseRegion.onEnter` ⇒ `_hoveredId` 落地。
///
/// 上下把手仍要求「悬停 / 选中 / 拖动中」才挂载（B26 · C8/C10），所以凡是要
/// 判上下把手几何的用例都得先走这一步。必须用**鼠标**指针：触摸不产生
/// enter / exit。
Future<void> _hover(WidgetTester tester, Offset at) async {
  final TestGesture mouse = await tester.createGesture(
    kind: PointerDeviceKind.mouse,
  );
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  await tester.pump();
  await mouse.moveTo(at);
  await tester.pump();
}

/// 起手一次纵向拖动，并**停在拖动中**（不松手），把断言机会留给调用方。
///
/// 先走 `±_kSlop` 让识别器认领手势（这一段不计入业务位移），再走 [dy]。
/// 这里同时是 B28-2 的取证手段：修之前，左右把手没有纵向识别器，这一串
/// 位移会被外层 `Draggable` 认领成整条拖拽（或干脆无人认领），边界分钟
/// 纹丝不动。
Future<TestGesture> _startVerticalDrag(
  WidgetTester tester,
  Offset at,
  double dy,
) async {
  final TestGesture gesture = await tester.startGesture(at);
  await tester.pump();
  await gesture.moveBy(Offset(0, dy < 0 ? -_kSlop : _kSlop));
  await tester.pump();
  await gesture.moveBy(Offset(0, dy));
  await tester.pump();
  return gesture;
}

/// 一次完整的横向拖动（`_kSlop` 只让识别器认领，不计入业务位移）。
Future<void> _dragHorizontal(
  WidgetTester tester,
  Offset at,
  double dx,
) async {
  final TestGesture gesture = await tester.startGesture(at);
  await tester.pump();
  await gesture.moveBy(Offset(dx < 0 ? -_kSlop : _kSlop, 0));
  await tester.pump();
  await gesture.moveBy(Offset(dx, 0));
  await tester.pump();
  await gesture.up();
  await tester.pump();
  await _settle(tester);
}

Future<String> _seed(
  WidgetTester tester,
  _Harness harness, {
  required int startMinute,
  required int endMinute,
  String title = '写方案',
}) async {
  await TimelineStore(harness.repos).createTodoWithSlot(
    date: _today,
    title: title,
    startMinute: startMinute,
    endMinute: endMinute,
  );
  final List<PlanItemData>? rows = await tester.runAsync(
    () => harness.repos.planItem.listByDate(_today),
  );
  final PlanItemData row = rows!.firstWhere(
    (PlanItemData r) => r.plannedStart == startMinute,
  );
  return row.id;
}

Future<PlanItemData> _rowOf(
  WidgetTester tester,
  _Harness harness,
  String id,
) async {
  final List<PlanItemData>? rows = await tester.runAsync(
    () => harness.repos.planItem.listByDate(_today),
  );
  return rows!.firstWhere((PlanItemData r) => r.id == id);
}

/// `reschedule` 落库次数（账本里该 plan_item 的行数）。
///
/// 种子自己也写一行，所以断言一律用「拖动前后的增量」而不是绝对值。
Future<int> _oplogCountOf(
  WidgetTester tester,
  _Harness harness,
  String id,
) async {
  final int? count = await tester.runAsync(() async {
    final List<OplogData> rows = await harness.db.select(harness.db.oplog).get();
    return rows
        .where((OplogData o) => o.entityTable == 'plan_item' && o.entityId == id)
        .length;
  });
  return count!;
}

void main() {
  // ---------------------------------------------------------------------------
  // T1：下边界把手必须挂在**末段**，上边界必须留在**首段**
  // ---------------------------------------------------------------------------
  testWidgets('T1：跨小时条目的下边界把手落在末段行带、不在首行行带', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String id = await _seed(
      tester,
      harness,
      startMinute: 9 * 60 + 50,
      endMinute: 11 * 60 + 20,
    );
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    final List<SlotSegment> segs = geom.segmentsOf(id);
    expect(
      segs,
      hasLength(3),
      reason: '场景前提：09:50–11:20 跨 10:00 / 11:00 ⇒ 三段',
    );

    final Rect headRect = geom.renderedRectOf(tester, id);
    await _hover(tester, headRect.center);
    expect(
      _verticalHandle('end', id),
      findsOneWidget,
      reason: '末段下边界把手没挂载（B26 · C8）',
    );

    final int headRow = geom.layout.rowOfMinute(segs.first.rowStartMinute);
    final int tailRow = geom.layout.rowOfMinute(segs.last.rowStartMinute);
    final List<double> tops = geom.layout.rowTops;

    final Rect endHandle = tester.getRect(_edgeHandle('end', id));
    final double endTopLocal = endHandle.top - geom.origin.dy;
    expect(
      endTopLocal,
      greaterThanOrEqualTo(tops[tailRow] - 1.5),
      reason: '下边界把手不在末段行带（B28-1 回归：仍挂在首段）',
    );
    expect(
      endTopLocal,
      lessThan(tops[tailRow + 1] + 1.5),
      reason: '下边界把手越过了末段行带的下沿',
    );
    expect(
      endTopLocal,
      greaterThanOrEqualTo(tops[headRow + 1] - 1.5),
      reason: '下边界把手还压在首段行带里 ⇒ 拖的是首段的底（正好是整点行界）',
    );

    // 另一半同样重要：上边界必须留在首段，否则「改开始时间」也会错位。
    final Rect startHandle = tester.getRect(_edgeHandle('start', id));
    final double startTopLocal = startHandle.top - geom.origin.dy;
    expect(
      startTopLocal,
      greaterThanOrEqualTo(tops[headRow] - 1.5),
      reason: '上边界不在首段行带',
    );
    expect(
      startTopLocal,
      lessThan(tops[headRow + 1] + 1.5),
      reason: '上边界被挪出了首段行带',
    );
  });

  // ---------------------------------------------------------------------------
  // T2 + T6：从末段下边界上拖一行 ⇒ end 减 60（跨小时减小），过程中跟着指针
  // ---------------------------------------------------------------------------
  testWidgets('T2/T6：末段下边界上拖一行 ⇒ end 减 60 且末段下缘跟着指针', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String id = await _seed(
      tester,
      harness,
      startMinute: 9 * 60 + 50,
      endMinute: 11 * 60 + 20,
    );
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    final List<SlotSegment> segs = geom.segmentsOf(id);
    expect(segs, hasLength(3), reason: '场景前提：09:50–11:20 跨两行');

    await _hover(tester, geom.renderedRectOf(tester, id).center);
    final Rect handle = tester.getRect(_edgeHandle('end', id));
    final int oplogBefore = await _oplogCountOf(tester, harness, id);

    final int tailRow = geom.layout.rowOfMinute(segs.last.rowStartMinute);
    final double rowH = geom.layout.rowHeights[tailRow];
    final TestGesture gesture = await _startVerticalDrag(
      tester,
      handle.center,
      -rowH,
    );

    // T6：末段下缘 = 下边界把手的下缘（把手高度 = 段矩形高度），必须跟着指针。
    expect(
      tester.getRect(_edgeHandle('end', id)).bottom,
      closeTo(handle.bottom - rowH, 1.5),
      reason: '拖下边界时末段下缘没跟着指针走（预览没平移被拖的那一段）',
    );

    await gesture.up();
    await tester.pump();
    await _settle(tester);

    final PlanItemData row = await _rowOf(tester, harness, id);
    expect(
      row.plannedEnd,
      680 - 60,
      reason: '结束时间没跨小时减小：仍是 ${row.plannedEnd}（1120 → 应 1020）',
    );
    expect(
      row.plannedStart,
      590,
      reason: '起点被带动了（${row.plannedStart}）⇒ 走的是整条拖拽',
    );
    expect(
      row.plannedEnd! >= row.plannedStart! + 1,
      isTrue,
      reason: '夹取失效：end 吞掉了 start',
    );
    expect(
      await _oplogCountOf(tester, harness, id) - oplogBefore,
      1,
      reason: '一次拖动必须只落一次库',
    );
  });

  // ---------------------------------------------------------------------------
  // T3：末段下边界零位移 ⇒ 预览矩形与静态矩形逐像素重合，且不落库
  // ---------------------------------------------------------------------------
  testWidgets('T3：末段下边界起手零位移 ⇒ 预览与静态矩形逐像素重合', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String id = await _seed(
      tester,
      harness,
      startMinute: 9 * 60 + 50,
      endMinute: 11 * 60 + 20,
    );
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    expect(geom.segmentsOf(id), hasLength(3), reason: '场景前提：03 段');
    await _hover(tester, geom.renderedRectOf(tester, id).center);

    final Rect before = tester.getRect(_edgeHandle('end', id));
    final int oplogBefore = await _oplogCountOf(tester, harness, id);

    // 只走 slop、业务位移 0：预览必须一动不动。
    final TestGesture gesture = await _startVerticalDrag(tester, before.center, 0);
    final Rect during = tester.getRect(_edgeHandle('end', id));
    expect(during.left, closeTo(before.left, 0.01), reason: '起手瞬间横向跳位');
    expect(during.top, closeTo(before.top, 0.01), reason: '起手瞬间纵向跳位');
    expect(during.right, closeTo(before.right, 0.01), reason: '起手瞬间宽度变了');
    expect(during.bottom, closeTo(before.bottom, 0.01), reason: '起手瞬间高度变了');

    await gesture.up();
    await tester.pump();
    await _settle(tester);

    expect(
      await _oplogCountOf(tester, harness, id) - oplogBefore,
      0,
      reason: '零位移却落库 ⇒ 预览分钟与原分钟不等',
    );
    expect(
      (await _rowOf(tester, harness, id)).plannedEnd,
      680,
      reason: '零位移改写了结束时间',
    );
  });

  // ---------------------------------------------------------------------------
  // T4a：右边界（end）把手下拖一行 ⇒ end +60
  // ---------------------------------------------------------------------------
  testWidgets('T4a：右边界把手纵拖一行 ⇒ end +60', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    // 09:00–10:30 跨 10:00 ⇒ 两段，末段 10:00–10:30 承载右边界。
    final String id = await _seed(
      tester,
      harness,
      startMinute: 9 * 60,
      endMinute: 10 * 60 + 30,
    );
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    final List<SlotSegment> segs = geom.segmentsOf(id);
    expect(segs, hasLength(2), reason: '场景前提：09:00–10:30 跨 10:00');

    // 左右把手常挂、不要求先选中（B25 · D9），故这里不悬停。
    final Rect handle = tester.getRect(_edgeHandle('end', id));
    final int tailRow = geom.layout.rowOfMinute(segs.last.rowStartMinute);
    final double rowH = geom.layout.rowHeights[tailRow];

    final TestGesture gesture = await _startVerticalDrag(
      tester,
      handle.center,
      rowH,
    );
    expect(
      tester.getRect(_edgeHandle('end', id)).top,
      closeTo(handle.top + rowH, 1.5),
      reason: '纵向拖动没有生效（B28-2：把手只有横向识别器时会纹丝不动）',
    );

    await gesture.up();
    await tester.pump();
    await _settle(tester);

    final PlanItemData row = await _rowOf(tester, harness, id);
    expect(
      row.plannedEnd,
      630 + 60,
      reason: '右边界纵拖一行没把结束时间推后一小时：${row.plannedEnd}',
    );
    expect(
      row.plannedStart,
      540,
      reason: '起点被改了（${row.plannedStart}）',
    );
  });

  // ---------------------------------------------------------------------------
  // T4b：左边界（start）把手下拖一行 ⇒ start +60
  // ---------------------------------------------------------------------------
  testWidgets('T4b：左边界把手纵拖一行 ⇒ start +60', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String id = await _seed(
      tester,
      harness,
      startMinute: 9 * 60 + 50,
      endMinute: 11 * 60 + 20,
    );
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    final List<SlotSegment> segs = geom.segmentsOf(id);
    expect(segs, hasLength(3), reason: '场景前提：09:50–11:20 跨两行');

    final Rect handle = tester.getRect(_edgeHandle('start', id));
    final int headRow = geom.layout.rowOfMinute(segs.first.rowStartMinute);
    final double rowH = geom.layout.rowHeights[headRow];

    final TestGesture gesture = await _startVerticalDrag(
      tester,
      handle.center,
      rowH,
    );
    expect(
      tester.getRect(_edgeHandle('start', id)).top,
      closeTo(handle.top + rowH, 1.5),
      reason: '左边界纵向拖动没有生效（B28-2）',
    );

    await gesture.up();
    await tester.pump();
    await _settle(tester);

    final PlanItemData row = await _rowOf(tester, harness, id);
    expect(
      row.plannedStart,
      590 + 60,
      reason: '左边界纵拖一行没把开始时间推后一小时：${row.plannedStart}',
    );
    expect(
      row.plannedEnd,
      680,
      reason: '终点被改了（${row.plannedEnd}）',
    );
  });

  // ---------------------------------------------------------------------------
  // T5a：横向不回归 —— 右边界拖到小时末可以继续扩展（原有能力必须还在）
  // ---------------------------------------------------------------------------
  testWidgets('T5a / 横向不回归：右边界右拖三列 ⇒ end 越过整点扩展', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String id = await _seed(
      tester,
      harness,
      startMinute: 9 * 60,
      endMinute: 9 * 60 + 30,
    );
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    final double cellWidth = geom.gridWidth / kGridCols;
    final Rect handle = tester.getRect(_edgeHandle('end', id));

    // 三列 = 45 分钟：09:30 → 10:15，必然跨过整点行界。
    await _dragHorizontal(tester, handle.center, 3 * cellWidth);

    final PlanItemData row = await _rowOf(tester, harness, id);
    expect(
      row.plannedEnd,
      570 + 45,
      reason: '右边界横向拖动被削弱：${row.plannedEnd}（应 615 = 10:15）',
    );
    expect(row.plannedStart, 540, reason: '起点被改了（${row.plannedStart}）');
  });

  // ---------------------------------------------------------------------------
  // T5b：横向不回归 —— 左边界拖到小时始可以继续扩展
  // ---------------------------------------------------------------------------
  testWidgets('T5b / 横向不回归：左边界左拖三列 ⇒ start 越过整点扩展', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String id = await _seed(
      tester,
      harness,
      startMinute: 9 * 60,
      endMinute: 9 * 60 + 30,
    );
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    final double cellWidth = geom.gridWidth / kGridCols;
    final Rect handle = tester.getRect(_edgeHandle('start', id));

    await _dragHorizontal(tester, handle.center, -3 * cellWidth);

    final PlanItemData row = await _rowOf(tester, harness, id);
    expect(
      row.plannedStart,
      540 - 45,
      reason: '左边界横向拖动被削弱：${row.plannedStart}（应 495 = 08:15）',
    );
    expect(row.plannedEnd, 570, reason: '终点被改了（${row.plannedEnd}）');
  });

  // ---------------------------------------------------------------------------
  // T7：松手只落一次库，且落的就是预览值
  // ---------------------------------------------------------------------------
  testWidgets('T7：纵向拖右边界松手 ⇒ 只落一次 reschedule 且参数 == 预览值', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    // 10:00–12:00 跨 11:00 ⇒ 两段，末段 11:00–12:00 承载右边界。
    final String id = await _seed(
      tester,
      harness,
      startMinute: 10 * 60,
      endMinute: 12 * 60,
    );
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    final List<SlotSegment> segs = geom.segmentsOf(id);
    expect(segs, hasLength(2), reason: '场景前提：10:00–12:00 跨 11:00');

    final Rect handle = tester.getRect(_edgeHandle('end', id));
    final int oplogBefore = await _oplogCountOf(tester, harness, id);
    final int tailRow = geom.layout.rowOfMinute(segs.last.rowStartMinute);
    final double rowH = geom.layout.rowHeights[tailRow];

    // 预览：一行 = 60 分钟 ⇒ 末段整体下移一整行。
    final TestGesture gesture = await _startVerticalDrag(
      tester,
      handle.center,
      rowH,
    );
    final double previewShift =
        tester.getRect(_edgeHandle('end', id)).top - handle.top;
    expect(
      previewShift,
      closeTo(geom.layout.yOfMinute(720 + 60) - geom.layout.yOfMinute(720), 1.5),
      reason: '预览位移与「预览分钟 → 像素」不同源（$previewShift）',
    );

    await gesture.up();
    await tester.pump();
    await _settle(tester);

    expect(
      await _oplogCountOf(tester, harness, id) - oplogBefore,
      1,
      reason: '松手必须只落一次 reschedule',
    );
    final PlanItemData row = await _rowOf(tester, harness, id);
    expect(
      row.plannedEnd,
      720 + 60,
      reason: '落库参数与预览值不一致：${row.plannedEnd}（预览应为 780）',
    );
    expect(row.plannedStart, 600, reason: '起点被改了（${row.plannedStart}）');
  });
}