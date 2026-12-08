// =============================================================================
// B30 W1 · 周目标表不得硬断词（真实版面宽度版）
// =============================================================================
// 缺陷（`docs\b30-plan.md` §1）：英文态周表把表头「Quadrant」断成
// 「Quadran」+「t」，把象限列的「Schedule it」断成「Schedul」+「e it」。
// 根因是列宽写死成常量（`orderWidth` / `quadrantWidth` / `dueWidth` /
// `doneWidth`），英文词的单位宽度超过常量 ⇒ Flutter 按字符硬切。
//
// W1 首版用例只测了一个 **918** 宽 —— 那是取证图里一张卡的量测值，不是任何
// 真实视口推出的版面宽度。本文件把宽度口径**坐实**：
//  1. [_weekTableWidth] 是可执行的推导链（视口 → 纸面内容宽 → 周页左列 →
//     表宽），每一步都引用源码常量，不留手算魔数；
//  2. [_pumpShellAt] 真挂 `LedgerShell` 实测纸面内容宽 = 770 / 860，
//     证明「770 / 860 是**内容**上限、不是含 26+26 内边距的外框」；
//  3. 场景宽度表里所有宽度都从 [_weekTableWidth] 现算，另把控制器裁决的
//     504 / 414 两个窄宽度**并行**覆盖（口径分歧见 `docs\b30-plan.md`）。
//
// 锁的口径：
//  1. **D-1 / D-3 表头**：每个宽度下英文表头逐词整行（词间折行合法）；
//  2. **D-3 数据格**：象限标签「Schedule it」与日期「2026-12-31」整词落行，
//     且渲染文本与原文逐字相同（没有截断 / 省略号）；
//  3. **D-2 预算**：窄到 414 时标题列宽仍不低于调整前的 flex 份额，
//     缺口由「完成 / 完成期限 / 象限」的余量出，「服务于」表头同样不断词；
//  4. **中文回归**：中文态所有实测需求都 ≤ 旧常量 ⇒ 列宽与 flex 3:2 份额
//     与改动前逐像素一致（含 414 / 412 两个最窄场景）。
//
// 「整词落行」的判据不靠看行数（词间折行是合法的），而是问渲染段落：
// 一个词的字符范围是否被排到同一行 —— 被硬断时它会跨两行。
//
// **必须用真字体量测**：`flutter_test` 默认的 Ahem 每字 1em（≈ 2 倍于 Inter），
// 在 412 / 414 这种真实窄宽度下会给出假红。这里在 `setUpAll` 里注册随包的
// `Inter-400.ttf` 与 `NotoSansSC-Regular.ttf`（族名取自 `AppFonts`，与
// `app_theme.dart` 的 `fontFamily` / `fontFamilyFallback` 对得上），
// 量测与渲染命中同一套字形。
// =============================================================================

import 'dart:io';
import 'dart:math' as math;

import 'package:fluxlog/src/data/goal_store.dart';
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/theme/app_fonts.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:fluxlog/src/widgets/goal_week_table.dart';
import 'package:fluxlog/src/widgets/shell/ledger_paper.dart';
import 'package:fluxlog/src/widgets/shell/ledger_shell.dart';
import 'package:fluxlog/src/widgets/shell/tool_rail.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// 操作列 = `GoalRowActions.width`(56) + 完成单选 `doneWidth`(24)。
const double _actionsWidth = 56 + 24;

/// 旧固定列之和（`orderWidth` + `quadrantWidth` + `dueWidth` + `doneWidth`）。
const double _legacyFixed =
    GoalWeekTable.orderWidth +
    GoalWeekTable.quadrantWidth +
    GoalWeekTable.dueWidth +
    GoalWeekTable.doneWidth;

/// 周页并排时右栏占宽（上游面板 + 面板间距，`goals_week_page.dart`）。
const double _upstreamColumn = ToolRail.railWidth + ToolRail.panelGap;

/// 周页并排所需的最小内容宽（`_sideBySideMinWidth`，同为源码常量推出）。
const double _sideBySideMinWidth =
    ToolRail.minColumnWidth + ToolRail.panelGap + ToolRail.railWidth;

/// 「本周目标」卡的表框：`EdgeInsets.all(12)` + `Border.all(width: 1)`。
const double _cardChrome = 12 * 2 + 1 * 2;

