// apps/desktop/test/b63_mobile_timeline_test.dart
//
// B63 W1 判别性测试：移动端「今天」tab 的图形化时间轴。
//
//  1. 渲染：条目按**真实行号**落位（7:00 的条目落在 r1，不得落 r0），
//     左侧 18 个整点刻度齐全（06:00–23:00）。
//  2. 点按空时段：逐格命中区回报**该格起始分钟**（465 / 480 两格分别命中），
//     而不是"随便给了个分钟"。
//  3. 点按 / 长按条目：回调携带正确 id；点按不得误触长按；长按空位不得
//     触发条目长按回调（否则会对着空气弹操作单）。
//  4. B44 回填窗口：`mobileBackfillSpan` 逐点对齐
//     `max(1, min(kHabitBackfillSpanMinutes, minute))`。
//  5. 回填 / 预排边界：同日等于 now → 回填、晚一刻 → 预排、昨天 → 回填、
//     明天 → 预排（§H-1 未来日只可预排）；默认结束分钟的封顶。
//
// 判别性说明：把 `mobileDefaultEndMinute` 的 `intent == backfill` 分支改成
// 恒用 `kSlotMinutes`，第 5 组里 00:00 那条立刻红（期望 1 实得 15）；
// 把 `_segments` 的 key 改成不带行号，第 1 组 `-r1` / `-r0` 同时红。
import 'package:fluxlog/src/mobile/mobile_timeline.dart';
import 'package:fluxlog/src/mobile/mobile_timeline_rules.dart';
import 'package:fluxlog/src/widgets/timeline/slot_state.dart';
import 'package:core_data/core_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// 最小宿主：Material 环境 + 文本方向 + **外层唯一的页面滚动**。
///
/// W1b：时间轴改按整日自然高度（792）铺开，滚动由外层页面负责。宿主必须复刻
/// 这个结构（真实「今天」页也是唯一一层 `SingleChildScrollView`），否则
/// `SizedBox(height: 792)` 会被 600 高的测试面压回 600，触发 RenderFlex 溢出
/// —— 那是宿主失真造成的假失败，不是真缺陷。
Widget _host(Widget child) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: child,
    ),
  ),
);

/// 7:00–8:00 的一条预排条目（行 1，四列里覆盖 0–1 列）。
const GridEntry _sevenToEight = GridEntry(
  id: 'e1',
  title: '写作',
  startMinute: 420,
  endMinute: 480,
  kind: SlotKind.plannedOpen,
  isDone: false,
);

