// apps/desktop/test/b43_e_habit_checkin_paths_test.dart
//
// B43 · E 组：三个打卡入口的统一口径（回填式写入 / 在册习惯全集 / 共享失效清单）。
//
// 盯三件事（对应 B43 派工书 E1 / E2 / E3）：
//   1. E1 主区卡带的打卡必须走 `incrementCheckinAndBackfill` —— 打卡后方格视图里
//      必须有一条 `is_habit_ref = 1` 的回填行。旧实现走 `upsertCheckin`，一行都不落。
//   2. E2 右栏把**未排程但仍在册**的习惯拖进网格必须生效 —— 旧实现在
//      `habitsForTodayProvider` 里找习惯，未排程 ⇒ 找不到 ⇒ 静默丢弃这次拖拽。
//   3. E3 `Ctrl+D` 的目标习惯取自 `activeHabitsProvider`（在册全集），且写入同样
//      带回填 —— 旧实现取 `habitsForTodayProvider`，在非每日习惯未排程的那天按下去
//      只剩「今天没有待打卡的习惯」这条假失败。
//
// 判别性：三条用例都用**未排程的在册习惯**或**回填行数量**当判据，
// 断言读仓储回读结果，不靠「控件存在即通过」。
import 'package:fluxlog/src/pages/today_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:fluxlog/src/widgets/habit_checkin_strip.dart';
import 'package:fluxlog/src/widgets/timeline/day_grid.dart';
import 'package:fluxlog/src/widgets/timeline/slot_state.dart';
import 'package:fluxlog/src/widgets/timeline/todo_rail_panel.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'l10n_harness.dart';

/// 固定「今天」= 2026-11-09（周一）。
const String _today = '2026-11-09';

const ValueKey<String> _kGrid = ValueKey<String>('day-grid');
const ValueKey<String> _kRangeStart = ValueKey<String>('slot-range-start');
const ValueKey<String> _kRangeConfirm = ValueKey<String>('slot-range-confirm');

/// 内存真库 + 真仓储 + 固定今天 / 选中日。
final class _Harness {
  _Harness._(this.container, this.repos);

  final ProviderContainer container;
  final FluxLogRepositories repos;

  /// [selected] 必须与 `DayGrid` 的 `date` 相同：`planItemsProvider` 跟着选中日
  /// 走，两者错开的话网格拿到的会是另一天的行。
  static _Harness create({String selected = _today}) {
    final db = openInMemoryFluxLogDatabase();
    final repos = FluxLogRepositories(db, deviceId: 'b43-e-checkin-paths-test');
    final container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
        selectedDateProvider.overrideWith((ref) => selected),
      ],
    );
    // `addTearDown` 按 LIFO 执行 ⇒ 先登记关库、后登记销毁容器，
    // 实际顺序是「先 dispose 容器、再 db.close」。反过来会永久挂起：
    // 容器仍持有 drift 流订阅时 `db.close()` 永远等不到流收尾。
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(container, repos);
  }

  /// 挂主区打卡卡带（`HabitCheckinStrip`）。
  Future<void> mountStrip(WidgetTester tester) {
    return tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light(DensityProfile.comfortable),
          home: const Scaffold(body: HabitCheckinStrip()),
        ),
      ),
    );
  }

  /// 挂网格 + 右栏两个拖拽源。
  ///
  /// `HabitOverviewPanel` 不是装饰：它渲染 `overview-habit-<id>` 拖拽源，
  /// 且它是**唯一**读 `activeHabitsProvider` 的界面（未排程习惯照样列出）。
  Future<void> mountGrid(WidgetTester tester, String date) {
    return tester.pumpWidget(
      // `AppLocalizations.of` 走严格 `L10nScope.of`，补祖先。
      l10nScope(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light(DensityProfile.comfortable),
            home: Scaffold(
              body: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: DayGrid(date: date)),
                  SizedBox(
                    width: 240,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: const <Widget>[
                        TodoRailPanel(),
                        SizedBox(height: 12),
                        HabitOverviewPanel(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 挂今日页正文（含 `Shortcuts` 绑定与 `_TodayHabitMarks` 回写标记）。
  Future<void> mountTodayPage(WidgetTester tester) {
    return tester.pumpWidget(
      l10nScope(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light(DensityProfile.comfortable),
            home: const Scaffold(body: TodayPage()),
          ),
        ),
      ),
    );
  }
}

void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1600, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 等真库流回来。
Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
  );
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
}

/// 收尾：卸掉界面放掉 drift 流订阅（框架在 tearDown 之前就检查 pending timer）。
Future<void> _flushTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1));
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await tester.pump();
}