/// 纸面左右内边距（`LedgerPaper` 默认 `fromLTRB(26,20,26,30)`）。
const double _paperPadding = 26 + 26;

/// 窄视口纸面左右内边距（`LedgerShell._buildNarrow` 传 16/16）。
const double _narrowPaperPadding = 16 + 16;

// =============================================================================
// 真实宽度推导链
// =============================================================================

/// 视口宽 → 「本周目标」卡里表格的真实可用宽。
///
/// 三步，每步都取自源码：
///  1. **纸面内容宽**：壳层宽版是
///     `Row[ NavRail(196), Expanded(Row[ Expanded(LedgerPaper), ToolRail(290) ]) ]`
///     ⇒ 纸面可用 = 视口 − 196 − 290；`LedgerPaper` 的内边距挂在
///     `SingleChildScrollView` 上、在 `Center` + `ConstrainedBox` **之外**
///     ⇒ 内容宽 = min(可用 − 52, 770 | 860)。`>= 1920` 才出第三栏，周页
///     不传 `secondaryRailPanels` ⇒ 不给第三栏。
///     窄版（`< 1280`）不限宽、内边距 16/16；Task 46 · D-46-b 起右轨在
///     `>= 960` 时留在右侧一列 ⇒ 内容宽 = 视口 − 290 − 32（`< 960` 只有测试
///     视口可达，右轨落底 ⇒ 视口 − 32）。
///  2. **周页左列幅**：内容宽 `>= 514`（210 + 14 + 290）时与上游面板并排
///     ⇒ 左列 = 内容宽 − 14 − 290；否则上下堆叠 ⇒ 左列 = 内容宽。
///  3. **表宽**：`_GoalCard` 的 `EdgeInsets.all(12)` + 1px 边框 ⇒ 表宽 =
///     左列 − 26。
double _weekTableWidth(double viewport) {
  final double paper;
  if (viewport < LedgerShell.narrowBreakpoint) {
    // Task 46 · D-46-b：`>= railSideBreakpoint`（960）时右轨留在右侧一列，
    // 纸面宽要扣掉它；`< 960` 才落底堆叠（那条只有测试视口可达）。
    paper = viewport >= LedgerShell.railSideBreakpoint
        ? viewport - LedgerShell.railWidth - _narrowPaperPadding
        : viewport - _narrowPaperPadding;
  } else {
    final double avail = viewport - LedgerShell.navWidth - LedgerShell.railWidth;
    final double limit = viewport >= LedgerShell.wideBreakpoint
        ? LedgerPaper.wideMaxWidth
        : LedgerPaper.standardMaxWidth;
    paper = math.min(avail - _paperPadding, limit);
  }
  final double left = paper < _sideBySideMinWidth
      ? paper
      : paper - _upstreamColumn;
  return left - _cardChrome;
}

/// 真实场景视口（表宽由 [_weekTableWidth] 现算）：
///   1920（宽屏上限）→ 530   1440（标准上限）→ 440
///   1280（折列下沿）→ 412   1279（窄屏、右轨在右侧）→ 627
///    520（小窗堆叠，右轨落底）→ 462
const List<double> _viewportScenarios = <double>[
  1920,
  1440,
  1280,
  1279,
  520,
];

/// 控制器裁决的窄宽度（另一套口径给出的值，本文件不复用其推导，
/// 只把它当独立场景覆盖）。
const List<double> _adjudicatedWidths = <double>[504, 414];

// =============================================================================
// 字体
// =============================================================================

/// 读字体字节：优先随包资源，取不到则直接读仓库里的同名文件。
Future<ByteData> _fontBytes(String assetPath) async {
  try {
    return await rootBundle.load(assetPath);
  } on Exception {
    return ByteData.sublistView(File(assetPath).readAsBytesSync());
  }
}

/// 注册一个字体族（族名必须与 `AppFonts` / 主题里的写法逐字一致）。
Future<void> _registerFont(String family, String assetPath) async {
  final FontLoader loader = FontLoader(family);
  loader.addFont(_fontBytes(assetPath));
  await loader.load();
}

// =============================================================================
// 数据
// =============================================================================

