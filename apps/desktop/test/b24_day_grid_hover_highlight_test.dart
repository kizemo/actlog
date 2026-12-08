// =============================================================================
// B24 · W3 / D4：方格时间轴任务条的悬停 / 选中底色必须**肉眼可辨**
// =============================================================================
// 用户诉求（计划 §1 第 6 条）：「鼠标悬停、选中的底色对比度太低，看不出来」。
// 判据（§2 D4）：
//   ① 悬停与选中两态的叠墨不透明度都落在可辨区间（悬停 0.12–0.18、
//      选中 0.16–0.22），且叠出来的底色与四态底色之间有足够通道差；
//   ② 两态彼此可区分：选中比悬停更深，且选中另有 ≥1px 描边环（第二重区分）。
//
// 为什么不用「猜一个好看的颜色」来断言：期望值一律由 `fillOfSlot` 的**公开
// 契约**（`Color.alphaBlend(ink.withValues(alpha: k…), 四态底色)`）重算，
// 常量本身再单独锁区间。实现若偷偷改回旧值 0.06 / 0.10，本文件当场判红。
//
// 等待口径照抄既有测试：`runAsync` 让 drift 真流跑完，再定量 `pump`；
// **禁用** `pumpAndSettle`（drift 流会让它挂到超时）。
// =============================================================================

import 'dart:math' as math;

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

import 'l10n_harness.dart';

const String _today = '2026-11-09';

/// 内存真库 + 真仓储 + 固定今天 / 选中日。
final class _Harness {
  _Harness._(this.container);

  final ProviderContainer container;

  static _Harness create() {
    final db = openInMemoryFluxLogDatabase();
    final repos = FluxLogRepositories(db, deviceId: 'b24-hover-highlight-test');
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
    return _Harness._(container);
  }

  Future<void> mount(WidgetTester tester) {
    return tester.pumpWidget(
      l10nScope(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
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

Future<void> _flushTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1));
}

Finder _entryOf(String planItemId) =>
    find.byKey(ValueKey<String>('day-grid-entry-$planItemId'));

Finder _ringOf(String planItemId) =>
    find.byKey(ValueKey<String>('day-grid-selected-ring-$planItemId'));

/// 条目外壳（`_chipShell` 的 `Container`）当前的底色。
Color _fillColorOf(WidgetTester tester, Finder entry) {
  final Container box = tester.widget<Container>(entry);
  return (box.decoration! as BoxDecoration).color!;
}

/// 选中环那层的边框（环是独立的 `DecoratedBox`，不改外壳那条 `BoxDecoration`）。
Border _ringBorderOf(WidgetTester tester, Finder ring) {
  final DecoratedBox box = tester.widget<DecoratedBox>(ring);
  return (box.decoration as BoxDecoration).border! as Border;
}

/// 布局层**正在渲染**的那份 `SlotLayout`（取几何只看实现真正用的那一份）。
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

/// 契约重算：四态底色 + 一层墨 ⇒ 该态底色。与实现同一表达式，但 alpha 用的是
/// **对外导出的常量**，而不是抄实现里的字面量。
Color _inkOver(Color base, double alpha) => Color.alphaBlend(
  ThemeTokens.light.ink.withValues(alpha: alpha),
  base,
);

/// 两色之间最大的单通道差（0–255 标尺）。判据「肉眼可辨」用它量化。
double _maxChannelDelta(Color a, Color b) {
  final double dr = (a.r - b.r).abs() * 255;
  final double dg = (a.g - b.g).abs() * 255;
  final double db = (a.b - b.b).abs() * 255;
  return math.max(dr, math.max(dg, db));
}

void main() {
  // ------------------------------------------------- ① 常量本身锁在可辨区间
  test('① 两态不透明度落在 D4 规定的可辨区间，且选中深于悬停', () {
    expect(
      kSlotHoverInkAlpha,
      inInclusiveRange(0.12, 0.18),
      reason: '悬停叠墨掉到 0.12 以下就退回「看不出被指着」',
    );
    expect(
      kSlotSelectedInkAlpha,
      inInclusiveRange(0.16, 0.22),
      reason: '选中叠墨掉到 0.16 以下就与悬停分不开',
    );
    expect(
      kSlotSelectedInkAlpha,
      greaterThan(kSlotHoverInkAlpha),
      reason: '选中必须比悬停更深，否则两态又回到旧版「差 4 个百分点」',
    );
    expect(
      kSlotSelectedInkAlpha - kSlotHoverInkAlpha,
      greaterThanOrEqualTo(0.05),
      reason: '两态至少拉开 5 个百分点（旧版 0.04 就是用户说看不出区别的那档）',
    );
  });

  // ------------------------------------------------------------ ② 悬停端到端
  testWidgets('② 悬停把计划条压暗到可辨下限，且不挂选中环', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await TimelineStore(
      harness.container.read(repositoriesProvider),
    ).createTodoWithSlot(
      date: _today,
      title: '写周报',
      startMinute: 9 * 60,
      endMinute: 9 * 60 + 15,
    );
    await harness.mount(tester);
    await _settle(tester);

    final SlotLayout layout = _layoutOf(tester);
    final GridEntry model = layout.segments.first.entry;
    final String id = model.id;
    final Finder entry = _entryOf(id);
    expect(entry, findsOneWidget, reason: '场景前提：条目没渲染出来');

    const ThemeTokens tokens = ThemeTokens.light;
    // 护栏：两个开关都关时仍是四态底色原值（既有逐值断言依赖它）。
    final Color base = fillOfSlot(model, tokens);
    expect(
      base,
      model.completed
          ? tokens.slotDone
          : colorOfSlotKind(model.kind, tokens),
      reason: '默认参数下底色被改写了',
    );
    final Color hovered = _inkOver(base, kSlotHoverInkAlpha);
    expect(
      _maxChannelDelta(hovered, base),
      greaterThanOrEqualTo(24),
      reason: '悬停色与未悬停色通道差 < 24/255（旧版 0.06 只有 9），肉眼仍看不出',
    );

    expect(_fillColorOf(tester, entry), base, reason: '没悬停就不许变色');
    expect(_ringOf(id), findsNothing, reason: '仅悬停不该有选中环');

    final TestGesture mouse = await _mouse(tester);
    await mouse.moveTo(tester.getCenter(entry));
    await tester.pump();

    expect(
      _fillColorOf(tester, entry),
      hovered,
      reason: '悬停底色不等于 kSlotHoverInkAlpha 叠墨的结果',
    );
    expect(
      _ringOf(id),
      findsNothing,
      reason: '悬停不该挂环 —— 环是「选中」与「仅悬停」的区分手段',
    );

    await mouse.moveTo(const Offset(1395, 2995));
    await tester.pump();
    expect(_fillColorOf(tester, entry), base, reason: '移出后底色没有回落');

    await _flushTimers(tester);
  });

