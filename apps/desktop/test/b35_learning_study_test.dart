// apps/desktop/test/b35_learning_study_test.dart
//
// B35 W4 判别性测试：学习页双标签页 + 右轨「立刻学习」+ 分节进度条 + 目录 + 上一节/下一节。
//
// 锁九件事（`docs/b35-plan.md` §3.4）：
//  1. 学习页有两个标签页（「学习管理」/「学习」），可来回切换；
//  2. 右轨计划行**有**「立刻学习」+「结束」，**没有**「暂停」（负断言）；
//  3. 点「立刻学习」⇒ 切到「学习」标签 + 定位到第一个未完成的节；
//  4. 进度条按分节逐片着色，已学片与未学片的渲染色**不相等**；
//  5. 上一节 / 下一节可跳转，首 / 末禁用；
//  6. 悬停进度条露出「目录」按钮，点开可见全部分节与已学 / 未学标记，点条目跳转；
//  7. 「标记本节已学」真写库：当前节转为已学、进度文字加一；
//  8. 无生效中计划 ⇒ 进度条**照出**（全部未学）+ `learningStudyNoPlan` 提示句；
//  9. 有计划但无分节 ⇒ `learningStudyEmpty` 空态。
//
// 判别性：把两个标签页删回单页 ⇒ 用例 1 红；把暂停按钮留在行里 ⇒ 用例 2 红；
// 「立刻学习」只切标签不定位 ⇒ 用例 3 红；两态同色 ⇒ 用例 4 红；
// 首末不禁用 ⇒ 用例 5 红；悬停不露按钮 / 目录不可跳转 ⇒ 用例 6 红；
// 标记已学不写库 ⇒ 用例 7 红；空态文案接错 ⇒ 用例 8、9 红。
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/pages/learning_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:fluxlog/src/widgets/learning/learning_rail_panels.dart';
import 'package:fluxlog/src/widgets/learning/learning_study_body.dart';
import 'package:fluxlog/src/widgets/learning/learning_study_body_markdown.dart';
import 'package:fluxlog/src/widgets/shell/tool_rail.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'l10n_harness.dart';

const String _today = '2026-11-09';
const String _materialId = 'lmat-seed-100words';

/// 四节夹具：每节 15 分钟（W1 的 15 分钟分片口径）。
const List<LearningSectionDraft> _drafts = <LearningSectionDraft>[
  LearningSectionDraft(id: 'sec-1', title: '词根导论', minutes: 15),
  LearningSectionDraft(id: 'sec-2', title: '高频动词', minutes: 15),
  LearningSectionDraft(id: 'sec-3', title: '场景会话', minutes: 15),
  LearningSectionDraft(id: 'sec-4', title: '复习巩固', minutes: 15),
];

/// B36 起学习页会在当前节卡片下方内联读讲义正文。widget 测试一律用固定夹具：
/// 既避免真实磁盘 IO（`G:\study\...` 不保证存在），也让正文内容可断言。
Future<LearningStudyBodyResult> _stubBodyLoader(
  LearningMaterialData? material,
  String sectionTitle, {
  void Function(LearningStudyBodyPhase phase)? onPhase,
}) async {
  return LearningStudyBodyLoaded(
    blocks: parseLearningMarkdown('**$sectionTitle**\n\n占位正文。'),
  );
}

/// 内存真库 + 真仓储 + 固定今天。
final class _Harness {
  _Harness._(this.db, this.repos, this.container);

  final FluxLogDatabase db;
  final FluxLogRepositories repos;
  final ProviderContainer container;

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b35-learning-study-test',
    );
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
        learningSectionBodyLoaderProvider.overrideWithValue(_stubBodyLoader),
      ],
    );
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(db, repos, container);
  }
}

/// 撑高测试面：真右轨 + 真页面比默认 800×600 高。
void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1600, 3000);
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

