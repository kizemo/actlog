// apps/desktop/test/task60_project_domain_edit_test.dart
//
// Task 60 · 「既有项目的所属领域可改」+ 领域真源单一化（界面侧）。
//
// 数据层（纯 `test()`）钉四条：
//   T1：`setProjectDomain` 落库 ⇒ `domain` 变、`rev` 递增 1、`updatedAt` 前进，
//       `listProjects()` 回读同值；
//   T2：传空串 ⇒ 清除领域，统计里落「未分类」桶且**恒排最后**；
//   T3：写入后 `oplog` 里有 `entity_table = 'project'`、`entity_id = 该项目 id`、
//       payload 含 `domain` 字段（同步侧看不到就等于丢改动）；
//   T4：真源单一 —— `projectDomainKeys` 就是那 6 个 key、顺序固定；
//       `projectDomainLabel` 对它们给非空且互不相同的译名，空串 ⇒ 未分类文案，
//       未知 key ⇒ 原样返回 key。
//
// 界面层（`testWidgets`）钉三条（B22 起改为「组件级 + 页面负控」）：
//   T5（负控）：项目页卡片内不再有领域编辑行 —— 零 `ChipRow`、零「所属领域」
//       标签、零分布面板，且库里那行的 `domain` 一分不改；
//   T6（组件级）：未知 key 的项目 ⇒ 分布面板单独成桶、原样显示 key
//       （不吞成「未分类」）。面板已不在页面上，改为组件级直挂；
//   T7（负控）：清除领域只剩数据层路径（T2 直接传空串）—— 页面没有芯片可点，
//       两个项目的 `domain` 原样留在库里。
//
// 异常分支（60.4c 的另一半，`project_store.dart:503-506` 那道守卫）钉两条：
//   T8：**不存在**的项目 id ⇒ 抛 `MissingEntityException`（kind=project），且不留下项目行、不落 oplog；
//   T9：**已被软删**（`deleted_at != null`）的项目行 ⇒ 同样抛 `MissingEntityException`，
//       墓碑行原样不动（domain / rev / deleted_at 三列都不许被改写）。
//
// 口径是**真库 + 真界面**：内存 drift 库 + 真仓储，页面自己走 `_reload()`。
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

/// 内存真库 + 真仓储 + 真项目页。
final class _Harness {
  _Harness._(this.container, this.db, this.store);

