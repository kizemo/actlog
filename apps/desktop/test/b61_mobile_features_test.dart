// apps/desktop/test/b61_mobile_features_test.dart
//
// B61 W1 判别性测试（先红后绿）：移动端三件功能增量。
//
//  T1 习惯管理：管理列表口径必须是 habit.listActive()（今天没排程的习惯也要能
//     管理），新增 / 编辑真写库，空名与「只给单位不给次数」必须被界面挡住，
//     归档后从 listActive 消失但历史打卡保留。
//  T2 记录页自定义区间：默认仍近 30 天；自定义后列表必须重新取数（区间外消失），
//     listRange 含两端，起点 > 终点不崩 / 不写库 / 有可见提示。
//  T3 详情弹层新增模式：保存即 create 一行（date = 今日），新增模式不出现
//     标记完成 / 已取消 / 删除，空标题沿用 mobileCaptureEmptyTitle 且不写库。
//
// 判别性（把判据反向实现，对应用例必红）：
//  * 管理列表改用 listScheduledFor(today) ⇒「今天没排程也能管理」红；
//  * 空名 / 只给单位不给次数仍落库 ⇒ 两条「不写库」红；
//  * 区间变了不重新取数 ⇒「区间外条目消失」红；
//  * listRange 写成不含端点 ⇒「两端当天可见」红；
//  * 起点 > 终点照样写状态 ⇒「非法区间」红；
//  * 新增模式仍显示三个按钮 ⇒「只出现保存」红。
//
// 夹具照抄 b59 / b60：内存 drift 库 + ProviderContainer 覆盖 + 真仓储；
// 禁用 pumpAndSettle（drift 活流会挂到超时），统一用 _settle。
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/l10n/l10n_scope.dart';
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

/// 默认 30 天窗口的第一天（今天 - 29）。
const String _windowStart = '2026-11-06';

/// 默认窗口外的第一天（今天 - 30）。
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
      deviceId: 'b61-mobile-features-test',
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

/// 等一个模态路由（bottom sheet / dialog）的过场动画走完。
Future<void> _settleRoute(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

Finder _key(String value) => find.byKey(ValueKey<String>(value));

/// 点一个可能在滚动容器里、当前不在可视区的控件。
Future<void> _tapKey(WidgetTester tester, String key) async {
  final Finder finder = _key(key);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
}

/// 进「记录」页并等数据回来。
///
/// B63 W3：记录页已退出底栏，改为从真实路由进入（断言不变弱）。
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
  await _settle(tester);
}

/// 打开习惯管理弹层。
Future<void> _openManager(WidgetTester tester) async {
  await _tapKey(tester, 'mobile-habit-manage');
  await _settleRoute(tester);
  await _settle(tester);
}

/// 打开区间弹层。
Future<void> _openRange(WidgetTester tester) async {
  await _tapKey(tester, 'mobile-records-range');
  await _settleRoute(tester);
}

/// 在区间弹层里填起止日期后点「应用」。
Future<void> _applyRange(
  WidgetTester tester, {
  required String start,
  required String end,
}) async {
  await tester.enterText(_key('mobile-records-range-start'), start);
  await tester.enterText(_key('mobile-records-range-end'), end);
  await _tapKey(tester, 'mobile-records-range-apply');
  await _settleRoute(tester);
  await _settle(tester);
}

/// 造一条真库条目，返回 id。
Future<String> _seedEntry(
  WidgetTester tester,
  _Harness harness, {
  required String title,
  String detail = '',
  String date = _today,
}) async {
  final String? id = await tester.runAsync(
    () => harness.repos.planItem.create(
      date: date,
      title: title,
      detail: detail,
    ),
  );
  return id!;
}

/// 造一条真库习惯，返回 id。
Future<String> _seedHabit(
  WidgetTester tester,
  _Harness harness, {
  required String name,
  String description = '',
  String? startDate,
  HabitFrequencyUnit? unit,
  int? times,
}) async {
  final String? id = await tester.runAsync(
    () => harness.repos.habit.createHabit(
      name: name,
      description: description,
      startDate: startDate,
      frequencyUnit: unit,
      frequencyTimes: times,
    ),
  );
  return id!;
}

/// 回读未归档习惯。
Future<List<HabitData>> _listActive(
  WidgetTester tester,
  _Harness harness,
) async {
  final List<HabitData>? rows =
      await tester.runAsync(() => harness.repos.habit.listActive());
  return rows ?? <HabitData>[];
}

/// 回读当天条目。
Future<List<PlanItemData>> _listToday(
  WidgetTester tester,
  _Harness harness,
) async {
  final List<PlanItemData>? rows = await tester.runAsync(
    () => harness.repos.planItem.listByDate(_today),
  );
  return rows ?? <PlanItemData>[];
}