/// 挂真页面 + 真右轨（生产布局：学习计划在右轨）。
Future<void> _pumpApp(WidgetTester tester, _Harness harness) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: harness.container,
      child: l10nScope(
        MaterialApp(
          theme: AppTheme.light(DensityProfile.comfortable),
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

/// 种子分类 / 资料 + 四节分节 + 一条工作计划；[doneCount] 指定前 N 节已学。
Future<String> _seedPlan(_Harness harness, {int doneCount = 0}) async {
  await seedLearningModule(harness.db);
  // B43 起种子自带一条生效计划（`learningSeedFluxLogPlanId`，随包资料 5 节），
  // 会抢在 `learning_study_view.dart:193` 的 `plans.first` 前面 ⇒ 夹具先把它
  // 置为 done，保证断言对象就是 `_materialId` 这条计划（不删任何数据）。
  await harness.repos.learning.setPlanStatus(
    learningSeedFluxLogPlanId,
    LearningPlanStatus.done,
  );
  await harness.repos.learning.replaceSections(_materialId, _drafts);
  final String planId = await harness.repos.learning.createPlan(
    materialId: _materialId,
    weekdayMask: WeekdayMask.workdays,
    dailyMinutes: 30,
    startDay: _today,
  );
  for (int i = 1; i <= doneCount; i++) {
    await harness.repos.learning.markSectionDone(
      planId: planId,
      sectionId: 'sec-$i',
      day: _today,
    );
  }
  return planId;
}

Finder _key(String value) => find.byKey(ValueKey<String>(value));

Future<void> _switchToStudy(WidgetTester tester) async {
  await tester.tap(_key('learning-tab-study'));
  await _settle(tester);
}

/// 鼠标悬停到 [finder] 上（桌面 MouseRegion 只在**鼠标**指针下触发）。
Future<void> _hover(WidgetTester tester, Finder finder) async {
  final TestGesture gesture = await tester.createGesture(
    kind: PointerDeviceKind.mouse,
  );
  await gesture.addPointer(location: Offset.zero);
  addTearDown(() => gesture.removePointer());
  await tester.pump();
  await gesture.moveTo(tester.getCenter(finder));
  await tester.pump();
}

void main() {
  final AppLocalizations zh = AppLocalizations.zh;

  group('B35 W4 学习页 · 双标签页', () {
    testWidgets('两个标签都在，可来回切换（学习管理 ⇄ 学习）', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      await tester.runAsync(() => _seedPlan(harness));
      await _pumpApp(tester, harness);

      // 默认落在「学习管理」：资源正文在，学习视图不在。
      expect(_key('learning-tab-manage'), findsOneWidget);
      expect(_key('learning-tab-study'), findsOneWidget);
      expect(find.text(zh.learningTabManage), findsOneWidget);
      expect(find.text(zh.learningTabStudy), findsOneWidget);
      expect(_key('learning-tab-indicator-manage'), findsOneWidget);
      expect(_key('learning-study-view'), findsNothing);

      await _switchToStudy(tester);
      expect(_key('learning-study-view'), findsOneWidget);
      expect(_key('learning-tab-indicator-study'), findsOneWidget);
      expect(_key('learning-tab-indicator-manage'), findsNothing);
      expect(_key('learning-material-add-$_materialId'), findsNothing);

      // 切回管理页：资源正文回来，学习视图消失。
      await tester.tap(_key('learning-tab-manage'));
      await _settle(tester);
      expect(_key('learning-material-add-$_materialId'), findsOneWidget);
      expect(_key('learning-study-view'), findsNothing);
      expect(tester.takeException(), isNull);

      await _flushTimers(tester);
    });
  });

  group('B35 W4 右轨计划行 · 立刻学习 / 结束', () {
    testWidgets('有「立刻学习」与「结束」，且「暂停」键与文案都不再出现', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      late String planId;
      await tester.runAsync(() async {
        planId = await _seedPlan(harness);
      });
      await _pumpApp(tester, harness);

      // 正向：这一行确实渲染了（判别力前提 —— 不是空列表里找 0 个）。
      expect(_key('learning-plan-item-$planId'), findsOneWidget);
      expect(_key('learning-plan-start-$planId'), findsOneWidget);
      expect(_key('learning-plan-end-$planId'), findsOneWidget);
      final Text startLabel = tester.widget<Text>(
        find.descendant(
          of: _key('learning-plan-start-$planId'),
          matching: find.byType(Text),
        ),
      );
      expect(startLabel.data, zh.learningStartNow);

      // 负断言：旧「暂停」按钮的键与文案都必须消失。
      expect(_key('learning-plan-pause-$planId'), findsNothing);
      expect(find.text(zh.learningPlanPause), findsNothing);

      await _flushTimers(tester);
    });
  });

  group('B35 W4 立刻学习 · 定位第一个未完成的节', () {
    testWidgets('点「立刻学习」⇒ 学习标签页 + 第 3 节（前 2 节已学）', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      late String planId;
      await tester.runAsync(() async {
        planId = await _seedPlan(harness, doneCount: 2);
      });
      await _pumpApp(tester, harness);
      expect(_key('learning-study-view'), findsNothing);

      await tester.tap(_key('learning-plan-start-$planId'));
      await _settle(tester);

      expect(_key('learning-study-view'), findsOneWidget);
      expect(_key('learning-tab-indicator-study'), findsOneWidget);
      expect(
        tester
            .widget<Text>(_key('learning-study-section-index'))
            .data,
        zh.learningSectionIndex(3),
      );
      expect(
        tester.widget<Text>(_key('learning-study-section-title')).data,
        '场景会话',
      );
      expect(
        tester.widget<Text>(_key('learning-study-progress-text')).data,
        zh.learningMaterialProgress(2, 4),
      );

      await _flushTimers(tester);
    });
  });

  group('B35 W4 进度条 · 逐片着色', () {
    testWidgets('已学片与未学片的渲染 Color 不相等（且都非 null）', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      await tester.runAsync(() => _seedPlan(harness, doneCount: 2));
      await _pumpApp(tester, harness);
      await _switchToStudy(tester);

      expect(_key('learning-study-progress-bar'), findsOneWidget);
      final Color? learned = tester
          .widget<Container>(_key('learning-study-progress-segment-sec-1'))
          .color;
      final Color? notLearned = tester
          .widget<Container>(_key('learning-study-progress-segment-sec-3'))
          .color;
      expect(learned, isNotNull);
      expect(notLearned, isNotNull);
      expect(
        learned,
        isNot(notLearned),
        reason: '已学 / 未学必须不同色，否则进度条读不出进度',
      );
      // 第二片口径与第一片一致（不是只给首片着色）。
      expect(
        tester
            .widget<Container>(_key('learning-study-progress-segment-sec-2'))
            .color,
        learned,
      );
      expect(
        tester
            .widget<Container>(_key('learning-study-progress-segment-sec-4'))
            .color,
        notLearned,
      );

      await _flushTimers(tester);
    });
  });

  group('B35 W4 上一节 / 下一节', () {
    testWidgets('可跳转；首节禁用上一节、末节禁用下一节', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      await tester.runAsync(() => _seedPlan(harness, doneCount: 1));
      await _pumpApp(tester, harness);
      await _switchToStudy(tester);

      // 落在第 2 节：上一节 / 下一节都可用。
      expect(
        tester.widget<Text>(_key('learning-study-section-title')).data,
        '高频动词',
      );
      expect(
        tester.widget<TextButton>(_key('learning-study-prev')).onPressed,
        isNotNull,
      );
      expect(
        tester.widget<TextButton>(_key('learning-study-next')).onPressed,
        isNotNull,
      );

      await tester.tap(_key('learning-study-prev'));
      await _settle(tester);
      expect(
        tester.widget<Text>(_key('learning-study-section-title')).data,
        '词根导论',
      );
      expect(
        tester.widget<TextButton>(_key('learning-study-prev')).onPressed,
        isNull,
        reason: '首节必须禁用「上一节」',
      );

      // 一路向后到末节 ⇒ 「下一节」禁用。
      for (var i = 0; i < 3; i++) {
        await tester.tap(_key('learning-study-next'));
        await _settle(tester);
      }
      expect(
        tester.widget<Text>(_key('learning-study-section-title')).data,
        '复习巩固',
      );
      expect(
        tester.widget<TextButton>(_key('learning-study-next')).onPressed,
        isNull,
        reason: '末节必须禁用「下一节」',
      );
      expect(tester.takeException(), isNull);

      await _flushTimers(tester);
    });
  });

  group('B35 W4 目录 · 悬停露出 + 条目跳转', () {
    testWidgets('悬停出现目录按钮；点开后已学 / 未学有文字标记，点条目跳转', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      await tester.runAsync(() => _seedPlan(harness, doneCount: 1));
      await _pumpApp(tester, harness);
      await _switchToStudy(tester);

      // 未悬停 ⇒ 没有目录按钮（判别力：证明「悬停」是条件）。
      expect(_key('learning-study-toc-button'), findsNothing);

      await _hover(tester, _key('learning-study-progress-hover'));
      expect(_key('learning-study-toc-button'), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(_key('learning-study-toc-button'))
            .tooltip,
        zh.learningTableOfContents,
      );

      await tester.tap(_key('learning-study-toc-button'));
      await _settle(tester);
      expect(_key('learning-study-toc-dialog'), findsOneWidget);
      expect(find.text(zh.learningTableOfContents), findsOneWidget);
      for (final LearningSectionDraft draft in _drafts) {
        expect(
          _key('learning-study-toc-item-${draft.id}'),
          findsOneWidget,
          reason: '目录必须列出全部分节（缺 ${draft.id}）',
        );
      }
      // 已学 / 未学有**文字**标记（不是只靠颜色）。
      expect(
        tester
            .widget<Text>(_key('learning-study-toc-state-sec-1'))
            .data,
        zh.learningSectionLearned,
      );
      expect(
        tester
            .widget<Text>(_key('learning-study-toc-state-sec-2'))
            .data,
        zh.learningSectionNotLearned,
      );

      await tester.tap(_key('learning-study-toc-item-sec-3'));
      await _settle(tester);
      expect(_key('learning-study-toc-dialog'), findsNothing);
      expect(
        tester.widget<Text>(_key('learning-study-section-title')).data,
        '场景会话',
      );

      await _flushTimers(tester);
    });
  });

  group('B35 W4 标记本节已学', () {
    testWidgets('点按钮后真写库：当前节转「已学」，进度文字 +1', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      late String planId;
      await tester.runAsync(() async {
        planId = await _seedPlan(harness, doneCount: 1);
      });
      await _pumpApp(tester, harness);
      await _switchToStudy(tester);

      // 显式翻到第 3 节（先让 sectionId 有值，标记后视图不该自己跳走）。
      await tester.tap(_key('learning-study-next'));
      await _settle(tester);
      expect(
        tester.widget<Text>(_key('learning-study-section-index')).data,
        zh.learningSectionIndex(3),
      );
      expect(_key('learning-study-current-learned'), findsNothing);

      await tester.tap(_key('learning-study-mark-done'));
      await _settle(tester);

      expect(_key('learning-study-mark-done'), findsNothing);
      expect(_key('learning-study-current-learned'), findsOneWidget);
      expect(
        tester.widget<Text>(_key('learning-study-progress-text')).data,
        zh.learningMaterialProgress(2, 4),
      );

      // 真落库（不是只改界面）：仓储读回来 sec-3 已学。
      late List<LearningSectionProgress> stored;
      await tester.runAsync(() async {
        stored = await harness.repos.learning.listSectionProgress(
          planId,
          _materialId,
        );
      });
      expect(
        stored.firstWhere((LearningSectionProgress s) => s.sectionId == 'sec-3').done,
        isTrue,
      );

      await _flushTimers(tester);
    });
  });

  group('B35 W4 空态', () {
    testWidgets('无生效中计划 ⇒ 进度条全部未学 + learningStudyNoPlan 提示', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      await tester.runAsync(() async {
        // 有资料 + 有分节，但**没有**计划：进度条应照出，且全部未学。
        await seedLearningModule(harness.db);
        // 「无生效中计划」的前提：B43 种子自带一条 ⇒ 先收尾（不删）。
        await harness.repos.learning.setPlanStatus(
          learningSeedFluxLogPlanId,
          LearningPlanStatus.done,
        );
        await harness.repos.learning.replaceSections(_materialId, _drafts);
      });
      await _pumpApp(tester, harness);
      await _switchToStudy(tester);

      // 提示句在（不是「无内容」白板）。
      expect(_key('learning-study-no-plan'), findsOneWidget);
      expect(
        tester.widget<Text>(_key('learning-study-no-plan')).data,
        zh.learningStudyNoPlan,
      );
      expect(_key('learning-study-empty'), findsNothing);

      // 进度条照出，且四片同色（全未学）—— 不是缺省掉进度条。
      expect(_key('learning-study-progress-bar'), findsOneWidget);
      final Color? notLearned = tester
          .widget<Container>(_key('learning-study-progress-segment-sec-1'))
          .color;
      expect(notLearned, isNotNull);
      for (final LearningSectionDraft draft in _drafts) {
        expect(
          tester
              .widget<Container>(
                _key('learning-study-progress-segment-${draft.id}'),
              )
              .color,
          notLearned,
          reason: '无计划时 ${draft.id} 应显示为未学',
        );
      }
      expect(
        tester.widget<Text>(_key('learning-study-progress-text')).data,
        zh.learningMaterialProgress(0, 4),
      );

      // 没有计划 ⇒ 无法标记已学，也不能把异常冒到 UI。
      expect(_key('learning-study-mark-done'), findsNothing);
      expect(tester.takeException(), isNull);

      await _flushTimers(tester);
    });

    testWidgets('有计划但无分节 ⇒ learningStudyEmpty', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      await tester.runAsync(() async {
        // 种子的资料自带 W1 的 100 个 15 分钟分片 ⇒ 另建一条**没有分节**的资料。
        await seedLearningModule(harness.db);
        // 同理：种子计划先收尾，否则 `plans.first` 是随包资料（有 5 节），
        // 看到的就不是本用例新建的「无分节」计划。
        await harness.repos.learning.setPlanStatus(
          learningSeedFluxLogPlanId,
          LearningPlanStatus.done,
        );
        final LearningMaterialData seeded =
            (await harness.repos.learning.findMaterial(_materialId)) ??
            (throw StateError('种子资料缺失'));
        final String emptyMaterialId = await harness.repos.learning
            .upsertMaterial(
              categoryId: seeded.categoryId,
              title: '无分节资料',
            );
        await harness.repos.learning.createPlan(
          materialId: emptyMaterialId,
          weekdayMask: WeekdayMask.workdays,
          dailyMinutes: 30,
          startDay: _today,
        );
      });
      await _pumpApp(tester, harness);
      await _switchToStudy(tester);

      expect(_key('learning-study-view'), findsOneWidget);
      expect(_key('learning-study-empty'), findsOneWidget);
      expect(
        tester.widget<Text>(_key('learning-study-empty')).data,
        zh.learningStudyEmpty,
      );
      expect(_key('learning-study-no-plan'), findsNothing);
      expect(_key('learning-study-progress-bar'), findsNothing);

      await _flushTimers(tester);
    });
  });
}