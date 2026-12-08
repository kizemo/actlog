// =============================================================================
// Task 66 · 月目标页（UI 半批 B2）
// =============================================================================
// 本文件钉住月页的口径（B17 任务 D 之后按「UI 已下线」反向重写）：
//  1. 上月复盘卡**已下线**：标题、内容、缺原因提示都不再渲染（数据层保留）。
//  2. 「改进措施 → 转为本月目标草稿」入口随之下线；B20 重接的「待确认草稿」
//     模块随后判定为需求误读、**整体移除**（队列与确认按钮都不再渲染）。
//  3. 本月目标行**不再挂派生标记行**（B18 下线：「服务于年目标」/「临时事项」
//     两个 ValueKey 都不再出现；行本身的渲染不受影响）。
//  4. 滚动候选**只算不写**：未确认前库里 0 增量。
//  5. 年度汇总条**已下线**：`goal-month-year-summary-*` / `goal-month-year-bar-empty`
//     都不再出现（`GoalMonthView.yearSummaries` 读模型保留）。
//
// 本批（B17 任务 D）**只撤 UI 入口**，不删用例：判据从 `findsOneWidget` 翻成
// `findsNothing`，用例条数不变，也不许 `skip:`。
//
// 测试接**真库**（内存 drift）：判据是「库里的真实行数与状态」，不是 UI 像素。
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
    show
        GoalKind,
        GoalPeriod,
        GoalRelation,
        GoalStatus,
        GoalTargetType;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'l10n_harness.dart';

/// 造完基础数据后的 id 集合。
class _Seed {
  /// 构造。
  const _Seed({
    required this.yearlyId,
    required this.noReasonId,
    required this.servedId,
    required this.adHocId,
  });

  /// 本年的年度目标 id。
  final String yearlyId;

  /// 上月「没写未完成原因」的月目标 id。
  final String noReasonId;

  /// 本月「服务于年目标」的月目标 id。
  final String servedId;

  /// 本月「临时事项」的月目标 id。
  final String adHocId;
}

/// 造基础数据：本年 1 条年目标 + 上月 2 条月目标 + 本月 2 条月目标。
Future<_Seed> _seed(GoalStore store) async {
  final GoalPeriod year = GoalPeriod.year(2026);
  final String yearlyId = await store.createGoal(
    kind: GoalKind.yearly,
    title: '年度主攻',
    domain: 'career',
    periodStart: year.startMillis,
    periodEnd: year.endMillis,
  );

  final GoalPeriod october = GoalPeriod.month(2026, 10);
  final String noReasonId = await store.createGoal(
    kind: GoalKind.monthly,
    title: '上月没写原因',
    domain: 'career',
    periodStart: october.startMillis,
    periodEnd: october.endMillis,
  );
  await store.createGoal(
    kind: GoalKind.monthly,
    title: '上月有原因',
    domain: 'learning',
    periodStart: october.startMillis,
    periodEnd: october.endMillis,
    reviewNote: '时间不够',
  );

  final GoalPeriod november = GoalPeriod.month(2026, 11);
  final String servedId = await store.createGoal(
    kind: GoalKind.monthly,
    title: '本月服务年目标',
    domain: 'career',
    periodStart: november.startMillis,
    periodEnd: november.endMillis,
  );
  await store.link(
    goalId: servedId,
    targetType: GoalTargetType.goal,
    targetId: yearlyId,
    relation: GoalRelation.serves,
  );
  final String adHocId = await store.createGoal(
    kind: GoalKind.monthly,
    title: '本月临时事项',
    domain: 'health',
    periodStart: november.startMillis,
    periodEnd: november.endMillis,
  );

  return _Seed(
    yearlyId: yearlyId,
    noReasonId: noReasonId,
    servedId: servedId,
    adHocId: adHocId,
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

/// 触发一次页面重载：走本页既有录入行提交（`_submitInput` 里的
/// `setState(() => _future = _load())`）。
///
/// 不用「重 pump 同结构 widget 树」：Element / State 会被复用、`initState`
/// 不重跑；而「先 pump 空树再 pump 页面」会换掉 `ProviderContainer`，缓存问题
/// 就不可判别了。侧效应只是多落一条不 `serves` 任何年目标的临时月目标，
/// 不影响本文件余下的断言。
Future<void> _reloadViaInput(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const ValueKey<String>('goal-month-input')),
    '重载占位',
  );
  await tester.pump();
  await tester.tap(find.byKey(const ValueKey<String>('goal-month-input-add')));
  await tester.pumpAndSettle();
}

