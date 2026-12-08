// apps/desktop/test/b63_mobile_habits_backfill_test.dart
//
// B63 W4b 判别性测试：习惯页 + 按钮 / 打卡自动回填 / 今日页新建选习惯。
//
// 锁四件事：
//  1. B1：习惯页底栏上方有 + 按钮，且**只在习惯 tab**出现；点它**直接**开新建
//     表单（不经过管理列表），存成真习惯（真库有这一条，不是假按钮）。
//  2. B2：习惯页打卡 ⇒ 同事务回填一条 `plan_item`（`source_type='habit'` /
//     `source_id=<习惯 id>` / `is_habit_ref=1` / `status='done'`）。
//  3. B2：今日页打卡 ⇒ 同样回填（两个入口都改，缺一就是半拉子）。
//     取消打卡 ⇒ 计数减到 0、勾选态回 false（取消口径是 decrement，不是 skip）。
//  4. B3：时间轴新建弹层能选已建立的习惯：选中保存 ⇒ 落库行挂在该习惯上
//     （`source_type='habit'`）；不选 ⇒ 仍是手填行（`source_type='manual'`）。
//
// 判别性（把判据反向实现，对应用例必红）：
//  * 只在习惯页显示 FAB ⇒ 别的 tab 也显示 ⇒ 用例 1b 红；
//  * 打卡只 upsertCheckin 不回填 ⇒ 回填行 0 条 ⇒ 用例 2 / 3 红；
//  * 取消仍写 `status='skip'` ⇒ 用例 2b 的 status / value 断言红；
//  * 习惯入格自己插 plan_item（不经 TimelineStore）⇒ `source_id` 对不上 ⇒ 用例 4 红；
//  * 不选习惯时改走 createFromHabit ⇒ 用例 4b 的 `source_type` 断言红。
//
// 夹具照抄 b63 W3：内存 drift 库 + ProviderContainer 覆盖 + 真仓储；
// 禁用 `pumpAndSettle`（drift 活流会挂到超时），统一用 `_settle`。
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/l10n/l10n_scope.dart';
import 'package:fluxlog/src/mobile/mobile_home.dart';
import 'package:fluxlog/src/mobile/mobile_timeline.dart';
import 'package:fluxlog/src/mobile/mobile_timeline_rules.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// 固定「今天」，与 `todayProvider` 的覆盖同一天。
const String _today = '2026-12-05';

class _Harness {
  _Harness(this.db, this.repos, this.container);

