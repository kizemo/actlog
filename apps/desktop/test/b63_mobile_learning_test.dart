// apps/desktop/test/b63_mobile_learning_test.dart
//
// B63 W3 判别性测试：学习页（v1 只读概览）。
//
// 锁四件事：
//  1. 没有生效中计划时显示空提示，不留白屏；
//  2. 统计是**派生量**：本周已学分钟 / 今日条数 / 计划进度都随真库变化
//     （`setSessionStatus(done)` 后 0 分钟 → 15 分钟、0 条 → 1 条、0/8 → 1/8）；
//  3. 分节弹层列的是真库分节（8 行），完成态来自日程 `done`，且能关闭；
//  4. 411 dp × 200% 字号下学习页（含弹层）不出 `RenderFlex overflowed`。
//
// 判别性（把判据反向实现，对应用例必红）：
//  * 统计写死 0 ⇒ 用例 2 红；弹层用假分节 ⇒ 用例 3 红；
//  * 弹层没有关闭入口 ⇒ 用例 3 红；写死高度 ⇒ 用例 4 红。
//
// 夹具照抄 b63_mobile_habits_test：内存 drift 库 + ProviderContainer 覆盖 +
// 真 `LearningRepository`；禁用 `pumpAndSettle`（drift 活流会挂到超时）。
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/l10n/l10n_scope.dart';
import 'package:fluxlog/src/mobile/mobile_home.dart';
import 'package:fluxlog/src/mobile/mobile_strings.dart';
import 'package:fluxlog/src/mobile_shell.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// 固定「今天」= 2026-12-05（周六）；所在周的周一 = 2026-11-30。
const String _today = '2026-12-05';
const String _weekStart = '2026-11-30';

class _Harness {
  _Harness(this.db, this.repos, this.container);

  final FluxLogDatabase db;
  final FluxLogRepositories repos;
  final ProviderContainer container;

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b63-mobile-learning-test',
    );
    final ProviderContainer container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        repositoriesProvider.overrideWithValue(repos),
        todayProvider.overrideWithValue(_today),
      ],
    );
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness(db, repos, container);
  }
}

class _Seed {
  const _Seed({required this.planId, required this.week, required this.today});

  final String planId;
  final List<LearningSessionData> week;
  final List<LearningSessionData> today;
}

Widget _app(Widget home) => L10nScope(
      localizations: AppLocalizations.forLanguage(AppLanguage.zh),
      child: MaterialApp(
        theme: AppTheme.light(DensityProfile.comfortable),
        home: home,
      ),
    );

Future<void> _pumpHome(WidgetTester tester, _Harness harness) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: harness.container,
      child: _app(const MobileShellHome()),
    ),
  );
}

/// 等真库流回来（禁用 `pumpAndSettle`：drift 的活流会把它挂到超时）。
Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 2; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    for (int j = 0; j < 10; j++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }
}

Finder _key(String value) => find.byKey(ValueKey<String>(value));

/// 点一个可能在滚动容器里、当前不在可视区的控件。
Future<void> _tapKey(WidgetTester tester, String key) async {
  final Finder finder = _key(key);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
}

