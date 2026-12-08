// =============================================================================
// B26 · D1：拖动落点必须精确到分钟，任务框几何也必须按分钟渲染
// =============================================================================
// 对应 `docs/b26-plan.md` §5 验收判据 1–6 / 10–11，与契约 C1–C11。
//
// 为什么断言都钉在「不是 15 的倍数」的值上：修前每一次拖动都被
// `alignMinuteDown` 吸到 00/15/30/45，`endMinute == 427`（07:07）这种值根本写不
// 进库。只要有任何一处残留吸附，这里就会判红 —— 这是本文件唯一的鉴别力来源。
//
// 几何口径与 b25 同源：段矩形的坐标系原点 = `_SlotPainter` 那个 `CustomPaint`
// 的左上角，它和段条目同处一个 `Stack`（`Positioned.fill`），所以
// `tester.getRect(...)` 出来的矩形可以直接和 `SlotLayout` 的分钟算术比对。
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
/// `onVerticalDragUpdate` / `onHorizontalDragUpdate`（b25 实证），所以它只负责让
/// 识别器认领手势，不计入业务位移。
const double _kSlop = 20;

/// 一小时行高：分钟 ↔ 像素的唯一换算口径。
const double _hourHeight = kHourRowHeight;

/// 分钟 → 该行的纵向像素偏移（原点 = 网格顶）。
double _yOf(int minute) => minute / 60 * _hourHeight;

final class _Harness {
  _Harness._(this.db, this.container, this.repos);

  final FluxLogDatabase db;
  final ProviderContainer container;
  final FluxLogRepositories repos;