/// 一条目标行。
GoalRow _goal({
  required String id,
  required String title,
  Quadrant? quadrant,
  int? dueDate,
  GoalKind kind = GoalKind.weekly,
}) => GoalRow(
  id: id,
  kind: kind,
  title: title,
  status: GoalStatus.active,
  periodStart: 0,
  createdAt: 0,
  updatedAt: 0,
  quadrant: quadrant,
  dueDate: dueDate,
);

/// 派生统计：完成度 1/2 ⇒ 50%。
const GoalExecutionStats _stats = GoalExecutionStats(
  tracksCount: 2,
  tracksInPeriod: 2,
  servesCount: 1,
  planItemTotal: 2,
  planItemDone: 1,
  planItemCancelled: 0,
  userCompleted: false,
  isDiscrepant: false,
  isUnplaced: false,
);

/// 英文态视图：Q2（「Schedule it」）+ 一个带完成期限的行。
GoalWeekView _enView() => GoalWeekView(
  period: GoalPeriod.week(2026, 48),
  items: <GoalWeekItem>[
    GoalWeekItem(
      goal: _goal(
        id: 'g1',
        title: 'Ship the weekly report',
        quadrant: Quadrant.q2,
        dueDate: DateTime(2026, 12, 31).millisecondsSinceEpoch,
      ),
      stats: _stats,
      order: 1,
      servedGoal: _goal(
        id: 'm1',
        title: 'Monthly main push',
        kind: GoalKind.monthly,
      ),
    ),
    GoalWeekItem(
      goal: _goal(id: 'g2', title: 'Read one chapter', quadrant: Quadrant.q1),
      stats: _stats,
      order: 2,
    ),
  ],
);

/// 中文态视图：所有实测需求都 ≤ 旧常量（无完成期限、Q1 三字标签）。
GoalWeekView _zhView() => GoalWeekView(
  period: GoalPeriod.week(2026, 48),
  items: <GoalWeekItem>[
    GoalWeekItem(
      goal: _goal(id: 'g1', title: '把周报写完', quadrant: Quadrant.q1),
      stats: _stats,
      order: 1,
      servedGoal: _goal(id: 'm1', title: '月度主攻', kind: GoalKind.monthly),
    ),
    GoalWeekItem(
      goal: _goal(id: 'g2', title: '读完一章', quadrant: Quadrant.q1),
      stats: _stats,
      order: 2,
    ),
  ],
);

// =============================================================================
// 挂载与量测
// =============================================================================

/// 把表格放进给定**表宽**的 `SizedBox` 里（宽度口径见 [_weekTableWidth]）。
Future<void> _pumpTable(
  WidgetTester tester, {
  required AppLocalizations t,
  required GoalWeekView view,
  required double width,
}) async {
  tester.view.physicalSize = Size(width + 80, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(DensityProfile.comfortable),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: GoalWeekTable(
              view: view,
              t: t,
              onEdit: (GoalRow goal) {},
              onDelete: (GoalRow goal) {},
              onToggleDone: (GoalRow goal) {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// 实测纸面内容宽：真挂壳层，用 `LayoutBuilder` 读正文拿到的 `maxWidth`。
double _probedPaperWidth = 0;

Future<void> _pumpShellAt(WidgetTester tester, double viewport) async {
  tester.view.physicalSize = Size(viewport, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(DensityProfile.comfortable),
      home: LedgerShell(
        content: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            _probedPaperWidth = constraints.maxWidth;
            return const SizedBox(height: 10);
          },
        ),
      ),
    ),
  );
  await tester.pump();
}

/// 文本里每个「词」的字符区间（切分口径与量测口径一致：空白处可断）。
List<(int, int)> _wordRanges(String text) {
  final List<(int, int)> ranges = <(int, int)>[];
  int start = -1;
  for (int i = 0; i < text.length; i++) {
    if (text[i] == ' ') {
      if (start >= 0) {
        ranges.add((start, i));
        start = -1;
      }
    } else if (start < 0) {
      start = i;
    }
  }
  if (start >= 0) {
    ranges.add((start, text.length));
  }
  return ranges;
}

/// 断言 [finder] 对应的文本**没有被硬断词**：渲染文本逐字等于 [text]，
/// 且每个词的所有字形都排在同一行（词间折行合法）。
void _expectNoWordBreak(WidgetTester tester, Finder finder, String text) {
  final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(
    finder,
  );
  expect(
    paragraph.text.toPlainText(),
    text,
    reason: '「$text」的渲染文本被改写（截断 / 省略号）',
  );
  for (final (int start, int end) in _wordRanges(text)) {
    final String word = text.substring(start, end);
    final List<TextBox> boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: start, extentOffset: end),
    );
    expect(boxes, isNotEmpty, reason: '「$word」没有被排出来');
    final double top = boxes.first.top;
    final bool sameLine = boxes.every(
      (TextBox box) => (box.top - top).abs() < 0.5,
    );
    expect(
      sameLine,
      isTrue,
      reason: '「$word」（在「$text」里）被拆到不同行 ⇒ 硬断词',
    );
  }
}

