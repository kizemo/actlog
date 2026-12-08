// =============================================================================
// B19 · 蓝图矩阵「起止日期」字号必须小于同一行目标标题字号（判别性用例）
// =============================================================================
// 用户反馈：蓝图页的起止日期和目标内容**一样大**，日期本应是次级信息 ⇒
// 期望日期字号**严格小于**同一行目标标题的字号（或至多相等之外的更小）。
//
// 现状（修复前）：`_periodLine` 与目标标题都走 `bodyStyle`（bodySmall）⇒
// 两者 fontSize 相等，本用例红。修复：日期列改用专用 `dateStyle`
// （labelSmall 角色 + `tokens.ink` 颜色）⇒ 转绿。
//
// 判别性：断言只读**同屏两个 Text 的 style.fontSize** 并比较大小 ——
// 换回 `bodyStyle` 立刻变回相等 ⇒ 必红；钉死具体像素值则会误伤密度三档，
// 所以只锁「严格小于」这一条序关系（compact 12/14、comfortable 12.5/15、
// roomy 13.5/16.5 三档都成立）。
//
// 注：不用 `pumpAndSettle` —— 蓝图矩阵在页面里挂着 drift 流，本项目统一
// 用 `pump` + 定时器 flush（见 `b16_nav_learning_test.dart` 的 `_settle`）。
// 本用例只挂矩阵本体（无 drift），仍沿用「不 settle」范式以防回流。
// =============================================================================

import 'package:fluxlog/src/data/goal_store.dart';
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:fluxlog/src/widgets/goal_blueprint_matrix.dart';
import 'package:fluxlog/src/widgets/goal_year_matrix.dart';
import 'package:core_domain/core_domain.dart'
    show GoalHorizon, GoalKind, GoalStatus;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'l10n_harness.dart';

/// 空的关系索引（矩阵只查 `serves`，本用例不涉链）。
const GoalServesIndex _noServes = GoalServesIndex(
  <String, List<GoalRow>>{},
  <String, List<GoalRow>>{},
);

/// 挂矩阵本体（不经过页面）：只有它，没有 drift 流。
Widget _matrixHost(List<GoalBlueprintRow> rows) => l10nScope(
  MaterialApp(
    theme: AppTheme.light(DensityProfile.comfortable),
    home: Scaffold(
      body: SingleChildScrollView(
        child: GoalBlueprintMatrix(
          t: AppLocalizations.zh,
          rows: rows,
          serves: _noServes,
          tracksCount: const <String, int>{},
          onSplitTodos: (GoalRow _) {},
        ),
      ),
    ),
  ),
);

/// 一条 career × 终极档的矩阵行。
GoalBlueprintRow _careerRow(GoalRow goal) => GoalBlueprintRow(
  domainKey: 'career',
  cells: <GoalHorizon, List<GoalRow>>{GoalHorizon.ultimate: <GoalRow>[goal]},
);

/// 造一条蓝图目标（只填矩阵要用的字段）。
GoalRow _blueprintGoal(String id, String title) => GoalRow(
  id: id,
  kind: GoalKind.blueprint,
  title: title,
  status: GoalStatus.active,
  periodStart: DateTime(2026, 11, 1).millisecondsSinceEpoch,
  periodEnd: DateTime(2026, 11, 30).millisecondsSinceEpoch,
  createdAt: 0,
  updatedAt: 0,
);

/// pump + 定时器 flush（禁 `pumpAndSettle`）。
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

/// 起止日期那一行 Text 的 fontSize。
double? _dateFontSize(WidgetTester tester, String id) => tester
    .widget<Text>(
      find.byKey(ValueKey<String>('goal-blueprint-period-text-$id')),
    )
    .style
    ?.fontSize;

/// 同一行目标标题 Text 的 fontSize（标题文本挂在 `goal-blueprint-goal-text-<id>`
/// 这个 GestureDetector 下，取它的第一个 Text 后代）。
double? _titleFontSize(WidgetTester tester, String id) => tester
    .widget<Text>(
      find.descendant(
        of: find.byKey(ValueKey<String>('goal-blueprint-goal-text-$id')),
        matching: find.byType(Text),
      ),
    )
    .style
    ?.fontSize;

void main() {
  testWidgets('蓝图矩阵：起止日期字号严格小于同一行目标标题字号', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _matrixHost(<GoalBlueprintRow>[
        _careerRow(_blueprintGoal('b19-font', 'B19 字号样本目标')),
      ]),
    );
    await _settle(tester);

    final double? dateSize = _dateFontSize(tester, 'b19-font');
    final double? titleSize = _titleFontSize(tester, 'b19-font');

    expect(dateSize, isNotNull, reason: '起止日期必须带 textTheme 角色样式');
    expect(titleSize, isNotNull, reason: '目标标题必须带 textTheme 角色样式');
    expect(
      dateSize! < titleSize!,
      isTrue,
      reason:
          '起止日期是次级信息 ⇒ 字号必须严格小于目标标题；'
          '实测 date=$dateSize / title=$titleSize',
    );
  });
}