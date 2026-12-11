// apps/desktop/test/task61_calendar_today_badge_test.dart
//
// Task 61 W2 曾用「逐像素基线」钉死「今天」格的两个矩形；B80 W3 把该格从
// 「居中日号 + 右上角角标」重做成「墨色实心方块 + 反白日号 + 下方角标」，
// 逐像素基线随之作废。本文件保留当年真正要守的**意图**，并改成几何断言：
//
//   1. 今天标记四边都严格内嵌于本格（不是贴在边上、也没有越界）；
//   2. 标记与上下左右的邻格都不相交（原缺陷的核心）；
//   3. 日号内嵌于标记（反白日号不会漏到方块外）；
//   4. 「今 / Today」角标落在标记下方，且不越出本格；
//   5. 中英两态几何一致（英文单词更长也不许把版式挤歪）；
//   6. 当天带形状徽标（`●`）时不重叠、不溢出。
//
// 断的都是**布局矩形**，不断字形：desktop 测试不预载字体（坑 51），
// 所以这里只比相对关系（内嵌 / 相交 / 上下），不比任何绝对像素基线。
//
// 判别力由文件末尾的 `_OverflowingMarkerCell` 提供：同一套断言作用在
// 「标记故意画到格宽 3 倍」的复刻件上必须判红。
import 'package:core_data/core_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/theme/app_tokens.dart';
import 'package:fluxlog/src/widgets/calendar_month_view.dart';

import 'l10n_harness.dart';

/// 固定月份。
const String _month = '2026-11';

/// 固定「今天」（2026-11-24 是周二）。
const String _today = '2026-11-24';

/// 「今天」格的日号字面量（`2026-11-24` → `24`，不补零）。
const String _dayNumberText = '24';

/// 扫描用的容器宽度（逻辑像素）。
const List<int> _widths = <int>[420, 600, 800, 1680];

/// 邻格：昨天、明天、上周同一天（周历首列为周日，2026-11-24 在第三列）。
const List<String> _neighborDates = <String>[
  '2026-11-23',
  '2026-11-25',
  '2026-11-17',
];

/// 那天带形状徽标（`●`）时用的摘要。
const List<CalendarDaySummary> _withShapeBadge = <CalendarDaySummary>[
  CalendarDaySummary(date: '2026-11-24', planDone: 1, planTotal: 2),
];

/// 一格「今天」的实测几何（全部是布局矩形，不含字形信息）。
class _Geometry {
  const _Geometry({
    required this.language,
    required this.containerWidth,
    required this.cell,
    required this.marker,
    required this.dayNumber,
    required this.badge,
    required this.neighbors,
  });

  /// 语言（中 / 英）。
  final AppLanguage language;

  /// 容器宽度（逻辑像素）。
  final double containerWidth;

  /// 「今天」格本身。
  final Rect cell;

  /// 今天标记（实心方块）。
  final Rect marker;

  /// 格内日号。
  final Rect dayNumber;

  /// 格内「今 / Today」角标。
  final Rect badge;

  /// 三个邻格。
  final List<Rect> neighbors;

  /// 标记是否越出本格（任一方向超出即 true）。
  bool get markerEscapesCell => !_contains(cell, marker);

  /// 日号是否落在标记外。
  bool get dayNumberEscapesMarker => !_contains(marker, dayNumber);

  /// 标记与任一邻格相交。
  bool get markerHitsNeighbor => neighbors.any(marker.overlaps);

  /// 单行摘要（写进断言失败信息里）。
  String describe(String label) {
    String r(Rect rect) =>
        '[${rect.left.toStringAsFixed(2)},${rect.top.toStringAsFixed(2)},'
        '${rect.right.toStringAsFixed(2)},${rect.bottom.toStringAsFixed(2)}]';
    return '$label ${language.name} W=${containerWidth.toStringAsFixed(0)} '
        'cell=${r(cell)} marker=${r(marker)} day=${r(dayNumber)} '
        'badge=${r(badge)} neighbors=${neighbors.map(r).join(',')} '
        'escapes=$markerEscapesCell hitsNeighbor=$markerHitsNeighbor';
  }
}

/// [inner] 是否完整落在 [outer] 内（含边界，容差 0.01px）。
bool _contains(Rect outer, Rect inner) {
  const double eps = 0.01;
  return inner.left >= outer.left - eps &&
      inner.top >= outer.top - eps &&
      inner.right <= outer.right + eps &&
      inner.bottom <= outer.bottom + eps;
}