/// 某段文本在当前布局下实际占到的宽度（格宽 = 该格 `SizedBox` 强制的宽）。
double _widthOf(WidgetTester tester, Finder header, String text) => tester
    .getSize(find.descendant(of: header, matching: find.text(text)))
    .width;

/// 周表表头行。
final Finder _headerRow = find.byKey(
  const ValueKey<String>('goal-week-header-row'),
);

/// 六个表头文案（列集合由计划 §5.1 定，不从界面反推）。
List<String> _headers(AppLocalizations t) => <String>[
  t.goalsColumnOrder,
  t.goalsColumnGoal,
  t.goalsColumnQuadrant,
  t.goalsColumnDue,
  t.goalsColumnDone,
  t.goalsColumnServes,
];

/// 断言当前布局下六个表头全部逐词整行。
void _expectHeadersIntact(
  WidgetTester tester,
  AppLocalizations t,
  double width,
) {
  expect(_headerRow, findsOneWidget, reason: '表宽 $width 下缺少表头行');
  for (final String header in _headers(t)) {
    final Finder cell = find.descendant(
      of: _headerRow,
      matching: find.text(header),
    );
    expect(cell, findsOneWidget, reason: '表宽 $width 下缺少表头「$header」');
    _expectNoWordBreak(tester, cell, header);
  }
}

