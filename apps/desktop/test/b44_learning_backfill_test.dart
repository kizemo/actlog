// apps/desktop/test/b44_learning_backfill_test.dart
//
// B44 意见 4 / A2 判别性测试：右轨「学习计划」+ 学习回填。
//
// 锁五件事（`docs/b44-plan.md` §5 AC1–AC5）：
//  1. 今日右轨多一块「学习计划」：每行 = 学习内容标题 + 「学习」按钮；
//  2. 点「学习」⇒ `studyNow`（切到学习页并定位）+ 壳层导航切到 `learning`；
//  3. 学习页停留**严格超过** 60 秒 ⇒ 自动回填一行（59 秒不得写；
//     B45 · D-45-a 起回填时段有 15 分钟下限，故 end 是 540+15）；
//  4. 点「标记本节已学完」⇒ 立即回填一行；
//  5. 同一节回填幂等：自动回填后再离开页面，仍只有一行。
//
// 判别性：面板不挂 ⇒ 用例 1 红；只改状态不切页 ⇒ 用例 2 红；
// 阈值写成 >= 60 或不做计时 ⇒ 用例 3 红；按钮不写回填 ⇒ 用例 4 红；
// 去掉幂等键 ⇒ 用例 5 红。
//
// 写法纪律（与 b35 同）：真库/真 I/O 的 `await` 必须整段包进
// `tester.runAsync(...)`，裸 await 会卡在 fake-async 区里永不返回。
import 'package:fluxlog/src/app.dart';
import 'package:fluxlog/src/data/learning_store.dart';
import 'package:fluxlog/src/pages/learning_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:fluxlog/src/widgets/learning/learning_study_body.dart';
import 'package:fluxlog/src/widgets/learning/learning_study_body_markdown.dart';
import 'package:fluxlog/src/widgets/shell/tool_rail.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:drift/drift.dart' show QueryRow, Variable;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'l10n_harness.dart';

const String _today = '2026-11-09';
const String _materialId = 'lmat-seed-100words';

/// 四节夹具：每节 15 分钟（与 b35 同一份，保证「当前节」可预期）。
const List<LearningSectionDraft> _drafts = <LearningSectionDraft>[
  LearningSectionDraft(id: 'sec-1', title: '词根导论', minutes: 15),
  LearningSectionDraft(id: 'sec-2', title: '高频动词', minutes: 15),
  LearningSectionDraft(id: 'sec-3', title: '场景会话', minutes: 15),
  LearningSectionDraft(id: 'sec-4', title: '复习巩固', minutes: 15),
];

/// 讲义正文夹具：不读磁盘（`G:\study\...` 不保证存在）。
Future<LearningStudyBodyResult> _stubBodyLoader(
  LearningMaterialData? material,
  String sectionTitle, {
  void Function(LearningStudyBodyPhase phase)? onPhase,
}) async {
  return LearningStudyBodyLoaded(
    blocks: parseLearningMarkdown('**$sectionTitle**\n\n占位正文。'),
  );
}

/// 内存真库 + 真仓储 + 固定今天 + 可注入假时钟。
final class _Harness {
  _Harness._(this.db, this.repos, this.container);

  final FluxLogDatabase db;
  final FluxLogRepositories repos;
  final ProviderContainer container;

  static _Harness create({DateTime Function()? clock}) {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b44-learning-backfill-test',
    );
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
        learningSectionBodyLoaderProvider.overrideWithValue(_stubBodyLoader),
        if (clock != null) learningStudyClockProvider.overrideWithValue(clock),
      ],
    );
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(db, repos, container);
  }
}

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

/// 卸掉整棵树（顺带让计时闸 dispose ⇒ 补一次判定）。
Future<void> _flushTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1));
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await tester.pump();
}

Widget _wrap(_Harness harness, Widget child) {
  return UncontrolledProviderScope(
    container: harness.container,
    child: l10nScope(
      MaterialApp(
        theme: AppTheme.light(DensityProfile.comfortable),
        home: Scaffold(body: child),
      ),
    ),
  );
}