void main() {
  group('时间轴渲染', () {
    testWidgets('条目按真实行号落位，18 个整点刻度齐全', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          MobileDayTimeline(
            entries: const <GridEntry>[_sevenToEight],
            nowMinute: 480,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 7:00 属于第 1 行（6:00 起算），不得落在第 0 行。
      expect(
        find.byKey(const ValueKey<String>('mobile-timeline-entry-e1-r1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('mobile-timeline-entry-e1-r0')),
        findsNothing,
      );
      // 条目标题与时段都上了屏。
      expect(find.textContaining('写作'), findsOneWidget);

      // 06:00–23:00 共 18 个整点刻度；05:00 不在窗口内。
      expect(
        find.textContaining(RegExp(r'^\d{2}:00$')),
        findsNWidgets(18),
      );
      expect(find.text('06:00'), findsOneWidget);
      expect(find.text('23:00'), findsOneWidget);
      expect(find.text('05:00'), findsNothing);

      // 「现在」线在窗口内可见。
      expect(
        find.byKey(const ValueKey<String>('mobile-timeline-now')),
        findsOneWidget,
      );
    });

    testWidgets('窗口外的当前时刻不画「现在」线', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          MobileDayTimeline(
            entries: const <GridEntry>[],
            nowMinute: 60, // 01:00，早于 06:00
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('mobile-timeline-now')),
        findsNothing,
      );
    });
  });

  group('点按空时段', () {
    testWidgets('逐格命中区回报该格起始分钟', (WidgetTester tester) async {
      int? tapped;
      await tester.pumpWidget(
        _host(
          MobileDayTimeline(
            entries: const <GridEntry>[],
            nowMinute: 480,
            onTapEmpty: (int minute) => tapped = minute,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 07:45 与 08:00 是相邻两格，分别回报各自的起始分钟。
      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-timeline-slot-465')),
      );
      expect(tapped, 465);

      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-timeline-slot-480')),
      );
      expect(tapped, 480);
    });

    testWidgets('没有回调时点空位不炸', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          MobileDayTimeline(
            entries: const <GridEntry>[],
            nowMinute: 480,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-timeline-slot-465')),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('点按 / 长按条目', () {
    testWidgets('点按走详情、长按走操作单，互不串味', (WidgetTester tester) async {
      GridEntry? tapped;
      GridEntry? longPressed;
      int? emptyTapped;
      await tester.pumpWidget(
        _host(
          MobileDayTimeline(
            entries: const <GridEntry>[_sevenToEight],
            nowMinute: 480,
            onTapEmpty: (int minute) => emptyTapped = minute,
            onTapEntry: (GridEntry entry) => tapped = entry,
            onLongPressEntry: (GridEntry entry) => longPressed = entry,
          ),
        ),
      );
      await tester.pumpAndSettle();

      const ValueKey<String> entryKey =
          ValueKey<String>('mobile-timeline-entry-e1-r1');

      await tester.tap(find.byKey(entryKey));
      expect(tapped?.id, 'e1');
      // 点条目不得冒充点空位（否则会在同格再建一条）。
      expect(emptyTapped, isNull);
      expect(longPressed, isNull);

      await tester.longPress(find.byKey(entryKey));
      expect(longPressed?.id, 'e1');
      // 长按不得顺带触发点按回调（否则详情与操作单同弹）。
      expect(tapped?.id, 'e1');
      expect(emptyTapped, isNull);

      // 空位长按：条目长按回调保持上一次的值，不被误触发。
      //
      // 注意这里**不能**断言 `emptyTapped` 仍为 null：空位只绑了 `onTap`，
      // 没有长按识别器，Flutter 的 TapGestureRecognizer 在按住超过
      // kLongPressTimeout 后松手仍会判定为一次 tap（实测回调 495）。也就是
      // 「长按空位 ≈ 点空位 → 开新建弹层」，属于可接受退化，已在报告记录。
      await tester.longPress(
        find.byKey(const ValueKey<String>('mobile-timeline-slot-495')),
      );
      expect(longPressed?.id, 'e1');
    });
  });

  group('B44 回填窗口', () {
    test('mobileBackfillSpan 逐点对齐 max(1, min(15, minute))', () {
      expect(mobileBackfillSpan(0), 1);
      expect(mobileBackfillSpan(1), 1);
      expect(mobileBackfillSpan(14), 14);
      expect(mobileBackfillSpan(15), 15);
      expect(mobileBackfillSpan(16), 15);
      expect(mobileBackfillSpan(1440), 15);
      // 同源证据：上界就是 core_data 的 B44 常量，不是移动侧另写的 15。
      expect(mobileBackfillSpan(1000), kHabitBackfillSpanMinutes);
    });
  });

  group('回填 / 预排判定', () {
    const String today = '2026-12-06';

    test('同日边界：等于 now 算回填，晚一刻算预排', () {
      expect(
        mobileIsBackfill(
          date: today,
          startMinute: 480,
          todayIso: today,
          nowMinute: 480,
        ),
        isTrue,
      );
      expect(
        mobileIsBackfill(
          date: today,
          startMinute: 495,
          todayIso: today,
          nowMinute: 480,
        ),
        isFalse,
      );
    });

    test('跨日：昨天整日回填，明天整日预排（§H-1）', () {
      expect(
        mobileIsBackfill(
          date: '2026-12-05',
          startMinute: 0,
          todayIso: today,
          nowMinute: 0,
        ),
        isTrue,
      );
      expect(
        mobileIsBackfill(
          date: '2026-12-07',
          startMinute: 0,
          todayIso: today,
          nowMinute: 1439,
        ),
        isFalse,
      );
    });

    test('未来日恒为预排，哪怕起点已经过去', () {
      expect(
        mobileSlotIntentOf(
          date: '2026-12-07',
          startMinute: 60,
          todayIso: today,
          nowMinute: 1439,
        ),
        MobileSlotIntent.planned,
      );
      expect(
        mobileSlotIntentOf(
          date: today,
          startMinute: 480,
          todayIso: today,
          nowMinute: 480,
        ),
        MobileSlotIntent.backfill,
      );
      expect(
        mobileSlotIntentOf(
          date: today,
          startMinute: 495,
          todayIso: today,
          nowMinute: 480,
        ),
        MobileSlotIntent.planned,
      );
    });

    test('默认结束分钟：回填受 B44 窗口压、预排走一格、都不越过 24:00', () {
      expect(
        mobileDefaultEndMinute(
          startMinute: 480,
          intent: MobileSlotIntent.backfill,
        ),
        495,
      );
      expect(
        mobileDefaultEndMinute(
          startMinute: 480,
          intent: MobileSlotIntent.planned,
        ),
        495,
      );
      // 00:00 回填：B44 保底 1 分钟，而不是一格 15 分钟。
      expect(
        mobileDefaultEndMinute(
          startMinute: 0,
          intent: MobileSlotIntent.backfill,
        ),
        1,
      );
      // 23:50 回填：15 分钟窗口被 24:00 封顶。
      expect(
        mobileDefaultEndMinute(
          startMinute: 1430,
          intent: MobileSlotIntent.backfill,
        ),
        1440,
      );
      expect(
        mobileDefaultEndMinute(
          startMinute: 1425,
          intent: MobileSlotIntent.planned,
        ),
        1440,
      );
    });
  });

  // ---------------------------------------------------------------------------
  // B63 W1b 缺陷①：真机「时间轴滚不到 21:00 以后，看不全 06:00–24:00」。
  //
  // 根因是同向嵌套滚动：时间轴自己套了一个 260–560 px 的
  // `SingleChildScrollView` + `SizedBox` 裁剪，外面今日页还有一层
  // `SingleChildScrollView`。修法是让时间轴按整日自然高度铺开，只保留外层
  // 一个滚动容器。下面三条判据全部压在「最后一格能不能看见 / 点到」上：
  //   · 时间轴内部不得再有 Scrollable（否则同向嵌套必复发）；
  //   · 时间轴高度 = 整日网格高度，而不是 260–560 的视口；
  //   · 初始看不到 23:45，滚动整页后能命中 23:45，且坐标在屏内。
  // 注意不能用 `findsOneWidget` 判「存在」：非惰性构建下旧实现也「存在」，
  // 只是被内层视口裁掉了 —— 这正是坑㉗。
  // ---------------------------------------------------------------------------
  group('整页滚动可达全天末尾（W1b 缺陷①）', () {
    const ValueKey<String> timelineKey = ValueKey<String>('mobile-timeline');
    const ValueKey<String> lastSlotKey =
        ValueKey<String>('mobile-timeline-slot-1425');

    testWidgets('时间轴不再自带滚动/裁剪，整页滚动可命中 23:45 最后一格',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // 模拟今日页时间轴上方的小节（标题 + 统计条 + 间距），
                  // 保证最后一格确实在首屏折叠线以下。
                  const SizedBox(height: 200),
                  MobileDayTimeline(
                    entries: const <GridEntry>[],
                    nowMinute: 480,
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 判据 1：初始确实看不到最后一格 —— 否则后面「滚到了」是假绿。
      expect(find.byKey(lastSlotKey).hitTestable(), findsNothing);

      // 判据 2（主判据·可见性）：像用户那样把**整页**往下拖，最后一格必须进入
      // 可视区并可命中。
      //
      // 起点必须落在时间轴之外的页面空白处（顶部 200px 占位）：这才是「整页
      // 统一滚动」的契约。旧实现把时间轴裁成 260–560 的视口，页面自身没有任何
      // 可滚余量 ⇒ 在这里拖十次也不会动，最后一格永远露不出来。
      // 反过来，如果从时间轴上拖动，旧实现的内层窗口会跟着滚到末端，最后一格
      // 反而能命中 —— 那正是嵌套滚动制造的假绿，不能用来判定。
      const Offset pageDragStart = Offset(400, 60);
      for (int i = 0; i < 8; i++) {
        if (find.byKey(lastSlotKey).hitTestable().evaluate().isNotEmpty) {
          break;
        }
        await tester.dragFrom(pageDragStart, const Offset(0, -200));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(find.byKey(lastSlotKey).hitTestable(), findsOneWidget);

      // 判据 2b：再拖到底，最后一格要**完整**进屏 —— 可见不等于「只露一角」，
      // 用户说的是「看不全 21:00 以后」。上面循环一命中就停，这里补足余量。
      await tester.dragFrom(pageDragStart, const Offset(0, -400));
      await tester.pumpAndSettle();

      final Rect lastSlot = tester.getRect(find.byKey(lastSlotKey));
      final double screenHeight =
          tester.view.physicalSize.height / tester.view.devicePixelRatio;
      expect(lastSlot.top, greaterThanOrEqualTo(0));
      expect(lastSlot.bottom, lessThanOrEqualTo(screenHeight));

      // 23:00 的整点刻度同样进了屏（对应用户说的「看不到 21:00 以后」）。
      final Rect tick = tester.getRect(find.text('23:00'));
      expect(tick.top, greaterThanOrEqualTo(0));
      expect(tick.bottom, lessThanOrEqualTo(screenHeight));

      // 判据 3：结构守卫 —— 时间轴内部不得再有 Scrollable，否则同向嵌套必复发。
      expect(
        find.descendant(
          of: find.byKey(timelineKey),
          matching: find.byType(Scrollable),
        ),
        findsNothing,
      );

      // 判据 4：按整日自然高度铺开，不是 260–560 的截断视口。
      expect(tester.getSize(find.byKey(timelineKey)).height, kGridHeight);
    });
  });

  // ---------------------------------------------------------------------------
  // B63 W1b 缺陷②：真机 200% 字号下，左侧「HH:mm」刻度折成两行 / 溢出。
  //
  // 判据压在「单行」这个行为上：换行时 RenderParagraph 会给出多个行盒。
  // 旧实现没有 maxLines / softWrap，200% 下 5 个字符会被切成一字一行。
  // ---------------------------------------------------------------------------
  group('整点刻度单行（W1b 缺陷②）', () {
    testWidgets('200% 文本缩放下刻度仍是单行且不溢出', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: MobileDayTimeline(
                entries: const <GridEntry>[],
                nowMinute: 480,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 布局没抛 overflow / 断言异常。
      expect(tester.takeException(), isNull);

      final Finder label = find.text('08:00');

      // 主判据·行为：整段文字只占一个行盒（换行会变成多个行盒）。
      // 旧实现没有 maxLines / softWrap，200% 下 5 个字符被切成一字一行。
      final RenderParagraph paragraph =
          tester.renderObject<RenderParagraph>(label);
      final List<TextBox> lines = paragraph.getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: 5),
      );
      expect(lines.length, 1);

      final Text text = tester.widget<Text>(label);
      expect(text.maxLines, 1);
      expect(text.softWrap, isFalse);

      // 单行靠 scaleDown 压进刻度栏，不会横向溢出。
      expect(
        tester.widget<FittedBox>(find.byType(FittedBox).first).fit,
        BoxFit.scaleDown,
      );
    });
  });

  // ---------------------------------------------------------------------------
  // B63 W1b 缺陷③：每小时缺「四分块」竖线 —— 其实一直画着，只是看不见。
  //
  // 根因是一刻钟竖线的权重：alpha 0.22 / 线宽 0.7，在高 DPI 真机上几乎融进
  // 背景。修法只**强化既有**三条竖线，不另加第二套网格，所以判据是数值契约：
  //   · 一刻钟线达可见阈值（alpha ≥ 0.40、线宽 ≥ 1.0）；
  //   · 层级不倒挂 —— 整点线必须仍强于一刻钟线；
  //   · 每行恰好 3 条内部竖线（第 1/2/3 列），位置在 1/4、2/4、3/4。
  // 旧值 0.22 / 0.7 同时跌破两条阈值 ⇒ 同断言转红（见报告里的变异探针）。
  // ---------------------------------------------------------------------------
  group('一刻钟竖线可见（W1b 缺陷③）', () {
    const Color ink = Color(0xFF000000);

    test('一刻钟线达可见阈值：alpha ≥ 0.40、线宽 ≥ 1.0', () {
      final Paint quarter = mobileGridLinePaint(ink, hour: false);
      expect(kMobileGridQuarterAlpha, greaterThanOrEqualTo(0.40));
      expect(kMobileGridQuarterStroke, greaterThanOrEqualTo(1.0));
      // 画笔真的吃这两个常量（而不是各自硬编码一份）。
      // 注意 `Color.withValues` 内部按 float32 存分量，0.46 回读是 0.4599999…，
      // 所以用容差比较，不能直接相等。
      expect(quarter.color.a, closeTo(kMobileGridQuarterAlpha, 1e-6));
      expect(quarter.strokeWidth, kMobileGridQuarterStroke);
    });

    test('层级不倒挂：整点仍强于一刻钟', () {
      final Paint hour = mobileGridLinePaint(ink, hour: true);
      final Paint quarter = mobileGridLinePaint(ink, hour: false);
      expect(hour.color.a, closeTo(kMobileGridHourAlpha, 1e-6));
      expect(hour.color.a, greaterThan(quarter.color.a));
      expect(hour.strokeWidth, greaterThanOrEqualTo(quarter.strokeWidth));
    });

    test('每行恰好 3 条一刻钟竖线，落在 1/4、2/4、3/4', () {
      final List<double> xs = mobileQuarterLineXPositions(400);
      expect(xs.length, 3);
      expect(xs, <double>[100, 200, 300]);
      // 与网格几何真源一致：一行四列，内部竖线恰 3 条。
      expect(kGridCols, 4);
    });
  });
}