// =============================================================================
// B25 · W2：左右边界把手（F3 / D9–D10）
// =============================================================================
// 判据对应 `docs/b25-plan.md` §5 验收判据 1–5：
//   1. 首段左缘有起点把手、末段右缘有终点把手，把手矩形与段边缘差 ≤2px；
//      命中带 ≥10px、光标是左右缩放；
//   2. 拖终点把手向右 1 列 ⇒ end +15，且一次拖动只写一次 `reschedule`；
//   3. 拖起点把手向左 1 列 ⇒ start −15（向左 = 更早，符号见 §5 括注）；
//   4. 坏样本鉴别力：把「像素 → 列」写成「1px = 1 分钟」的实现必须判红
//      （拖 0.3 列这种不过半格的位移必须一格都不动、一次都不写）；
//   5. 既有 day_grid 行为不得回归 —— 本文件只加不改，回归另跑
//      `timeline_day_grid_test.dart` / `task53_continuation_hit_test.dart` /
//      `b24_day_grid_*`（见交付报告）。
//
// 为什么判据按「列」而不是「分钟」：横轴 1 行 = 1 小时 = `kGridCols`(4) 列，
// 列宽 = 内容区宽 / `kGridCols`。像素 → 列 → 15 分钟吸附是本轮唯一的换算口径，
// 因此这里所有容差都换算成列宽的比例，而不是写死像素。
//
// 几何口径（与源码 `_segmentRectFor` 同源）：段矩形由 `SlotLayout.tileRect`
// 给出，坐标系原点是 `_SlotPainter` 那个 `CustomPaint` 的左上角 —— 它是网格
// `Stack` 里的 `Positioned.fill`，与左右把手**共用一个 Stack**，因此
// `tester.getRect(paint).width` 就是源码里的 `gridWidth`（`day_grid.dart:450`
// 已经扣掉 1px 边框），把手全局矩形可以直接和「段矩形 + 绘制原点」比对。
// =============================================================================

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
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

/// 吃掉 `kTouchSlop`（18）的首段位移。`DragStartBehavior.start` 不把这一段
/// 投递给 `onHorizontalDragUpdate`（b23 `:488` 实证），所以它只用来让识别器
/// 认领这次手势，不计入业务位移。
const double _kSlop = 20;

/// 造一条 09:00–10:30 的条目：跨 10:00 这个整点 ⇒ 布局切成两段，
/// 首段挂起点把手、末段挂终点把手，一条任务只有一对左右边界。
const int _kStartMinute = 9 * 60;
const int _kEndMinute = 10 * 60 + 30;

final class _Harness {
  _Harness._(this.db, this.container, this.repos);

  final FluxLogDatabase db;
  final ProviderContainer container;
  final FluxLogRepositories repos;

  static _Harness create() {
    final db = openInMemoryFluxLogDatabase();
    final repos = FluxLogRepositories(db, deviceId: 'b25-edge-resize-test');
    final container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
        selectedDateProvider.overrideWith((ref) => _today),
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

  /// 一列（15 分钟）的宽度。判据里的「1 列」全部乘它换算成像素。
  double get cellWidth => gridWidth / kGridCols;

  Rect globalOf(Rect local) => local.shift(origin);

  List<SlotSegment> segmentsOf(String id) => layout.segments
      .where((SlotSegment s) => s.entry.id == id)
      .toList(growable: false);
}

void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 等库写入 / 流刷新落地。
///
/// 禁用 `pumpAndSettle`：drift 的流监听一直有微任务，settle 会挂到超时
/// （b23 / b24 同款口径）。`runAsync` 让真实异步队列前进，再定量 pump 把
/// `setState` 的结果画出来。
Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
  );
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
}

/// 网格布局 + 绘制原点 + 内容区宽度，全部问盘上真源要。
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

Finder _edgeHandle(String edge, String id) =>
    find.byKey(ValueKey<String>('day-grid-edge-handle-$edge-$id'));

