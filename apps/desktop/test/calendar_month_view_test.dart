// apps/desktop/test/calendar_month_view_test.dart
import 'package:core_data/core_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxlog/src/theme/app_tokens.dart';
import 'package:fluxlog/src/widgets/calendar_month_view.dart';

/// 取某一格最外层那个 `Container` 的装饰（底色在它身上）。
///
/// 坑 51：desktop 测试不预载字体，一律断言结构与 token 值，不比字形/像素。
Container _cellBox(WidgetTester tester, String date) {
  return tester.widget<Container>(
    find
        .descendant(
          of: find.byKey(ValueKey('day-$date')),
          matching: find.byType(Container),
        )
        .first,
  );
}

/// 取某一格最外层的装饰（必定存在，`border` 恒为 null —— B80 W3 已把网格线归零）。
BoxDecoration _cellDecoration(WidgetTester tester, String date) {
  return _cellBox(tester, date).decoration! as BoxDecoration;
}

Text _cellNumber(WidgetTester tester, String date, String number) {
  return tester.widget<Text>(
    find.descendant(
      of: find.byKey(ValueKey('day-$date')),
      matching: find.text(number),
    ),
  );
}

/// 今天格里的实心方块。
Finder _todayMarker(WidgetTester tester, String date) {
  return find.descendant(
    of: find.byKey(ValueKey('day-$date')),
    matching: find.byKey(const ValueKey('calendar-today-marker')),
  );
}

/// 完成度洗底用的摘要（1/4 与 2/2 两档，外加一条 0% 的空档）。
const List<CalendarDaySummary> _washDays = <CalendarDaySummary>[
  CalendarDaySummary(date: '2026-11-03', planDone: 1, planTotal: 4),
  CalendarDaySummary(date: '2026-11-04', planDone: 0, planTotal: 3),
  CalendarDaySummary(date: '2026-11-06', planDone: 2, planTotal: 2),
];

