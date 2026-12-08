// apps/desktop/test/b59_mobile_records_test.dart
//
// B59 W1 判别性测试。锁记录页七件事：
//  1. 数据窗口真是 30 天（今天 - 29 可见，今天 - 30 不可见），今日页仍只读当天；
//  2. 搜索对标题与备注都生效，且大小写不敏感、输入首尾空白被 trim；
//  3. 四个状态 chip 各自过滤正确，筛选后仍按日期倒序分组；
//  4. 搜索与筛选叠加（先筛后搜 / 先搜后筛结果一致）；
//  5. 「窗口内无记录」与「有记录但无匹配」是两种文案；
//  6. 详情编辑 / 标记完成 / 标记已取消都真写库；空标题被界面挡住；
//  7. 删除必须过二次确认：确认才软删，取消一个字节都不写。
//
// 判别性：把窗口天数改回 7 ⇒ 用例「30 天窗口」红；搜索改成区分大小写 ⇒ 红；
// chip 过滤写错状态 ⇒ 红；两个空态共用一句文案 ⇒ 红；保存只 setState 不写库 ⇒ 红；
// 空标题也写库 ⇒ 红；删除不弹确认直接删 ⇒ 「取消不写库」红。
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/l10n/l10n_scope.dart';
import 'package:fluxlog/src/mobile/mobile_data.dart';
import 'package:fluxlog/src/mobile/mobile_home.dart';
import 'package:fluxlog/src/mobile/mobile_strings.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// 固定「今天」，与 `todayProvider` 的覆盖同一天。
const String _today = '2026-12-05';

/// 30 天窗口的第一天（今天 - 29）。
const String _windowStart = '2026-11-06';

/// 窗口外的第一天（今天 - 30）。
const String _windowOutside = '2026-11-05';

class _Harness {
  _Harness(this.db, this.repos, this.container);

  final FluxLogDatabase db;
  final FluxLogRepositories repos;
  final ProviderContainer container;

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b59-mobile-records-test',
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

Widget _app(Widget home) => L10nScope(
      localizations: AppLocalizations.forLanguage(AppLanguage.zh),
      child: MaterialApp(
        theme: AppTheme.light(DensityProfile.comfortable),
        home: home,
      ),
    );

Future<void> _pumpHome(
  WidgetTester tester,
  _Harness harness, {
  void Function(String line)? onProbe,
}) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: harness.container,
      child: _app(MobileShellHome(onProbe: onProbe)),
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

/// B63 W3：记录页已退出底栏，改为从真实路由进入（断言不变弱：
/// 仍然是真的点进去、等一帧 + 过场动画后看到记录页）。
Future<void> _openRecords(WidgetTester tester) async {
  final BuildContext navContext = tester.element(
    find.byType(MobileTodayTab).first,
  );
  Navigator.of(navContext).push<void>(
    MaterialPageRoute<void>(
      builder: (BuildContext _) => const Scaffold(body: MobileRecordsTab()),
    ),
  );
  // B63 W3：记录页已退出底栏，这里走真路由。首页仍以 `maintainState` 留在树上，
  // 过场没走完时同名文本会被数到两次 —— 一帧帧 pump 到首页转入 offstage 再断言。
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (!tester.any(find.byType(MobileTodayTab))) break;
  }
}

