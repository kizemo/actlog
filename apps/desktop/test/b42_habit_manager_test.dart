// =============================================================================
// B42 · 习惯管理页（去铅笔 / 就地编辑 / 打卡按钮 + 进度文案 / 计数落库）
// =============================================================================
// 覆盖 `docs\b42-plan.md` §3.3 的六条判据中的四条：
//   1. 习惯管理行：无 `habit-manager-edit-*` 铅笔节点；有 `habit-manager-checkin-*`
//      按钮；有 `habit-manager-progress-*` 且文案逐字 `N/M 日` / `N/M 周`；
//   2. 就地编辑：点名称 → 出现 `habit-manager-name-edit-*` → 回车 → 库中名称已变；
//   3. 频次就地编辑：点频次 → 出现 `habit-manager-freq-edit-*` → 保存 → 库中频次已变；
//   4. 计数落库：打卡 2 次 ⇒ `habit_checkin.value == 2`；撤销 ⇒ `== 1`；
//      另有周口径进度：「每周 5 次」本周打 2 次 ⇒ 文案 `2/5 周`。
//
// 判别性：断言读的是**仓储回读值**与**逐字文案**，不是「控件存在即通过」。
// =============================================================================
import 'package:fluxlog/src/pages/habit_manager_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'l10n_harness.dart';

/// 固定「今天」。2026-11-09 是**周一** —— 周口径用例靠这个事实取当周区间。
const String _today = '2026-11-09';

final class _Harness {
  _Harness._(this.container, this.repos, this.db);

  final ProviderContainer container;
  final FluxLogRepositories repos;
  final FluxLogDatabase db;

  static _Harness create() {
    final db = openInMemoryFluxLogDatabase();
    final repos = FluxLogRepositories(db, deviceId: 'b42-b2-habit-manager-test');
    final container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
      ],
    );
    // `addTearDown` 按 LIFO 执行 ⇒ 先 dispose 容器、再 db.close。
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(container, repos, db);
  }

  Future<String> addHabit(
    String name, {
    HabitFrequencyUnit? unit,
    int? times,
  }) {
    return repos.habit.createHabit(
      name: name,
      frequencyUnit: unit,
      frequencyTimes: times,
      startDate: '2026-11-01',
    );
  }

  Future<void> mountPage(WidgetTester tester) {
    return tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: l10nScope(
          MaterialApp(
            theme: AppTheme.light(DensityProfile.comfortable),
            home: const Scaffold(body: HabitManagerPage()),
          ),
        ),
      ),
    );
  }
}

void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 等真库流回来；刻意不用 `pumpAndSettle`（加载动画可能永不静止）。
Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
  );
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
}

/// 收尾：卸掉界面放掉 drift 流订阅，避免 tearDown 撞 pending timer。
Future<void> _flushTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1));
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await tester.pump();
}

Key _key(String value) => ValueKey<String>(value);

/// 进度文案的逐字断言（从 Text 控件读，不拼字符串猜）。
String _progressText(WidgetTester tester, String habitId) {
  final Finder finder = find.byKey(_key('habit-manager-progress-$habitId'));
  expect(finder, findsOneWidget, reason: '每行必须有进度文案');
  return tester.widget<Text>(finder).data!;
}