/// 网格里 [minute] 那一格的全局坐标（纵向 +1 躲开格线）。
Offset _gridPointFor(WidgetTester tester, int minute) {
  final Rect grid = tester.getRect(find.byKey(_kGrid));
  final double dy = (minute - kGridStartHour * 60) / 60 * kHourRowHeight;
  return Offset(grid.left + grid.width / 2, grid.top + dy + 1);
}

/// 从右轨条目拖到网格上 [minute] 处。
Future<void> _dragRailToGrid(
  WidgetTester tester, {
  required String railKey,
  required int minute,
}) async {
  final Offset from = tester.getCenter(find.byKey(ValueKey<String>(railKey)));
  final Offset to = _gridPointFor(tester, minute);
  final TestGesture gesture = await tester.startGesture(from);
  await tester.pump();
  await gesture.moveTo(Offset.lerp(from, to, 0.4)!);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.moveTo(Offset.lerp(from, to, 0.8)!);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.moveTo(to);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.up();
  await tester.pump();
  await _settle(tester);
}

/// 取 `TodayPage` 自己注册给 `Ctrl+D` 的意图实例。
///
/// 为什么这里不按真键：`Shortcuts` 只在自己**子树内**有主焦点时才收键，
/// 而裸挂 `TodayPage` 时焦点只能落在它上方（壳层是专门在 `Shortcuts` 之下留了
/// 焦点节点才按得动，见 `nav_shortcut_test.dart:99-114`）。物理按键 → 激活器
/// 这一段由 `nav_shortcut_test` 的 Ctrl+1…9 覆盖；本条用例钉的是 B43/E3 真正
/// 改动的部分：Ctrl+D 意图 → 目标习惯选择 → 写库口径。
Intent _ctrlDIntent(WidgetTester tester) {
  final Shortcuts shortcuts = tester.widget<Shortcuts>(
    find
        .descendant(
          of: find.byType(TodayPage),
          matching: find.byType(Shortcuts),
        )
        .first,
  );
  for (final MapEntry<ShortcutActivator, Intent> entry
      in shortcuts.shortcuts.entries) {
    final ShortcutActivator activator = entry.key;
    if (activator is SingleActivator &&
        activator.trigger == LogicalKeyboardKey.keyD &&
        activator.control) {
      return entry.value;
    }
  }
  throw StateError('TodayPage 没有给 Ctrl+D 绑定意图');
}

/// 在本页触发 `Ctrl+D` 对应的动作（越过焦点要求，见 [_ctrlDIntent]）。
Future<void> _invokeCtrlD(WidgetTester tester) async {
  final Object? result = Actions.invoke(
    tester.element(find.byType(DayGrid)),
    _ctrlDIntent(tester),
  );
  if (result is Future<void>) {
    await result;
  }
  await _settle(tester);
}