  static _Harness create({DayWindow? window}) {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b26-free-minute',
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

  /// 一列（15 分钟）的宽度：判据里「1.4 列」这类位移靠它换算。
  double get cellWidth => gridWidth / kGridCols;

  Rect globalOf(Rect local) => local.shift(origin);

  List<SlotSegment> segmentsOf(String id) => layout.segments
      .where((SlotSegment s) => s.entry.id == id)
      .toList(growable: false);

  /// 某条目在树里那个 `Draggable` 的全局矩形 —— 它就是**渲染出来的**段矩形
  /// （`_minuteRectOf` 的结果），比 `SlotLayout.tileRect` 更能代表「用户看到
  /// 的那一段」。只在单段条目上可用（`Draggable` 只挂在首段）。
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
/// （b23 / b24 / b25 同款口径）。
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

/// 上下把手（B23）的 key：B26 起挂载条件是「悬停 **或** 选中 **或** 正在拖」，
/// 所以这里先把鼠标移上去，不必先点选（C8）。
Finder _verticalHandle(String edge, String id) =>
    find.byKey(ValueKey<String>('day-grid-handle-$edge-$id'));

/// 左右边界把手（B25）的 key：常挂，无需悬停。
Finder _edgeHandle(String edge, String id) =>
    find.byKey(ValueKey<String>('day-grid-edge-handle-$edge-$id'));

/// 把鼠标移到 [at] 并停住 —— 触发 `MouseRegion.onEnter` ⇒ `_hoveredId` 落地。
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

/// 纵向拖把手：业务位移就是 [dy]（先走掉的 `_kSlop` 不进累加）。
Future<void> _dragVertical(
  WidgetTester tester,
  Finder handle,
  double dy,
) async {
  final TestGesture gesture = await tester.startGesture(
    tester.getCenter(handle),
  );
  await tester.pump();
  await gesture.moveBy(Offset(0, dy < 0 ? -_kSlop : _kSlop));
  await tester.pump();
  await gesture.moveBy(Offset(0, dy));
  await tester.pump();
  await gesture.up();
  await tester.pump();
}

/// 横向拖边界把手：业务位移就是 [dx]。
Future<void> _dragHorizontal(
  WidgetTester tester,
  Finder handle,
  double dx,
) async {
  final TestGesture gesture = await tester.startGesture(
    tester.getCenter(handle),
  );
  await tester.pump();
  await gesture.moveBy(const Offset(_kSlop, 0));
  await tester.pump();
  await gesture.moveBy(Offset(dx, 0));
  await tester.pump();
  await gesture.up();
  await tester.pump();
}

Future<String> _seed(
  WidgetTester tester,
  _Harness harness, {
  required int startMinute,
  required int endMinute,
}) async {
  await TimelineStore(harness.repos).createTodoWithSlot(
    date: _today,
    title: '写方案',
    startMinute: startMinute,
    endMinute: endMinute,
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
  testWidgets('判据 1：下边界拖到 07:07 ⇒ endMinute 427，且只写一次', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    // 种子 06:00–06:30：下把手在 06:30，往 07:07 拖 37 分钟。
    final String id = await _seed(
      tester,
      harness,
      startMinute: 6 * 60,
      endMinute: 6 * 60 + 30,
    );
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    final List<SlotSegment> segs = geom.segmentsOf(id);
    expect(segs, hasLength(1), reason: '场景前提：30 分钟的条目不该被切成多段');

    final Finder handle = _verticalHandle('end', id);
    // C8：没选中、只把指针移上去，把手就得在（用户报的是「抓不到」）。
    await _hover(tester, geom.globalOf(geom.layout.tileRect(segs.single, geom.gridWidth)).center);
    expect(
      handle,
      findsOneWidget,
      reason: '悬停后下把手仍未挂载：C8「不要求先选中」不成立',
    );

    final int before = await _oplogCountOf(tester, harness, id);
    // 落点口径与源码同源：`_resizeOriginY` = endMinute 的像素位置。
    await _dragVertical(tester, handle, _yOf(427) - _yOf(390));
    await _settle(tester);

    final PlanItemData row = await _rowOf(tester, harness, id);
    expect(
      row.plannedEnd!,
      427,
      reason: '下边界落点被吸附了：期望 427（07:07），实际 ${row.plannedEnd!}',
    );
    expect(row.plannedStart!, 360, reason: '拖下边界不该动起点');
    expect(
      await _oplogCountOf(tester, harness, id) - before,
      1,
      reason: '一次拖动必须只落一次库（C4 / 判据 1）',
    );
  });

  testWidgets('判据 2：上边界拖到 06:53 ⇒ startMinute 413', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    // 种子 07:00–08:00：上把手在 07:00，往 06:53 拖 7 分钟。
    final String id = await _seed(
      tester,
      harness,
      startMinute: 7 * 60,
      endMinute: 8 * 60,
    );
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    final SlotSegment head = geom
        .segmentsOf(id)
        .firstWhere((SlotSegment s) => !s.continuesAbove);
    final Finder handle = _verticalHandle('start', id);
    await _hover(tester, geom.globalOf(geom.layout.tileRect(head, geom.gridWidth)).center);
    expect(handle, findsOneWidget, reason: '悬停后上把手仍未挂载');

    final int before = await _oplogCountOf(tester, harness, id);
    await _dragVertical(tester, handle, _yOf(413) - _yOf(420));
    await _settle(tester);

    final PlanItemData row = await _rowOf(tester, harness, id);
    expect(
      row.plannedStart!,
      413,
      reason: '上边界落点被吸附了：期望 413（06:53），实际 ${row.plannedStart!}',
    );
    expect(row.plannedEnd!, 480, reason: '拖上边界不该动终点');
    expect(
      await _oplogCountOf(tester, harness, id) - before,
      1,
      reason: '一次拖动必须只落一次库',
    );
  });

  testWidgets('判据 3 / C9：上边界拖到窗口之外（04:40）不被静默压回 06:00', (tester) async {
    _useTallSurface(tester);
    // 默认窗口 06:00 起，`DayWindow.clampMinute` 会把更早的落点压回 360。
    // 把窗口拉到整日，才能验证「夹取只夹整日」这条契约本身。
    final _Harness harness = _Harness.create(
      window: DayWindow.fromHours(0, 24),
    );
    final String id = await _seed(
      tester,
      harness,
      startMinute: 7 * 60,
      endMinute: 8 * 60,
    );
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    final SlotSegment head = geom
        .segmentsOf(id)
        .firstWhere((SlotSegment s) => !s.continuesAbove);
    final Finder handle = _verticalHandle('start', id);
    await _hover(tester, geom.globalOf(geom.layout.tileRect(head, geom.gridWidth)).center);
    expect(handle, findsOneWidget, reason: '悬停后上把手仍未挂载');

    // 04:40 = 280，比窗口默认起点（06:00 = 360）早 80 分钟。
    await _dragVertical(tester, handle, _yOf(280) - _yOf(420));
    await _settle(tester);

    final PlanItemData row = await _rowOf(tester, harness, id);
    expect(
      row.plannedStart!,
      280,
      reason:
          '落点被网格窗口夹死了：期望 280（04:40），实际 ${row.plannedStart!}'
          '（360 = 06:00 ⇒ 正是 `clampMinute` 的静默回弹，C9 不成立）',
    );
    expect(row.plannedStart!, greaterThanOrEqualTo(0), reason: 'C6：分钟下界 0');
  });

  testWidgets('判据 4 / C3：右边界拖 1.4 列 ⇒ endMinute 原值 + 21', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    // 09:00–10:30 跨整点 ⇒ 末段挂终点把手（b25 场景原样复用）。
    final String id = await _seed(
      tester,
      harness,
      startMinute: 9 * 60,
      endMinute: 10 * 60 + 30,
    );
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    expect(geom.segmentsOf(id), hasLength(2), reason: '场景前提：跨 10:00 ⇒ 两段');

    final int before = await _oplogCountOf(tester, harness, id);
    await _dragHorizontal(
      tester,
      _edgeHandle('end', id),
      1.4 * geom.cellWidth,
    );
    await _settle(tester);

    final PlanItemData row = await _rowOf(tester, harness, id);
    expect(
      row.plannedEnd!,
      651,
      reason:
          '1.4 列 = 21 分钟（10:51 = 651）：期望 651，实际 ${row.plannedEnd!}'
          '（645 = 10:45 ⇒ 残留「1.4 列只走 1 列」的量化，C3 不成立）',
    );
    expect(row.plannedStart!, 540, reason: '拖右边界不该动起点');
    expect(
      await _oplogCountOf(tester, harness, id) - before,
      1,
      reason: '一次拖动必须只落一次库',
    );
  });