void main() {
  late FluxLogDatabase db;
  late FluxLogRepositories repos;
  late GoalStore store;

  setUp(() {
    db = openInMemoryFluxLogDatabase();
    repos = FluxLogRepositories(db, deviceId: 'task66-month-test');
    store = GoalStore(repos);
  });

  tearDown(() async {
    await db.close();
  });

  // B17 任务 D：复盘卡的 UI 入口已下线，用例保留、判据反向。
  testWidgets('月页：上月复盘卡已下线，未完成原因与改进措施都不再渲染',
      (WidgetTester tester) async {
    await _seed(store);
    await _pumpMonth(tester, repos: repos);

    final AppLocalizations zh = AppLocalizations.zh;
    expect(find.text(zh.goalMonthReviewSection), findsNothing);
    expect(find.text('上月没写原因'), findsNothing);
    expect(find.text('上月有原因'), findsNothing);
    expect(find.text(zh.goalMonthReviewReasonMissing), findsNothing);
    expect(find.text('时间不够'), findsNothing);
    // 空态 key 也随卡一起下线（它原先只在复盘卡里渲染）。
    expect(
      find.byKey(const ValueKey<String>('goal-month-review-empty')),
      findsNothing,
    );
  });

  // B18：行下的派生标记行整条下线 ⇒ 用例保留、判据反向（findsOneWidget → findsNothing）。
  testWidgets('月页：不再渲染派生标记行（服务于年目标 / 临时事项 已下线）',
      (WidgetTester tester) async {
    final _Seed seed = await _seed(store);
    await _pumpMonth(tester, repos: repos);

    // 前置：库里确实同时存在「有 serves 年目标」与「没有上层目标」两种本月目标。
    expect((await store.listGoals()).length, greaterThan(0));
    expect(
      find.byKey(ValueKey<String>('goal-month-serves-yearly-${seed.servedId}')),
      findsNothing,
      reason: '派生标记行已下线（即使该行真有 serves 年目标的关系）',
    );
    expect(
      find.byKey(ValueKey<String>('goal-month-ad-hoc-${seed.adHocId}')),
      findsNothing,
      reason: '派生标记行已下线（没有上层目标的行走同一条出口）',
    );
    // 行本体照旧渲染 ⇒ 删的是标记行，不是整个行。
    expect(
      find.byKey(ValueKey<String>('goal-month-row-${seed.servedId}')),
      findsOneWidget,
    );
    // B17 任务 D：年度汇总条的 UI 已下线 ⇒ 行与空态都不再出现。
    expect(
      find.byKey(
        ValueKey<String>('goal-month-year-summary-${seed.yearlyId}'),
      ),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('goal-month-year-bar-empty')),
      findsNothing,
    );
  });

  // B20 重接的「待确认草稿」模块已判定为需求误读 ⇒ **整体移除**（只撤界面：
  // `GoalStore.rollYearlyMonthlyDrafts` / `saveWeeklyDrafts` 与 l10n getter 全保留）。
  // 本用例钉住：该模块的任何 key / 文案都不再渲染，且打开页面零增量。
  testWidgets('月页：待确认草稿模块已整体移除且库零增量',
      (WidgetTester tester) async {
    final _Seed seed = await _seed(store);
    await _pumpMonth(tester, repos: repos);

    final int before = (await store.listGoals()).length;
    final AppLocalizations zh = AppLocalizations.zh;

    expect(
      find.byKey(ValueKey<String>('goal-review-improve-${seed.noReasonId}')),
      findsNothing,
      reason: '「改进措施」输入随复盘卡一起下线',
    );
    expect(
      find.byKey(ValueKey<String>('goal-review-convert-${seed.noReasonId}')),
      findsNothing,
      reason: '「转为本月目标草稿」入口随复盘卡一起下线',
    );
    // 队列整体移除：段头、空态、逐条草稿、确认按钮、成功提示全部零命中。
    expect(
      find.text(zh.goalDraftPending),
      findsNothing,
      reason: '段头随模块移除',
    );
    expect(
      find.byKey(const ValueKey<String>('goal-month-draft-pending')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('goal-month-pending-empty')),
      findsNothing,
      reason: '空态文案随模块移除',
    );
    expect(
      find.byKey(const ValueKey<String>('goal-month-draft-confirm')),
      findsNothing,
      reason: '确认按钮随模块移除',
    );
    expect(
      find.byKey(const ValueKey<String>('goal-month-draft-saved')),
      findsNothing,
    );
    final List<GoalRow> rows = await store.listGoals();
    expect(rows.length, before);
    expect(
      rows.where((GoalRow goal) => goal.status == GoalStatus.draft),
      isEmpty,
      reason: '没有任何自动落库路径',
    );
  });

  // B16 项 5：左列底部「滚动候选」段头卡已撤掉 —— 候选列表与它的加号都
  // 不再渲染；「待确认草稿」模块也已在 B20 之后整体移除。
  testWidgets('月页：滚动候选段头卡已撤，候选不渲染且库零增量',
      (WidgetTester tester) async {
    final _Seed seed = await _seed(store);
    await _pumpMonth(tester, repos: repos);

    final int before = (await store.listGoals()).length;
    final AppLocalizations zh = AppLocalizations.zh;
    expect(find.text(zh.goalsDraftSection), findsNothing);
    expect(find.text(zh.goalsDraftEmpty), findsNothing);
    expect(
      find.byKey(ValueKey<String>('goal-month-candidate-${seed.servedId}')),
      findsNothing,
      reason: '候选列表已随段头卡一起撤掉',
    );
    expect(
      find.byKey(
        ValueKey<String>('goal-month-candidate-add-${seed.servedId}'),
      ),
      findsNothing,
      reason: '候选的加号入口也一并撤掉',
    );
    // 待确认草稿模块已整体移除 ⇒ 段头与空态都不再渲染。
    expect(find.text(zh.goalDraftPending), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('goal-month-pending-empty')),
      findsNothing,
    );
    // 没有任何自动落库路径。
    expect((await store.listGoals()).length, before);
  });

  // 待确认草稿模块整体移除后：即使存在「未与本月月目标建 serves」的年目标，
  // 页面也不再派生任何队列行，更没有可点确认把草稿写进库的入口。
  testWidgets('月页：未拆分的年目标不再入队，页面不产生草稿行',
      (WidgetTester tester) async {
    final _Seed seed = await _seed(store);
    final GoalPeriod year = GoalPeriod.year(2026);
    final String unsplitId = await store.createGoal(
      kind: GoalKind.yearly,
      title: '年度未拆',
      domain: 'learning',
      periodStart: year.startMillis,
      periodEnd: year.endMillis,
    );
    final int before = (await store.listGoals()).length;

    await _pumpMonth(tester, repos: repos);

    // ① 打开页面 = 零写库。
    expect(
      (await store.listGoals()).length,
      before,
      reason: '打开页面不得写库',
    );

    // ② 未拆分的年目标不再出现在队列里（整段已移除）；已服务的同理由此可见。
    expect(
      find.byKey(ValueKey<String>('goal-month-pending-$unsplitId')),
      findsNothing,
      reason: '待确认草稿模块已移除，未拆年目标不再入队',
    );
    expect(
      find.byKey(ValueKey<String>('goal-month-pending-${seed.yearlyId}')),
      findsNothing,
      reason: '已服务的年目标同样不渲染（整段移除）',
    );
    expect(
      find.byKey(const ValueKey<String>('goal-month-pending-empty')),
      findsNothing,
      reason: '空态文案也随模块移除',
    );
    expect(
      find.byKey(const ValueKey<String>('goal-month-draft-confirm')),
      findsNothing,
      reason: '确认按钮已随模块移除 ⇒ 页面上没有任何写草稿入口',
    );

    // ③ 库里不会因此多出草稿行。
    final List<GoalRow> rows = await store.listGoals();
    expect(rows.length, before);
    expect(
      rows.where((GoalRow goal) => goal.status == GoalStatus.draft),
      isEmpty,
      reason: '没有任何自动落库路径',
    );
  });

  // 待确认草稿模块整体移除后：无论重载多少次、队列数据源是否被缓存，队列行都不会
  // 再出现（原「数据源不得永久缓存」的判据随之失去对象）。
  testWidgets('月页：重载后仍不渲染待确认队列',
      (WidgetTester tester) async {
    await _seed(store);
    final GoalPeriod year = GoalPeriod.year(2026);
    final String firstId = await store.createGoal(
      kind: GoalKind.yearly,
      title: '首个未拆',
      domain: 'learning',
      periodStart: year.startMillis,
      periodEnd: year.endMillis,
    );

    await _pumpMonth(tester, repos: repos);
    expect(
      find.byKey(ValueKey<String>('goal-month-pending-$firstId')),
      findsNothing,
      reason: '队列已整体移除，未拆年目标不渲染',
    );
    expect(
      find.byKey(const ValueKey<String>('goal-month-draft-pending')),
      findsNothing,
    );

    // ① 页面打开之后才建的年目标，重载后依旧不出现在队列里。
    final String laterId = await store.createGoal(
      kind: GoalKind.yearly,
      title: '后加未拆',
      domain: 'health',
      periodStart: year.startMillis,
      periodEnd: year.endMillis,
    );
    await _reloadViaInput(tester);
    expect(
      find.byKey(ValueKey<String>('goal-month-pending-$laterId')),
      findsNothing,
      reason: '队列已整体移除，后建的年目标同样不渲染',
    );
    expect(
      find.byKey(const ValueKey<String>('goal-month-draft-confirm')),
      findsNothing,
    );

    // ② 页面打开之后才建的 serves 关系也不改变这一点。
    final GoalPeriod november = GoalPeriod.month(2026, 11);
    final String servingId = await store.createGoal(
      kind: GoalKind.monthly,
      title: '后建服务关系',
      domain: 'career',
      periodStart: november.startMillis,
      periodEnd: november.endMillis,
    );
    await store.link(
      goalId: servingId,
      targetType: GoalTargetType.goal,
      targetId: firstId,
      relation: GoalRelation.serves,
    );
    await _reloadViaInput(tester);
    expect(
      find.byKey(ValueKey<String>('goal-month-pending-$firstId')),
      findsNothing,
      reason: '队列已整体移除，已服务的年目标同样不渲染',
    );
    expect(
      find.byKey(ValueKey<String>('goal-month-pending-$laterId')),
      findsNothing,
    );
  });

  testWidgets('月页英文态：区块标题走英文，界面不残留中文文案',
      (WidgetTester tester) async {
    await _seed(store);
    await _pumpMonth(tester, repos: repos, language: AppLanguage.en);

    final AppLocalizations en = AppLocalizations.en;
    // B17 任务 D：复盘卡下线 ⇒ 英文界面同样不出现它的标题。
    expect(find.text(en.goalMonthReviewSection), findsNothing);
    expect(find.text(en.goalMonthGoalsSection), findsOneWidget);
    expect(find.text(AppLocalizations.zh.goalMonthReviewSection), findsNothing);
    expect(find.text(AppLocalizations.zh.goalMonthGoalsSection), findsNothing);
  });
}