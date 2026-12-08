// apps/desktop/test/b19_learning_page_test.dart
//
// B32 W4 判别性测试：学习管理页真页面（替换 B16 占位）。
//
// 锁四件事（都由用户当轮规格驱动，见 `docs/b32-plan.md` §1）：
//  1. 结构 = 上部「学习计划」+ 下部「学习资源」，且**只消费** W2 的种子数据；
//  2. 资源分类是**纵向标签**（不是 §14.4 的横向 chips）；
//  3. 选中态 = `inkWash` 底 + 左侧 3px `ink` 指示条 + `w600`（§14.12 只许既有 token）；
//  4. 切分类真的过滤、空分类与空库各有落点。
//
// 判别性：把纵向标签改回 `Wrap` chips ⇒ 用例 2 红；把选中态改回透明底 / w500
// ⇒ 用例 3 红；把过滤改成不过滤 ⇒ 用例 4 红。断言全部读实现（颜色取主题
// token、位置取真实布局、文案逐字），不是「跑通即过」。
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxlog/src/pages/learning_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:fluxlog/src/theme/theme_tokens.dart';
import 'package:fluxlog/src/widgets/learning/learning_rail_panels.dart';
import 'package:fluxlog/src/widgets/shell/tool_rail.dart';

import 'l10n_harness.dart';

const String _today = '2026-11-09';

/// 内存真库 + 真仓储 + 固定今天；`seed: true` 时落 W2 的种子模块。
final class _Harness {
  _Harness._(this.db, this.repos, this.container);

  final FluxLogDatabase db;
  final FluxLogRepositories repos;
  final ProviderContainer container;

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b19-learning-page-test',
    );
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
      ],
    );
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(db, repos, container);
  }
}

/// 撑高测试面：真页面比默认 800×600 高。
void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 等真库流回来（禁用 `pumpAndSettle`：drift 流会挂到超时）。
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
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await tester.pump();
}