  final FluxLogDatabase db;
  final FluxLogRepositories repos;
  final ProviderContainer container;

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b63-mobile-habits-backfill-test',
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

/// 造一条真库习惯（起算日 = 今天 ⇒ 今日排程里有它），返回 id。
Future<String> _seedHabit(
  WidgetTester tester,
  _Harness harness, {
  String name = 'B63 习惯',
}) async {
  await tester.runAsync(() async {
    await harness.repos.habit.create(name: name, startDate: _today);
  });
  final List<HabitData> habits = await tester.runAsync(
        () => harness.repos.habit.listScheduledFor(_today),
      ) ??
      <HabitData>[];
  return habits.single.id;
}

/// 当天里挂在某个习惯上的回填行（`source_type='habit'`）。
Future<List<PlanItemData>> _habitRows(
  WidgetTester tester,
  _Harness harness,
  String habitId,
) async {
  final List<PlanItemData> rows = await tester.runAsync(
        () => harness.repos.planItem.listByDate(_today),
      ) ??
      <PlanItemData>[];
  return rows
      .where((PlanItemData row) => row.sourceId == habitId)
      .toList(growable: false);
}

/// 打开发新建弹层的壳：点一下按钮把 [MobileTimelineCreateSheet] 作为模态弹层
/// 打开（与真机上「点时间格」同一条路由，弹层能正常 pop）。
Widget _createSheetApp() => _app(
      Scaffold(
        body: Builder(
          builder: (BuildContext context) => TextButton(
            key: const ValueKey<String>('open-create-sheet'),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (BuildContext sheetContext) =>
                  const MobileTimelineCreateSheet(
                date: _today,
                todayIso: _today,
                nowMinute: 600,
                startMinute: 600,
                intent: MobileSlotIntent.planned,
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );

void main() {
  group('B63 W4b · 习惯页 + 按钮', () {
    testWidgets('+ 按钮只在习惯 tab 出现，点它直接开新建表单并存成真习惯', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      await _pumpHome(tester, harness);
      await _settle(tester);

      // 今天 tab 不该有这个按钮。
      expect(_key('mobile-habits-fab-new'), findsNothing);

      await _tapKey(tester, 'mobile-tab-habits');
      await _settle(tester);
      expect(_key('mobile-habits-fab-new'), findsOneWidget);

      // 点 + ⇒ 直接是新建表单（不是管理列表）。
      await _tapKey(tester, 'mobile-habits-fab-new');
      await _settleRoute(tester);
      await _settle(tester);
      expect(_key('mobile-habit-create-sheet'), findsOneWidget);
      expect(_key('mobile-habit-name'), findsOneWidget);
      // 「管理列表」入口不该被这一步顶出来。
      expect(find.byKey(const ValueKey<String>('mobile-habit-new')), findsNothing);

      await tester.enterText(_key('mobile-habit-name'), 'W4b 晚饭后散步');
      await _tapKey(tester, 'mobile-habit-save');
      await _settleRoute(tester);
      await _settle(tester);

      // 真库里有这一条习惯（不是假按钮）。
      final List<HabitData> active = await tester.runAsync(
            () => harness.repos.habit.listActive(),
          ) ??
          <HabitData>[];
      expect(
        active.where((HabitData h) => h.name == 'W4b 晚饭后散步').length,
        1,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('B63 W4b · 打卡自动回填', () {
    testWidgets('习惯页打卡 ⇒ 同事务回填一行（habit 来源 / done）', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      final String habitId = await _seedHabit(tester, harness);

      await _pumpHome(tester, harness);
      await _settle(tester);
      await _tapKey(tester, 'mobile-tab-habits');
      await _settle(tester);

      await _tapKey(tester, 'mobile-habits-checkin-$habitId');
      await _settle(tester);

      final List<PlanItemData> rows = await _habitRows(tester, harness, habitId);
      expect(rows.length, 1, reason: '打卡后必须有且只有一条回填行');
      expect(rows.first.sourceType, 'habit');
      expect(rows.first.sourceId, habitId);
      expect(rows.first.isHabitRef, 1);
      expect(rows.first.status, 'done');
      expect(rows.first.date, _today);
      expect(tester.takeException(), isNull);
    });

    testWidgets('取消打卡 ⇒ 计数减到 0、勾选态回 false（decrement 口径）', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      final String habitId = await _seedHabit(tester, harness);

      await _pumpHome(tester, harness);
      await _settle(tester);
      await _tapKey(tester, 'mobile-tab-habits');
      await _settle(tester);

      final String checkboxKey = 'mobile-habits-checkin-$habitId';
      await _tapKey(tester, checkboxKey);
      await _settle(tester);
      expect(tester.widget<Checkbox>(_key(checkboxKey)).value, isTrue);

      await _tapKey(tester, checkboxKey);
      await _settle(tester);

      final HabitCheckinData? row = await tester.runAsync<HabitCheckinData?>(
        () => harness.repos.habit.findCheckin(habitId, _today),
      );
      expect(row, isNotNull);
      expect(row!.value, 0, reason: '取消 = decrement：计数减到 0');
      // 仓储保留那一行、`status` 不变（不是 `skip`）。
      expect(row.status, 'done');
      expect(tester.widget<Checkbox>(_key(checkboxKey)).value, isFalse);
      // 回填行是既成事实：取消计数不撤销它（与 PC 的 decrement 口径一致）。
      expect((await _habitRows(tester, harness, habitId)).length, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('今日页打卡 ⇒ 同样回填（第二个入口）', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      final String habitId = await _seedHabit(tester, harness);

      await _pumpHome(tester, harness);
      await _settle(tester);

      await _tapKey(tester, 'mobile-habit-$habitId');
      await _settle(tester);

      final List<PlanItemData> rows = await _habitRows(tester, harness, habitId);
      expect(rows.length, 1, reason: '今日页打卡也必须回填');
      expect(rows.first.sourceType, 'habit');
      expect(rows.first.sourceId, habitId);
      expect(rows.first.isHabitRef, 1);
      expect(rows.first.status, 'done');
      expect(tester.takeException(), isNull);
    });
  });

  group('B63 W4b · 今日页新建选习惯', () {
    testWidgets('选一个习惯保存 ⇒ 落库行挂在该习惯上', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      final String habitId = await _seedHabit(
        tester,
        harness,
        name: 'W4b 早起',
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: harness.container,
          child: _createSheetApp(),
        ),
      );
      await _settle(tester);
      await _tapKey(tester, 'open-create-sheet');
      await _settleRoute(tester);
      await _settle(tester);

      // 习惯选择控件在（没习惯时不该出现，这里有一条）。
      expect(_key('mobile-timeline-create-habit-$habitId'), findsOneWidget);
      await _tapKey(tester, 'mobile-timeline-create-habit-$habitId');
      await _settle(tester);

      // 标题默认取习惯名。
      final TextField field = tester.widget<TextField>(
        _key('mobile-timeline-create-title'),
      );
      expect(field.controller?.text, 'W4b 早起');

      await _tapKey(tester, 'mobile-timeline-create-save');
      await _settleRoute(tester);
      await _settle(tester);

      final List<PlanItemData> rows = await tester.runAsync(
            () => harness.repos.planItem.listByDate(_today),
          ) ??
          <PlanItemData>[];
      final List<PlanItemData> habitRows = rows
          .where((PlanItemData row) => row.sourceId == habitId)
          .toList(growable: false);
      expect(habitRows.length, 1);
      expect(habitRows.first.sourceType, 'habit');
      expect(habitRows.first.isHabitRef, 1);
      expect(habitRows.first.status, 'done');
      expect(habitRows.first.plannedStart, 600);
      expect(habitRows.first.plannedEnd, 615);
      expect(tester.takeException(), isNull);
    });

    testWidgets('不选习惯 ⇒ 仍是手填行（manual 路径不变）', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      await _seedHabit(tester, harness, name: 'W4b 早起');

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: harness.container,
          child: _createSheetApp(),
        ),
      );
      await _settle(tester);
      await _tapKey(tester, 'open-create-sheet');
      await _settleRoute(tester);
      await _settle(tester);

      await tester.enterText(
        _key('mobile-timeline-create-title'),
        'W4b 手填条目',
      );
      await _tapKey(tester, 'mobile-timeline-create-save');
      await _settleRoute(tester);
      await _settle(tester);

      final List<PlanItemData> rows = await tester.runAsync(
            () => harness.repos.planItem.listByDate(_today),
          ) ??
          <PlanItemData>[];
      final List<PlanItemData> manual = rows
          .where((PlanItemData row) => row.title == 'W4b 手填条目')
          .toList(growable: false);
      expect(manual.length, 1);
      expect(manual.first.sourceType, 'manual');
      expect(tester.takeException(), isNull);
    });
  });
}