/// 上下把手（B23）的 key：只在**选中态**的首段挂载，用来反证「边界把手常挂」。
Finder _verticalHandle(String edge, String id) =>
    find.byKey(ValueKey<String>('day-grid-handle-$edge-$id'));

/// 把手自己那层 `MouseRegion` 的光标（它是 `GestureDetector` 的祖先）。
MouseCursor? _cursorOf(WidgetTester tester, Finder handle) {
  final Iterable<MouseRegion> regions = tester.widgetList<MouseRegion>(
    find.ancestor(of: handle, matching: find.byType(MouseRegion)),
  );
  return regions.isEmpty ? null : regions.first.cursor;
}

/// 拖动把手：先吃掉 slop，再按 [steps] 逐段推进（业务位移 = sum(steps)）。
///
/// 分多段是判据要求：一次拖动里指针会分多帧进 `onHorizontalDragUpdate`，
/// 累加与吸附都必须在帧间成立，最后一帧松手只落一次库。
Future<void> _dragEdge(
  WidgetTester tester,
  Finder handle,
  List<double> steps,
) async {
  final TestGesture gesture = await tester.startGesture(
    tester.getCenter(handle),
  );
  await tester.pump();
  await gesture.moveBy(const Offset(_kSlop, 0));
  await tester.pump();
  for (final double step in steps) {
    await gesture.moveBy(Offset(step, 0));
    await tester.pump();
  }
  await gesture.up();
  await tester.pump();
}