// =============================================================================
// 用例
// =============================================================================

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // 与 `app_theme.dart` 的 `fontFamily` / `fontFamilyFallback` 同名注册，
    // 让 table 的量测（`TextPainter`）与渲染（`RenderParagraph`）都走真字形。
    await _registerFont(AppFonts.body, 'assets/fonts/Inter-400.ttf');
    await _registerFont(
      AppFonts.bodyFallback.first,
      'assets/fonts/NotoSansSC-Regular.ttf',
    );
  });

  testWidgets('真实宽度链：纸面内容宽实测 770 / 860（770 是内容上限，不是外框）',
      (WidgetTester tester) async {
    await _pumpShellAt(tester, 1440);
    expect(
      _probedPaperWidth,
      moreOrLessEquals(LedgerPaper.standardMaxWidth, epsilon: 1e-6),
      reason: '标准视口下正文拿到的可用宽应正好是 770（内边距已在限宽盒之外）',
    );

    await _pumpShellAt(tester, 1920);
    expect(
      _probedPaperWidth,
      moreOrLessEquals(LedgerPaper.wideMaxWidth, epsilon: 1e-6),
      reason: '宽屏正文可用宽应正好是 860',
    );

    // 未触顶的视口：内容宽 = 视口 − 196（导航）− 290（右轨）− 52（纸面内边距），
    // 不留 770 上限。
    await _pumpShellAt(tester, 1280);
    expect(
      _probedPaperWidth,
      moreOrLessEquals(
        1280 - LedgerShell.navWidth - LedgerShell.railWidth - _paperPadding,
        epsilon: 1e-6,
      ),
      reason: '1280 视口还没到 770 上限，应逐像素来自可用宽',
    );

    // 推导链与实测对账：表宽 = 实测内容宽 − 并排右栏 − 卡片表框。
    expect(
      _weekTableWidth(1440),
      moreOrLessEquals(440, epsilon: 1e-6),
      reason: '1440 视口 → 表 440',
    );
    expect(
      _weekTableWidth(1920),
      moreOrLessEquals(530, epsilon: 1e-6),
      reason: '1920 视口 → 表 530',
    );
    expect(
      _weekTableWidth(1280),
      moreOrLessEquals(412, epsilon: 1e-6),
      reason: '1280 视口 → 表 412（折列下沿；导航 196 后内容宽 742）',
    );
    expect(
      _weekTableWidth(1279),
      moreOrLessEquals(627, epsilon: 1e-6),
      reason: '1279 视口（窄屏、右轨在右侧 290）→ 表 627',
    );
    expect(
      _weekTableWidth(520),
      moreOrLessEquals(462, epsilon: 1e-6),
      reason: '520 视口（堆叠）→ 表 462',
    );
  });

  testWidgets('英文态：五个真实宽度 + 504 + 414 下表头六词逐词整行',
      (WidgetTester tester) async {
    final AppLocalizations en = AppLocalizations.en;
    final List<double> widths = <double>[
      for (final double viewport in _viewportScenarios)
        _weekTableWidth(viewport),
      ..._adjudicatedWidths,
    ];
    expect(widths.toSet().length, widths.length, reason: '场景宽度不应重复');

    for (final double width in widths) {
      await _pumpTable(tester, t: en, view: _enView(), width: width);
      _expectHeadersIntact(tester, en, width);
      expect(
        tester.getSize(_headerRow).width,
        moreOrLessEquals(width, epsilon: 1e-6),
        reason: '表宽 $width：表头一行必须正好铺满可用宽',
      );
    }
  });

  testWidgets('英文态：象限标签「Schedule it」与完成期限整词落行，不省略',
      (WidgetTester tester) async {
    final AppLocalizations en = AppLocalizations.en;
    // 标准视口的真实版面宽（1440 → 440）。
    await _pumpTable(
      tester,
      t: en,
      view: _enView(),
      width: _weekTableWidth(1440),
    );

    final Finder quadrant = find.text(en.quadrantQ2ShortLabel);
    expect(quadrant, findsOneWidget);
    _expectNoWordBreak(tester, quadrant, en.quadrantQ2ShortLabel);

    final Finder due = find.text('2026-12-31');
    expect(due, findsOneWidget);
    _expectNoWordBreak(tester, due, '2026-12-31');

    expect(find.textContaining('…'), findsNothing, reason: '不得截断成省略号');
  });

  testWidgets('英文态（414 / 504）：D-2 目标列不低于旧 flex 份额，「服务于」表头仍整词',
      (WidgetTester tester) async {
    final AppLocalizations en = AppLocalizations.en;
    for (final double width in _adjudicatedWidths) {
      await _pumpTable(tester, t: en, view: _enView(), width: width);

      final double legacyFree = width - _legacyFixed - _actionsWidth;
      final double legacyGoal = legacyFree / 5 * 3;
      final double legacyServes = legacyFree / 5 * 2;

      // D-2：标题列只增不减（缺口不从标题列扣）。
      expect(
        _widthOf(tester, _headerRow, en.goalsColumnGoal),
        greaterThanOrEqualTo(legacyGoal - 1e-6),
        reason: '表宽 $width：目标列宽不得低于调整前的 flex 3 份额',
      );
      // 固定列不低于旧常量（象限列只会因实测需求变宽）。
      expect(
        _widthOf(tester, _headerRow, en.goalsColumnQuadrant),
        greaterThanOrEqualTo(GoalWeekTable.quadrantWidth),
        reason: '表宽 $width：象限列宽不得小于旧常量',
      );
      if (width >= 504) {
        // 504 的预算还够：「服务于」按旧口径让出（低于 flex 2 份额），
        // 固定列一个都不动。
        expect(
          _widthOf(tester, _headerRow, en.goalsColumnServes),
          lessThan(legacyServes),
          reason: '表宽 $width：列变宽后「服务于」应让出预算',
        );
        expect(
          _widthOf(tester, _headerRow, en.goalsColumnDone),
          moreOrLessEquals(GoalWeekTable.doneWidth, epsilon: 1e-6),
          reason: '表宽 $width：预算够时「完成」列应保持旧常量',
        );
      } else {
        // 414：扣掉变宽的固定列后只剩 31.2px，比表头「Serves」还窄 ⇒
        // 「服务于」拿到自己的整词下限（反而比旧 flex 份额宽），缺口只能
        // 从「完成」列的余量出（64 → 约 47，仍 ≥ 它自己的实测需求）。
        expect(
          _widthOf(tester, _headerRow, en.goalsColumnServes),
          greaterThanOrEqualTo(legacyServes),
          reason: '表宽 $width：「服务于」应拿到表头整词下限，而不是被压到断词',
        );
        expect(
          _widthOf(tester, _headerRow, en.goalsColumnDone),
          lessThan(GoalWeekTable.doneWidth),
          reason: '表宽 $width：缺口应由「完成」列余量让出',
        );
        expect(
          _widthOf(tester, _headerRow, en.goalsColumnDue),
          moreOrLessEquals(GoalWeekTable.dueWidth, epsilon: 1e-6),
          reason: '表宽 $width：「完成」列余量够用，不该再动「完成期限」',
        );
      }
      // D-3 在窄宽度下同样成立：六个表头都不断词（含「Serves」）。
      _expectHeadersIntact(tester, en, width);
      // 操作列与表头留空列同宽 ⇒ 一行正好铺满。
      expect(
        tester.getSize(_headerRow).width,
        moreOrLessEquals(width, epsilon: 1e-6),
        reason: '表宽 $width：表头一行必须正好铺满可用宽',
      );
    }
  });

  testWidgets('中文态：414 / 412 / 440 下列宽与 flex 3:2 份额逐像素不变',
      (WidgetTester tester) async {
    final AppLocalizations zh = AppLocalizations.zh;
    final List<double> widths = <double>[
      414,
      _weekTableWidth(1280),
      _weekTableWidth(1440),
    ];
    for (final double width in widths) {
      await _pumpTable(tester, t: zh, view: _zhView(), width: width);
      final double legacyFree = width - _legacyFixed - _actionsWidth;

      for (final (double expected, String header) in <(double, String)>[
        (GoalWeekTable.orderWidth, zh.goalsColumnOrder),
        (GoalWeekTable.quadrantWidth, zh.goalsColumnQuadrant),
        (GoalWeekTable.dueWidth, zh.goalsColumnDue),
        (GoalWeekTable.doneWidth, zh.goalsColumnDone),
      ]) {
        expect(
          _widthOf(tester, _headerRow, header),
          moreOrLessEquals(expected, epsilon: 1e-6),
          reason: '表宽 $width：「$header」应与旧常量逐像素一致',
        );
      }
      expect(
        _widthOf(tester, _headerRow, zh.goalsColumnGoal),
        moreOrLessEquals(legacyFree / 5 * 3, epsilon: 1e-6),
        reason: '表宽 $width：中文态目标列仍应拿到旧 flex 3 份额',
      );
      expect(
        _widthOf(tester, _headerRow, zh.goalsColumnServes),
        moreOrLessEquals(legacyFree / 5 * 2, epsilon: 1e-6),
        reason: '表宽 $width：中文态服务于列仍应拿到旧 flex 2 份额',
      );
      expect(
        tester.getSize(_headerRow).width,
        moreOrLessEquals(width, epsilon: 1e-6),
        reason: '表宽 $width：表头一行必须正好铺满可用宽',
      );
    }
    // 数据格同样不该变：中文标签本来就窄（这里只是兜住「无多余列宽」）。
    expect(
      find.text(zh.quadrantQ1ShortLabel),
      findsNWidgets(2),
      reason: '两条目标都显示 Q1 标签',
    );
  });

  testWidgets('补充场景 918（B30 取证图卡宽）：三条原始口径仍成立',
      (WidgetTester tester) async {
    final AppLocalizations en = AppLocalizations.en;
    const double width = 918;
    await _pumpTable(tester, t: en, view: _enView(), width: width);

    _expectHeadersIntact(tester, en, width);

    final double legacyFree = width - _legacyFixed - _actionsWidth;
    expect(
      _widthOf(tester, _headerRow, en.goalsColumnGoal),
      greaterThanOrEqualTo(legacyFree / 5 * 3 - 1e-6),
      reason: '目标列宽不得低于调整前的 flex 3 份额',
    );
    expect(
      _widthOf(tester, _headerRow, en.goalsColumnServes),
      lessThan(legacyFree / 5 * 2),
      reason: '列变宽后「服务于」应让出预算',
    );
    expect(
      tester.getSize(_headerRow).width,
      moreOrLessEquals(width, epsilon: 1e-6),
      reason: '表头一行必须正好铺满可用宽',
    );
  });
}