/// 等一个模态路由（bottom sheet / dialog）的过场动画走完。
Future<void> _settleRoute(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

/// 弹层里的分节行（键前缀 `mobile-learning-section-`）。
Finder _sectionRows() => find.byWidgetPredicate(
      (Widget widget) {
        final Key? key = widget.key;
        return key is ValueKey<String> &&
            key.value.startsWith('mobile-learning-section-');
      },
    );

/// 造一份 8 节 × 15 分钟的真库资料 + 全周计划，并把本周日程排出来。
///
/// 计划起算日 = 今天（周六）⇒ `ensureWeek` 只排周六 / 周日各 2 节（每日配额
/// 30 分钟 = 2 节），8 节只用掉 4 节 ⇒ 计划仍是 `active`，不会被置 `done`。
Future<_Seed> _seedLearning(WidgetTester tester, _Harness harness) async {
  final _Seed? seed = await tester.runAsync<_Seed>(() async {
    final LearningRepository repo = harness.repos.learning;
    final String categoryId = await repo.upsertCategory(name: 'B63 分类');
    final String materialId = await repo.upsertMaterial(
      categoryId: categoryId,
      title: 'B63 学习资料',
    );
    await repo.replaceSections(
      materialId,
      <LearningSectionDraft>[
        for (int i = 1; i <= 8; i++)
          LearningSectionDraft(title: '第 $i 节', minutes: 15),
      ],
    );
    final String planId = await repo.createPlan(
      materialId: materialId,
      weekdayMask: WeekdayMask.all,
      dailyMinutes: 30,
      startDay: _today,
    );
    await repo.ensureWeek(_weekStart);
    final List<LearningSessionData> week =
        await repo.watchWeek(_weekStart).first;
    return _Seed(
      planId: planId,
      week: week,
      today: week
          .where((LearningSessionData session) => session.day == _today)
          .toList(growable: false),
    );
  });
  return seed!;
}

Future<void> _markDone(
  WidgetTester tester,
  _Harness harness,
  String sessionId,
) async {
  await tester.runAsync(
    () => harness.repos.learning.setSessionStatus(
      sessionId,
      LearningSessionStatus.done,
    ),
  );
}

void main() {
  group('B63 W3 学习页', () {
    testWidgets('没有生效中计划时显示空提示', (WidgetTester tester) async {
      final _Harness harness = _Harness.create();
      final AppLocalizations t = AppLocalizations.forLanguage(AppLanguage.zh);

      await _pumpHome(tester, harness);
      await _settle(tester);
      await _tapKey(tester, 'mobile-tab-learning');
      await _settle(tester);

      expect(_key('mobile-learning-empty'), findsOneWidget);
      expect(find.text(t.mobileLearningEmpty), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('统计随真库变化：0 分钟/0 条 ⇒ 15 分钟/1 条/进度 1/8', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      final AppLocalizations t = AppLocalizations.forLanguage(AppLanguage.zh);
      final _Seed seed = await _seedLearning(tester, harness);
      expect(seed.today, hasLength(2));

      await _pumpHome(tester, harness);
      await _settle(tester);
      await _tapKey(tester, 'mobile-tab-learning');
      await _settle(tester);

      // 计划卡在、空态不在，标题走材料标题（计划表没有计划名）。
      expect(_key('mobile-learning-empty'), findsNothing);
      expect(_key('mobile-learning-plan-${seed.planId}'), findsOneWidget);
      expect(find.text('B63 学习资料'), findsOneWidget);

      // 未学状态：统计全 0，进度 0/8，本周未学。
      expect(find.text(t.mobileLearningMinutesValue(0)), findsOneWidget);
      expect(find.text(t.mobileLearningCountValue(0)), findsOneWidget);
      expect(
        find.textContaining(t.mobileLearningProgress(0, 8)),
        findsOneWidget,
      );
      expect(
        find.textContaining(t.mobileLearningNotDoneThisWeek),
        findsOneWidget,
      );

      // 真写库：把今天的第一条日程标记完成 ⇒ 三处派生量必须同时变。
      await _markDone(tester, harness, seed.today.first.id);
      await _settle(tester);

      expect(find.text(t.mobileLearningMinutesValue(15)), findsOneWidget);
      expect(find.text(t.mobileLearningCountValue(1)), findsOneWidget);
      expect(
        find.textContaining(t.mobileLearningProgress(1, 8)),
        findsOneWidget,
      );
      expect(find.textContaining(t.mobileLearningDoneThisWeek), findsOneWidget);
      expect(find.textContaining(t.mobileLearningNotDoneThisWeek), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('明细弹层列真库分节，完成态随日程，能关闭', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      final AppLocalizations t = AppLocalizations.forLanguage(AppLanguage.zh);
      final _Seed seed = await _seedLearning(tester, harness);
      await _markDone(tester, harness, seed.today.first.id);

      tester.view.physicalSize = const Size(411, 891);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpHome(tester, harness);
      await _settle(tester);
      await _tapKey(tester, 'mobile-tab-learning');
      await _settle(tester);

      await _tapKey(tester, 'mobile-learning-plan-${seed.planId}');
      await _settleRoute(tester);
      await _settle(tester);

      expect(find.text(t.mobileLearningSectionsTitle), findsOneWidget);
      expect(_sectionRows(), findsNWidgets(8));
      for (final LearningSessionData session in seed.today) {
        expect(
          _key('mobile-learning-section-${session.sectionId}'),
          findsOneWidget,
          reason: '今日日程对应分节缺行',
        );
      }
      // 恰有 1 节已学（真库 done）、7 节未学。
      expect(
        find.descendant(
          of: _sectionRows(),
          matching: find.byIcon(Icons.check_circle),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _sectionRows(),
          matching: find.byIcon(Icons.radio_button_unchecked),
        ),
        findsNWidgets(7),
      );
      expect(
        find.descendant(
          of: _sectionRows(),
          matching: find.textContaining(t.mobileLearningSectionDone),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _sectionRows(),
          matching: find.textContaining(t.mobileLearningSectionTodo),
        ),
        findsNWidgets(7),
      );

      await tester.tap(_key('mobile-learning-close'));
      await _settleRoute(tester);
      await _settle(tester);

      expect(find.text(t.mobileLearningSectionsTitle), findsNothing);
      expect(_sectionRows(), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('411 dp × 200% 字号下学习页与弹层不溢出', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      final _Seed seed = await _seedLearning(tester, harness);

      tester.view.physicalSize = const Size(411, 891);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: harness.container,
          child: const MobileShellApp(
            language: AppLanguage.zh,
            textScale: 2.0,
          ),
        ),
      );
      await _settle(tester);
      expect(tester.takeException(), isNull);

      await tester.tap(_key('mobile-tab-learning'));
      await tester.pump();
      expect(tester.takeException(), isNull);

      await _tapKey(tester, 'mobile-learning-plan-${seed.planId}');
      await _settleRoute(tester);
      await _settle(tester);
      expect(tester.takeException(), isNull);
    });
  });
}