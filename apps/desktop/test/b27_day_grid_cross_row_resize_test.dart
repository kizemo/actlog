// =============================================================================
// B27 · D2：上下边界把手必须能跨行拖动（拖不到上一行 / 下一行）
// =============================================================================
// 对应 `docs/b27-plan.md` §2 R1–R4 与 §3 T1–T5。
//
// 两个缺陷各有**独立**的可观测形态，缺一不可：
//
//   缺陷 1（层级倒挂）：段左上角 / 右上角被网格级的左右把手压住 —— 那两条
//     12px 宽的带占满段高，纯纵向运动谁都认领不了 ⇒ 抓「起始 / 终止时间点」
//     拖不动。T1 就用「段左上角内缩 2px 起手 + 纯纵向位移」来打它。
//
//   缺陷 2（纵向基准错位）：拖动基准取 `yOfMinute(边界分钟)`，而段是**行顶
//     对齐**渲染的，两者最多差近一行。按下瞬间预览矩形就跳过去、落点也按错
//     的像素算。T2 用「起手零位移 ⇒ 预览必须与静态矩形逐像素重合」打它，
//     T3 / R4 用「上缘必须跟着指针走 + 落点按新基准算」打它。
//
// 断言的鉴别力来源：所有场景的起点分钟都**不在行首**（:50 / :20），
// `yOfMinute(起始分钟)` 与段渲染上缘因此差 34–53px，任何一处回退都会当场判红。
//
// 几何口径与 b25 / b26 同源：`SlotLayout` 的像素是 `_SlotPainter` 那个
// `CustomPaint` 的**局部**坐标（与段条目同处一个 `Stack` 的 `Positioned.fill`），
// 而 `tester.getRect(...)` 给的是**全局**坐标 —— 两者差 `_Geom.origin`。
//
// 行高全一致时这份平移不影响 `minuteAt` 的差值（线性区间平移保值），一旦某一行
// 被撑高（R4 的 66px 行），分段斜率变了、平移不再保值 ⇒ 分钟算术必须先把锚点
// 落回局部坐标，否则「预期」自己就带偏：R4 实测偏 2.93px（= 44px/60min × 4min）。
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
/// `onVerticalDragUpdate`（b25 / b26 实证），所以它只负责让识别器认领手势，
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
      deviceId: 'b27-cross-row',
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

  /// 全局 y → 网格绘制坐标 y。
  ///
  /// `SlotLayout.yOfMinute` / `minuteAt` 吃的是局部坐标，而 `tester.getRect`
  /// 给的是全局坐标，差的就是 [origin]。行高不一致时这层换算不能省。
  double localTop(double globalTop) => globalTop - origin.dy;

  /// 某条目**渲染出来的**首段矩形。`Draggable` 只挂在首段，且它的
  /// `Positioned.fill` 与段条目同尺寸，所以这就是「用户看到的那一段」。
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
/// （b23 / b24 / b25 / b26 同款口径）。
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

/// 上下边界把手的 key（B23 起就有，B27 只是改了它挂在哪一层）。
Finder _verticalHandle(String edge, String id) =>
    find.byKey(ValueKey<String>('day-grid-handle-$edge-$id'));

/// 把鼠标移到 [at] 并停住 —— 触发 `MouseRegion.onEnter` ⇒ `_hoveredId` 落地。
///
/// 必须用**鼠标**指针：悬停挂载把手是 `MouseRegion` 的能力，触摸指针不产生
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
/// 先走 `_kSlop` 让识别器认领手势（这一段不计入业务位移），再走 [dy]。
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

/// R2 的目标口径：以段的**渲染上缘**为锚点，按「分钟位移量」改写边界分钟。
///
/// 写成测试侧独立实现（而不是读组件私有状态）：这样它同时是「落点算得对」
/// 与「预览和落库同源」两条判据的唯一期望来源。
///
/// [globalAnchorTop] 是 `tester.getRect` 的**全局**上缘；`SlotLayout` 的像素是
/// 网格局部坐标，所以先经 [_Geom.localTop] 落回去再问 `minuteAt`。
int _expectedMinute(
  _Geom geom,
  double globalAnchorTop,
  double accum,
  int baseMinute,
) {
  final double anchorY = geom.localTop(globalAnchorTop);
  return clampToDay(
    baseMinute +
        (geom.layout.minuteAt(anchorY + accum) -
            geom.layout.minuteAt(anchorY)),
  );
}

