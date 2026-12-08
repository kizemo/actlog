// =============================================================================
// B41 · 左导航去编号 + 底部「设置」齿轮 + 左缘对齐
// =============================================================================
// 本文件锁住 B41 §2.6 的三条口径：
//  1. 导航行**不再渲染** mono 序号（原 `01`–`07`），导航文案仍在；
//  2. 底部「设置」是 **Material 齿轮图标 + 文字「设置」**（不再是自绘 16px
//     小齿轮），点击仍回调 `settings`；
//  3. 齿轮图标左缘与导航文字左缘**同一条竖线**（≤1px）—— 两处共用同一个
//     左右内边距常量，这是硬契约。
//
// 口径提醒：本文件只断言 B41 的新行为；旧编号 / 旧齿轮的既有用例
// （`shell_nav_rail_test.dart` / `task64_nav_gear_test.dart` /
// `b16_nav_learning_test.dart` / `b17_nav_seven_test.dart`）由后续棒次同步。
// =============================================================================

import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:fluxlog/src/widgets/shell/nav_rail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 竖排导航的 9 项中文文案（zh 态是 `shellLocalizationsOf` 的回落值）。
const List<String> _zhLabels = <String>[
  '日志',
  '待办',
  '习惯',
  '蓝图',
  '目标',
  '项目',
  '学习',
  '日历',
  '心态',
];

/// 包一层最小宿主：只有真实高度，导航栏的 `Spacer` 才有界。
///
/// 不套 `L10nScope` —— `shellLocalizationsOf` 取不到时回落中文态（见
/// `key_bar.dart`），既有 `shell_nav_rail_test.dart` 也是这么挂的。
Future<void> _pumpNav(
  WidgetTester tester, {
  ValueChanged<String>? onSelected,
}) async {
  tester.view.physicalSize = const Size(1300, 900);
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
            width: NavRail.width,
            height: 800,
            child: NavRail(onSelected: onSelected),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('导航行不再渲染序号：01–09 全无，9 项文案仍在', (
    WidgetTester tester,
  ) async {
    await _pumpNav(tester);

    // 序号是两位 mono 数字（`01`、`07`），B41 起一位也不该留。
    for (final String index in <String>[
      '01',
      '02',
      '03',
      '04',
      '05',
      '06',
      '07',
      '08',
      '09',
    ]) {
      expect(find.text(index), findsNothing, reason: '导航不应再出现序号 $index');
    }

    // 结构性兜底：导航栏里任何「纯 1–2 位数字」文本都不存在 ——
    // 这条不依赖具体序号取值，将来加第 9 项也不会漏。
    expect(
      find.descendant(
        of: find.byType(NavRail),
        matching: find.textContaining(RegExp(r'^\d{1,2}$')),
      ),
      findsNothing,
      reason: '导航栏内不得出现纯数字序号文本',
    );

    // 文案一个都没少（去的是编号，不是导航项）。
    for (final String label in _zhLabels) {
      expect(find.text(label), findsOneWidget, reason: '缺少导航项 $label');
    }
  });

  testWidgets('底部「设置」= Material 齿轮 + 文字，点击仍回调 settings', (
    WidgetTester tester,
  ) async {
    final List<String> tapped = <String>[];
    await _pumpNav(tester, onSelected: tapped.add);

    expect(
      find.byIcon(Icons.settings),
      findsOneWidget,
      reason: '设置入口必须是 Material 齿轮图标',
    );
    expect(
      find.text('设置'),
      findsOneWidget,
      reason: '齿轮旁边必须有「设置」文字（l10n shellNavSettings）',
    );
    expect(
      find.byTooltip('设置'),
      findsOneWidget,
      reason: '原齿轮有 tooltip，换成 Material 图标后必须保留',
    );

    // 齿轮本身可点（命中链走 InkWell）。
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pump();
    expect(tapped, <String>['settings']);

    // 文字也可点（同一行同一个 InkWell）。
    await tester.tap(find.text('设置'));
    await tester.pump();
    expect(tapped, <String>['settings', 'settings']);
  });

  testWidgets('齿轮左缘与导航图标左缘同一条竖线（≤1px）', (
    WidgetTester tester,
  ) async {
    await _pumpNav(tester);

    final double iconLeft = tester
        .getRect(find.byIcon(Icons.settings))
        .left;

    // B42：导航项自带左侧图标 ⇒ 对齐基准从「文字左缘」改成「图标左缘」。
    for (final String label in _zhLabels) {
      final Finder navIcon = find
          .descendant(
            of: find.ancestor(
              of: find.text(label),
              matching: find.byType(Row),
            ).first,
            matching: find.byType(Icon),
          )
          .first;
      final double navIconLeft = tester.getRect(navIcon).left;
      expect(
        (iconLeft - navIconLeft).abs(),
        lessThanOrEqualTo(1),
        reason: '「设置」齿轮左缘（$iconLeft）必须与导航项「$label」'
            '图标左缘（$navIconLeft）对齐',
      );
    }
  });
}