void main() {
  group('B42 习惯管理页 · 行内控件（C4 / C5）', () {
    testWidgets('去铅笔：没有 edit 入口，有打卡按钮与 `N/M 日` 进度', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      final String id = await harness.addHabit(
        '晨读',
        unit: HabitFrequencyUnit.day,
        times: 3,
      );
      await harness.mountPage(tester);
      await _settle(tester);

      // C4：铅笔图标必须**彻底消失**，且不得有等价入口顶替。
      expect(
        find.byKey(_key('habit-manager-edit-$id')),
        findsNothing,
        reason: 'C4 要求删除原铅笔按钮 key',
      );
      expect(
        find.byIcon(Icons.edit_outlined),
        findsNothing,
        reason: 'C4 要求删除 IconButton(Icons.edit_outlined)',
      );

      // C5：按钮表达打卡，不是 Checkbox。
      expect(find.byKey(_key('habit-manager-checkin-$id')), findsOneWidget);
      expect(find.byType(Checkbox), findsNothing, reason: 'C5 禁用 Checkbox');
      expect(find.text('打卡'), findsOneWidget);

      // C2：日频 ⇒ `N/M 日`，分子分母之间无空格。
      expect(_progressText(tester, id), '0/3 日');

      await _flushTimers(tester);
    });

    testWidgets('打卡 2 次 ⇒ 库中 value==2；撤销 ⇒ value==1（增量不是覆盖）', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      final String id = await harness.addHabit(
        '晨读',
        unit: HabitFrequencyUnit.day,
        times: 3,
      );
      await harness.mountPage(tester);
      await _settle(tester);

      await tester.tap(find.byKey(_key('habit-manager-checkin-$id')));
      await _settle(tester);
      expect(await harness.repos.habit.checkinCount(habitId: id, date: _today), 1);
      expect(_progressText(tester, id), '1/3 日');

      // 第二次点「打卡」必须**继续 +1**：若按钮仍是开关语义，这里会是 0。
      await tester.tap(find.byKey(_key('habit-manager-checkin-$id')));
      await _settle(tester);
      expect(
        await harness.repos.habit.checkinCount(habitId: id, date: _today),
        2,
        reason: 'C1：同习惯同一天累加到 value=2',
      );
      expect(_progressText(tester, id), '2/3 日');

      // 「撤销」独立成键，减法有下限。
      await tester.tap(find.byKey(_key('habit-manager-checkin-undo-$id')));
      await _settle(tester);
      expect(
        await harness.repos.habit.checkinCount(habitId: id, date: _today),
        1,
      );
      expect(_progressText(tester, id), '1/3 日');

      await _flushTimers(tester);
    });

    testWidgets('周口径：每周 5 次，本周打 2 次 ⇒ 文案 `2/5 周`', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      final String id = await harness.addHabit(
        '跑步',
        unit: HabitFrequencyUnit.week,
        times: 5,
      );
      // 2026-11-09 是周一 ⇒ 这两笔都落在同一个「周一起算」的桶里。
      await harness.repos.habit.incrementCheckin(habitId: id, date: '2026-11-09');
      await harness.repos.habit.incrementCheckin(habitId: id, date: '2026-11-10');

      await harness.mountPage(tester);
      await _settle(tester);

      expect(_progressText(tester, id), '2/5 周');

      await _flushTimers(tester);
    });

    testWidgets('未设频次退化为日口径（不是崩溃、也不是空白）', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      final String id = await harness.addHabit('无频次');
      await harness.mountPage(tester);
      await _settle(tester);

      // `frequencyTimes` 缺省 ⇒ 分母兜底 1。
      expect(_progressText(tester, id), '0/1 日');

      await _flushTimers(tester);
    });
  });

  group('B42 习惯管理页 · 就地编辑（C4）', () {
    testWidgets('名称：点文本进编辑 → 回车 → 库中名称已变', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      final String id = await harness.addHabit('晨读');
      await harness.mountPage(tester);
      await _settle(tester);

      expect(find.byKey(_key('habit-manager-name-edit-$id')), findsNothing);
      await tester.tap(find.byKey(_key('habit-manager-name-$id')));
      await tester.pump();
      expect(
        find.byKey(_key('habit-manager-name-edit-$id')),
        findsOneWidget,
        reason: 'C4：点名称文本必须就地变 TextField，不得弹对话框',
      );

      await tester.enterText(
        find.byKey(_key('habit-manager-name-edit-$id')),
        '晨读十五分',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await _settle(tester);

      final List<HabitData> habits = await harness.repos.habit.listActive();
      expect(
        habits.firstWhere((HabitData h) => h.id == id).name,
        '晨读十五分',
        reason: '回车提交必须写库',
      );
      expect(find.byKey(_key('habit-manager-name-edit-$id')), findsNothing);

      await _flushTimers(tester);
    });

    testWidgets('频次：点频次进编辑 → 选每周 + 次数 3 → 保存 → 库中已变', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      final String id = await harness.addHabit(
        '晨读',
        unit: HabitFrequencyUnit.day,
        times: 1,
      );
      await harness.mountPage(tester);
      await _settle(tester);

      expect(find.byKey(_key('habit-manager-freq-edit-$id')), findsNothing);
      await tester.tap(find.byKey(_key('habit-manager-freq-$id')));
      await tester.pump();
      expect(
        find.byKey(_key('habit-manager-freq-edit-$id')),
        findsOneWidget,
        reason: 'C4：点频次文本必须就地展开编辑器',
      );

      await tester.tap(find.byKey(_key('habit-manager-freq-unit-week-$id')));
      await tester.pump();
      await tester.enterText(
        find.byKey(_key('habit-manager-freq-times-$id')),
        '3',
      );
      await tester.tap(find.byKey(_key('habit-manager-freq-save-$id')));
      await _settle(tester);

      final HabitData habit = (await harness.repos.habit.listActive())
          .firstWhere((HabitData h) => h.id == id);
      expect(habit.frequencyUnit, HabitFrequencyUnit.week.code);
      expect(habit.frequencyTimes, 3);
      expect(find.byKey(_key('habit-manager-freq-edit-$id')), findsNothing);

      await _flushTimers(tester);
    });
  });
}