/// 预览矩形的上缘（**全局**坐标，可直接和 `getRect` 比）：锚点 + 目标分钟
/// 相对原分钟的像素位移。
///
/// 起点在行顶对齐的格里 ⇒ `accum == 0` 时它就等于静态上缘（R2 硬判据）。
double _expectedTop(
  _Geom geom,
  double globalAnchorTop,
  int fromMinute,
  int toMinute,
) {
  return geom.origin.dy +
      geom.localTop(globalAnchorTop) +
      (geom.layout.yOfMinute(toMinute) - geom.layout.yOfMinute(fromMinute));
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
  // T1 / R1：抓「起始时间点」＝段左上角，必须走**纵向改边界**
  // ---------------------------------------------------------------------------
  testWidgets('T1 / R1：段左上角内缩 2px 起手纵拖 ⇒ 改的是边界而不是整条', (
    tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    // 09:00–10:00 只占一行 ⇒ 单段，段左上角就是「起始时间点」那一角。
    final String id = await _seed(
      tester,
      harness,
      startMinute: 9 * 60,
      endMinute: 10 * 60,
    );
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    expect(geom.segmentsOf(id), hasLength(1), reason: '场景前提：09:00–10:00 单段');
    final Rect before = geom.renderedRectOf(tester, id);
    await _hover(tester, before.center);
    expect(
      _verticalHandle('start', id),
      findsOneWidget,
      reason: '悬停后上把手仍未挂载（B26 · C8）',
    );

    final int oplogBefore = await _oplogCountOf(tester, harness, id);
    // 起手点 = 段左上角**内缩 2px**。层级倒挂时这里命中 12px 宽的左右把手，
    // 纯纵向位移既过不了横向识别器也过不了 tap ⇒ 整次操作毫无反应。
    const double dragDy = -30;
    final TestGesture gesture = await _startVerticalDrag(
      tester,
      Offset(before.left + 2, before.top + 2),
      dragDy,
    );

    final int expectedStart = _expectedMinute(
      geom,
      before.top,
      dragDy,
      9 * 60,
    );
    expect(
      expectedStart,
      499,
      reason:
          '锚点口径不对：段渲染上缘往上 30px 应该改写 41 分钟'
          '（期望 499 = 08:19，实际 $expectedStart）',
    );
    expect(
      geom.renderedRectOf(tester, id).top,
      closeTo(_expectedTop(geom, before.top, 9 * 60, expectedStart), 1.5),
      reason: '拖动中段的渲染上缘没跟着指针走（缺陷 2）',
    );

    await gesture.up();
    await tester.pump();
    await _settle(tester);

    final PlanItemData row = await _rowOf(tester, harness, id);
    expect(
      row.plannedStart!,
      expectedStart,
      reason: '起始边界没被拖动：仍是 ${row.plannedStart}（整次操作毫无反应）',
    );
    expect(
      row.plannedEnd!,
      600,
      reason: '终点被改了（${row.plannedEnd}）⇒ 走的是整条拖拽，不是纵向改边界',
    );
    expect(
      await _oplogCountOf(tester, harness, id) - oplogBefore,
      1,
      reason: '一次拖动必须只落一次库',
    );
  });

  // ---------------------------------------------------------------------------
  // T2 / R2：起手零位移 ⇒ 预览矩形必须与静态矩形逐像素重合
  // ---------------------------------------------------------------------------
  testWidgets('T2 / R2：起手零位移 ⇒ 预览矩形与静态矩形逐像素重合（不跳）', (
    tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    // 09:50 起：`yOfMinute(590)` 比段渲染上缘低 34.67px —— 缺陷 2 一按下
    // 就跳这么多，肉眼是一块明显的位移。
    final String id = await _seed(
      tester,
      harness,
      startMinute: 9 * 60 + 50,
      endMinute: 10 * 60 + 30,
    );
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    expect(geom.segmentsOf(id), hasLength(2), reason: '场景前提：跨 10:00 ⇒ 两段');
    final Rect before = geom.renderedRectOf(tester, id);
    await _hover(tester, before.center);
    final int oplogBefore = await _oplogCountOf(tester, harness, id);

    // 段顶边中部起手（离左右把手 ≥ 10px）：未修的代码也能起手纵向拖，
    // 于是这条用例只在「基准」上判红，不会和 T1 的层级问题互相混淆。
    final TestGesture gesture = await tester.startGesture(
      Offset(before.center.dx, before.top + 2),
    );
    await tester.pump();
    // 只吃掉 slop：此刻 `_resizingId` 已置位、预览态已生效，但业务位移严格为 0。
    await gesture.moveBy(const Offset(0, -_kSlop));
    await tester.pump();

    final Rect during = geom.renderedRectOf(tester, id);
    expect(
      during.top,
      closeTo(before.top, 0.01),
      reason:
          '按下瞬间预览上缘跳了 ${during.top - before.top}px（缺陷 2：基准取的是'
          ' `yOfMinute(起始分钟)` 而不是段的渲染上缘）',
    );
    expect(
      during.bottom,
      closeTo(before.bottom, 0.01),
      reason: '按下瞬间预览下缘跳了 ${during.bottom - before.bottom}px（缺陷 2）',
    );
    expect(during.left, closeTo(before.left, 0.01), reason: '零位移不该动横轴');
    expect(during.width, closeTo(before.width, 0.01), reason: '零位移不该改宽度');

    await gesture.up();
    await tester.pump();
    await _settle(tester);

    final PlanItemData row = await _rowOf(tester, harness, id);
    expect(row.plannedStart!, 590, reason: '零位移不该改起点');
    expect(row.plannedEnd!, 630, reason: '零位移不该改终点');
    expect(
      await _oplogCountOf(tester, harness, id) - oplogBefore,
      0,
      reason: '零位移不该落库',
    );
  });

  // ---------------------------------------------------------------------------
  // T3 / R2：跨 ≥2 条行界上拖 110px
  // ---------------------------------------------------------------------------
  testWidgets('T3：上边界跨 2 条行界上拖 110px ⇒ 落点按新基准算、预览跟随', (
    tester,
  ) async {
    _useTallSurface(tester);
    // 窗口拉到整日：默认 06:00 起的窗口会把更早的落点夹回窗口起点，
    // 那样就分不清「基准算错」和「窗口夹取」。
    final _Harness harness = _Harness.create(
      window: DayWindow.fromHours(0, 24),
    );
    // 07:50 起：起点分钟不在行首 ⇒ `yOfMinute(470)` 比段渲染上缘低 34.67px，
    // 新旧基准的像素差远大于断言容差，这条用例才有鉴别力。
    final String id = await _seed(
      tester,
      harness,
      startMinute: 7 * 60 + 50,
      endMinute: 8 * 60 + 20,
    );
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    final Rect before = geom.renderedRectOf(tester, id);
    await _hover(tester, before.center);
    expect(_verticalHandle('start', id), findsOneWidget, reason: '悬停后上把手仍未挂载');

    const double dragDy = -110;
    final TestGesture gesture = await _startVerticalDrag(
      tester,
      Offset(before.center.dx, before.top + 2),
      dragDy,
    );

    final int expectedStart = _expectedMinute(
      geom,
      before.top,
      dragDy,
      7 * 60 + 50,
    );
    expect(
      expectedStart,
      320,
      reason:
          '锚点=段渲染上缘 ⇒ 110px 折 150 分钟，期望 320（05:20），'
          '实际 $expectedStart',
    );
    expect(
      7 * 60 + 50 - expectedStart,
      greaterThanOrEqualTo(2 * 60),
      reason: '场景前提：位移必须跨 ≥2 条行界（实际 ${7 * 60 + 50 - expectedStart} 分钟）',
    );
    expect(
      geom.renderedRectOf(tester, id).top,
      closeTo(
        _expectedTop(geom, before.top, 7 * 60 + 50, expectedStart),
        1.5,
      ),
      reason:
          '拖动中段的渲染上缘没跟着指针走：'
          '${geom.renderedRectOf(tester, id).top} vs '
          '${_expectedTop(geom, before.top, 7 * 60 + 50, expectedStart)}',
    );

    await gesture.up();
    await tester.pump();
    await _settle(tester);

    final PlanItemData row = await _rowOf(tester, harness, id);
    expect(
      row.plannedStart!,
      320,
      reason: '跨行落点算错了：期望 320（05:20），实际 ${row.plannedStart}',
    );
    expect(row.plannedEnd!, 500, reason: '拖上边界不该动终点');
  });

  // ---------------------------------------------------------------------------
  // T5：跨段边界松手 —— `reschedule` 恰好一次，预览态当场清掉
  // ---------------------------------------------------------------------------
  testWidgets('T5：跨段边界松手 ⇒ 只落一次库，芯片回到新行的静态位置', (
    tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create(
      window: DayWindow.fromHours(0, 24),
    );
    // 06:50–08:10：起点下行、下边界在下一行，拖起点跨过 07:00 这条段边界。
    final String id = await _seed(
      tester,
      harness,
      startMinute: 6 * 60 + 50,
      endMinute: 8 * 60 + 10,
    );
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    expect(
      geom.segmentsOf(id).length,
      greaterThanOrEqualTo(2),
      reason: '场景前提：条目必须跨段',
    );
    final Rect before = geom.renderedRectOf(tester, id);
    await _hover(tester, before.center);

    final int oplogBefore = await _oplogCountOf(tester, harness, id);
    const double dragDy = 30;
    final TestGesture gesture = await _startVerticalDrag(
      tester,
      Offset(before.center.dx, before.top + 2),
      dragDy,
    );

    final int expectedStart = _expectedMinute(
      geom,
      before.top,
      dragDy,
      6 * 60 + 50,
    );
    expect(
      geom.renderedRectOf(tester, id).top,
      closeTo(_expectedTop(geom, before.top, 6 * 60 + 50, expectedStart), 1.5),
      reason: '拖动中的预览上缘不对',
    );

    await gesture.up();
    await tester.pump();
    await _settle(tester);

    final PlanItemData row = await _rowOf(tester, harness, id);
    expect(row.plannedStart!, expectedStart, reason: '落点错了');
    expect(row.plannedEnd!, 490, reason: '拖上边界不该动终点');
    expect(
      await _oplogCountOf(tester, harness, id) - oplogBefore,
      1,
      reason: '跨段边界的一次拖动必须只落一次库（每段各写一次就是错的）',
    );

    // 预览态清掉：芯片回到**新行**的行内顶对齐静态位置，而不是停在拖动预览处。
    final _Geom after = _geomOf(tester);
    final SlotSegment head = after
        .segmentsOf(id)
        .firstWhere((SlotSegment s) => !s.continuesAbove);
    final Rect staticRect = after.layout.tileRect(head, after.gridWidth);
    // `tileRect` 与 `_Geom.layout` 同处网格局部坐标，`renderedRectOf` 是全局
    // 坐标 ⇒ 比较前把局部上缘换算回全局，否则差的就是 `_Geom.origin`。
    final double staticTop = after.origin.dy + staticRect.top;
    final Rect rendered = after.renderedRectOf(tester, id);
    expect(
      rendered.top,
      closeTo(staticTop, 1.5),
      reason:
          '松手后芯片没回到静态位置：渲染 ${rendered.top} vs 静态 $staticTop'
          '（预览态没清干净）',
    );
    expect(
      before.top + dragDy,
      isNot(closeTo(staticTop, 1.5)),
      reason: '场景前提：预览位置与新行静态位置必须可区分，否则这条断言没有鉴别力',
    );
  });

  // ---------------------------------------------------------------------------
  // R4：行高被撑到 > 44px 时，预览与落库必须同源
  // ---------------------------------------------------------------------------
  testWidgets('R4：行高被撑到 66px ⇒ 预览与落库同源（不按 44px 硬算）', (
    tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create(
      window: DayWindow.fromHours(0, 24),
    );
    // 08:00–08:15 塞三条重叠条目 ⇒ 08 点这一行被撑到 3 个车道（66px）。
    for (var i = 0; i < 3; i++) {
      await _seed(
        tester,
        harness,
        startMinute: 8 * 60,
        endMinute: 8 * 60 + 15,
        title: '并排 $i',
      );
    }
    // 目标 08:50–12:00：起点落在**被撑高那一行的靠后位置**，段渲染上缘却贴
    // 行顶 ⇒ 基准差 53px，是缺陷 2 最严重的形态。
    final String id = await _seed(
      tester,
      harness,
      startMinute: 8 * 60 + 50,
      endMinute: 12 * 60,
      title: '目标',
    );
    await harness.mount(tester);
    await _settle(tester);

    final _Geom geom = _geomOf(tester);
    expect(
      geom.layout.yOfMinute(9 * 60) - geom.layout.yOfMinute(8 * 60),
      greaterThan(kHourRowHeight),
      reason: '三车道没把 08:00 那一行撑高，R4 场景不成立',
    );
    final Rect before = geom.renderedRectOf(tester, id);
    await _hover(tester, before.center);
    final int oplogBefore = await _oplogCountOf(tester, harness, id);

    const double dragDy = 140;
    final TestGesture gesture = await _startVerticalDrag(
      tester,
      Offset(before.center.dx, before.top + 2),
      dragDy,
    );

    final int expectedStart = _expectedMinute(
      geom,
      before.top,
      dragDy,
      8 * 60 + 50,
    );
    expect(
      geom.renderedRectOf(tester, id).top,
      closeTo(
        _expectedTop(geom, before.top, 8 * 60 + 50, expectedStart),
        1.5,
      ),
      reason: '撑高的行里预览上缘与落点不同源（缺陷 2 的最严重形态）',
    );
    expect(
      expectedStart - (8 * 60 + 50),
      lessThan((dragDy / kHourRowHeight * 60).round()),
      reason:
          '按 44px 硬算位移了：撑高的行是 66px，140px 折不出 '
          '${(dragDy / kHourRowHeight * 60).round()} 分钟',
    );

    await gesture.up();
    await tester.pump();
    await _settle(tester);

    final PlanItemData row = await _rowOf(tester, harness, id);
    expect(
      row.plannedStart!,
      expectedStart,
      reason:
          '落库与预览不同源：期望 $expectedStart，实际 ${row.plannedStart}',
    );
    expect(row.plannedEnd!, 720, reason: '拖上边界不该动终点');
    expect(
      await _oplogCountOf(tester, harness, id) - oplogBefore,
      1,
      reason: '一次拖动必须只落一次库',
    );
  });
}