/// 挂**生产同一份**今日右轨清单（`todayRailPanels`），不启动窗口壳。
Future<void> _pumpRail(
  WidgetTester tester,
  _Harness harness, {
  void Function(String navId)? onGo,
}) async {
  await tester.pumpWidget(
    _wrap(
      harness,
      Builder(
        builder: (BuildContext context) => SizedBox(
          width: ToolRail.railWidth,
          child: ToolRail(panels: todayRailPanels(context, onGo: onGo)),
        ),
      ),
    ),
  );
  await _settle(tester);
}

/// 挂学习页并**先**把页面状态置为「学这一节的 study 页」。
Future<void> _pumpStudy(
  WidgetTester tester,
  _Harness harness, {
  required String planId,
}) async {
  harness.container
      .read(learningPageControllerProvider.notifier)
      .studyNow(planId: planId, materialId: _materialId);
  await tester.pumpWidget(
    _wrap(
      harness,
      const SingleChildScrollView(child: LearningPage()),
    ),
  );
  await _settle(tester);
}

/// 种子：分类 / 资料 / 四节 + 一条工作计划（复用 b35 口径）。
Future<String> _seedPlan(_Harness harness) async {
  await seedLearningModule(harness.db);
  // 种子自带一条生效计划（5 节，随包资料）⇒ 先置 done，断言对象才是本条。
  await harness.repos.learning.setPlanStatus(
    learningSeedFluxLogPlanId,
    LearningPlanStatus.done,
  );
  await harness.repos.learning.replaceSections(_materialId, _drafts);
  return harness.repos.learning.createPlan(
    materialId: _materialId,
    weekdayMask: WeekdayMask.workdays,
    dailyMinutes: 30,
    startDay: _today,
  );
}

/// 学习内容标题（真库直读，不写死种子文案；也避开 StreamProvider `.future`
/// 在 fake-async 区里的等待）。
Future<String> _materialTitle(_Harness harness) async {
  final QueryRow? row = await harness.db
      .customSelect(
        'SELECT title FROM learning_material WHERE id = ?',
        variables: <Variable<Object>>[Variable<String>(_materialId)],
      )
      .getSingleOrNull();
  return row?.read<String>('title') ?? '';
}

/// 读回某节当天的回填行。
Future<List<QueryRow>> _backfillRows(FluxLogDatabase db, String sectionId) {
  return db
      .customSelect(
        'SELECT title, status, planned_start, planned_end, origin_ref '
        'FROM plan_item WHERE date = ? AND origin_ref = ? AND deleted_at IS NULL',
        variables: <Variable<Object>>[
          Variable<String>(_today),
          Variable<String>('learning:$_materialId:$sectionId'),
        ],
      )
      .get();
}

/// 某节当天的回填行（真库 I/O ⇒ 必须走 runAsync）。
Future<List<QueryRow>> _rowsOf(WidgetTester tester, _Harness harness,
    String sectionId) async {
  final List<QueryRow>? rows =
      await tester.runAsync(() => _backfillRows(harness.db, sectionId));
  return rows ?? const <QueryRow>[];
}

Finder _key(String value) => find.byKey(ValueKey<String>(value));