/// 以指定宽度 + 语言渲染月视图并量出「今天」格及其邻格的几何。
Future<_Geometry> _measure(
  WidgetTester tester,
  AppLanguage language,
  double width, {
  String? badgeText,
  List<CalendarDaySummary> days = const <CalendarDaySummary>[],
}) async {
  // 角标文案由语言决定：中文态是「今」，英文态是 `Today`。缺省按语言推导，
  // 避免调用方漏传时量到一个不存在的文本（会以 `Found 0 widgets` 失败）。
  final String badgeLabel =
      badgeText ?? (language == AppLanguage.en ? 'Today' : '今');
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = Size(width, 600);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    l10nScope(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: CalendarMonthView(
                month: _month,
                days: days,
                today: _today,
              ),
            ),
          ),
        ),
      ),
      language: language,
    ),
  );
  await tester.pump();

  final Finder cell = find.byKey(const ValueKey<String>('day-$_today'));
  final Finder marker = find.descendant(
    of: cell,
    matching: find.byKey(const ValueKey<String>('calendar-today-marker')),
  );
  expect(marker, findsOneWidget, reason: '今天格必须有且只有一个实心标记');

  return _Geometry(
    language: language,
    containerWidth: width,
    cell: tester.getRect(cell),
    marker: tester.getRect(marker),
    dayNumber: tester.getRect(
      find.descendant(of: cell, matching: find.text(_dayNumberText)),
    ),
    badge: tester.getRect(
      find.descendant(of: cell, matching: find.text(badgeLabel)),
    ),
    neighbors: <Rect>[
      for (final date in _neighborDates)
        tester.getRect(find.byKey(ValueKey<String>('day-$date'))),
    ],
  );
}