void main() {
  testWidgets('E1：卡带打卡走回填写入，方格视图里出现 is_habit_ref=1 的行', (tester) async {
    final _Harness harness = _Harness.create();
    // 每日排程 ⇒ 卡带今天一定列出它（卡带读 `habitsForTodayProvider`）。
    final String habitId = await harness.repos.habit.create(
      name: '晨间写作',
      scheduleType: 'daily',
      startDate: '2026-11-01',
    );
    await harness.repos.dayLog.ensureByDate(_today);

    await harness.mountStrip(tester);
    await _settle(tester);
    expect(find.text('○'), findsOneWidget);

    await tester.tap(find.text('晨间写作'));
    await _settle(tester);

    expect(
      await harness.repos.habit.checkinCount(habitId: habitId, date: _today),
      1,
    );
    // 判据：旧实现走 `upsertCheckin`（只写打卡表），这里会是 0 行。
    final List<PlanItemData> afterCheckin = await harness.repos.planItem
        .listByDate(_today);
    expect(afterCheckin, hasLength(1));
    expect(afterCheckin.single.title, '晨间写作');
    expect(afterCheckin.single.isHabitRef, 1);
    expect(find.text('✓'), findsOneWidget);

    // 再点一次 = 撤销。卡带的撤销是**软删**（既有 `habit_checkin_strip_test`
    // 把 `findCheckin` 为 null 钉死了），与右栏 / Ctrl+D 的计数式撤销不同口径。
    await tester.tap(find.text('晨间写作'));
    await _settle(tester);

    expect(await harness.repos.habit.findCheckin(habitId, _today), isNull);
    // 撤销只撤这条打卡记录，不回退已经回填的计划行（`decrementCheckinAndBackfill`
    // 同样只减计数），所以回填行仍在。
    expect(
      await harness.repos.planItem.listByDate(_today),
      hasLength(1),
      reason: '回填行是既成事实，撤销一次打卡不该删掉当天的计划记录',
    );

    await _flushTimers(tester);
  });

  testWidgets('E2：右栏把未排程的在册习惯拖进网格也能落格', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    // 周三习惯：2026-11-09 是周一 ⇒ 未排程，但仍在册（右栏照样列出来）。
    final String habitId = await harness.repos.habit.create(
      name: '周三复盘',
      scheduleType: 'weekdays',
      weekdays: '3',
      startDate: '2026-11-01',
    );
    await harness.repos.dayLog.ensureByDate(_today);

    // 前提（判据成立的前提，先钉死，免得后面绿得莫名其妙）。
    expect(
      await harness.repos.habit.listScheduledFor(_today),
      isEmpty,
      reason: '周三习惯不该出现在周一（2026-11-09）的排程里',
    );
    expect(
      (await harness.repos.habit.listActive()).map((h) => h.id),
      contains(habitId),
    );

    await harness.mountGrid(tester, _today);
    await _settle(tester);
    expect(find.byKey(ValueKey<String>('overview-habit-$habitId')), findsOneWidget);

    await _dragRailToGrid(
      tester,
      railKey: 'overview-habit-$habitId',
      minute: 10 * 60,
    );

    // 旧实现从 `habitsForTodayProvider` 找习惯 ⇒ 未排程找不到 ⇒ 连弹窗都不会出。
    expect(find.byKey(_kRangeStart), findsOneWidget);

    await tester.tap(find.byKey(_kRangeConfirm));
    await _settle(tester);

    final List<PlanItemData> plans =
        (await tester.runAsync(() => harness.repos.planItem.listByDate(_today)))!;
    expect(plans, hasLength(1));
    expect(plans.single.title, '周三复盘');
    expect(plans.single.isHabitRef, 1);
    expect(plans.single.plannedStart, 10 * 60);

    await _flushTimers(tester);
  });

  testWidgets('E3：Ctrl+D 从在册全集挑目标并回填，主区标记同步回显', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String habitId = await harness.repos.habit.create(
      name: '周三复盘',
      scheduleType: 'weekdays',
      weekdays: '3',
      startDate: '2026-11-01',
    );
    await harness.repos.dayLog.ensureByDate(_today);
    expect(await harness.repos.habit.listScheduledFor(_today), isEmpty);

    await harness.mountTodayPage(tester);
    await _settle(tester);
    expect(
      find.byKey(const ValueKey<String>('today-habit-marks')),
      findsNothing,
      reason: '还没打卡时主区不该有标记区',
    );

    await _invokeCtrlD(tester);

    // 旧实现取 `habitsForTodayProvider`：未排程 ⇒ 目标为空 ⇒ 一次写库都不发生。
    expect(
      await harness.repos.habit.checkinCount(habitId: habitId, date: _today),
      1,
    );
    final List<PlanItemData> plans =
        (await tester.runAsync(() => harness.repos.planItem.listByDate(_today)))!;
    expect(plans, hasLength(1));
    expect(plans.single.title, '周三复盘');
    expect(plans.single.isHabitRef, 1);

    // 主区标记读同一份打卡流 ⇒ 必须回显刚打卡的习惯名。
    expect(
      find.descendant(
        of: find.byKey(ValueKey<String>('today-habit-mark-$habitId')),
        matching: find.text('周三复盘'),
      ),
      findsOneWidget,
    );

    await _flushTimers(tester);
  });
}