void main() {
  testWidgets('右轨「学习计划」：一行一计划，标题 + 「学习」按钮，点按钮切页', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String planId =
        (await tester.runAsync(() => _seedPlan(harness)))!;
    final String title =
        (await tester.runAsync(() => _materialTitle(harness)))!;
    expect(title, isNotEmpty, reason: '夹具资料必须能解析出标题');

    final List<String> navs = <String>[];
    await _pumpRail(tester, harness, onGo: navs.add);

    expect(find.text('学习计划'), findsOneWidget, reason: '面板标题走 l10n 复用');
    final Finder item = _key('rail-learning-plan-item-$planId');
    expect(item, findsOneWidget);
    expect(
      tester.widget<Text>(item).data,
      title,
      reason: '行文本只能是学习内容标题',
    );

    final Finder study = _key('rail-learning-start-$planId');
    expect(study, findsOneWidget);
    expect(
      find.descendant(of: study, matching: find.text('学习')),
      findsOneWidget,
    );

    await tester.tap(study);
    await _settle(tester);

    final LearningPageState page = harness.container.read(
      learningPageControllerProvider,
    );
    expect(page.tab, LearningPageTab.study, reason: '点「学习」必须切到学习页');
    expect(page.planId, planId);
    expect(page.materialId, _materialId);
    expect(navs, <String>['learning'], reason: '壳层导航也要跟着切');

    await _flushTimers(tester);
  });

  testWidgets('停留 59 秒不回填，第 61 秒自动回填一行（标题=学习标题）', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    DateTime now = DateTime(2026, 11, 9, 9);
    final _Harness harness = _Harness.create(clock: () => now);
    final String planId =
        (await tester.runAsync(() => _seedPlan(harness)))!;
    final String title =
        (await tester.runAsync(() => _materialTitle(harness)))!;

    await _pumpStudy(tester, harness, planId: planId);
    expect(_key('learning-session-$planId-sec-1'), findsOneWidget);

    // 59 秒：不写（阈值是「严格大于 60」）。
    now = DateTime(2026, 11, 9, 9, 0, 59);
    await tester.pump(const Duration(seconds: 1));
    await _settle(tester);
    expect(await _rowsOf(tester, harness, 'sec-1'), isEmpty);

    // 61 秒：tick 判定通过 ⇒ 落一行。
    now = DateTime(2026, 11, 9, 9, 1, 1);
    await tester.pump(const Duration(seconds: 1));
    await _settle(tester);

    final List<QueryRow> rows = await _rowsOf(tester, harness, 'sec-1');
    expect(rows, hasLength(1));
    expect(rows.single.read<String>('title'), title);
    expect(rows.single.read<String>('status'), PlanStatus.done.code);
    expect(rows.single.read<int>('planned_start'), 540);
    // B45 · D-45-a：时段有 15 分钟下限，61 秒也至少占到 540+15=555。
    expect(rows.single.read<int>('planned_end'), 555);

    await _flushTimers(tester);

    // 离开页面（闸 dispose）再判定一次：仍然只有一行（幂等）。
    expect(await _rowsOf(tester, harness, 'sec-1'), hasLength(1));
  });

  testWidgets('点「标记本节已学完」立即回填一行', (WidgetTester tester) async {
    _useTallSurface(tester);
    DateTime now = DateTime(2026, 11, 9, 9);
    final _Harness harness = _Harness.create(clock: () => now);
    final String planId =
        (await tester.runAsync(() => _seedPlan(harness)))!;
    final String title =
        (await tester.runAsync(() => _materialTitle(harness)))!;

    await _pumpStudy(tester, harness, planId: planId);
    expect(await _rowsOf(tester, harness, 'sec-1'), isEmpty);

    now = DateTime(2026, 11, 9, 9, 2);
    await tester.tap(_key('learning-study-mark-done'));
    await _settle(tester);

    final List<QueryRow> rows = await _rowsOf(tester, harness, 'sec-1');
    expect(rows, hasLength(1), reason: '标记已学完必须立刻回填');
    expect(rows.single.read<String>('title'), title);
    expect(rows.single.read<int>('planned_end'), 555);

    // 分节进度照旧置 done（回填不替代原有标记）。
    final List<LearningSectionProgress>? progress = await tester.runAsync(
      () => harness.container.read(
        learningSectionProgressProvider((
          planId: planId,
          materialId: _materialId,
        )).future,
      ),
    );
    expect(progress, isNotNull);
    expect(progress!.first.done, isTrue);

    await _flushTimers(tester);
  });
}