void main() {
  testWidgets('四个容器宽度下：今天标记内嵌于本格，且不与任何邻格相交', (tester) async {
    for (final int width in _widths) {
      final _Geometry zh = await _measure(tester, AppLanguage.zh, width.toDouble());

      expect(
        zh.markerEscapesCell,
        isFalse,
        reason: '标记四边都必须严格内嵌于本格：${zh.describe('ZH')}',
      );
      expect(
        zh.marker.width,
        closeTo(zh.marker.height, 0.01),
        reason: '标记是正方形：${zh.describe('ZH')}',
      );
      expect(
        zh.marker.width,
        lessThan(zh.cell.width / 2),
        reason: '标记是格内方块，不是横贯整格的色带：${zh.describe('ZH')}',
      );
      expect(
        zh.markerHitsNeighbor,
        isFalse,
        reason: '标记不得碰到上下左右的邻格：${zh.describe('ZH')}',
      );
      expect(
        zh.dayNumberEscapesMarker,
        isFalse,
        reason: '反白日号必须落在标记内：${zh.describe('ZH')}',
      );

      // 角标在标记下方独立一行，且水平不越出本格。
      expect(
        zh.badge.top,
        greaterThanOrEqualTo(zh.marker.bottom - 0.01),
        reason: '角标必须在标记下方：${zh.describe('ZH')}',
      );
      expect(
        zh.badge.overlaps(zh.marker),
        isFalse,
        reason: '角标不得与标记重叠：${zh.describe('ZH')}',
      );
      expect(
        zh.badge.left,
        greaterThanOrEqualTo(zh.cell.left - 0.01),
        reason: '角标左边不得越出本格：${zh.describe('ZH')}',
      );
      expect(
        zh.badge.right,
        lessThanOrEqualTo(zh.cell.right + 0.01),
        reason: '角标右边不得越出本格：${zh.describe('ZH')}',
      );
    }
  });

  testWidgets('英文态「Today」与中文态「今」几何一致：只在角标行体现，不动方块', (tester) async {
    for (final int width in _widths) {
      final _Geometry en = await _measure(
        tester,
        AppLanguage.en,
        width.toDouble(),
      );
      final _Geometry zh = await _measure(
        tester,
        AppLanguage.zh,
        width.toDouble(),
        badgeText: '今',
      );

      // 标记与日号由固定尺寸 + 居中布局决定，两态必须逐边相同。
      expect(en.marker.left, closeTo(zh.marker.left, 0.05),
          reason: 'W=$width 标记左边：EN=${en.describe('EN')} ZH=${zh.describe('ZH')}');
      expect(en.marker.top, closeTo(zh.marker.top, 0.05),
          reason: 'W=$width 标记上边：EN=${en.describe('EN')} ZH=${zh.describe('ZH')}');
      expect(en.marker.width, closeTo(zh.marker.width, 0.05),
          reason: 'W=$width 标记宽度：EN=${en.describe('EN')} ZH=${zh.describe('ZH')}');
      expect(en.marker.height, closeTo(zh.marker.height, 0.05),
          reason: 'W=$width 标记高度：EN=${en.describe('EN')} ZH=${zh.describe('ZH')}');
      expect(en.dayNumber.left, closeTo(zh.dayNumber.left, 0.05),
          reason: 'W=$width 日号左边两态必须相同：'
              'EN=${en.describe('EN')} ZH=${zh.describe('ZH')}');
      expect(en.dayNumber.top, closeTo(zh.dayNumber.top, 0.05),
          reason: 'W=$width 日号上边两态必须相同：'
              'EN=${en.describe('EN')} ZH=${zh.describe('ZH')}');
      expect(en.dayNumber.width, closeTo(zh.dayNumber.width, 0.05),
          reason: 'W=$width 日号宽度两态必须相同：'
              'EN=${en.describe('EN')} ZH=${zh.describe('ZH')}');
      expect(en.dayNumber.height, closeTo(zh.dayNumber.height, 0.05),
          reason: 'W=$width 日号高度两态必须相同：'
              'EN=${en.describe('EN')} ZH=${zh.describe('ZH')}');

      // 英文角标更长，但仍是同一行、同样不越界、同样不与标记重叠。
      for (final _Geometry g in <_Geometry>[en, zh]) {
        expect(g.badge.overlaps(g.marker), isFalse,
            reason: 'W=$width 角标不得重叠：${g.describe('BADGE')}');
        expect(g.badge.right, lessThanOrEqualTo(g.cell.right + 0.01),
            reason: 'W=$width 角标不得越界：${g.describe('BADGE')}');
        expect(g.badge.top, greaterThanOrEqualTo(g.marker.bottom - 0.01),
            reason: 'W=$width 角标必须在标记下方：${g.describe('BADGE')}');
      }
    }
  });

  testWidgets('当天带形状徽标时不重叠、不溢出、方标记仍内嵌', (tester) async {
    for (final int width in _widths) {
      final _Geometry en = await _measure(
        tester,
        AppLanguage.en,
        width.toDouble(),
        days: _withShapeBadge,
      );

      // RenderFlex 溢出会直接让本用例红；这里再显式钉一遍几何关系。
      expect(en.markerEscapesCell, isFalse,
          reason: '带徽标时标记仍须内嵌：${en.describe('EN+SHAPE')}');
      expect(en.markerHitsNeighbor, isFalse,
          reason: '带徽标时不得碰邻格：${en.describe('EN+SHAPE')}');
      expect(en.dayNumberEscapesMarker, isFalse,
          reason: '带徽标时日号仍在标记内：${en.describe('EN+SHAPE')}');
      expect(en.badge.overlaps(en.marker), isFalse,
          reason: '带徽标时角标仍不与标记重叠：${en.describe('EN+SHAPE')}');
      expect(en.badge.right, lessThanOrEqualTo(en.cell.right + 0.01),
          reason: '带徽标时角标不越界：${en.describe('EN+SHAPE')}');

      // 形状徽标真的渲染出来了，且落在本格内。
      final Finder cell = find.byKey(const ValueKey<String>('day-$_today'));
      final Finder shape = find.descendant(of: cell, matching: find.text('●'));
      expect(shape, findsOneWidget, reason: 'W=$width 当天应带形状徽标');
      expect(_contains(en.cell, tester.getRect(shape)), isTrue,
          reason: 'W=$width 形状徽标不得越出本格');
    }
  });

  testWidgets('阴性对照：英文态没有「今」，中文态没有「Today」', (tester) async {
    await _measure(tester, AppLanguage.en, 800);
    expect(find.text('今'), findsNothing, reason: '英文态不该残留中文角标');
    expect(find.text('Today'), findsOneWidget);

    await _measure(tester, AppLanguage.zh, 800, badgeText: '今');
    expect(find.text('Today'), findsNothing, reason: '中文态不该残留英文角标');
    expect(find.text('今'), findsOneWidget);
  });

  testWidgets('装置判别力：标记画到格宽 3 倍时「内嵌」断言必须判红', (tester) async {
    // 先量生产控件在同一宽度下的格宽，保证复刻件用的是同一尺寸。
    final _Geometry en = await _measure(tester, AppLanguage.en, 420);
    expect(en.markerEscapesCell, isFalse, reason: '生产控件本身必须通过');

    await tester.pumpWidget(
      l10nScope(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: en.cell.width,
                child: _OverflowingMarkerCell(width: en.cell.width * 3),
              ),
            ),
          ),
        ),
        language: AppLanguage.en,
      ),
    );
    await tester.pump();

    final Rect fakeCell =
        tester.getRect(find.byKey(const ValueKey<String>('fake-cell')));
    final Rect fakeMarker =
        tester.getRect(find.byKey(const ValueKey<String>('fake-marker')));

    expect(
      _contains(fakeCell, fakeMarker),
      isFalse,
      reason: '越界样本必须被判为「不内嵌」，否则本装置没有判别力：'
          'cell=${fakeCell.toString()} marker=${fakeMarker.toString()}',
    );
    expect(
      fakeMarker.width,
      greaterThan(fakeCell.width),
      reason: '样本标记确实比格宽更宽',
    );
  });
}

/// 反例：标记故意画到格宽 3 倍（复刻「标记越界」这类缺陷）。
///
/// 只用于证明 [main] 里的内嵌断言有判别力，**不碰**生产控件。
class _OverflowingMarkerCell extends StatelessWidget {
  const _OverflowingMarkerCell({required this.width});

  /// 故意越界的标记宽度（比格宽更宽）。
  final double width;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ThemeTokens t = context.tokens;
    return Container(
      key: const ValueKey<String>('fake-cell'),
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTokens.radius),
      ),
      child: Center(
        child: OverflowBox(
          maxWidth: width,
          child: Container(
            key: const ValueKey<String>('fake-marker'),
            width: width,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: t.ink,
              borderRadius: BorderRadius.circular(AppTokens.radius),
            ),
            child: Text(
              _dayNumberText,
              style: theme.textTheme.labelLarge?.copyWith(color: t.paper),
            ),
          ),
        ),
      ),
    );
  }
}