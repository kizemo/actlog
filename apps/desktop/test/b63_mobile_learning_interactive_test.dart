// apps/desktop/test/b63_mobile_learning_interactive_test.dart
//
// B63 W4 判别性测试：学习页交互版（A 段六项）。
//
// 锁六件事：
//  1. **A6 手机端自产数据**：新建「资料（标题＋来源 URL）＋分节＋计划」⇒ 分类 /
//     资料 / 分节 / 计划四样都落库，界面出现计划卡；
//  2. **A1 开始学习**：开始 → 停止 ⇒ 时长**真实写库**（`plan_item` 回填行 +
//     `learning_session` 已学日程），学习页统计与库回读一致；
//  3. **A2 回填**：为**指定日期**补记 ⇒ 落库同一处（该日的回填行 + 该日的已学
//     日程），今天**没有**多出行（证明写的是指定日期，不是今天）；
//  4. **A3 收藏**：收藏 / 取消收藏 ⇒ 落库、收藏栏可见；
//  5. **A4 下载落盘**：真文件在盘上、**`.part` 不残留**、已下载栏可见；
//  6. **A5 阅读器**：点目录项打开**该分节**的正文；没有正文来源时显示
//     `summary` ＋ 来源链接（不空白、不假内容）。
// 另外：空态（无计划时也有新建入口）、200% 字号全程无 overflow。
//
// 判别性（把判据反向实现，对应用例必红）：
//  * 时长只写界面不写库 ⇒ 用例 2 / 3 红；
//  * 下载不落盘 / 残留 `.part` ⇒ 用例 5 红；
//  * 阅读器不按分节定位（永远给全文）⇒ 用例 6 红；
//  * 新建资料丢掉来源 URL ⇒ 用例 1 红；
//  * 收藏只写界面 ⇒ 用例 4 红。
//
// 夹具照抄 `b63_mobile_learning_test.dart`：内存 drift 库 + ProviderContainer
// 覆盖 + 真 `LearningRepository`；禁用 `pumpAndSettle`（drift 活流会挂到超时）。
import 'dart:convert';
import 'dart:io';

import 'package:fluxlog/src/data/learning_store.dart';
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/l10n/l10n_scope.dart';
import 'package:fluxlog/src/mobile/mobile_home.dart';
import 'package:fluxlog/src/mobile/mobile_learning_download_service.dart';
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
import 'package:path/path.dart' as p;

/// 固定「今天」= 2026-12-05（周六）。
const String _today = '2026-12-05';

class _Harness {
  _Harness({
    required this.db,
    required this.repos,
    required this.downloadRoot,
  });

  final FluxLogDatabase db;
  final FluxLogRepositories repos;
  final Directory downloadRoot;
  late final ProviderContainer container;

  /// 假时钟（学习计时用；`learningStudyClockProvider` 覆盖成它）。
  DateTime now = DateTime.parse('2026-12-05T10:00:00');

  /// 下载通道返回的字节（注入点：绕开 flutter_test 的 400 假客户端）。
  List<int> fetchBytes = utf8.encode('# W4 正文\n\n## W4 第 1 节\n\n第一段正文\n');

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b63-w4-interactive-test',
    );
    final Directory root = Directory.systemTemp.createTempSync('b63_w4_downloads');
    final _Harness harness = _Harness(
      db: db,
      repos: repos,
      downloadRoot: root,
    );
    harness.container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        repositoriesProvider.overrideWithValue(repos),
        todayProvider.overrideWithValue(_today),
        learningStudyClockProvider.overrideWithValue(() => harness.now),
        mobileLearningDownloadRootProvider.overrideWith((Ref ref) async => root),
        mobileLearningFetchProvider.overrideWithValue(
          (Uri uri) async => harness.fetchBytes,
        ),
      ],
    );
    addTearDown(db.close);
    addTearDown(harness.container.dispose);
    addTearDown(() {
      try {
        if (root.existsSync()) {
          root.deleteSync(recursive: true);
        }
      } on Object {
        // 临时目录清理失败不掩盖用例本身的结论（Windows 上句柄可能还没释放）。
      }
    });
    return harness;
  }
}

