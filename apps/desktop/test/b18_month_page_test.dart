// =============================================================================
// B18 波 · 月目标页（行内三处冗余下线）
// =============================================================================
// B17 给月页加了「按类别分区渲染」与「行尾完成单选」，副作用是三处冗余。本批
// 只收紧月页的**展示出口**，数据层与 l10n getter 一律不动：
//  1. 行内**不再有类别列** ⇒ 分类名的唯一出处是分区小标题
//     `goal-section-title-<displayKey>`（`widgets/goals/goal_section.dart` 渲染）。
//  2. 「进行中 / 已完成」状态文本**不再渲染** ⇒ 完成状态只由行尾完成单选
//     `goal-row-done-<id>` 表达（该按钮必须保留）。
//  3. 派生标记行（「服务于年目标」/「临时事项」）**整条下线** ⇒ 两个 ValueKey
//     `goal-month-serves-yearly-<id>` / `goal-month-ad-hoc-<id>` 都不再出现。
//
// 鉴别力：造数时刻意让「同一类别的两条行 + 一条已完成 + 一条 `serves` 年目标」
// 同时存在 —— 只要任一处冗余回归，下面的 `findsNothing` 就会变回
// `findsOneWidget` / `findsNWidgets(3)`。
// 测试接**真库**（内存 drift）：判据是「页面上还有什么」+「库里的真实状态」。
// =============================================================================

import 'package:fluxlog/src/data/goal_store.dart';
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/pages/goals_month_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart' hide Goal, GoalLink;
import 'package:core_domain/core_domain.dart'
    show GoalKind, GoalPeriod, GoalRelation, GoalStatus, GoalTargetType;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'l10n_harness.dart';

/// 本批用到的目标 id。
class _Seed {
  /// 构造。
  const _Seed({
    required this.doneLearningId,
    required this.activeLearningId,
    required this.servedHealthId,
    required this.adHocHealthId,
  });

  /// 类别 = `learning` 且**已完成**的本月目标。
  final String doneLearningId;

  /// 类别 = `learning` 且**进行中**的本月目标（与上一条同分区）。
  final String activeLearningId;

  /// 类别 = `health`，且 `serves` 一条年目标的本月目标。
  final String servedHealthId;

  /// 类别 = `health`，且**没有**上层目标的本月目标（旧口径的「临时事项」）。
  final String adHocHealthId;
}

/// 造数据：1 条年目标 + 4 条本月目标（两条同类别、一条已、一条挂 `serves`）。
Future<_Seed> _seed(GoalStore store) async {
  final GoalPeriod year = GoalPeriod.year(2026);
  final String yearlyId = await store.createGoal(
    kind: GoalKind.yearly,
    title: '年度主攻',
    domain: 'career',
    periodStart: year.startMillis,
    periodEnd: year.endMillis,
  );

  final GoalPeriod november = GoalPeriod.month(2026, 11);
  final String doneLearningId = await store.createGoal(
    kind: GoalKind.monthly,
    title: '读完一本',
    domain: 'learning',
    status: GoalStatus.done,
    periodStart: november.startMillis,
    periodEnd: november.endMillis,
  );
  final String activeLearningId = await store.createGoal(
    kind: GoalKind.monthly,
    title: '再读一本',
    domain: 'learning',
    periodStart: november.startMillis,
    periodEnd: november.endMillis,
  );
  final String servedHealthId = await store.createGoal(
    kind: GoalKind.monthly,
    title: '服务年目标的事',
    domain: 'health',
    periodStart: november.startMillis,
    periodEnd: november.endMillis,
  );
  await store.link(
    goalId: servedHealthId,
    targetType: GoalTargetType.goal,
    targetId: yearlyId,
    relation: GoalRelation.serves,
  );
  final String adHocHealthId = await store.createGoal(
    kind: GoalKind.monthly,
    title: '临时杂事',
    domain: 'health',
    periodStart: november.startMillis,
    periodEnd: november.endMillis,
  );

  return _Seed(
    doneLearningId: doneLearningId,
    activeLearningId: activeLearningId,
    servedHealthId: servedHealthId,
    adHocHealthId: adHocHealthId,
  );
}