/// 回读全年条目（判「一条都没多写」用）。
Future<List<PlanItemData>> _listAll(
  WidgetTester tester,
  _Harness harness,
) async {
  final List<PlanItemData>? rows = await tester.runAsync(
    () => harness.repos.planItem.listRange('2026-01-01', '2026-12-31'),
  );
  return rows ?? <PlanItemData>[];
}

void main() {
  final AppLocalizations zh = AppLocalizations.forLanguage(AppLanguage.zh);

  // ===========================================================================
  // T1 习惯管理
  // ===========================================================================
  group('T1 习惯管理', () {
    testWidgets('管理列表口径是 listActive：今天没排程的习惯也能管理', (WidgetTester tester) async {
      final _Harness h = _Harness.create();
      // startDate 在今天之后 ⇒ 是「未归档」但今天不排程：listScheduledFor 会漏掉它。
      final String futureId = await _seedHabit(
        tester,
        h,
        name: '月度复盘',
        startDate: '2026-12-31',
      );
      await _seedHabit(tester, h, name: '早起喝水');
      await _pumpHome(tester, h);
      await _settle(tester);

      expect(find.text('今日习惯'), findsOneWidget);
      await _openManager(tester);

      expect(find.text('习惯管理'), findsOneWidget);
      expect(find.text('月度复盘'), findsOneWidget);
      expect(_key('mobile-habit-edit-$futureId'), findsOneWidget);
      expect(find.text('早起喝水'), findsWidgets);
    });

    testWidgets('新增习惯：listActive 恰多一行且名称一致', (WidgetTester tester) async {
      final _Harness h = _Harness.create();
      await _pumpHome(tester, h);
      await _settle(tester);
      expect(await _listActive(tester, h), isEmpty);

      await _openManager(tester);
      await _tapKey(tester, 'mobile-habit-new');
      await tester.pump();
      await tester.enterText(_key('mobile-habit-name'), '晚饭后散步');
      await tester.enterText(_key('mobile-habit-description'), '绕小区一圈');
      await _tapKey(tester, 'mobile-habit-save');
      await _settle(tester);

      final List<HabitData> active = await _listActive(tester, h);
      expect(active.length, 1);
      expect(active.single.name, '晚饭后散步');
      expect(active.single.description, '绕小区一圈');
    });

    testWidgets('编辑习惯：名称变成新值且行数不变', (WidgetTester tester) async {
      final _Harness h = _Harness.create();
      final String id = await _seedHabit(tester, h, name: '早起喝水');
      await _pumpHome(tester, h);
      await _settle(tester);

      await _openManager(tester);
      await _tapKey(tester, 'mobile-habit-edit-$id');
      await tester.pump();
      expect(_key('mobile-habit-name'), findsOneWidget);
      await tester.enterText(_key('mobile-habit-name'), '早起喝温水');
      await _tapKey(tester, 'mobile-habit-save');
      await _settle(tester);

      final List<HabitData> active = await _listActive(tester, h);
      expect(active.length, 1);
      expect(active.single.name, '早起喝温水');
    });

    testWidgets('空名：一行都不写 + 可见错误提示', (WidgetTester tester) async {
      final _Harness h = _Harness.create();
      await _pumpHome(tester, h);
      await _settle(tester);

      await _openManager(tester);
      await _tapKey(tester, 'mobile-habit-new');
      await tester.pump();
      await _tapKey(tester, 'mobile-habit-save');
      await _settle(tester);

      expect(await _listActive(tester, h), isEmpty);
      expect(find.text('习惯名称不能为空'), findsOneWidget);
    });

    testWidgets('只给频率单位不给次数：不写库 + 可见提示', (WidgetTester tester) async {
      final _Harness h = _Harness.create();
      await _pumpHome(tester, h);
      await _settle(tester);

      await _openManager(tester);
      await _tapKey(tester, 'mobile-habit-new');
      await tester.pump();
      await tester.enterText(_key('mobile-habit-name'), '每周复盘');
      await _tapKey(tester, 'mobile-habit-freq-week');
      await tester.pump();
      await _tapKey(tester, 'mobile-habit-save');
      await _settle(tester);

      expect(await _listActive(tester, h), isEmpty);
      expect(find.text('选择了频率就必须填次数'), findsOneWidget);
    });

    testWidgets('频率成对（每周 3 次）落库 week / 3', (WidgetTester tester) async {
      final _Harness h = _Harness.create();
      await _pumpHome(tester, h);
      await _settle(tester);

      await _openManager(tester);
      await _tapKey(tester, 'mobile-habit-new');
      await tester.pump();
      await tester.enterText(_key('mobile-habit-name'), '跑步');
      await _tapKey(tester, 'mobile-habit-freq-week');
      await tester.pump();
      await tester.enterText(_key('mobile-habit-times'), '3');
      await _tapKey(tester, 'mobile-habit-save');
      await _settle(tester);

      final List<HabitData> active = await _listActive(tester, h);
      expect(active.length, 1);
      expect(active.single.frequencyUnit, 'week');
      expect(active.single.frequencyTimes, 3);
    });

    testWidgets('归档：从 listActive 消失，历史打卡保留', (WidgetTester tester) async {
      final _Harness h = _Harness.create();
      final String id = await _seedHabit(tester, h, name: '睡前阅读');
      await tester.runAsync(
        () => h.repos.habit.upsertCheckin(
          habitId: id,
          date: _today,
          status: CheckinStatus.done,
          value: 1,
        ),
      );
      await _pumpHome(tester, h);
      await _settle(tester);

      await _openManager(tester);
      await _tapKey(tester, 'mobile-habit-edit-$id');
      await tester.pump();
      await _tapKey(tester, 'mobile-habit-archive');
      await _settle(tester);

      expect(await _listActive(tester, h), isEmpty);
      final List<HabitCheckinData>? checkins = await tester.runAsync(
        () => h.repos.habit.listCheckinsRange(_today, _today),
      );
      expect(checkins, isNotNull);
      expect(checkins!.length, 1);
    });
  });

  // ===========================================================================
  // T2 记录页自定义区间
  // ===========================================================================
  group('T2 自定义区间', () {
    testWidgets('默认态仍是近 30 天：首日可见、窗外不可见', (WidgetTester tester) async {
      final _Harness h = _Harness.create();
      await _seedEntry(tester, h, title: '窗口首日', date: _windowStart);
      await _seedEntry(tester, h, title: '窗口之外', date: _windowOutside);
      await _pumpHome(tester, h);
      await _settle(tester);
      await _openRecords(tester);

      expect(find.text(zh.mobileRecordsSubtitle), findsOneWidget);
      expect(find.text('窗口首日'), findsOneWidget);
      expect(find.text('窗口之外'), findsNothing);
    });

    testWidgets('自定义区间后重新取数：区间外消失、区间内可见', (WidgetTester tester) async {
      final _Harness h = _Harness.create();
      await _seedEntry(tester, h, title: '今天', date: _today);
      await _seedEntry(tester, h, title: '十一月二十', date: '2026-11-20');
      await _seedEntry(tester, h, title: '十一月初五', date: '2026-11-05');
      await _pumpHome(tester, h);
      await _settle(tester);
      await _openRecords(tester);
      expect(find.text('今天'), findsOneWidget);

      await _openRange(tester);
      await _applyRange(tester, start: '2026-11-01', end: '2026-11-21');

      expect(find.text('十一月二十'), findsOneWidget);
      expect(find.text('今天'), findsNothing);
      // 2026-11-05 在默认窗口（11-06 起）之外、在新窗口（11-01 起）之内：
      // 它必须**出现**，这正是「重新取数」而非本地过滤的证据。
      expect(find.text('十一月初五'), findsOneWidget);
      expect(find.text('2026-11-01 至 2026-11-21 的条目'), findsOneWidget);
    });

    testWidgets('区间两端当天的条目都可见（含两端）', (WidgetTester tester) async {
      final _Harness h = _Harness.create();
      await _seedEntry(tester, h, title: '起点当天', date: '2026-11-01');
      await _seedEntry(tester, h, title: '终点当天', date: '2026-11-21');
      await _seedEntry(tester, h, title: '越界前一天', date: '2026-10-31');
      await _pumpHome(tester, h);
      await _settle(tester);
      await _openRecords(tester);

      await _openRange(tester);
      await _applyRange(tester, start: '2026-11-01', end: '2026-11-21');

      expect(find.text('起点当天'), findsOneWidget);
      expect(find.text('终点当天'), findsOneWidget);
      expect(find.text('越界前一天'), findsNothing);
    });

    testWidgets('非法区间：不崩、不写库、有可见提示', (WidgetTester tester) async {
      final _Harness h = _Harness.create();
      await _seedEntry(tester, h, title: '今天', date: _today);
      await _pumpHome(tester, h);
      await _settle(tester);
      await _openRecords(tester);

      await _openRange(tester);
      await _applyRange(tester, start: '2026-12-05', end: '2026-11-06');

      expect(find.text('区间的开始日期不能晚于结束日期'), findsOneWidget);
      // 弹层没被关掉：用户还能改。
      expect(_key('mobile-records-range-apply'), findsOneWidget);
      // 一个字节都没多写。
      expect((await _listAll(tester, h)).length, 1);
    });

    testWidgets('近 7 天预设生效：副标题与列表同步', (WidgetTester tester) async {
      final _Harness h = _Harness.create();
      await _seedEntry(tester, h, title: '今天', date: _today);
      await _seedEntry(tester, h, title: '十一月二十', date: '2026-11-20');
      await _pumpHome(tester, h);
      await _settle(tester);
      await _openRecords(tester);

      await _openRange(tester);
      await _tapKey(tester, 'mobile-records-range-7');
      await tester.pump();
      await _tapKey(tester, 'mobile-records-range-apply');
      await _settleRoute(tester);
      await _settle(tester);

      expect(find.text('2026-11-29 至 2026-12-05 的条目'), findsOneWidget);
      expect(find.text('今天'), findsOneWidget);
      expect(find.text('十一月二十'), findsNothing);
    });
  });

  // ===========================================================================
  // T3 详情弹层复用为「新增」
  // ===========================================================================
  group('T3 弹层新增模式', () {
    testWidgets('新增模式保存：库中恰多一行，date = 今日', (WidgetTester tester) async {
      final _Harness h = _Harness.create();
      await _seedEntry(tester, h, title: '既有条目');
      await _pumpHome(tester, h);
      await _settle(tester);
      await _openRecords(tester);

      await _tapKey(tester, 'mobile-entry-new');
      await _settleRoute(tester);
      await tester.enterText(_key('mobile-entry-title'), '新建的条目');
      await tester.enterText(_key('mobile-entry-detail'), '备注一');
      await _tapKey(tester, 'mobile-entry-save');
      await _settle(tester);

      final List<PlanItemData> rows = await _listToday(tester, h);
      expect(rows.length, 2);
      final PlanItemData created =
          rows.firstWhere((PlanItemData row) => row.title == '新建的条目');
      expect(created.date, _today);
      expect(created.detail, '备注一');
      expect(_key('mobile-entry-sheet'), findsNothing);
    });

    testWidgets('编辑模式保存：行数不变、标题被改写', (WidgetTester tester) async {
      final _Harness h = _Harness.create();
      final String id = await _seedEntry(tester, h, title: '原标题');
      await _pumpHome(tester, h);
      await _settle(tester);
      await _openRecords(tester);

      await _tapKey(tester, 'mobile-records-entry-$id');
      await _settleRoute(tester);
      await tester.enterText(_key('mobile-entry-title'), '改后标题');
      await _tapKey(tester, 'mobile-entry-save');
      await _settle(tester);

      final List<PlanItemData> rows = await _listToday(tester, h);
      expect(rows.length, 1);
      expect(rows.single.title, '改后标题');
    });

    testWidgets('新增模式只有保存：标记完成 / 已取消 / 删除都不存在', (WidgetTester tester) async {
      final _Harness h = _Harness.create();
      await _pumpHome(tester, h);
      await _settle(tester);
      await _openRecords(tester);

      await _tapKey(tester, 'mobile-entry-new');
      await _settleRoute(tester);

      expect(_key('mobile-entry-sheet'), findsOneWidget);
      expect(_key('mobile-entry-save'), findsOneWidget);
      expect(_key('mobile-entry-mark-done'), findsNothing);
      expect(_key('mobile-entry-mark-dropped'), findsNothing);
      expect(_key('mobile-entry-delete'), findsNothing);
    });

    testWidgets('编辑模式三个按钮都在', (WidgetTester tester) async {
      final _Harness h = _Harness.create();
      final String id = await _seedEntry(tester, h, title: '既有条目');
      await _pumpHome(tester, h);
      await _settle(tester);
      await _openRecords(tester);

      await _tapKey(tester, 'mobile-records-entry-$id');
      await _settleRoute(tester);

      expect(_key('mobile-entry-mark-done'), findsOneWidget);
      expect(_key('mobile-entry-mark-dropped'), findsOneWidget);
      expect(_key('mobile-entry-delete'), findsOneWidget);
    });

    testWidgets('新增模式空标题：不写库 + 沿用 mobileCaptureEmptyTitle', (WidgetTester tester) async {
      final _Harness h = _Harness.create();
      await _pumpHome(tester, h);
      await _settle(tester);
      await _openRecords(tester);

      await _tapKey(tester, 'mobile-entry-new');
      await _settleRoute(tester);
      await _tapKey(tester, 'mobile-entry-save');
      await _settle(tester);

      expect(await _listAll(tester, h), isEmpty);
      expect(find.text(zh.mobileCaptureEmptyTitle), findsOneWidget);
      expect(_key('mobile-entry-sheet'), findsOneWidget);
    });
  });
}