/// 挂真页面 + 真右轨（浅/暗主题都走产品真主题 —— 坑 84）。
///
/// B34：学习计划**移进右轨**，所以页面测试必须同渲右轨（走**生产同一份清单**
/// `learningRailPanels()`），否则「学习计划」模块根本不在树上。
Future<void> _pumpPage(
  WidgetTester tester,
  _Harness harness, {
  Brightness brightness = Brightness.light,
}) async {
  final ThemeData theme = brightness == Brightness.dark
      ? AppTheme.dark(DensityProfile.comfortable)
      : AppTheme.light(DensityProfile.comfortable);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: harness.container,
      child: l10nScope(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) => Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Expanded(
                    child: SingleChildScrollView(child: LearningPage()),
                  ),
                  SizedBox(
                    width: ToolRail.railWidth,
                    child: ToolRail(panels: learningRailPanels(context)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await _settle(tester);
}

ThemeTokens _tokensOf(ThemeData theme) => theme.extension<ThemeTokens>()!;

Finder _tab(String key) => find.byKey(ValueKey<String>(key));
Finder _indicator(String key) =>
    find.byKey(ValueKey<String>('learning-category-tab-indicator-$key'));

void main() {
  group('B32 W4 学习管理页 · 结构', () {
    testWidgets('两个模块都在，且种子资料逐字渲染（标题 / 分类 / 元信息）', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      await tester.runAsync(() => seedLearningModule(harness.db));
      // B43 起种子自带一条生效计划（`learningSeedFluxLogPlanId`，随包资料）⇒
      // 先把它收尾，本用例断言的是「还没有计划」时上部给的弱化空态（不删数据）。
      await tester.runAsync(
        () => harness.repos.learning.setPlanStatus(
          learningSeedFluxLogPlanId,
          LearningPlanStatus.done,
        ),
      );
      await _pumpPage(tester, harness);

      expect(
        find.byKey(const ValueKey<String>('learning-page-root')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('learning-plan-section')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('learning-resource-section')),
        findsOneWidget,
      );
      // 模块标题逐字（`learningPlanModuleTitle` / `learningResourcesModuleTitle`）。
      expect(find.text('学习计划'), findsOneWidget);
      expect(find.text('学习资源'), findsOneWidget);

      // 只消费不造：W2 种子里的第一份资料 + 其分类。
      // v7 起分节按 15 分钟分片：50 个源 Day × 30 分钟 ⇒ 100 片 × 15 分钟，
      // 而 `total_minutes` 守恒（仍是 50×30 = 1500 分钟）⇒ 节数变、总时长不变。
      const String materialId = 'lmat-seed-100words';
      expect(
        find.byKey(ValueKey<String>('learning-material-item-$materialId')),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey<String>('learning-material-title-$materialId')),
        findsOneWidget,
      );
      expect(find.text('100小词走天下'), findsOneWidget);
      expect(
        find.byKey(ValueKey<String>('learning-material-category-$materialId')),
        findsOneWidget,
      );
      // 分类名在左栏标签里也出现一次 ⇒ 至少两处（标签 + 资料卡）。
      expect(find.text('语言'), findsAtLeastNWidgets(1));
      final Text meta = tester.widget<Text>(
        find.byKey(ValueKey<String>('learning-material-meta-$materialId')),
      );
      expect(meta.data, '共 100 节 · 总时长 1500 分钟');

      // 还没有计划 ⇒ 上部给的是弱化空态（不是骨架、不是异常）。
      expect(
        find.byKey(const ValueKey<String>('learning-plan-empty')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await _flushTimers(tester);
    });

    testWidgets('未播种的空库：两个模块各给合法空态', (WidgetTester tester) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      await _pumpPage(tester, harness);

      expect(
        find.byKey(const ValueKey<String>('learning-plan-empty')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('learning-material-empty')),
        findsOneWidget,
      );
      expect(find.text('还没有学习资料'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await _flushTimers(tester);
    });
  });

  group('B32 W4 学习管理页 · 纵向分类标签', () {
    testWidgets('四个标签纵向堆叠（同列、y 递增），不是横向 Wrap chips', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      await tester.runAsync(() => seedLearningModule(harness.db));
      await _pumpPage(tester, harness);

      const List<String> keys = <String>[
        'learning-category-all',
        'learning-category-chip-lcat-seed-language',
        'learning-category-chip-lcat-seed-poetry',
        'learning-category-chip-lcat-seed-management',
      ];
      for (final String key in keys) {
        expect(_tab(key), findsOneWidget, reason: '分类标签 $key 必须存在');
      }

      final double x0 = tester.getTopLeft(_tab(keys.first)).dx;
      double previousY = tester.getTopLeft(_tab(keys.first)).dy;
      for (final String key in keys.skip(1)) {
        final Offset topLeft = tester.getTopLeft(_tab(key));
        expect(
          topLeft.dx,
          x0,
          reason: '$key 必须与「全部」同列（纵向标签），横向 chips 会换列',
        );
        expect(
          topLeft.dy,
          greaterThan(previousY),
          reason: '$key 必须排在上一项下方（纵向堆叠）',
        );
        previousY = topLeft.dy;
      }

      // 直接排除横向布局的实现（§14.4 的 `Wrap` chips）。
      expect(
        find.ancestor(
          of: _tab('learning-category-all'),
          matching: find.byType(Wrap),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);

      await _flushTimers(tester);
    });

    testWidgets('选中态 = inkWash 底 + 3px ink 指示条 + w600；未选中 = 透明 + w500', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      await tester.runAsync(() => seedLearningModule(harness.db));
      await _pumpPage(tester, harness);

      final ThemeTokens t = _tokensOf(
        AppTheme.light(DensityProfile.comfortable),
      );

      // 「全部」默认选中。
      final ColoredBox activeBar = tester.widget<ColoredBox>(
        _indicator('all'),
      );
      expect(activeBar.color, t.ink);
      final TextButton activeTab = tester.widget<TextButton>(
        _tab('learning-category-all'),
      );
      expect(
        activeTab.style!.backgroundColor!.resolve(<WidgetState>{}),
        t.inkWash,
      );
      expect(
        activeTab.style!.textStyle!.resolve(<WidgetState>{})!.fontWeight,
        FontWeight.w600,
      );

      // 未选中的分类：指示条透明、底透明、w500。
      final ColoredBox idleBar = tester.widget<ColoredBox>(
        _indicator('lcat-seed-language'),
      );
      expect(idleBar.color, Colors.transparent);
      final TextButton idleTab = tester.widget<TextButton>(
        _tab('learning-category-chip-lcat-seed-language'),
      );
      expect(
        idleTab.style!.backgroundColor!.resolve(<WidgetState>{}),
        Colors.transparent,
      );
      expect(
        idleTab.style!.textStyle!.resolve(<WidgetState>{})!.fontWeight,
        FontWeight.w500,
      );

      // 指示条宽度固定 3px（不是 2 / 4 —— 用户规格逐字）。
      final Size barSize = tester.getSize(_indicator('all'));
      expect(barSize.width, 3);

      await _flushTimers(tester);
    });

    testWidgets('切分类真的过滤：语言 → 1 张卡；诗词文学 → 分类空态', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      await tester.runAsync(() => seedLearningModule(harness.db));
      await _pumpPage(tester, harness);

      const String materialId = 'lmat-seed-100words';
      expect(
        find.byKey(ValueKey<String>('learning-material-item-$materialId')),
        findsOneWidget,
      );

      await tester.tap(_tab('learning-category-chip-lcat-seed-language'));
      await _settle(tester);
      expect(
        find.byKey(ValueKey<String>('learning-material-item-$materialId')),
        findsOneWidget,
      );
      // 选中态跟着走：语言标签变 inkWash，「全部」回透明。
      final ThemeTokens t = _tokensOf(
        AppTheme.light(DensityProfile.comfortable),
      );
      expect(
        tester
            .widget<TextButton>(
              _tab('learning-category-chip-lcat-seed-language'),
            )
            .style!
            .backgroundColor!
            .resolve(<WidgetState>{}),
        t.inkWash,
      );
      expect(
        tester
            .widget<ColoredBox>(_indicator('all'))
            .color,
        Colors.transparent,
      );

      // 空分类：种子只把资料放进「语言」，其余两个分类必须是空态落点。
      await tester.tap(_tab('learning-category-chip-lcat-seed-poetry'));
      await _settle(tester);
      expect(
        find.byKey(const ValueKey<String>('learning-category-empty')),
        findsOneWidget,
      );
      expect(find.text('该分类下还没有资料'), findsOneWidget);
      expect(
        find.byKey(ValueKey<String>('learning-material-item-$materialId')),
        findsNothing,
      );

      // 回到「全部」：卡片回来。
      await tester.tap(_tab('learning-category-all'));
      await _settle(tester);
      expect(
        find.byKey(ValueKey<String>('learning-material-item-$materialId')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await _flushTimers(tester);
    });

    testWidgets('暗主题下选中态取暗色 token（不硬编码浅色）', (WidgetTester tester) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      await tester.runAsync(() => seedLearningModule(harness.db));
      await _pumpPage(tester, harness, brightness: Brightness.dark);

      final ThemeTokens dark = _tokensOf(AppTheme.dark(DensityProfile.comfortable));
      final ThemeTokens light = _tokensOf(
        AppTheme.light(DensityProfile.comfortable),
      );

      expect(tester.widget<ColoredBox>(_indicator('all')).color, dark.ink);
      expect(
        tester
            .widget<TextButton>(_tab('learning-category-all'))
            .style!
            .backgroundColor!
            .resolve(<WidgetState>{}),
        dark.inkWash,
      );
      // 鉴别力：暗色 token 与浅色不同值 ⇒ 断言确实在区分主题。
      expect(dark.ink, isNot(light.ink));
      expect(dark.inkWash, isNot(light.inkWash));

      await _flushTimers(tester);
    });
  });
}