class _Seed {
  const _Seed({
    required this.planId,
    required this.materialId,
    required this.sectionIds,
    required this.sectionTitles,
  });

  final String planId;
  final String materialId;
  final List<String> sectionIds;
  final List<String> sectionTitles;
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

/// 下载根目录下的全部文件（根目录不存在 ⇒ 空列表）。
List<File> _downloadedFiles(_Harness harness) {
  if (!harness.downloadRoot.existsSync()) {
    return const <File>[];
  }
  return harness.downloadRoot
      .listSync(recursive: true)
      .whereType<File>()
      .toList();
}

/// 轮询等一个条件成立。
///
/// 真异步 I/O（写盘、写库）不靠 `pump` 推进 ⇒ 必须给真实时间，
/// 否则会在下载落定前就断言（`.part` 还在盘上）。
Future<bool> _waitUntil(
  WidgetTester tester,
  bool Function() condition, {
  int tries = 60,
}) async {
  for (int i = 0; i < tries; i++) {
    if (condition()) {
      return true;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  return condition();
}

/// 轮询等一个**异步**探针返回非空（写库 / 读盘都是真异步，落在文件写完之后）。
Future<T?> _waitForValue<T>(
  WidgetTester tester,
  Future<T?> Function() probe, {
  int tries = 60,
}) async {
  for (int i = 0; i < tries; i++) {
    final T? value = await tester.runAsync<T?>(probe);
    if (value != null) {
      return value;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  return null;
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

/// 造一份真库资料 + 计划，并把本周日程排出来。
Future<_Seed> _seedLearning(
  WidgetTester tester,
  _Harness harness, {
  String? sourceUrl,
  String? summary,
  List<String>? sectionTitles,
}) async {
  final _Seed? seed = await tester.runAsync<_Seed>(() async {
    final LearningRepository repo = harness.repos.learning;
    final String categoryId = await repo.upsertCategory(name: 'B63 W4 分类');
    final String materialId = await repo.upsertMaterial(
      categoryId: categoryId,
      title: 'B63 W4 学习资料',
      source: sourceUrl,
      summary: summary,
    );
    final List<String> titles = sectionTitles ??
        <String>[for (int i = 1; i <= 8; i++) '第 $i 节'];
    await repo.replaceSections(
      materialId,
      <LearningSectionDraft>[
        for (final String title in titles)
          LearningSectionDraft(title: title, minutes: 15),
      ],
    );
    final String planId = await repo.createPlan(
      materialId: materialId,
      weekdayMask: WeekdayMask.all,
      dailyMinutes: 30,
      startDay: _today,
    );
    // **不**调 `ensureWeek`：排课会把「分节全被消费」的计划置 `done`，而学习页
    // 只列 `active` 计划 ⇒ 计划卡会当场消失（与 A6 建表单同因，见表单文件头）。
    final List<LearningSectionData> sections =
        await repo.watchSections(materialId).first;
    return _Seed(
      planId: planId,
      materialId: materialId,
      sectionIds: sections.map((LearningSectionData s) => s.id).toList(),
      sectionTitles: sections.map((LearningSectionData s) => s.title).toList(),
    );
  });
  return seed!;
}

/// 打开学习页并展开某个计划的分节弹层。
Future<void> _openPlanSheet(
  WidgetTester tester,
  _Harness harness,
  String planId,
) async {
  await _pumpHome(tester, harness);
  await _settle(tester);
  await _tapKey(tester, 'mobile-tab-learning');
  await _settle(tester);
  await _tapKey(tester, 'mobile-learning-plan-$planId');
  await _settleRoute(tester);
  await _settle(tester);
}

void main() {
  group('B63 W4 学习页交互', () {
    testWidgets('A6 手机端自产资料：标题＋来源 URL＋分节＋计划都落库', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();

      await _pumpHome(tester, harness);
      await _settle(tester);
      await _tapKey(tester, 'mobile-tab-learning');
      await _settle(tester);

      await _tapKey(tester, 'mobile-learning-new-material');
      await _settleRoute(tester);
      await _settle(tester);

      await tester.enterText(_key('mobile-learning-material-category'), 'W4 手机分类');
      await tester.enterText(_key('mobile-learning-material-name'), 'W4 手机自产资料');
      await tester.enterText(
        _key('mobile-learning-material-url'),
        'https://example.com/w4.md',
      );
      await tester.enterText(
        _key('mobile-learning-material-section-title-0'),
        'W4 第 1 节',
      );
      await tester.enterText(
        _key('mobile-learning-material-section-minutes-0'),
        '20',
      );
      await tester.enterText(
        _key('mobile-learning-material-section-title-1'),
        'W4 第 2 节',
      );
      await tester.enterText(
        _key('mobile-learning-material-section-minutes-1'),
        '20',
      );
      await tester.enterText(_key('mobile-learning-material-daily'), '40');
      await _tapKey(tester, 'mobile-learning-material-save');
      await _settleRoute(tester);
      await _settle(tester);

      // 库回读：资料（含来源 URL）+ 分节 + 计划。
      final List<LearningMaterialData>? materials = await tester.runAsync(
        () => harness.repos.learning.watchMaterials().first,
      );
      final LearningMaterialData material = materials!.firstWhere(
        (LearningMaterialData m) => m.title == 'W4 手机自产资料',
      );
      expect(material.source, 'https://example.com/w4.md');
      expect(material.categoryId, isNotEmpty);
      final List<LearningSectionData>? sections = await tester.runAsync(
        () => harness.repos.learning.watchSections(material.id).first,
      );
      expect(
        sections!.map((LearningSectionData s) => s.title).toList(),
        <String>['W4 第 1 节', 'W4 第 2 节'],
      );
      expect(
        sections.map((LearningSectionData s) => s.minutes).toList(),
        <int>[20, 20],
      );
      final List<LearningPlanData>? plans = await tester.runAsync(
        () => harness.repos.learning.watchActivePlans().first,
      );
      expect(
        plans!.any((LearningPlanData p) => p.materialId == material.id),
        isTrue,
      );
      // 界面：计划卡出现（材料标题）。
      expect(find.text('W4 手机自产资料'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('A1 开始学习 → 停止 ⇒ 时长真实写库，学习页统计同步', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      final _Seed seed = await _seedLearning(tester, harness);
      await _openPlanSheet(tester, harness, seed.planId);

      final String sectionId = seed.sectionIds.first;
      await _tapKey(tester, 'mobile-learning-start-$sectionId');
      await _settleRoute(tester);
      await _settle(tester);
      expect(_key('mobile-learning-study-start'), findsOneWidget);

      // 先按「开始」⇒ 弹层换成「停止」；再让假时钟真走 20 分钟。
      await _tapKey(tester, 'mobile-learning-study-start');
      await _settle(tester);
      expect(_key('mobile-learning-study-stop'), findsOneWidget);
      harness.now = harness.now.add(const Duration(minutes: 20));
      await tester.pump(const Duration(seconds: 1));
      await _tapKey(tester, 'mobile-learning-study-stop');
      await _settle(tester);
      await _settle(tester);
      expect(_key('mobile-learning-session-result'), findsOneWidget);

      // 库回读：今天的回填行（今日页可见）+ 该节已学（学习页可见）。
      final List<PlanItemData>? items = await tester.runAsync(
        () => harness.repos.planItem.listByDate(_today),
      );
      expect(
        items!.where((PlanItemData i) => (i.originRef ?? '').startsWith('learning:')),
        isNotEmpty,
      );
      final List<LearningSectionProgress>? progress = await tester.runAsync(
        () => harness.repos.learning
            .watchSectionProgress(seed.planId, seed.materialId)
            .first,
      );
      expect(
        progress!
            .firstWhere((LearningSectionProgress s) => s.sectionId == sectionId)
            .done,
        isTrue,
      );

      // 关掉两层弹层后，学习页统计必须是库里的真值。
      await _tapKey(tester, 'mobile-learning-session-close');
      await _settleRoute(tester);
      await _settle(tester);
      await _tapKey(tester, 'mobile-learning-close');
      await _settleRoute(tester);
      await _settle(tester);
      final AppLocalizations t = AppLocalizations.forLanguage(AppLanguage.zh);
      expect(find.text(t.mobileLearningMinutesValue(15)), findsOneWidget);
      expect(find.text(t.mobileLearningCountValue(1)), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('A2 回填指定日期 ⇒ 落库同一处，今天不多出行', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      final _Seed seed = await _seedLearning(tester, harness);
      await _openPlanSheet(tester, harness, seed.planId);

      await _tapKey(tester, 'mobile-learning-backfill');
      await _settleRoute(tester);
      await _settle(tester);
      expect(_key('mobile-learning-backfill-save'), findsOneWidget);

      // 日期选择器：挑 12 月 4 日（**不是**今天）。
      await _tapKey(tester, 'mobile-learning-backfill-date');
      await _settleRoute(tester);
      await _settle(tester);
      final Finder dayCell = find.descendant(
        of: find.byType(CalendarDatePicker),
        matching: find.text('4'),
      );
      expect(dayCell, findsOneWidget);
      await tester.tap(dayCell);
      await _settle(tester);
      await tester.tap(find.text('OK'));
      await _settleRoute(tester);
      await _settle(tester);

      await _tapKey(tester, 'mobile-learning-backfill-save');
      await _settle(tester);
      await _settle(tester);
      expect(_key('mobile-learning-session-result'), findsOneWidget);

      // 库回读：写进了 12 月 4 日，今天**没有**学习回填行。
      final List<PlanItemData>? items = await tester.runAsync(
        () => harness.repos.planItem.listByDate('2026-12-04'),
      );
      expect(
        items!.where((PlanItemData i) => (i.originRef ?? '').startsWith('learning:')),
        isNotEmpty,
      );
      final List<PlanItemData>? todayItems = await tester.runAsync(
        () => harness.repos.planItem.listByDate(_today),
      );
      expect(
        todayItems!.where((PlanItemData i) => (i.originRef ?? '').startsWith('learning:')),
        isEmpty,
      );
    });

    testWidgets('A3 收藏 / 取消收藏 ⇒ 落库且收藏栏可见', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      final _Seed seed = await _seedLearning(tester, harness);
      await _openPlanSheet(tester, harness, seed.planId);

      await _tapKey(tester, 'mobile-learning-favorite');
      await _settle(tester);
      await _settle(tester);
      LearningMaterialData? material = await tester.runAsync<LearningMaterialData?>(
        () => harness.repos.learning.findMaterial(seed.materialId),
      );
      expect(material!.favorite, 1);

      // 收藏栏可见。
      await _tapKey(tester, 'mobile-learning-close');
      await _settleRoute(tester);
      await _settle(tester);
      expect(
        _key('mobile-learning-favorite-${seed.materialId}'),
        findsOneWidget,
      );

      // 取消收藏 ⇒ 落库回 0。
      await _tapKey(tester, 'mobile-learning-plan-${seed.planId}');
      await _settleRoute(tester);
      await _settle(tester);
      await _tapKey(tester, 'mobile-learning-favorite');
      await _settle(tester);
      await _settle(tester);
      material = await tester.runAsync<LearningMaterialData?>(
        () => harness.repos.learning.findMaterial(seed.materialId),
      );
      expect(material!.favorite, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('A4 下载落盘 ⇒ 真文件在盘上、.part 不残留、已下载栏可见', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      harness.fetchBytes = utf8.encode('# W4 正文\n\n第一段正文\n');
      final _Seed seed = await _seedLearning(
        tester,
        harness,
        sourceUrl: 'https://example.com/w4-notes.md',
      );
      await _openPlanSheet(tester, harness, seed.planId);

      await _tapKey(tester, 'mobile-learning-download');
      await _settle(tester);

      // 下载是**真异步**（写盘 + 写库）⇒ 轮询等它落定，不靠 `pump` 猜时间。
      final bool landed = await _waitUntil(
        tester,
        () => _downloadedFiles(harness).any(
          (File f) => f.path.endsWith('w4-notes.md'),
        ),
      );
      expect(landed, isTrue, reason: '下载没有落成真文件');

      // 真文件在盘上（且内容就是下载通道给的字节）。
      final List<File> files = _downloadedFiles(harness);
      expect(files.where((File f) => f.path.endsWith('.part')), isEmpty);
      final File body = files.firstWhere(
        (File f) => f.path.endsWith('w4-notes.md'),
      );
      expect(body.existsSync(), isTrue);
      expect(body.readAsStringSync(), contains('第一段正文'));

      // 库回读：已下载路径指向那个真文件（**写库在写盘之后** ⇒ 也要等）。
      final LearningMaterialData? material =
          await _waitForValue<LearningMaterialData>(
        tester,
        () async {
          final LearningMaterialData? row =
              await harness.repos.learning.findMaterial(seed.materialId);
          if (row == null || (row.downloadedPath ?? '').trim().isEmpty) {
            return null;
          }
          return row;
        },
      );
      expect(
        material,
        isNotNull,
        reason: '下载没有写进库（downloaded_path 仍为空）',
      );
      expect(material!.downloadedPath, body.path);

      // 已下载栏可见。
      await _tapKey(tester, 'mobile-learning-close');
      await _settleRoute(tester);
      await _settle(tester);
      expect(
        _key('mobile-learning-downloaded-${seed.materialId}'),
        findsOneWidget,
      );
      expect(
        find.textContaining('第一段正文'),
        findsNothing,
        reason: '已下载栏只显示路径与字节数，不显示正文',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('A5 阅读器：点目录项打开该分节正文（按分节定位）', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      final _Seed seed = await _seedLearning(
        tester,
        harness,
        sectionTitles: <String>['W4 第 1 节', 'W4 第 2 节'],
      );
      final File body = File(p.join(harness.downloadRoot.path, 'w4-body.md'));
      await tester.runAsync(() async {
        await body.writeAsString(
          '# W4 正文\n\n## W4 第 1 节\n\n第一段正文\n\n## W4 第 2 节\n\n第二段正文\n',
        );
        await harness.repos.learning.markDownloaded(
          seed.materialId,
          localPath: body.path,
        );
      });

      await _openPlanSheet(tester, harness, seed.planId);
      await _tapKey(tester, 'mobile-learning-section-${seed.sectionIds.first}');
      await _settleRoute(tester);
      await _settle(tester);

      // 读盘是真异步 I/O ⇒ 轮询等正文出现。
      final bool shown = await _waitUntil(
        tester,
        () => find.text('第一段正文').evaluate().isNotEmpty,
      );
      expect(shown, isTrue, reason: '阅读器没有显示该分节正文');

      // 只显示**本节**正文：另一节的内容不得出现。
      expect(find.text('第一段正文'), findsOneWidget);
      expect(find.text('第二段正文'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('A5 阅读器：没有正文来源时显示摘要＋来源链接（不空白）', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      final _Seed seed = await _seedLearning(
        tester,
        harness,
        sourceUrl: 'https://example.com/w4.md',
        summary: 'W4 这份资料的摘要',
      );
      await _openPlanSheet(tester, harness, seed.planId);
      await _tapKey(tester, 'mobile-learning-section-${seed.sectionIds.first}');
      await _settleRoute(tester);
      await _settle(tester);

      expect(_key('mobile-learning-reader-empty'), findsOneWidget);
      expect(find.text('W4 这份资料的摘要'), findsOneWidget);
      expect(find.text('https://example.com/w4.md'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('空态：没有计划时显示空提示，且有新建资料入口', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      final AppLocalizations t = AppLocalizations.forLanguage(AppLanguage.zh);

      await _pumpHome(tester, harness);
      await _settle(tester);
      await _tapKey(tester, 'mobile-tab-learning');
      await _settle(tester);

      expect(_key('mobile-learning-empty'), findsOneWidget);
      expect(find.text(t.mobileLearningEmpty), findsOneWidget);
      expect(_key('mobile-learning-new-material'), findsOneWidget);
      expect(find.text(t.mobileLearningFavoritesEmpty), findsOneWidget);
      expect(find.text(t.mobileLearningDownloadedEmpty), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('411 dp × 200% 字号下学习页、弹层、新建表单都不溢出', (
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

      await _tapKey(tester, 'mobile-learning-close');
      await _settleRoute(tester);
      await _settle(tester);

      await _tapKey(tester, 'mobile-learning-new-material');
      await _settleRoute(tester);
      await _settle(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