  testWidgets('判据 5：整条拖下一行 + 指针偏 7 分钟 ⇒ 落点按分钟走 67 分钟（不吸附）', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String id = await _seed(
      tester,
      harness,
      startMinute: 6 * 60,
      endMinute: 6 * 60 + 30,
    );
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    final Rect tile = geom.renderedRectOf(tester, id);

    // 位移口径：一行（60 分钟）+ 7 分钟。落点的参照物是**反馈块左上角**
    // （`DragTarget` 只给 `details.offset`，见 `_onDrop`）：抓住块中部拖动时，
    // 块顶跟着指针平移同样的分钟数、抓握偏移保持不变 —— 让块顶跳到指针所在
    // 分钟反而会在按下瞬间凭空位移十几分钟。所以「跟着指针走」在这条用例里
    // 表现为「块顶位移 = 指针位移」。
    final double travel = 67 / 60 * _hourHeight;
    final int before = await _oplogCountOf(tester, harness, id);
    final TestGesture gesture = await tester.startGesture(tile.center);
    await tester.pump();
    await gesture.moveBy(const Offset(0, _kSlop));
    await tester.pump();
    await gesture.moveBy(Offset(0, travel - _kSlop));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    await _settle(tester);

    final PlanItemData row = await _rowOf(tester, harness, id);
    // 6:00 + 67 分钟 = 7:07 ⇒ 427。改前吸附到 15 分钟，只可能是 420（7:00）。
    expect(
      row.plannedStart!,
      6 * 60 + 67,
      reason: '整条搬运的落点没按分钟走：'
          '实际 ${row.plannedStart!}（期望 427 = 6:00 + 一行 + 7 分钟）',
    );
    expect(row.plannedStart! % kSlotMinutes, isNot(0), reason: '落点仍是 15 的倍数 ⇒ 吸附没去掉');
    expect(row.plannedEnd! - row.plannedStart!, 30, reason: '搬运不能改时长');
    expect(
      await _oplogCountOf(tester, harness, id) - before,
      1,
      reason: '一次拖动必须只落一次库',
    );
  });

  testWidgets('判据 6a / C5：06:07–07:23 的首段按分钟画，不从列线起步', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String id = await _seed(
      tester,
      harness,
      startMinute: 6 * 60 + 7,
      endMinute: 7 * 60 + 23,
    );
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    final double cw = geom.cellWidth;
    final Rect head = geom.renderedRectOf(tester, id);
    final double rowLeft = geom.origin.dx;

    expect(
      head.left - rowLeft,
      closeTo(7 / kSlotMinutes * cw + 2, 0.6),
      reason:
          '首段左缘没落在 06:07：期望 ${(7 / 15 * cw + 2).toStringAsFixed(2)}px，'
          '实际 ${(head.left - rowLeft).toStringAsFixed(2)}px'
          '（2px ⇒ 被画在 06:00 的列线上）',
    );
    expect(
      head.width,
      closeTo((60 - 7) / kSlotMinutes * cw - 4, 0.6),
      reason:
          '首段宽度不是 06:07–07:00 的 53 分钟：期望 '
          '${((53 / 15) * cw - 4).toStringAsFixed(2)}px，'
          '实际 ${head.width.toStringAsFixed(2)}px（整列宽 ⇒ 按列量化）',
    );
  });

  testWidgets('判据 6b / C5：单行内 06:07–06:53 的左右缘各自按分钟', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String id = await _seed(
      tester,
      harness,
      startMinute: 6 * 60 + 7,
      endMinute: 6 * 60 + 53,
    );
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    final double cw = geom.cellWidth;
    final Rect rect = geom.renderedRectOf(tester, id);
    final double rowLeft = geom.origin.dx;

    // 46 分钟的跨度：与 06:07–07:23 的 53 + 23 分钟合起来，即是判据 6 的
    // 「76 分钟按分钟渲染」—— 跨行那段被行界切开，只能逐段量。
    expect(
      rect.left - rowLeft,
      closeTo(7 / kSlotMinutes * cw + 2, 0.6),
      reason: '左缘不是 06:07',
    );
    expect(
      rect.right - rowLeft,
      closeTo(53 / kSlotMinutes * cw - 2, 0.6),
      reason:
          '右缘不是 06:53：期望 ${(53 / 15 * cw - 2).toStringAsFixed(2)}px，'
          '实际 ${(rect.right - rowLeft).toStringAsFixed(2)}px',
    );
  });

  testWidgets('判据 10 / C7：位移不足半分钟 ⇒ 零写库', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String id = await _seed(
      tester,
      harness,
      startMinute: 6 * 60,
      endMinute: 6 * 60 + 30,
    );
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    final SlotSegment seg = geom.segmentsOf(id).single;
    final Finder handle = _verticalHandle('end', id);
    await _hover(tester, geom.globalOf(geom.layout.tileRect(seg, geom.gridWidth)).center);
    expect(handle, findsOneWidget, reason: '悬停后下把手仍未挂载');

    final int before = await _oplogCountOf(tester, harness, id);
    // 0.3 分钟的像素位移：四舍五入回原来那一分钟 ⇒ 值没变。
    await _dragVertical(tester, handle, 0.3 / 60 * _hourHeight);
    await _settle(tester);

    final PlanItemData row = await _rowOf(tester, harness, id);
    expect(row.plannedEnd!, 390, reason: '半个格子以内的位移不该改值');
    expect(
      await _oplogCountOf(tester, harness, id) - before,
      0,
      reason: '值没变却落了库：账本被无意义记录污染（C7）',
    );
  });

  testWidgets('判据 11 / C6：上边界拖过终点 ⇒ 夹到 end − 1，start < end 恒成立', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String id = await _seed(
      tester,
      harness,
      startMinute: 6 * 60,
      endMinute: 6 * 60 + 30,
    );
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    final SlotSegment seg = geom.segmentsOf(id).single;
    final Finder handle = _verticalHandle('start', id);
    await _hover(tester, geom.globalOf(geom.layout.tileRect(seg, geom.gridWidth)).center);
    expect(handle, findsOneWidget, reason: '悬停后上把手仍未挂载');

    // 往下拖 90 分钟，远超终点 06:30 ⇒ 只能贴到 end − 1。
    await _dragVertical(tester, handle, _yOf(360 + 90) - _yOf(360));
    await _settle(tester);

    final PlanItemData row = await _rowOf(tester, harness, id);
    expect(
      row.plannedStart!,
      389,
      reason:
          '上边界越过终点没被夹住：期望 389（= end − 1），实际 ${row.plannedStart!}',
    );
    expect(row.plannedEnd!, 390, reason: '夹取不该顺手改终点');
    expect(row.plannedStart!, lessThan(row.plannedEnd!), reason: 'C6：start < end 恒成立');
    expect(row.plannedEnd!, lessThanOrEqualTo(1440), reason: 'C6：分钟上界 1440');
  });
}