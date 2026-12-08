import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:fluxlog/src/widgets/shell/key_bar.dart';
import 'package:fluxlog/src/widgets/shell/ledger_paper.dart';
import 'package:fluxlog/src/widgets/shell/ledger_shell.dart';
import 'package:fluxlog/src/widgets/shell/nav_rail.dart';
import 'package:fluxlog/src/widgets/shell/tool_rail.dart';

/// 基准视口 1440×900（裁定 F）；测试里逐个用例改尺寸。
Future<void> _pumpShell(
  WidgetTester tester,
  Size size, {
  List<ShellRailPanel> secondary = const <ShellRailPanel>[],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(DensityProfile.comfortable),
      home: LedgerShell(
        currentNavId: 'today',
        secondaryRailPanels: secondary,
        content: const Text('账页正文'),
      ),
    ),
  );
}

double _paperMaxWidth(WidgetTester tester) {
  return tester
      .widget<ConstrainedBox>(find.byKey(LedgerPaper.bodyKey))
      .constraints
      .maxWidth;
}

void main() {
  testWidgets('1440×900：导航 196 + 账页 770 + 右轨 290，底部无快捷键条', (
    WidgetTester tester,
  ) async {
    await _pumpShell(tester, const Size(1440, 900));

    // Task 46 / D-46-a：左导航 214 → 196。
    expect(NavRail.width, 196);
    expect(ToolRail.railWidth, 290);
    expect(LedgerPaper.standardMaxWidth, 770);

    expect(tester.getSize(find.byKey(const Key('shell-nav'))).width, 196);
    expect(tester.getSize(find.byKey(const Key('shell-rail'))).width, 290);
    expect(_paperMaxWidth(tester), 770);
    // 1440 不到第三栏断点，第三栏不存在。
    expect(find.byKey(const Key('shell-rail2')), findsNothing);

    // Task 54 诉求③：纸面背景的浅灰规则横线已按用户要求移除，
    // 所以这里断言**不存在**规则线绘制器（旧实现是
    // `CustomPaint(painter: LedgerRulePainter)`，每 32 逻辑 px 一条）。
    // 用 runtimeType 名字匹配：该类已删除，直接写类型会编译不过。
    expect(
      find.byWidgetPredicate(
        (Widget widget) =>
            widget is CustomPaint &&
            widget.painter != null &&
            widget.painter!.runtimeType.toString().contains('LedgerRule'),
      ),
      findsNothing,
      reason: '账页纸面不允许再挂背景横线绘制器（Task 54 诉求③）',
    );
    expect(find.byType(Divider), findsNothing);

    // Task 56 诉求③：底部快捷键条已删除（`shell-keybar` 不再装配），
    // 账页直接铺到视口底边 —— 底下不再有第二行布局。
    expect(find.byKey(const Key('shell-keybar')), findsNothing);
    expect(find.byType(KeyBar), findsNothing);
    final Rect paper = tester.getRect(find.byKey(const Key('shell-ledger-paper')));
    expect(paper.bottom, 900);

    // 右轨默认注入真实「快捷键」面板，不是空栏。
    expect(find.text('快捷键'), findsOneWidget);
    expect(find.byType(KeyHintList), findsOneWidget);
    // 键帽只在右轨面板出现一次（底部那份已删）。
    expect(find.text('Ctrl+N'), findsOneWidget);
  });

  testWidgets('1920：账页放宽到 860，出现 286 第三栏', (WidgetTester tester) async {
    await _pumpShell(
      tester,
      const Size(1920, 900),
      secondary: const <ShellRailPanel>[
        ShellRailPanel(title: '闭环提示', child: Text('三条待闭环')),
      ],
    );

    expect(LedgerPaper.wideMaxWidth, 860);
    expect(ToolRail.rail2Width, 286);
    expect(_paperMaxWidth(tester), 860);
    expect(tester.getSize(find.byKey(const Key('shell-rail2'))).width, 286);
    expect(find.text('闭环提示'), findsOneWidget);
  });

  testWidgets('1200：导航折叠成顶栏、右轨留在右侧一列、账页取消限宽', (
    WidgetTester tester,
  ) async {
    await _pumpShell(tester, const Size(1200, 900));

    final NavRail nav = tester.widget<NavRail>(find.byKey(const Key('shell-nav')));
    final ToolRail rail = tester.widget<ToolRail>(find.byKey(const Key('shell-rail')));
    expect(nav.horizontal, isTrue);
    // Task 46 / D-46-b：1200 >= 960 ⇒ 右轨不再压到账页下方，仍占右侧一列。
    expect(rail.stacked, isFalse);
    expect(tester.getSize(find.byKey(const Key('shell-nav'))).width, 1200);
    expect(_paperMaxWidth(tester), double.infinity);

    // 右轨在账页右侧、与账页同高起步（不再是账页下方的整行）。
    final Rect railRect = tester.getRect(find.byKey(const Key('shell-rail')));
    final Rect navRect = tester.getRect(find.byKey(const Key('shell-nav')));
    // 右轨与顶栏在同一行起步 ⇒ top 应与顶栏底边齐平（相等即正确），只禁重叠。
    expect(
      railRect.top,
      greaterThanOrEqualTo(navRect.bottom),
      reason: '右轨必须在顶栏之下起步，不许与顶栏重叠',
    );
    expect(railRect.width, 290);
    expect(railRect.left, closeTo(1200 - 290, 0.5));
    expect(find.byKey(const Key('shell-rail2')), findsNothing);

    // 窄屏同样不装配底部快捷键条；右轨那份清单保留（这次在右侧一列里）。
    expect(find.byType(KeyBar), findsNothing);
    expect(find.byType(KeyHintList), findsOneWidget);
  });

  testWidgets('900（< 960）：右轨落回账页下方、账页取消限宽', (
    WidgetTester tester,
  ) async {
    await _pumpShell(tester, const Size(900, 900));

    final ToolRail rail = tester.widget<ToolRail>(find.byKey(const Key('shell-rail')));
    expect(rail.stacked, isTrue);
    final Rect railRect = tester.getRect(find.byKey(const Key('shell-rail')));
    final Rect navRect = tester.getRect(find.byKey(const Key('shell-nav')));
    expect(railRect.top, greaterThan(navRect.bottom));
    expect(railRect.width, closeTo(900 - 32, 0.5));
    expect(_paperMaxWidth(tester), double.infinity);
  });

  testWidgets('断点常量与判定一致：1279 折叠、1280 不折叠、1919 三栏关闭', (
    WidgetTester tester,
  ) async {
    expect(LedgerShell.narrowBreakpoint, 1280);
    expect(LedgerShell.wideBreakpoint, 1920);
    // Task 46 / D-46-b：右轨归位断点 = 原生窗口最小宽 960。
    expect(LedgerShell.railSideBreakpoint, 960);

    await _pumpShell(tester, const Size(1279, 900));
    expect(
      tester.widget<NavRail>(find.byKey(const Key('shell-nav'))).horizontal,
      isTrue,
    );
    // 1279 >= 960：折叠成顶栏，但右轨仍留在右侧一列。
    expect(
      tester.widget<ToolRail>(find.byKey(const Key('shell-rail'))).stacked,
      isFalse,
    );

    await _pumpShell(tester, const Size(1280, 900));
    expect(
      tester.widget<NavRail>(find.byKey(const Key('shell-nav'))).horizontal,
      isFalse,
    );
    expect(_paperMaxWidth(tester), 770);

    await _pumpShell(
      tester,
      const Size(1919, 900),
      secondary: const <ShellRailPanel>[
        ShellRailPanel(title: '闭环提示', child: Text('三条待闭环')),
      ],
    );
    expect(_paperMaxWidth(tester), 770);
    expect(find.byKey(const Key('shell-rail2')), findsNothing);
  });
}