void main() {
  testWidgets('月历渲染 42 格并按形状显示徽标', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CalendarMonthView(
            month: '2026-11',
            days: <CalendarDaySummary>[
              CalendarDaySummary(
                date: '2026-11-07',
                planDone: 2,
                planTotal: 3,
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('2026-11'), findsOneWidget);
    expect(find.text('●'), findsOneWidget);
    // 补白格也会渲染日号（12-07），所以必须按 key 定位，否则 '7' 会命中 2 个。
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('day-2026-11-07')),
        matching: find.text('7'),
      ),
      findsOneWidget,
    );
    // 日号不补零：'07' 不应出现。
    expect(find.text('07'), findsNothing);
  });

  testWidgets('网格恒为 42 格', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CalendarMonthView(
            month: '2026-11',
            days: <CalendarDaySummary>[],
          ),
        ),
      ),
    );
    final grid = tester.widget<GridView>(
      find.byKey(const ValueKey('month-grid')),
    );
    expect(grid.childrenDelegate.estimatedChildCount, 42);
  });

  testWidgets('点某天回调该天日期', (tester) async {
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CalendarMonthView(
            month: '2026-11',
            days: const <CalendarDaySummary>[],
            onPickDay: (date) => picked = date,
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('day-2026-11-07')));
    await tester.pump();
    expect(picked, '2026-11-07');
  });

  // B80 W3 · 网格线归零：任何格都不再有描边，格子之间只靠留白分隔。
  testWidgets('格子不画网格线（无边框），留白与格高负责分隔', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CalendarMonthView(
            month: '2026-11',
            days: <CalendarDaySummary>[],
            today: '2026-11-07',
          ),
        ),
      ),
    );
    for (final date in <String>[
      '2026-11-01', // 周末
      '2026-11-02', // 工作日
      '2026-11-07', // 今天（且是周末）
    ]) {
      expect(
        _cellDecoration(tester, date).border,
        isNull,
        reason: '$date 不该再有 1px 描边',
      );
    }
  });

  // B80 W3 · 今天：`ink` 实心方块 + `paper` 反白日号（颜色 × 形状双通道）。
  testWidgets('今天用实心方块标记：方块内嵌于格、日号反白', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CalendarMonthView(
            month: '2026-11',
            days: <CalendarDaySummary>[],
            today: '2026-11-07',
          ),
        ),
      ),
    );

    final cell = find.byKey(const ValueKey('day-2026-11-07'));
    expect(cell, findsOneWidget);
    expect(_todayMarker(tester, '2026-11-07'), findsOneWidget);

    final marker = tester.widget<Container>(
      _todayMarker(tester, '2026-11-07'),
    );
    final markerDecoration = marker.decoration! as BoxDecoration;
    expect(
      markerDecoration.color,
      ThemeTokens.light.ink,
      reason: '今天用墨色实心块，不再靠描边',
    );

    // 方块必须真的是一块「方块」：等边、且明显窄于整格。
    // 若退化成横贯整格的色带（`Container` 只给 minWidth + alignment 时会这样），
    // 这条断言立刻变红。
    final Rect cellRect = tester.getRect(cell);
    final Rect markerRect = tester.getRect(_todayMarker(tester, '2026-11-07'));
    expect(
      markerRect.width,
      closeTo(markerRect.height, 0.01),
      reason: '标记必须是正方形：$markerRect',
    );
    expect(
      markerRect.width,
      lessThan(cellRect.width / 2),
      reason: '标记是格内的方块，不是横贯整格的色带：'
          'marker=$markerRect cell=$cellRect',
    );
    // 四边都严格内嵌于本格（矩阵内缩 > 0）。
    expect(markerRect.left, greaterThan(cellRect.left));
    expect(markerRect.top, greaterThan(cellRect.top));
    expect(markerRect.right, lessThan(cellRect.right));
    expect(markerRect.bottom, lessThan(cellRect.bottom));

    final number = _cellNumber(tester, '2026-11-07', '7');
    expect(
      number.style?.color,
      ThemeTokens.light.paper,
      reason: '日号压在墨色块上，必须反白',
    );
    expect(number.style?.fontWeight, FontWeight.w600);
  });

  // 需求 10 · 今天：强调通道必须可判别（实心块 + 反白日号 + w600 + 「今」文字）。
  // 2026-11-05 是周四（工作日），用来把「今天」与「周末」两条通道拆开验。
  testWidgets('今天有四条可判别的强调通道，且只有今天有', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CalendarMonthView(
            month: '2026-11',
            days: <CalendarDaySummary>[],
            today: '2026-11-05',
          ),
        ),
      ),
    );

    final cell = find.byKey(const ValueKey('day-2026-11-05'));
    expect(
      find.descendant(
        of: cell,
        matching: find.byKey(const ValueKey('calendar-cell-today')),
      ),
      findsOneWidget,
      reason: '今天必须带 calendar-cell-today 这个稳定 key',
    );

    // 通道 1：墨色实心方块（形状）。
    final marker = tester
        .widget<Container>(_todayMarker(tester, '2026-11-05'))
        .decoration! as BoxDecoration;
    expect(marker.color, ThemeTokens.light.ink, reason: '今天用墨色实心块');

    // 通道 2 / 3：反白日号 + 加重字重。
    final number = _cellNumber(tester, '2026-11-05', '5');
    expect(number.style?.color, ThemeTokens.light.paper, reason: '日号反白');
    expect(number.style?.fontWeight, FontWeight.w600, reason: '今天日号加重');

    // 通道 4：「今」文字（双通道不靠颜色也成立）。
    expect(
      find.descendant(of: cell, matching: find.text('今')),
      findsOneWidget,
      reason: '今天要有「今」角标',
    );

    // 工作日且无完成度 ⇒ 不铺底色（洗底只表达完成度，不表达「今天」）。
    expect(
      _cellDecoration(tester, '2026-11-05').color,
      isNull,
      reason: '工作日且无完成度时不应有底色',
    );

    // 非今天的工作日：四条通道一条都不成立 —— 强调才「可判别」。
    final other = find.byKey(const ValueKey('day-2026-11-04'));
    expect(
      find.descendant(
        of: other,
        matching: find.byKey(const ValueKey('calendar-cell-today')),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: other,
        matching: find.byKey(const ValueKey('calendar-today-marker')),
      ),
      findsNothing,
    );
    expect(_cellDecoration(tester, '2026-11-04').border, isNull);
    expect(
      _cellNumber(tester, '2026-11-04', '4').style?.color,
      ThemeTokens.light.ink,
    );
    expect(
      _cellNumber(tester, '2026-11-04', '4').style?.fontWeight,
      isNot(FontWeight.w600),
    );
    expect(find.descendant(of: other, matching: find.text('今')), findsNothing);
  });

  // 需求 10 · 周末：只有一条弱化通道（日号降成 meta 中性灰）。
  // 2026-11-01 是周日；2026-11-02 是周一，作对照。
  testWidgets('周末只弱化日号字色，不铺底色、不标红', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CalendarMonthView(
            month: '2026-11',
            days: <CalendarDaySummary>[],
            today: '2026-11-10',
          ),
        ),
      ),
    );

    final weekend = find.byKey(const ValueKey('day-2026-11-01'));
    expect(
      find.descendant(
        of: weekend,
        matching: find.byKey(const ValueKey('calendar-cell-weekend')),
      ),
      findsOneWidget,
      reason: '周末必须带 calendar-cell-weekend 这个稳定 key',
    );

    expect(
      _cellDecoration(tester, '2026-11-01').color,
      isNull,
      reason: '周末与工作日同底：不再铺 sunken 下沉底',
    );
    expect(
      _cellNumber(tester, '2026-11-01', '1').style?.color,
      ThemeTokens.light.meta,
      reason: '周末日号降权到 meta 中性灰',
    );
    // 赭石只承载缺口/警示，周末不标红。
    expect(
      _cellNumber(tester, '2026-11-01', '1').style?.color,
      isNot(ThemeTokens.light.accentInk),
    );

    // 对照：周一（11-02，非今天非周末）不弱化 —— 字色回墨色。
    final weekday = find.byKey(const ValueKey('day-2026-11-02'));
    expect(
      find.descendant(
        of: weekday,
        matching: find.byKey(const ValueKey('calendar-cell-weekend')),
      ),
      findsNothing,
    );
    expect(_cellDecoration(tester, '2026-11-02').color, isNull);
    expect(
      _cellNumber(tester, '2026-11-02', '2').style?.color,
      ThemeTokens.light.ink,
    );
  });

  // 需求 10 · 组合场景：今天恰逢周末（2026-11-07 是周六）⇒ 两个 key 同时存在，
  // 且强调压住弱化：日号仍是反白色，没有被灰字吞掉。
  testWidgets('今天恰逢周末时两条通道同时成立且强调不被弱化吞掉', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CalendarMonthView(
            month: '2026-11',
            days: <CalendarDaySummary>[],
            today: '2026-11-07',
          ),
        ),
      ),
    );

    final cell = find.byKey(const ValueKey('day-2026-11-07'));
    expect(
      find.descendant(
        of: cell,
        matching: find.byKey(const ValueKey('calendar-cell-today')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: cell,
        matching: find.byKey(const ValueKey('calendar-cell-weekend')),
      ),
      findsOneWidget,
      reason: '今天与周末是两条独立通道，key 必须能同时命中',
    );

    final marker = tester
        .widget<Container>(_todayMarker(tester, '2026-11-07'))
        .decoration! as BoxDecoration;
    expect(marker.color, ThemeTokens.light.ink, reason: '强调优先：仍是墨色块');
    expect(_cellDecoration(tester, '2026-11-07').color, isNull);
    expect(
      _cellNumber(tester, '2026-11-07', '7').style?.color,
      ThemeTokens.light.paper,
      reason: '今天日号不得被周末弱化降成 meta',
    );
    expect(
      _cellNumber(tester, '2026-11-07', '7').style?.color,
      isNot(ThemeTokens.light.meta),
    );
    expect(
      _cellNumber(tester, '2026-11-07', '7').style?.fontWeight,
      FontWeight.w600,
    );
    expect(find.descendant(of: cell, matching: find.text('今')), findsOneWidget);
  });

  // B80 W3 · 完成度洗底：只铺很淡的一层，0% / 无数据一律不铺。
  testWidgets('完成度洗底是很淡的一层，0% 与无数据都不铺底', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CalendarMonthView(
            month: '2026-11',
            days: _washDays,
          ),
        ),
      ),
    );

    // 1/4 完成度：有底，但明显淡。
    final Color? partialColor = _cellDecoration(tester, '2026-11-03').color;
    expect(partialColor, isNotNull, reason: '有完成度就该有洗底');
    final Color partial = partialColor!;
    expect(partial.a, greaterThan(0));
    expect(
      partial.a,
      lessThanOrEqualTo(0.35),
      reason: '洗底封顶 0.35：再深就成色块，不是「很淡的一层」',
    );
    expect(
      partial.a,
      closeTo(0.25 * 0.35, 1e-9),
      reason: '1/4 完成度 ⇒ 上限的 1/4（按比例加深）',
    );
    // 只调不透明度，不另造色：RGB 三通道必须仍是 inkWash。
    expect(partial.r, closeTo(ThemeTokens.light.inkWash.r, 1e-9));
    expect(partial.g, closeTo(ThemeTokens.light.inkWash.g, 1e-9));
    expect(partial.b, closeTo(ThemeTokens.light.inkWash.b, 1e-9));

    // 100% 完成度：吃满上限。
    final Color? fullColor = _cellDecoration(tester, '2026-11-06').color;
    expect(fullColor, isNotNull);
    expect(
      fullColor,
      ThemeTokens.light.inkWash.withValues(alpha: 0.35),
      reason: '满完成度取上限',
    );

    // 0% 完成度：不铺底（有计划但一件没做，不该看起来像「做了」）。
    expect(
      _cellDecoration(tester, '2026-11-04').color,
      isNull,
      reason: 'planDone == 0 不铺底',
    );
    // 无摘要：不铺底。
    expect(
      _cellDecoration(tester, '2026-11-05').color,
      isNull,
      reason: '无数据不铺底',
    );
  });
}