  // ------------------------------------------------------------ ③ 选中端到端
  testWidgets('③ 选中比悬停更深，且另有 ≥1px 描边环', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await TimelineStore(
      harness.container.read(repositoriesProvider),
    ).createTodoWithSlot(
      date: _today,
      title: '写周报',
      startMinute: 9 * 60,
      endMinute: 9 * 60 + 15,
    );
    await harness.mount(tester);
    await _settle(tester);

    final SlotLayout layout = _layoutOf(tester);
    final GridEntry model = layout.segments.first.entry;
    final String id = model.id;
    final Finder entry = _entryOf(id);
    expect(entry, findsOneWidget, reason: '场景前提：条目没渲染出来');

    const ThemeTokens tokens = ThemeTokens.light;
    final Color base = fillOfSlot(model, tokens);
    final Color hovered = _inkOver(base, kSlotHoverInkAlpha);
    final Color selected = _inkOver(base, kSlotSelectedInkAlpha);
    expect(
      _maxChannelDelta(selected, base),
      greaterThanOrEqualTo(36),
      reason: '选中色与未选中色通道差 < 36/255（旧版 0.10 只有 15）',
    );
    expect(
      _maxChannelDelta(selected, hovered),
      greaterThanOrEqualTo(6),
      reason: '选中与仅悬停的通道差 < 6/255，两态仍然分不开',
    );

    await tester.tap(entry);
    await _settle(tester);

    expect(
      _fillColorOf(tester, entry),
      selected,
      reason: '选中底色不等于 kSlotSelectedInkAlpha 叠墨的结果',
    );

    final Finder ring = _ringOf(id);
    expect(ring, findsOneWidget, reason: '选中后没有描边环');
    final Border border = _ringBorderOf(tester, ring);
    expect(
      border.left.width,
      greaterThanOrEqualTo(1.0),
      reason: '描边环宽度不足 1px，不足以做第二重区分',
    );
    for (final BorderSide side in <BorderSide>[
      border.left,
      border.top,
      border.right,
      border.bottom,
    ]) {
      expect(
        side.width,
        greaterThanOrEqualTo(1.0),
        reason: '环的四条边都必须是实线（≥1px），不能只有一条',
      );
      expect(side.style, BorderStyle.solid, reason: '环必须是实线');
    }

    await _flushTimers(tester);
  });
}