/// 挂起月目标页（自带 MaterialApp + ProviderScope，只补一层 l10n）。
Future<void> _pumpMonth(
  WidgetTester tester, {
  required FluxLogRepositories repos,
  AppLanguage language = AppLanguage.zh,
}) async {
  tester.view.physicalSize = const Size(1400, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(DensityProfile.comfortable),
      home: l10nScope(
        ProviderScope(
          overrides: <Override>[
            currentPreferencesProvider.overrideWithValue(
              AppPreferences.defaults,
            ),
            todayProvider.overrideWithValue('2026-11-25'),
            repositoriesProvider.overrideWithValue(repos),
            goalStoreProvider.overrideWithValue(GoalStore(repos)),
          ],
          child: const Scaffold(
            body: SingleChildScrollView(child: GoalsMonthPage()),
          ),
        ),
        language: language,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 从库里按 id 取一行。
Future<GoalRow> _row(GoalStore store, String id) async {
  final List<GoalRow> rows = await store.listGoals();
  return rows.firstWhere((GoalRow goal) => goal.id == id);
}

/// 推进异步（全项目禁用 `pumpAndSettle`：drift 流会让它挂住）。
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

/// 某个控件最近的一层 `Row` 的格子数（用于「表头与行内逐位对应」）。
int _cellCount(WidgetTester tester, Finder target) => tester
    .widget<Row>(find.ancestor(of: target, matching: find.byType(Row)).first)
    .children
    .length;

void main() {
  late FluxLogDatabase db;
  late FluxLogRepositories repos;
  late GoalStore store;

  setUp(() {
    db = openInMemoryFluxLogDatabase();
    repos = FluxLogRepositories(db, deviceId: 'b18-month-page-test');
    store = GoalStore(repos);
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('B18 月页：行内不再渲染类别列，分类名唯一出处是分区小标题',
      (WidgetTester tester) async {
    final _Seed seed = await _seed(store);
    await _pumpMonth(tester, repos: repos);

    final AppLocalizations zh = AppLocalizations.zh;
    // `learning` 分区里有**两条**行：旧口径下分类名出现 1（小标题）+ 2（类别列）
    // = 3 次；现在只剩分区小标题那一次。
    expect(
      find.text(zh.goalCategoryLearning),
      findsOneWidget,
      reason: '行内类别列已删 ⇒ 分类名只在分区小标题出现一次',
    );
    expect(
      find.text(zh.goalCategoryHealth),
      findsOneWidget,
      reason: 'health 分区的两条行同样不再各带一份分类名',
    );
    // 唯一那一处确实是分区小标题，且分区本体仍在（本批只撤行内类别列）。
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey<String>('goal-section-title-learning')),
          )
          .data,
      zh.goalCategoryLearning,
    );
    expect(
      find.byKey(const ValueKey<String>('goal-section-learning')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('goal-section-health')),
      findsOneWidget,
    );
    // 行本体没被动：标题还在。
    expect(
      find.byKey(ValueKey<String>('goal-month-row-${seed.activeLearningId}')),
      findsOneWidget,
    );
  });

  testWidgets('B18 月页：不再渲染「进行中 / 已完成」状态文本',
      (WidgetTester tester) async {
    final _Seed seed = await _seed(store);
    await _pumpMonth(tester, repos: repos);

    final AppLocalizations zh = AppLocalizations.zh;
    // 前置：库里确实同时有「已完成」与「进行中」的行 ⇒ 上面的 findsNothing 有鉴别力。
    expect((await _row(store, seed.doneLearningId)).isDone, isTrue);
    expect((await _row(store, seed.activeLearningId)).isDone, isFalse);

    expect(
      find.text(zh.goalStatusActive),
      findsNothing,
      reason: '完成列已删 ⇒ 「进行中」不再作为文本出现',
    );
    expect(
      find.text(zh.goalStatusDone),
      findsNothing,
      reason: '完成列已删 ⇒ 「已完成」不再作为文本出现',
    );
  });

  testWidgets('B18 月页：派生标记行下线，服务于年目标 / 临时事项 两个 key 都不渲染',
      (WidgetTester tester) async {
    final _Seed seed = await _seed(store);
    await _pumpMonth(tester, repos: repos);

    final AppLocalizations zh = AppLocalizations.zh;
    expect(
      find.byKey(
        ValueKey<String>('goal-month-serves-yearly-${seed.servedHealthId}'),
      ),
      findsNothing,
      reason: '派生标记行整条下线（即使该行真有 serves 年目标的关系）',
    );
    expect(
      find.byKey(ValueKey<String>('goal-month-ad-hoc-${seed.adHocHealthId}')),
      findsNothing,
      reason: '派生标记行整条下线（没有上层目标的行走同一条出口）',
    );
    // 文案本身也不再出现（key 与文本双保险）。
    expect(find.text(zh.goalMonthServesYearly), findsNothing);
    expect(find.text(zh.goalMonthAdHoc), findsNothing);
    // 行本体照旧渲染 ⇒ 删的是标记行，不是整个行。
    expect(
      find.byKey(ValueKey<String>('goal-month-row-${seed.servedHealthId}')),
      findsOneWidget,
    );
    expect(
      find.byKey(ValueKey<String>('goal-month-row-${seed.adHocHealthId}')),
      findsOneWidget,
    );
  });

  testWidgets('B18 月页：表头删掉类别列与完成列，其余表头保留',
      (WidgetTester tester) async {
    await _seed(store);
    await _pumpMonth(tester, repos: repos);

    final AppLocalizations zh = AppLocalizations.zh;
    expect(find.text(zh.goalMonthColumnCategory), findsNothing);
    expect(find.text(zh.goalMonthColumnDone), findsNothing);
    // 余下的表头格仍在（两侧各删两格 ⇒ 逐位对应不被破坏）。
    // B20：序号列整列下线 ⇒ 表头「序号」格必须消失（l10n getter 本体保留）。
    expect(find.text(zh.goalMonthColumnIndex), findsNothing);
    expect(find.text(zh.goalMonthColumnMethods), findsOneWidget);
  });

  testWidgets('B18 月页：行尾完成单选仍在，且点了照样落库',
      (WidgetTester tester) async {
    final _Seed seed = await _seed(store);
    await _pumpMonth(tester, repos: repos);

    final String id = seed.activeLearningId;
    final Finder done = find.byKey(ValueKey<String>('goal-row-done-$id'));
    expect(done, findsOneWidget, reason: '完成状态唯一出口 = 行尾单选，必须保留');
    // 已完成的行同样带着单选（口径是「当前是否完成」，不是「能否点」）。
    expect(
      find.byKey(ValueKey<String>('goal-row-done-${seed.doneLearningId}')),
      findsOneWidget,
    );

    await tester.tap(done);
    await tester.pumpAndSettle();
    expect((await _row(store, id)).isDone, isTrue);
  });

  testWidgets('B20 月页：序号列与行尾铅笔一并下线，点标题仍能就地编辑',
      (WidgetTester tester) async {
    final _Seed seed = await _seed(store);
    await _pumpMonth(tester, repos: repos);

    final AppLocalizations zh = AppLocalizations.zh;

    // ① 表头「序号」格整列下线（l10n getter 本体保留，只是本页不渲染）。
    expect(
      find.text(zh.goalMonthColumnIndex),
      findsNothing,
      reason: 'B20：序号列整列下线，表头不能再有「序号」格',
    );

    // ② 行尾铅笔下线（周页保留）；编辑入口搬到「方法和措施」格，复用同 key。
    expect(
      find.byIcon(Icons.edit_outlined),
      findsNothing,
      reason: 'B20：月页行尾铅笔下线 ⇒ 页面上一个 edit_outlined 都不该有',
    );
    final Finder rowEdit = find.byKey(
      ValueKey<String>('goal-month-row-edit-${seed.activeLearningId}'),
    );
    expect(
      rowEdit,
      findsOneWidget,
      reason: 'B20：编辑入口搬到「方法和措施」格，同 key 必须仍能命中',
    );
    expect(
      find.descendant(of: rowEdit, matching: find.byType(IconButton)),
      findsNothing,
      reason: 'B20：方法格入口是文字格上的手势，不是换位置的铅笔图标按钮',
    );

    // ③ 行内不再有前导序号数字：行内第一个 Text 就是标题本身。
    final Finder row = find
        .ancestor(
          of: find.byKey(
            ValueKey<String>('goal-month-row-${seed.activeLearningId}'),
          ),
          matching: find.byType(Row),
        )
        .first;
    final List<Text> texts = tester
        .widgetList<Text>(find.descendant(of: row, matching: find.byType(Text)))
        .toList();
    expect(
      texts.first.data,
      '再读一本',
      reason: '行内首格必须是标题本身，序号列已删',
    );

    // ③b 行尾只剩「删除 + 完成单选」两个图标按钮（铅笔已搬走、没有多塞）。
    expect(
      find.descendant(of: row, matching: find.byType(IconButton)),
      findsNWidgets(2),
      reason: 'B20：行尾只剩删除与完成单选两个图标按钮',
    );

    // ④ 表头与行内格数仍逐位对应（删列必须两侧同步，不许只删一边）。
    expect(
      _cellCount(tester, find.text(zh.goalsColumnGoal)),
      _cellCount(
        tester,
        find.byKey(
          ValueKey<String>('goal-month-row-${seed.activeLearningId}'),
        ),
      ),
      reason: '表头与数据行必须逐位对应，否则列错位',
    );

    // ⑤ 回归保护：点标题进就地编辑这条链路不受删铅笔影响。
    await tester.tap(
      find.byKey(
        ValueKey<String>('goal-month-title-${seed.activeLearningId}'),
      ),
    );
    await _settle(tester);
    expect(
      find.byKey(
        ValueKey<String>('goal-month-title-edit-${seed.activeLearningId}'),
      ),
      findsOneWidget,
      reason: 'B20 删的是行尾铅笔，不是点标题就地编辑',
    );
  });
}