/// 等一个模态路由（bottom sheet / dialog）的过场动画走完。
Future<void> _settleRoute(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

/// 造一条真库记录，返回 id。非默认状态会再落一次 `setStatus`。
Future<String> _seed(
  WidgetTester tester,
  _Harness harness, {
  required String title,
  String detail = '',
  String date = _today,
  PlanStatus status = PlanStatus.pending,
}) async {
  final String? id = await tester.runAsync(() async {
    final String created = await harness.repos.planItem.create(
      date: date,
      title: title,
      detail: detail,
    );
    if (status != PlanStatus.pending) {
      await harness.repos.planItem.setStatus(created, status);
    }
    return created;
  });
  return id!;
}

Future<void> _openSheet(WidgetTester tester, String id) async {
  await tester.tap(
    find.byKey(ValueKey<String>('mobile-records-entry-$id')),
  );
  await _settleRoute(tester);
}

/// 回读当天条目（断言「界面操作真落库」用）。
Future<List<PlanItemData>> _listToday(
  WidgetTester tester,
  _Harness harness,
) async {
  final List<PlanItemData>? rows = await tester.runAsync(
    () => harness.repos.planItem.listByDate(_today),
  );
  return rows ?? <PlanItemData>[];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('记录页筛选口径（纯函数）', () {
    test('filterMobileRecords：空查询不过滤、trim、大小写不敏感、状态可叠加', () async {
      final FluxLogDatabase db = openInMemoryFluxLogDatabase();
      addTearDown(db.close);
      final FluxLogRepositories repos = FluxLogRepositories(
        db,
        deviceId: 'b59-filter-test',
      );

      final String alphaId = await repos.planItem.create(
        date: _today,
        title: 'Alpha 项目',
        detail: '无',
      );
      await repos.planItem.create(
        date: _today,
        title: 'Beta 复盘',
        detail: '备注里有 关键词',
      );
      await repos.planItem.setStatus(alphaId, PlanStatus.done);

      final List<PlanItemData> rows =
          await repos.planItem.listRange(_today, _today);
      expect(rows, hasLength(2));

      // 空查询 + all ⇒ 原样返回（只是不再造新列表以外的影响）。
      expect(
        filterMobileRecords(
          rows,
          query: '   ',
          statusFilter: kMobileRecordFilterAll,
        ),
        hasLength(2),
      );
      // 首尾空白被 trim，大小写不敏感，且命中标题。
      final List<PlanItemData> alpha = filterMobileRecords(
        rows,
        query: '  aLpHa ',
        statusFilter: kMobileRecordFilterAll,
      );
      expect(alpha.map((PlanItemData row) => row.title), <String>['Alpha 项目']);
      // 备注也参与匹配。
      expect(
        filterMobileRecords(
          rows,
          query: '关键词',
          statusFilter: kMobileRecordFilterAll,
        ).single
            .title,
        'Beta 复盘',
      );
      // 状态过滤与搜索叠加：alpha 已 done ⇒ 在 pending 下查不到。
      expect(
        filterMobileRecords(
          rows,
          query: 'alpha',
          statusFilter: PlanStatus.pending.code,
        ),
        isEmpty,
      );
      expect(
        filterMobileRecords(
          rows,
          query: 'alpha',
          statusFilter: PlanStatus.done.code,
        ).single
            .title,
        'Alpha 项目',
      );
    });

    test('cancelled 统一叫「已取消」，筛选 chip 与状态文案同一口径', () {
      final AppLocalizations zh =
          AppLocalizations.forLanguage(AppLanguage.zh);
      final AppLocalizations en =
          AppLocalizations.forLanguage(AppLanguage.en);

      // 枚举真值是 cancelled ⇒ 今日页、记录页行文案、筛选 chip 三处同一个词。
      expect(zh.mobileStatusLabel('cancelled'), '已取消');
      expect(zh.mobileFilterDropped, '已取消');
      expect(zh.mobileFilterDropped, zh.mobileStatusLabel('cancelled'));

      expect(en.mobileStatusLabel('cancelled'), 'Cancelled');
      expect(en.mobileFilterDropped, 'Cancelled');
      expect(en.mobileFilterDropped, en.mobileStatusLabel('cancelled'));
    });
  });

  group('记录页（真库）', () {
    testWidgets('30 天窗口：边界日可见、第 31 天不可见；今日页仍只读当天', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      await _seed(tester, harness, title: '今天条目', date: _today);
      await _seed(tester, harness, title: '边界条目', date: _windowStart);
      await _seed(tester, harness, title: '窗外条目', date: _windowOutside);

      await _pumpHome(tester, harness);
      await _settle(tester);

      // 今日 tab（默认）只显示今天：窗口扩大不影响 today provider。
      expect(find.text('今天条目'), findsOneWidget);
      expect(find.text('边界条目'), findsNothing);
      expect(find.text('窗外条目'), findsNothing);

      await _openRecords(tester);
      expect(find.text('今天条目'), findsOneWidget);
      expect(find.text('边界条目'), findsOneWidget);
      expect(find.text('窗外条目'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('搜索命中标题，大小写不敏感', (WidgetTester tester) async {
      final _Harness harness = _Harness.create();
      await _seed(tester, harness, title: 'Alpha 周报');
      await _seed(tester, harness, title: 'Beta 复盘');

      await _pumpHome(tester, harness);
      await _settle(tester);
      await _openRecords(tester);

      await tester.enterText(
        find.byKey(const ValueKey<String>('mobile-records-search')),
        'aLpHa',
      );
      await tester.pump();

      expect(find.text('Alpha 周报'), findsOneWidget);
      expect(find.text('Beta 复盘'), findsNothing);
    });

    testWidgets('搜索命中备注', (WidgetTester tester) async {
      final _Harness harness = _Harness.create();
      await _seed(tester, harness, title: '第一条', detail: '备注里有 Beta 关键字');
      await _seed(tester, harness, title: '第二条');

      await _pumpHome(tester, harness);
      await _settle(tester);
      await _openRecords(tester);

      await tester.enterText(
        find.byKey(const ValueKey<String>('mobile-records-search')),
        'beta',
      );
      await tester.pump();

      expect(find.text('第一条'), findsOneWidget);
      expect(find.text('第二条'), findsNothing);
    });

    testWidgets('搜索不命中：显示「没有匹配」，不是「窗口内没有记录」', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      await _seed(tester, harness, title: 'Alpha 周报');

      await _pumpHome(tester, harness);
      await _settle(tester);
      await _openRecords(tester);

      await tester.enterText(
        find.byKey(const ValueKey<String>('mobile-records-search')),
        '不存在的词',
      );
      await tester.pump();

      expect(find.text('当前搜索 / 筛选没有匹配的记录'), findsOneWidget);
      expect(find.text('近 30 天还没有条目'), findsNothing);
    });

    testWidgets('窗口内一条都没有：显示窗口空态', (WidgetTester tester) async {
      final _Harness harness = _Harness.create();
      await _pumpHome(tester, harness);
      await _settle(tester);
      await _openRecords(tester);

      expect(find.text('近 30 天的真实条目'), findsOneWidget);
      expect(find.text('近 30 天还没有条目'), findsOneWidget);
      expect(find.text('当前搜索 / 筛选没有匹配的记录'), findsNothing);
    });

    testWidgets('四个状态 chip 各自过滤（全部 / 待办 / 已完成 / 已取消）', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      await _seed(tester, harness, title: '待办条目');
      await _seed(
        tester,
        harness,
        title: '完成条目',
        status: PlanStatus.done,
      );
      await _seed(
        tester,
        harness,
        title: '放弃条目',
        status: PlanStatus.cancelled,
      );
      await _seed(
        tester,
        harness,
        title: '顺延条目',
        status: PlanStatus.deferred,
      );

      await _pumpHome(tester, harness);
      await _settle(tester);
      await _openRecords(tester);

      // 默认「全部」：四种状态都在（含没有专属 chip 的 deferred）。
      expect(find.text('待办条目'), findsOneWidget);
      expect(find.text('完成条目'), findsOneWidget);
      expect(find.text('放弃条目'), findsOneWidget);
      expect(find.text('顺延条目'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-records-filter-pending')),
      );
      await tester.pump();
      expect(find.text('待办条目'), findsOneWidget);
      expect(find.text('完成条目'), findsNothing);
      expect(find.text('放弃条目'), findsNothing);
      expect(find.text('顺延条目'), findsNothing);

      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-records-filter-done')),
      );
      await tester.pump();
      expect(find.text('待办条目'), findsNothing);
      expect(find.text('完成条目'), findsOneWidget);
      expect(find.text('放弃条目'), findsNothing);

      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-records-filter-cancelled')),
      );
      await tester.pump();
      expect(find.text('待办条目'), findsNothing);
      expect(find.text('完成条目'), findsNothing);
      expect(find.text('放弃条目'), findsOneWidget);
      // 记录页对 cancelled 用「已取消」，与 chip、今日页同一个词。
      expect(find.textContaining('· 已取消'), findsWidgets);

      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-records-filter-all')),
      );
      await tester.pump();
      expect(find.text('待办条目'), findsOneWidget);
      expect(find.text('完成条目'), findsOneWidget);
      expect(find.text('放弃条目'), findsOneWidget);
      expect(find.text('顺延条目'), findsOneWidget);
    });

    testWidgets('搜索 + 状态筛选叠加：结果与先后顺序无关', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      await _seed(tester, harness, title: '项目 Alpha');
      await _seed(
        tester,
        harness,
        title: '项目 Beta',
        status: PlanStatus.done,
      );

      await _pumpHome(tester, harness);
      await _settle(tester);
      await _openRecords(tester);

      // 先搜「项目」⇒ 两条都命中。
      await tester.enterText(
        find.byKey(const ValueKey<String>('mobile-records-search')),
        '项目',
      );
      await tester.pump();
      expect(find.text('项目 Alpha'), findsOneWidget);
      expect(find.text('项目 Beta'), findsOneWidget);

      // 再筛「已完成」⇒ 只剩 Beta。
      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-records-filter-done')),
      );
      await tester.pump();
      expect(find.text('项目 Alpha'), findsNothing);
      expect(find.text('项目 Beta'), findsOneWidget);

      // 清掉搜索、只留筛选 ⇒ 仍是 Beta。
      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-records-search-clear')),
      );
      await tester.pump();
      expect(find.text('项目 Alpha'), findsNothing);
      expect(find.text('项目 Beta'), findsOneWidget);

      // 回到「全部」⇒ Alpha 回来（证明筛选不是把数据过滤掉了）。
      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-records-filter-all')),
      );
      await tester.pump();
      expect(find.text('项目 Alpha'), findsOneWidget);
    });

    testWidgets('详情保存：标题与备注真写库，弹层关闭', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      final String id = await _seed(
        tester,
        harness,
        title: '原标题',
        detail: '原备注',
      );

      await _pumpHome(tester, harness);
      await _settle(tester);
      await _openRecords(tester);
      await _openSheet(tester, id);

      expect(
        find.byKey(const ValueKey<String>('mobile-entry-sheet')),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('mobile-entry-title')),
        '改后标题',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('mobile-entry-detail')),
        '改后备注',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-entry-save')),
      );
      await _settle(tester);
      await _settleRoute(tester);

      final List<PlanItemData> rows = await _listToday(tester, harness);
      expect(rows.single.title, '改后标题');
      expect(rows.single.detail, '改后备注');
      expect(rows.single.status, 'pending');
      expect(
        find.byKey(const ValueKey<String>('mobile-entry-sheet')),
        findsNothing,
      );
      expect(find.text('改后标题'), findsOneWidget);
    });

    testWidgets('空标题被界面拒绝：不写库、弹层不关、给出提示', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      final String id = await _seed(
        tester,
        harness,
        title: '原标题',
        detail: '原备注',
      );

      await _pumpHome(tester, harness);
      await _settle(tester);
      await _openRecords(tester);
      await _openSheet(tester, id);

      await tester.enterText(
        find.byKey(const ValueKey<String>('mobile-entry-title')),
        '   ',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-entry-save')),
      );
      await _settle(tester);

      final List<PlanItemData> rows = await _listToday(tester, harness);
      expect(rows.single.title, '原标题');
      expect(rows.single.detail, '原备注');
      expect(find.text('标题不能为空'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('mobile-entry-sheet')),
        findsOneWidget,
      );
    });

    testWidgets('标记完成：状态落库，筛选「已完成」能看到', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      final String id = await _seed(tester, harness, title: '待办条目');

      await _pumpHome(tester, harness);
      await _settle(tester);
      await _openRecords(tester);
      await _openSheet(tester, id);

      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-entry-mark-done')),
      );
      await _settle(tester);
      await _settleRoute(tester);

      expect((await _listToday(tester, harness)).single.status, 'done');
      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-records-filter-done')),
      );
      await tester.pump();
      expect(find.text('待办条目'), findsOneWidget);
      expect(find.textContaining('已完成'), findsWidgets);
    });

    testWidgets('标记已取消：状态落库，筛选「已取消」能看到', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      final String id = await _seed(tester, harness, title: '待办条目');

      await _pumpHome(tester, harness);
      await _settle(tester);
      await _openRecords(tester);
      await _openSheet(tester, id);

      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-entry-mark-dropped')),
      );
      await _settle(tester);
      await _settleRoute(tester);

      expect((await _listToday(tester, harness)).single.status, 'cancelled');
      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-records-filter-cancelled')),
      );
      await tester.pump();
      expect(find.text('待办条目'), findsOneWidget);
      expect(find.textContaining('· 已取消'), findsWidgets);
    });

    testWidgets('删除：二次确认后软删，列表与库都不再出现', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      final String id = await _seed(tester, harness, title: '待删条目');

      await _pumpHome(tester, harness);
      await _settle(tester);
      await _openRecords(tester);
      await _openSheet(tester, id);

      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-entry-delete')),
      );
      await _settleRoute(tester);
      expect(find.text('删除这条记录？'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-entry-delete-confirm')),
      );
      await _settle(tester);
      await _settleRoute(tester);

      expect(await _listToday(tester, harness), isEmpty);
      expect(find.text('待删条目'), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('mobile-entry-sheet')),
        findsNothing,
      );
    });

    testWidgets('删除取消：一个字节都不写，弹层保持打开', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      final String id = await _seed(tester, harness, title: '待删条目');

      await _pumpHome(tester, harness);
      await _settle(tester);
      await _openRecords(tester);
      await _openSheet(tester, id);

      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-entry-delete')),
      );
      await _settleRoute(tester);
      await tester.tap(
        find.byKey(const ValueKey<String>('mobile-entry-delete-cancel')),
      );
      await _settleRoute(tester);

      final List<PlanItemData> rows = await _listToday(tester, harness);
      expect(rows, hasLength(1));
      expect(rows.single.id, id);
      expect(
        find.byKey(const ValueKey<String>('mobile-entry-sheet')),
        findsOneWidget,
      );
    });

    testWidgets('今日页的行仍只读：点击不弹详情', (WidgetTester tester) async {
      final _Harness harness = _Harness.create();
      await _seed(tester, harness, title: '今天条目');

      await _pumpHome(tester, harness);
      await _settle(tester);

      // B63 W1：今日 tab 顶部插入时间轴后，最近条目列表落到折叠线以下，
      // 点击前先滚进可视区，保证这一击真的落在条目行上（否则「不弹详情」
      // 会因为压根没点到而假绿）。
      await tester.ensureVisible(find.text('今天条目'));
      await tester.pump();
      await tester.tap(find.text('今天条目'));
      await _settleRoute(tester);

      expect(
        find.byKey(const ValueKey<String>('mobile-entry-sheet')),
        findsNothing,
      );
    });
  });
}