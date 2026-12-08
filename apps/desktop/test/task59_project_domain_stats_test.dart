// apps/desktop/test/task59_project_domain_stats_test.dart
//
// Task 59 · 项目页「领域分布」面板 + 新建项目的「所属领域」。
//
// **B22 变更（`docs/b22-projects-plan.md`）**：项目页只保留「甘特图 + 项目/任务
// 起止日期」，领域分布面板与新建表单的领域芯片**整体下线**。因此界面层拆成两半：
//   · 面板**组件自身**的口径仍然成立（W1/W4/W5/W5b）—— 改成组件级直挂，
//     不经过项目页，钉住「纯展示组件」的行为，将来复用时不至于失守；
//   · 项目页**零领域 UI** 是新的硬约束（W2/W3/W6/W7）—— 负控，先自证页面
//     真渲染，再断言零芯片 / 零领域行 / 零面板。
//
// 数据层（纯 `test()`）钉七条（B22 未动）：
//   D1：空列表 ⇒ 空统计（不是「一个未分类桶」）；
//   D2：分桶计数与 ratio 正确（2×career + 1×learning ⇒ 2/3、1/3）；
//   D3：排序 = 数量降序 → 同数按 key 字典序升序；
//   D4：未分类（空串）**恒排最后**，哪怕它是最大桶；
//   D5：未知 key 单独成桶（照实统计，不猜译名、不丢弃）；
//   D6：写链贯通 —— `createProject(domain:)` 落库，`listProjects()` 原样回读；
//   D7：oplog payload 的字段级 diff 里记着 `domain`（同步侧看不到就等于丢改动）。
//
// 口径：数据层与写链用**真库**，面板用组件级直挂，项目页负控用真库 + 真页面。
import 'package:fluxlog/src/data/project_domain_stats.dart';
import 'package:fluxlog/src/data/project_store.dart';
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/l10n/l10n_scope.dart';
import 'package:fluxlog/src/pages/projects_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/widgets/chip_row.dart';
import 'package:fluxlog/src/widgets/project_domain_stats_panel.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

const String _today = '2026-11-09';

/// 造一行 `ProjectRow`（只填统计用得上的字段）。
ProjectRow _project(String id, String domain) => ProjectRow(
  id: id,
  name: id,
  goal: '',
  startDate: null,
  endDate: null,
  status: 'active',
  milestones: const <MilestoneRow>[],
  domain: domain,
);

/// 内存真库 + 真仓储 + 真项目页。
final class _Harness {
  _Harness._(this.container, this.repos, this.store);

  final ProviderContainer container;
  final FluxLogRepositories repos;
  final ProjectStore store;

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'task59-domain-stats-test',
    );
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
        selectedDateProvider.overrideWith((ref) => _today),
      ],
    );
    // LIFO ⇒ 先 dispose 容器、再 db.close。
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(container, repos, ProjectStore(repos));
  }

  /// 项目页是内容体，Scaffold 由调用方给。
  Future<void> mount(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: L10nScope(
          localizations: AppLocalizations.zh,
          child: const MaterialApp(home: Scaffold(body: ProjectsPage())),
        ),
      ),
    );
  }
}

/// 撑高测试面：新建表单 + 甘特图 + 项目卡在 800×600 下会被挤。
void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 等真库流回来（禁用 `pumpAndSettle`：drift 流会挂到超时）。
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 30));
  }
}

/// 按提示文案找输入框（项目页的输入框没有 key）。
Finder _fieldByHint(String hint) => find.byWidgetPredicate(
  (Widget w) => w is TextField && w.decoration?.hintText == hint,
  description: 'TextField(hint: $hint)',
);