/// 造一条 [_kStartMinute]–[_kEndMinute] 的任务并返回 id。
Future<String> _seed(WidgetTester tester, _Harness harness) async {
  await TimelineStore(harness.repos).createTodoWithSlot(
    date: _today,
    title: '写方案',
    startMinute: _kStartMinute,
    endMinute: _kEndMinute,
  );
  final List<PlanItemData>? rows = await tester.runAsync(
    () => harness.repos.planItem.listByDate(_today),
  );
  return rows!.single.id;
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

/// `reschedule` 落库次数（oplog 里该 plan_item 的行数）。
///
/// `FluxLogRepositories` 是 `final class`、字段 `late final`，无法子类化打桩，
/// 因此用「写入副作用」当计数器：一次 upsert 一行 oplog（`task39` 先例）。
Future<int> _oplogCountOf(
  WidgetTester tester,
  _Harness harness,
  String id,
) async {
  final int? count = await tester.runAsync(() async {
    final List<OplogData> rows = await harness.db.select(harness.db.oplog).get();
    return rows
        .where(
          (OplogData o) => o.entityTable == 'plan_item' && o.entityId == id,
        )
        .length;
  });
  return count!;
}

void main() {
  testWidgets('① 跨行条目：起点把手贴首段左缘、终点把手贴末段右缘（差 ≤2px）', (
    tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String id = await _seed(tester, harness);
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    final List<SlotSegment> segs = geom.segmentsOf(id);
    expect(
      segs.length,
      2,
      reason: '场景前提：09:00–10:30 跨 10:00 整点，应被切成两段，实际 ${segs.length} 段',
    );
    final SlotSegment head = segs.firstWhere(
      (SlotSegment s) => !s.continuesAbove,
    );
    final SlotSegment tail = segs.firstWhere(
      (SlotSegment s) => !s.continuesBelow,
    );
    expect(head.row, isNot(tail.row), reason: '场景前提：首段与末段必须落在不同行');

    // 「常挂」：还没选中，边界把手就得在（用户报的缺陷是「抓不到」，
    // 藏进选中态等于没修）；上下把手反过来必须不在。
    expect(
      _edgeHandle('start', id),
      findsOneWidget,
      reason: '首段左缘没有起点把手（未选中态也必须可见）',
    );
    expect(
      _edgeHandle('end', id),
      findsOneWidget,
      reason: '末段右缘没有终点把手（未选中态也必须可见）',
    );
    expect(
      _verticalHandle('end', id),
      findsNothing,
      reason: '场景前提：未选中时不该有上下把手，否则「常挂」这条判不出来',
    );

    final Rect headRect = geom.globalOf(geom.layout.tileRect(head, geom.gridWidth));
    final Rect tailRect = geom.globalOf(geom.layout.tileRect(tail, geom.gridWidth));
    final Rect startRect = tester.getRect(_edgeHandle('start', id));
    final Rect endRect = tester.getRect(_edgeHandle('end', id));

    expect(
      (startRect.left - headRect.left).abs(),
      lessThanOrEqualTo(2.0),
      reason:
          '起点把手左缘 ${startRect.left.toStringAsFixed(2)} 与首段左缘 '
          '${headRect.left.toStringAsFixed(2)} 差超 2px（把手必须贴着段边缘）',
    );
    expect(
      (startRect.top - headRect.top).abs(),
      lessThanOrEqualTo(2.0),
      reason: '起点把手上缘没贴首段上缘（差超 2px）',
    );
    expect(
      (startRect.bottom - headRect.bottom).abs(),
      lessThanOrEqualTo(2.0),
      reason: '起点把手下缘没贴首段下缘（差超 2px）',
    );
    expect(
      (endRect.right - tailRect.right).abs(),
      lessThanOrEqualTo(2.0),
      reason:
          '终点把手右缘 ${endRect.right.toStringAsFixed(2)} 与末段右缘 '
          '${tailRect.right.toStringAsFixed(2)} 差超 2px（把手必须贴着段边缘）',
    );
    expect(
      (endRect.top - tailRect.top).abs(),
      lessThanOrEqualTo(2.0),
      reason: '终点把手上缘没贴末段上缘（差超 2px）',
    );
    expect(
      (endRect.bottom - tailRect.bottom).abs(),
      lessThanOrEqualTo(2.0),
      reason: '终点把手下缘没贴末段下缘（差超 2px）',
    );
    // 首段在上、末段在下：这条把「起点把手挂在首段、终点把手挂在末段」钉死，
    // 只比左缘是分不出来的（两段都在 col 0）。
    expect(
      endRect.top,
      greaterThan(startRect.top),
      reason: '终点把手应挂在**末段**（更靠下），实际却和起点把手同高',
    );

    expect(
      startRect.width,
      greaterThanOrEqualTo(10.0),
      reason: '起点把手命中带宽 ${startRect.width.toStringAsFixed(2)}px < 10px，抓不住',
    );
    expect(
      endRect.width,
      greaterThanOrEqualTo(10.0),
      reason: '终点把手命中带宽 ${endRect.width.toStringAsFixed(2)}px < 10px，抓不住',
    );
    expect(
      startRect.height,
      greaterThanOrEqualTo(10.0),
      reason: '起点把手命中带高 ${startRect.height.toStringAsFixed(2)}px < 10px，抓不住',
    );
    expect(
      _cursorOf(tester, _edgeHandle('start', id)),
      SystemMouseCursors.resizeLeftRight,
      reason: '起点把手的光标不是左右缩放：指针压上去看不出「能左右拖」',
    );
    expect(
      _cursorOf(tester, _edgeHandle('end', id)),
      SystemMouseCursors.resizeLeftRight,
      reason: '终点把手的光标不是左右缩放：指针压上去看不出「能左右拖」',
    );
  });

  testWidgets('② 拖终点把手向右 1.2 列 ⇒ end +18（按分钟，不再吸附整格），且只写一次 reschedule', (
    tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String id = await _seed(tester, harness);
    await harness.mount(tester);
    await _settle(tester);

    final PlanItemData before = await _rowOf(tester, harness, id);
    expect(before.plannedStart, _kStartMinute, reason: '场景前提：起点应是 540');
    expect(before.plannedEnd, _kEndMinute, reason: '场景前提：终点应是 630');
    final int opsBefore = await _oplogCountOf(tester, harness, id);

    final _Geom geom = _geomOf(tester);
    // 三帧走完 1.2 列：B26 起横向位移按「像素 ÷ 列宽 × 15 分钟」换算（C3），
    // 1.2 列 ⇒ 18 分钟，不再吸附成整格。
    await _dragEdge(tester, _edgeHandle('end', id), <double>[
      geom.cellWidth * 0.4,
      geom.cellWidth * 0.4,
      geom.cellWidth * 0.4,
    ]);
    await _settle(tester);

    final PlanItemData after = await _rowOf(tester, harness, id);
    expect(
      after.plannedEnd,
      _kEndMinute + 18,
      reason:
          '拖 1.2 列 ⇒ 终点 ${_kEndMinute + 18}（C3：按分钟换算，1 列 = 15 分钟），'
          '实际 ${after.plannedEnd}（差 1 列说明还在按整格吸附）',
    );
    expect(after.plannedStart, _kStartMinute, reason: '拖终点不许改起点');
    expect(
      await _oplogCountOf(tester, harness, id) - opsBefore,
      1,
      reason: '一次拖动只许写一次 reschedule（多次落库 = 中途每帧都写）',
    );
    expect(
      after.rev,
      before.rev + 1,
      reason: 'rev 必须只前进 1（${before.rev} → ${after.rev}）：多前进就是重复落库',
    );
  });

  testWidgets('③ 拖起点把手向左 1.2 列 ⇒ start −18（按分钟）', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String id = await _seed(tester, harness);
    await harness.mount(tester);
    await _settle(tester);

    final PlanItemData before = await _rowOf(tester, harness, id);
    expect(before.plannedStart, _kStartMinute, reason: '场景前提：起点应是 540');
    final int opsBefore = await _oplogCountOf(tester, harness, id);

    final _Geom geom = _geomOf(tester);
    await _dragEdge(tester, _edgeHandle('start', id), <double>[
      -geom.cellWidth * 0.4,
      -geom.cellWidth * 0.4,
      -geom.cellWidth * 0.4,
    ]);
    await _settle(tester);

    final PlanItemData after = await _rowOf(tester, harness, id);
    expect(
      after.plannedStart,
      _kStartMinute - 18,
      reason:
          '向左拖 1.2 列 ⇒ 起点变早 18 分钟（C3）⇒ ${_kStartMinute - 18}，'
          '实际 ${after.plannedStart}（符号反了就是「向左变晚」）',
    );
    expect(after.plannedEnd, _kEndMinute, reason: '拖起点不许改终点');
    expect(
      await _oplogCountOf(tester, harness, id) - opsBefore,
      1,
      reason: '一次拖动只许写一次 reschedule',
    );
  });

  testWidgets('④ 起点远拖左侧：夹到整日 0 点（C9：不被渲染窗口 06:00 夹死）', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String id = await _seed(tester, harness);
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    await _dragEdge(tester, _edgeHandle('start', id), <double>[
      -geom.cellWidth * 40,
    ]);
    await _settle(tester);

    final PlanItemData after = await _rowOf(tester, harness, id);
    // B26 · C9：夹取下限是**整日** 0 点，不是渲染窗口起点 06:00。
    // `DayWindow.clampMinute` 会把往上/往左拖出来的落点静默压回 360，用户
    // 看到的是「拖到 06:00 就拖不动了」；拖动路径因此改走 `clampToDay`
    // （`slot_state.dart`），只保证 `0 ≤ minute ≤ 1440`。
    expect(
      after.plannedStart,
      0,
      reason:
          '远拖左侧必须夹到整日 0 点，实际 ${after.plannedStart}'
          '（360 说明还被渲染窗口夹着，<0 说明没夹取）',
    );
    expect(after.plannedEnd, _kEndMinute, reason: '夹取不许把终点一起带走');
  });

  testWidgets('⑤ 起点远拖右侧：夹到 end − 1（C6：最短 1 分钟）', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String id = await _seed(tester, harness);
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    await _dragEdge(tester, _edgeHandle('start', id), <double>[
      geom.cellWidth * 40,
    ]);
    await _settle(tester);

    final PlanItemData after = await _rowOf(tester, harness, id);
    expect(
      after.plannedStart,
      _kEndMinute - 1,
      reason:
          '起点最多推到 end − 1 = ${_kEndMinute - 1}（C6：最短 1 分钟），'
          '实际 ${after.plannedStart}（推过头就是 0 长度 / 负长度）',
    );
  });

  testWidgets('⑥ 终点远拖右侧：夹到 1440（当天结束）', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String id = await _seed(tester, harness);
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    await _dragEdge(tester, _edgeHandle('end', id), <double>[
      geom.cellWidth * 60,
    ]);
    await _settle(tester);

    final PlanItemData after = await _rowOf(tester, harness, id);
    expect(
      after.plannedEnd,
      1440,
      reason: '终点最多推到 1440（当天最后一分钟），实际 ${after.plannedEnd}',
    );
    expect(after.plannedStart, _kStartMinute, reason: '夹取不许把起点一起带走');
  });

  testWidgets('⑦ 坏样本鉴别力：拖 0.3 列只该走 4 分钟（不是「1px = 1 分钟」）', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String id = await _seed(tester, harness);
    await harness.mount(tester);
    await _settle(tester);

    final PlanItemData before = await _rowOf(tester, harness, id);
    final int opsBefore = await _oplogCountOf(tester, harness, id);

    final _Geom geom = _geomOf(tester);
    // 0.3 列按 C3 换算 = 0.3 × 15 = 4.5 分钟 ⇒ 落到 4~5 分钟（B26 起最小步进
    // 就是 1 分钟，不再「不足半格就一格不动」）。这里要防的坏样本改成
    // 「把像素当分钟」：0.3 列 ≈ 27px 会变成 +27 分钟。
    await _dragEdge(tester, _edgeHandle('end', id), <double>[
      geom.cellWidth * 0.3,
    ]);
    await _settle(tester);

    final PlanItemData after = await _rowOf(tester, harness, id);
    final int delta = after.plannedEnd! - before.plannedEnd!;
    expect(
      delta,
      inInclusiveRange(4, 5),
      reason:
          '拖 0.3 列 ≈ 4.5 分钟（C3），实际走了 $delta 分钟'
          '（≈27 说明把像素当分钟了）',
    );
    expect(
      await _oplogCountOf(tester, harness, id) - opsBefore,
      1,
      reason: '一次拖动只许写一次（0 = 预览没变化，>1 = 每帧都写）',
    );
    expect(after.rev, before.rev + 1, reason: 'rev 只许前进 1：一次真实变更一次写');
  });

  testWidgets('⑧ 点边界把手不吞芯片点击：仍然选中条目', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String id = await _seed(tester, harness);
    await harness.mount(tester);
    await _settle(tester);

    expect(
      _verticalHandle('end', id),
      findsNothing,
      reason: '场景前提：未选中时不该有上下把手',
    );
    await tester.tap(_edgeHandle('end', id));
    await tester.pump();
    await _settle(tester);

    // 上下把手只在选中态挂载（`day_grid.dart:1264`）⇒ 它出现就是「已选中」。
    expect(
      _verticalHandle('end', id),
      findsOneWidget,
      reason: '点边界把手后条目没被选中：把手把芯片的点击吞掉了（D10 明令不许）',
    );
    final PlanItemData after = await _rowOf(tester, harness, id);
    expect(after.plannedEnd, _kEndMinute, reason: '单击不许改时间');
    expect(after.plannedStart, _kStartMinute, reason: '单击不许改时间');
  });
}