  final ProviderContainer container;
  final FluxLogDatabase db;
  final ProjectStore store;

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'task60-domain-edit-test',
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
    return _Harness._(container, db, ProjectStore(repos));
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

/// 撑高测试面：表单 + 面板 + 甘特图 + 卡片在 800×600 下会被挤。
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

/// 组件级直挂分布面板：B22 起页面不再挂它，面板口径单独钉。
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
  group('数据层 · setProjectDomain', () {
    late FluxLogDatabase db;
    late ProjectStore store;

    setUp(() {
      db = openInMemoryFluxLogDatabase();
      store = ProjectStore(
        FluxLogRepositories(db, deviceId: 'task60-domain-edit-test'),
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('T1：落库后 rev +1、updatedAt 前进，listProjects() 回读新领域', () async {
      final String id = await store.createProject(name: 'x');
      final ProjectData before = await (db.select(
        db.project,
      )..where((t) => t.id.equals(id))).getSingle();
      expect(before.domain, '', reason: '不传 domain 的新项目落在未分类');

      // `nowMillis()` 是毫秒：跨过一个刻度，`updated_at` 才可能真的前进。
      await Future<void>.delayed(const Duration(milliseconds: 5));

      await store.setProjectDomain(projectId: id, domain: 'career');

      final ProjectData after = await (db.select(
        db.project,
      )..where((t) => t.id.equals(id))).getSingle();
      expect(after.domain, 'career', reason: '改的就是这一列');
      expect(
        after.rev,
        before.rev + 1,
        reason: '每次写业务列都要抬 rev：同步端靠它判新旧，漏抬会被旧记录覆盖回去',
      );
      expect(
        after.updatedAt,
        greaterThan(before.updatedAt),
        reason: 'updatedAt 必须前进，否则增量拉取看不出这次改动',
      );

      final List<ProjectRow> rows = await store.listProjects();
      expect(rows.single.domain, 'career', reason: '回读链路不许把 domain 丢掉');
    });

    test('T2：传空串 ⇒ 清除领域，统计落「未分类」桶且排最后', () async {
      final String id = await store.createProject(name: 'x', domain: 'career');
      await store.createProject(name: 'y', domain: 'family');

      await store.setProjectDomain(projectId: id, domain: '');

      final ProjectData row = await (db.select(
        db.project,
      )..where((t) => t.id.equals(id))).getSingle();
      expect(row.domain, '', reason: '空串就是「清除」，不是写 NULL 或哨兵值');

      final List<ProjectDomainStat> stats = projectDomainStats(
        await store.listProjects(),
      );
      expect(
        stats.map((ProjectDomainStat s) => s.domain).toList(),
        <String>['family', ''],
        reason: '空串桶即使与其它桶同数量也恒排最后',
      );
      expect(stats.last.count, 1);
    });

    test('T3：写入后 oplog 记到 project / 该项目 id / payload 含 domain', () async {
      final String id = await store.createProject(name: 'x');

      await store.setProjectDomain(projectId: id, domain: 'career');

      final int count =
          (await db
                  .customSelect(
                    "SELECT COUNT(*) AS c FROM oplog "
                    "WHERE entity_table = 'project' AND entity_id = '$id'",
                  )
                  .get())
              .first
              .read<int>('c');
      expect(
        count,
        2,
        reason: 'create 一条 + 改领域一条：一次业务写只许留一条痕，多一条就是重复记账',
      );

      // 最后那条必须是 upsert，且 payload（字段级 diff）里带 domain 与新值。
      final String payload =
          (await db
                  .customSelect(
                    'SELECT payload FROM oplog '
                    "WHERE entity_table = 'project' AND entity_id = '$id' "
                    'ORDER BY id DESC LIMIT 1',
                  )
                  .getSingle())
              .read<String>('payload');
      expect(
        payload,
        contains('"domain"'),
        reason: 'payload 里没有 domain ⇒ 同步端重放时收不到这次领域改动',
      );
      expect(
        payload,
        contains('"career"'),
        reason: 'payload 要带新值，不能只留字段名',
      );
    });

    test('T4（真源）：projectDomainKeys 固定 6 个 key，projectDomainLabel 全覆盖', () {
      final AppLocalizations t = AppLocalizations.zh;

      expect(
        projectDomainKeys,
        <String>['career', 'wealth', 'family', 'learning', 'social', 'health'],
        reason: 'key 清单的真源只有一处，顺序也是它定的',
      );

      final List<String> labels = projectDomainKeys
          .map((String key) => t.projectDomainLabel(key))
          .toList();
      expect(
        labels.where((String label) => label.isEmpty),
        isEmpty,
        reason: '六个 key 都必须有译名，缺一个就说明真源与 l10n 脱钩',
      );
      expect(
        labels.toSet().length,
        projectDomainKeys.length,
        reason: '六枚芯片的文案必须互不相同，否则用户点不出区别',
      );

      expect(
        t.projectDomainLabel(''),
        t.projectsDomainStatsUncategorized,
        reason: '空串 ⇒ 未分类文案（与统计面板同一句）',
      );
      expect(
        t.projectDomainLabel('legacy-x'),
        'legacy-x',
        reason: '未知 key 原样返回：它不是未分类，不许被吞成一句通用文案',
      );
    });

    test('T8（60.4c）：不存在的项目 id ⇒ 抛 MissingEntityException，且不落任何写入', () async {
      // 不建这行：守卫的「project == null」半边只有这条能撞到。
      const String missingId = 'task60-missing-project';

      await expectLater(
        store.setProjectDomain(projectId: missingId, domain: 'career'),
        throwsA(
          isA<MissingEntityException>()
              .having(
                (MissingEntityException e) => e.kind,
                'kind',
                MissingEntityException.projectKind,
              )
              .having((MissingEntityException e) => e.id, 'id', missingId),
        ),
        reason: '项目不存在时必须抛错，不许静默当成功（否则调用方以为改成了）',
      );

      final List<ProjectData> rows =
          await (db.select(db.project)
                ..where((t) => t.id.equals(missingId)))
              .get();
      expect(rows, isEmpty, reason: '被拒的写不许凭空造出一行项目');

      final int oplogCount =
          (await db
                  .customSelect(
                    "SELECT COUNT(*) AS c FROM oplog "
                    "WHERE entity_table = 'project' AND entity_id = '$missingId'",
                  )
                  .get())
              .first
              .read<int>('c');
      expect(oplogCount, 0, reason: '守卫在写之前就抛：oplog 里一条痕都不该有');
    });

    test('T9（60.4c）：已软删的项目行 ⇒ 同样抛 MissingEntityException，墓碑行原样不动', () async {
      final String id = await store.createProject(name: '甲', domain: 'career');
      final ProjectData before =
          await (db.select(db.project)..where((t) => t.id.equals(id))).getSingle();

      // 项目表既没有仓储层、也没有 `deleteProject` 之类的 API（全仓搜索零命中），
      // 写入通道只有 `repos.oplog.writeWithOplog`（`project_store.dart:4-8` 的口径）
      // ⇒ 墓碑按同一套账本规矩造：业务行与 delete 记录同事务，payload 记
      // `{"deleted_at": <ms>}`。
      const int tombstoneAt = 1762041600000;
      await store.repos.oplog.writeWithOplog<void>(
        table: TableNames.project,
        id: id,
        isDelete: true,
        deletedAt: tombstoneAt,
        write: () => db.customStatement(
          'UPDATE project SET deleted_at = ?, updated_at = ?, rev = ? '
          'WHERE id = ?',
          <Object?>[tombstoneAt, tombstoneAt, before.rev + 1, id],
        ),
      );

      final ProjectData tomb =
          await (db.select(db.project)..where((t) => t.id.equals(id))).getSingle();
      expect(
        tomb.deletedAt,
        tombstoneAt,
        reason: '前提：造出来的必须是墓碑行 —— 否则 T9 撞的是「不存在」那一半，会假绿',
      );
      expect(
        await store.listProjects(),
        isEmpty,
        reason: '墓碑行不出现在列表里但行还在：这是「已删除」与「不存在」的分界',
      );

      await expectLater(
        store.setProjectDomain(projectId: id, domain: 'family'),
        throwsA(
          isA<MissingEntityException>()
              .having(
                (MissingEntityException e) => e.kind,
                'kind',
                MissingEntityException.projectKind,
              )
              .having((MissingEntityException e) => e.id, 'id', id),
        ),
        reason: '已删项目改领域必须抛错，不许把墓碑行复活',
      );

      final ProjectData after =
          await (db.select(db.project)..where((t) => t.id.equals(id))).getSingle();
      expect(after.domain, 'career', reason: '守卫先抛 ⇒ 领域列不许被改写');
      expect(
        after.rev,
        tomb.rev,
        reason: '被拒的写不许抬 rev：抬了就等于告诉同步端「这一行变了」',
      );
      expect(after.deletedAt, tombstoneAt, reason: '墓碑时刻也不许被顺手清掉');

      final int oplogCount =
          (await db
                  .customSelect(
                    "SELECT COUNT(*) AS c FROM oplog "
                    "WHERE entity_table = 'project' AND entity_id = '$id'",
                  )
                  .get())
              .first
              .read<int>('c');
      expect(
        oplogCount,
        2,
        reason: 'create 一条 + 墓碑一条；被拒的改领域不许落第三条账',
      );
    });
  });

  group('界面层 · 卡片内的领域编辑', () {
    testWidgets('T5（负控）：B22 起卡片内不再有领域编辑行', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      await harness.store.createProject(name: '甲');
      await harness.mount(tester);
      await _settle(tester);

      final AppLocalizations t = AppLocalizations.zh;

      // 自证页面真渲染（否则下面全是「什么都没画」的假绿）。
      expect(find.text('甲'), findsWidgets, reason: '项目卡片已渲染，负控才有意义');

      // B22 契约：下线领域面板与领域编辑 ⇒ 页面上没有任何芯片 / 领域行 / 面板。
      expect(
        find.byType(ChipRow),
        findsNothing,
        reason: '卡片内联的领域编辑行已下线（连表单那一排也没有了）',
      );
      expect(find.text(t.projectsDomainFieldLabel), findsNothing);
      expect(find.text(t.projectsDomainStatsTitle), findsNothing);
      expect(find.byType(ProjectDomainStatsPanel), findsNothing);

      // 界面没有入口 ⇒ 库里的值一分不改（改领域只剩数据层 T1/T2 两条路）。
      final List<ProjectRow> rows =
          await tester.runAsync(() => harness.store.listProjects()) ??
          const <ProjectRow>[];
      expect(rows, hasLength(1));
      expect(rows.single.domain, '', reason: '没有芯片可点 ⇒ domain 保持空串');
    });

    testWidgets('T6（组件级）：未知 key ⇒ 面板单独成桶并原样显示 key', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      // 6 个固定 key 之外的取值（同步进来的历史 key 就长这样）。
      await harness.store.createProject(name: '甲', domain: 'legacy-y');
      final List<ProjectRow> rows =
          await tester.runAsync(() => harness.store.listProjects()) ??
          const <ProjectRow>[];
      await _mountPanel(tester, rows);

      final AppLocalizations t = AppLocalizations.zh;
      final Finder panel = find.byType(ProjectDomainStatsPanel);
      expect(panel, findsOneWidget);

      expect(
        find.descendant(of: panel, matching: find.text('legacy-y')),
        findsOneWidget,
        reason: '未知 key 必须原样当文本显示（不猜译名、不丢信息）',
      );
      expect(
        find.descendant(
          of: panel,
          matching: find.text(t.projectsDomainStatsUncategorized),
        ),
        findsNothing,
        reason: '未知 key ≠ 未分类：两者被并桶就意味着信息丢失',
      );
    });

    testWidgets('T7（负控）：清除领域只剩数据层路径，页面无芯片可点', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      // 两个项目：甲是未分类，乙留在 family。B22 之后页面上没有任何入口能
      // 改它们 —— 这条用例钉的就是「界面侧没有第二条写路径」。
      await harness.store.createProject(name: '甲');
      await harness.store.createProject(name: '乙', domain: 'family');
      await harness.mount(tester);
      await _settle(tester);

      final AppLocalizations t = AppLocalizations.zh;

      // 自证页面真渲染（两张卡都在）。
      expect(find.text('甲'), findsWidgets);
      expect(find.text('乙'), findsWidgets);

      // 没有芯片 ⇒ 既点不出「改成事业」，也点不出「再点一次清除」。
      expect(
        find.byType(ChipRow),
        findsNothing,
        reason: 'B22 下线卡片内联领域编辑 ⇒ 清除领域的界面路径不存在',
      );
      expect(find.text(t.projectsDomainCareer), findsNothing);

      final List<ProjectRow> rows =
          await tester.runAsync(() => harness.store.listProjects()) ??
          const <ProjectRow>[];
      expect(rows, hasLength(2), reason: '页面渲染不该写库');
      expect(
        rows.firstWhere((ProjectRow p) => p.name == '甲').domain,
        '',
        reason: '甲仍是未分类',
      );
      expect(
        rows.firstWhere((ProjectRow p) => p.name == '乙').domain,
        'family',
        reason: '乙仍是 family —— 没有被界面「顺手」改写',
      );

      // 清除领域的真路径仍在数据层：`setProjectDomain(domain: '')`（本文件 T2）。
    });
  });
}