/// 组件级直挂分布面板：口径与页面接线无关，只钉「纯展示」的行为。
Future<void> _mountPanel(WidgetTester tester, List<ProjectRow> rows) async {
  final AppLocalizations t = AppLocalizations.zh;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ProjectDomainStatsPanel(
          title: t.projectsDomainStatsTitle,
          stats: projectDomainStats(rows),
          labelOf: t.projectDomainLabel,
          countText: t.projectsDomainStatsCount,
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  group('数据层 · projectDomainStats', () {
    test('D1：空列表 ⇒ 空统计', () {
      final List<ProjectDomainStat> stats = projectDomainStats(
        const <ProjectRow>[],
      );
      expect(stats, isEmpty, reason: '没有项目就没有分布，不许凭空造一个空桶');
    });

    test('D2：分桶计数与 ratio 正确', () {
      final List<ProjectDomainStat> stats = projectDomainStats(<ProjectRow>[
        _project('a', 'career'),
        _project('b', 'career'),
        _project('c', 'learning'),
      ]);
      expect(stats.length, 2, reason: '两个领域 ⇒ 两个桶');
      expect(stats.first.domain, 'career');
      expect(stats.first.count, 2);
      expect(
        stats.first.ratio,
        closeTo(2 / 3, 1e-9),
        reason: 'ratio = count / 项目总数',
      );
      expect(stats.last.domain, 'learning');
      expect(stats.last.count, 1);
      expect(stats.last.ratio, closeTo(1 / 3, 1e-9));
    });

    test('D3：数量降序；数量相同时按 key 字典序升序', () {
      final List<ProjectDomainStat> stats = projectDomainStats(<ProjectRow>[
        _project('a', 'learning'),
        _project('b', 'family'),
        _project('c', 'career'),
        _project('d', 'career'),
        _project('e', 'family'),
      ]);
      expect(stats.map((ProjectDomainStat s) => s.domain).toList(), <String>[
        'career',
        'family',
        'learning',
      ], reason: 'career / family 同为 2 ⇒ 字典序 career 在前');
      expect(stats.map((ProjectDomainStat s) => s.count).toList(), <int>[
        2,
        2,
        1,
      ]);
    });

    test('D4：未分类（空串）恒排最后，哪怕它是最大桶', () {
      final List<ProjectDomainStat> stats = projectDomainStats(<ProjectRow>[
        _project('a', ''),
        _project('b', ''),
        _project('c', ''),
        _project('d', 'career'),
      ]);
      expect(stats.map((ProjectDomainStat s) => s.domain).toList(), <String>[
        'career',
        '',
      ], reason: '空串桶数量最多也必须沉底，不能按数量排到第一');
      expect(stats.last.count, 3);
    });

    test('D5：未知 key 照实单独成桶（不猜译名、不丢弃）', () {
      final List<ProjectDomainStat> stats = projectDomainStats(<ProjectRow>[
        _project('a', 'weird-key'),
        _project('b', 'career'),
      ]);
      final ProjectDomainStat weird = stats.firstWhere(
        (ProjectDomainStat s) => s.domain == 'weird-key',
      );
      expect(weird.count, 1, reason: '未知 key 也占一桶，绝不能并进未分类');
      expect(weird.ratio, closeTo(0.5, 1e-9));
      expect(stats.length, 2);
    });
  });

  group('数据层 · 写链', () {
    late FluxLogDatabase db;
    late ProjectStore store;

    setUp(() {
      db = openInMemoryFluxLogDatabase();
      store = ProjectStore(
        FluxLogRepositories(db, deviceId: 'task59-domain-write-test'),
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('D6：createProject(domain:) 落库，listProjects() 原样回读', () async {
      final String id = await store.createProject(name: 'x', domain: 'career');

      final List<ProjectData> rows = await db.select(db.project).get();
      expect(rows.length, 1);
      expect(rows.single.id, id);
      expect(rows.single.domain, 'career', reason: '写库那行的 domain 必须是所选 key');

      final ProjectRow read = (await store.listProjects()).single;
      expect(read.domain, 'career', reason: '回读链路不许把 domain 丢掉');
    });

    test('D7：createProject(domain:) 的 oplog payload 记到 domain', () async {
      final String id = await store.createProject(name: 'x', domain: 'career');

      // oplog 的 payload 是字段级 diff（`{"domain": ..., ...}`），同步侧只按
      // diff 重放；口径照 `packages/core_data/test/plan_item_detail_test.dart:65-74`。
      final int hits =
          (await db
                  .customSelect(
                    "SELECT COUNT(*) AS c FROM oplog WHERE entity_id = '$id' "
                    "AND op = 'upsert' AND payload LIKE '%\"domain\"%'",
                  )
                  .get())
              .first
              .read<int>('c');
      expect(hits, 1, reason: '新建项目没把 domain 记进 oplog ⇒ 同步端永远收不到领域');
    });
  });

  group('界面层 · 分布面板组件（组件级直挂）', () {
    testWidgets('W1：面板渲染标题、本地化标签与「N 个项目」', (WidgetTester tester) async {
      await _mountPanel(tester, <ProjectRow>[
        _project('a', 'career'),
        _project('b', 'career'),
        _project('c', 'learning'),
      ]);

      final AppLocalizations t = AppLocalizations.zh;
      final Finder panel = find.byType(ProjectDomainStatsPanel);
      expect(panel, findsOneWidget);

      expect(
        find.descendant(
          of: panel,
          matching: find.text(t.projectsDomainStatsTitle),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: panel, matching: find.text(t.projectsDomainCareer)),
        findsOneWidget,
        reason: 'career 桶要显示本地化标签（不是原样 key）',
      );
      expect(
        find.descendant(
          of: panel,
          matching: find.text(t.projectsDomainLearning),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: panel,
          matching: find.text(
            t.projectsDomainStatsCount.replaceAll('{n}', '2'),
          ),
        ),
        findsOneWidget,
        reason: '2 个 career 项目',
      );
      expect(
        find.descendant(
          of: panel,
          matching: find.text(
            t.projectsDomainStatsCount.replaceAll('{n}', '1'),
          ),
        ),
        findsOneWidget,
        reason: '1 个 learning 项目',
      );
    });

    testWidgets('W4：比例条长度严格正比于 ratio（2:1 ⇒ 2:1）', (WidgetTester tester) async {
      await _mountPanel(tester, <ProjectRow>[
        _project('a', 'career'),
        _project('b', 'career'),
        _project('c', 'learning'),
      ]);

      final Finder careerTrack = find.byKey(
        ProjectDomainStatsPanel.barTrackKey('career'),
      );
      final Finder careerFill = find.byKey(
        ProjectDomainStatsPanel.barFillKey('career'),
      );
      final Finder learningFill = find.byKey(
        ProjectDomainStatsPanel.barFillKey('learning'),
      );
      expect(careerTrack, findsOneWidget);
      expect(careerFill, findsOneWidget);
      expect(learningFill, findsOneWidget);

      final double track = tester.getSize(careerTrack).width;
      final double career = tester.getSize(careerFill).width;
      final double learning = tester.getSize(learningFill).width;

      expect(track, greaterThan(0));
      expect(
        career,
        closeTo(track * 2 / 3, 1.0),
        reason: '2/3 的桶 ⇒ 条长 = 轨道宽 × 2/3',
      );
      expect(
        learning,
        closeTo(track / 3, 1.0),
        reason: '1/3 的桶 ⇒ 条长 = 轨道宽 × 1/3',
      );
      expect(
        career / learning,
        closeTo(2.0, 0.05),
        reason: '条长之比必须等于 ratio 之比',
      );
    });

    testWidgets('W5：未知领域 key 原样显示，不被吞成「未分类」', (WidgetTester tester) async {
      // 6 个固定 key 之外的取值（同步进来的历史 key 就长这样）。
      await _mountPanel(tester, <ProjectRow>[_project('a', 'legacy-x')]);

      final AppLocalizations t = AppLocalizations.zh;
      final Finder panel = find.byType(ProjectDomainStatsPanel);
      expect(panel, findsOneWidget);

      expect(
        find.descendant(of: panel, matching: find.text('legacy-x')),
        findsOneWidget,
        reason: '未知 key 必须原样当文本显示（不猜译名、不丢信息）',
      );
      expect(
        find.descendant(
          of: panel,
          matching: find.text(t.projectsDomainStatsUncategorized),
        ),
        findsNothing,
        reason:
            '未知 key ≠ 未分类：`projectDomainLabel` 的 `default: return key` '
            '若被改成返回未分类文案，这条会挂',
      );
    });

    testWidgets('W5b：空串 domain ⇒ 面板显示「未分类」，不借用「未设置」', (
      WidgetTester tester,
    ) async {
      // 不传 domain ⇒ 默认空串 = 未分类。
      await _mountPanel(tester, <ProjectRow>[_project('a', '')]);

      final AppLocalizations t = AppLocalizations.zh;
      final Finder panel = find.byType(ProjectDomainStatsPanel);
      expect(panel, findsOneWidget);

      expect(
        find.descendant(
          of: panel,
          matching: find.text(t.projectsDomainStatsUncategorized),
        ),
        findsOneWidget,
        reason: '空串桶就是未分类桶',
      );
      expect(
        find.descendant(of: panel, matching: find.text(t.projectsDomainUnset)),
        findsNothing,
        reason: '「未设置」是表单占位文案，面板里出现说明标签接线串了',
      );
    });
  });

  group('界面层 · 项目页零领域 UI（B22 负控）', () {
    testWidgets('W2（负控）：项目页零面板、零芯片', (WidgetTester tester) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      await harness.mount(tester);
      await _settle(tester);

      // 自证页面真渲染：新建表单在（按提示文案找得到输入框）。
      expect(
        _fieldByHint(AppLocalizations.zh.projectsNameHint),
        findsOneWidget,
        reason: '项目页已渲染，负控才有意义',
      );

      expect(
        find.byType(ProjectDomainStatsPanel),
        findsNothing,
        reason: 'B22 起项目页不画分布面板',
      );
      expect(
        find.byType(ChipRow),
        findsNothing,
        reason: 'B22 起项目页没有任何芯片（表单领域选择与卡片内联编辑都下线）',
      );
    });

    testWidgets('W3（负控）：没有领域可选 ⇒ 新项目 domain 落空串', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      await harness.mount(tester);
      await _settle(tester);

      final AppLocalizations t = AppLocalizations.zh;
      expect(find.byType(ChipRow), findsNothing, reason: '没有芯片可选');

      await tester.enterText(_fieldByHint(t.projectsNameHint), '甲');
      await tester.pump();
      await tester.tap(find.text(t.projectsNewProjectAction));
      await _settle(tester);

      final List<ProjectRow> rows =
          await tester.runAsync(() => harness.store.listProjects()) ??
          const <ProjectRow>[];
      expect(rows, hasLength(1), reason: '提交后应落一个新项目');
      expect(
        rows.single.domain,
        '',
        reason: '界面已无领域入口 ⇒ 只能落默认空串（未分类）',
      );
    });

    testWidgets('W6（负控）：库里有未知 key 的项目 ⇒ 页面零领域文案', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      // 6 个固定 key 之外的取值（同步进来的历史 key 就长这样）。
      await harness.store.createProject(name: '甲', domain: 'legacy-x');
      await harness.mount(tester);
      await _settle(tester);

      final AppLocalizations t = AppLocalizations.zh;

      // 自证页面真渲染（项目名进了卡片）。
      expect(find.text('甲'), findsWidgets, reason: '项目卡已渲染，负控才有意义');

      expect(
        find.text(t.projectsDomainFieldLabel),
        findsNothing,
        reason: '「所属领域」这一行在 B22 已下线',
      );
      expect(find.text(t.projectsDomainStatsTitle), findsNothing);
      expect(
        find.text('legacy-x'),
        findsNothing,
        reason: '历史 key 不该再被渲染成领域文案',
      );
      expect(find.byType(ChipRow), findsNothing);
      expect(find.byType(ProjectDomainStatsPanel), findsNothing);
    });

    testWidgets('W7（负控 + 真源）：页面零芯片；key 清单与译名由数据层单点给', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      await harness.store.createProject(name: '甲');
      await harness.mount(tester);
      await _settle(tester);

      final AppLocalizations t = AppLocalizations.zh;

      // 旧 W7 钉的是「页面芯片 vs 数据层 key 清单」两处真源。B22 把页面芯片
      // 那一侧整个删了 ⇒ 这里只钉「页面零芯片」+「数据层单点仍然自洽」，
      // 两边合成一条不会再漂的约束。
      expect(find.byType(ChipRow), findsNothing, reason: '页面没有第二处领域真源');

      const Set<String> expectedKeys = <String>{
        'career',
        'wealth',
        'family',
        'learning',
        'social',
        'health',
      };
      expect(
        projectDomainKeys.toSet(),
        expectedKeys,
        reason: 'projectDomainKeys 必须仍是这 6 个 key（数据层真源）',
      );

      final Set<String> labels = <String>{};
      for (final String key in projectDomainKeys) {
        final String label = t.projectDomainLabel(key);
        expect(
          label,
          isNotEmpty,
          reason: '每个固定 key 都要有本地化译名（漏一个就会显示空标签）',
        );
        expect(
          label,
          isNot(key),
          reason: '固定 key 不许原样当译名返回（那就是漏映射）',
        );
        labels.add(label);
      }
      expect(
        labels,
        hasLength(projectDomainKeys.length),
        reason: '6 个译名必须互不相同',
      );

      expect(
        t.projectDomainLabel(''),
        t.projectsDomainStatsUncategorized,
        reason: '空串 ⇒ 未分类文案',
      );
      expect(
        t.projectDomainLabel('legacy-x'),
        'legacy-x',
        reason: '未知 key 原样返回（不猜译名、不吞成未分类）',
      );
    });
  });
}