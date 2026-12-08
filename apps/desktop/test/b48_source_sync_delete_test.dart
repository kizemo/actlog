// apps/desktop/test/b48_source_sync_delete_test.dart
//
// B48 · 网格里删掉打卡 / 学习回填行，来源记录也要跟着消失。
//
// 用户原话：在日志主页面，通过打卡、学习回填进表格中的记录，如果直接在表格里
// 删除，也应该同步去除学习和习惯的原始记录，数据库应同步。
//
// 本文件走的是**真实 UI 通道**（单击 → Delete → 二次确认），不是直接调仓储：
// 仓储层的行为由 `packages/core_data/test/b48_source_sync_delete_test.dart`
// 逐条钉死；这里只证明「网格那三条删除通道确实接到了新方法上」。
//
//  ① 习惯行 ⇒ 删完 `habit_checkin` 的活行随之消失（打卡被撤销）；
//  ② 学习行 ⇒ 删完对应 `learning_session` 回到 `planned` 且 `completed_at` 清空。
//
// ③ 拖出即删（`_deleteByDragOut`）与 ① ② 共用同一个
// `softDeleteWithSource` 调用，未单独起 UI 用例：那种用法在测试视口里依赖
// 拖拽落点跑出 `_gridKey` 的渲染矩形，稳定性差，且不增加对「是否连带撤销」的
// 判别力。该通道的接线由 `day_grid.dart:1483` 一处直读可证。
//
// 等待口径照抄既有测试（b23_timeline_test / b19_learning_page_test）：
// widget test 跑在 fake-async 时钟下，**任何仓储 / DB 调用都必须包在
// `tester.runAsync` 里**，否则 Future 永不完成、测试挂到超时（既不绿也不红）。
// `runAsync` 返回 `T?`，取值统一用 `!`。禁用 `pumpAndSettle`（drift 流会挂）。
//
// 判别性：把 `day_grid.dart` 三处调用换回裸 `softDelete` ⇒ ① ② 全红。
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/widgets/timeline/day_grid.dart';

import 'l10n_harness.dart';

/// 固定「今天」= 被测日，避开未来日的拦截分支。
const String _today = '2026-11-09';

/// 二次确认层的确认按钮 key（与 `showConfirmDialog` 一致）。
const ValueKey<String> _confirmKey = ValueKey<String>('confirm-dialog-confirm');

/// 单用例上限：等待口径出错时快速红掉，不占满默认的 10 分钟。
const Timeout _caseTimeout = Timeout(Duration(minutes: 3));

final class _Harness {
  _Harness._(this.container, this.repos, this.db);

  final ProviderContainer container;
  final FluxLogRepositories repos;
  final FluxLogDatabase db;

  static _Harness create() {
    final db = openInMemoryFluxLogDatabase();
    final repos = FluxLogRepositories(db, deviceId: 'b48-source-sync');
    final container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
        selectedDateProvider.overrideWith((ref) => _today),
      ],
    );
    // `addTearDown` 按 LIFO 执行 ⇒ 先 dispose 容器、再 db.close。
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(container, repos, db);
  }

  /// 打一次卡（顺带回填出一条习惯行），返回那条 plan_item 的 id。
  ///
  /// 包 `runAsync`：这是真异步（sqlite + drift），fake-async 时钟下不会完成。
  Future<String> checkinHabit(WidgetTester tester, String name) async {
    return (await tester.runAsync(() async {
      final String habitId = await repos.habit.create(
        name: name,
        startDate: _today,
      );
      await repos.habit.incrementCheckinAndBackfill(
        habitId: habitId,
        date: _today,
        checkinMinute: 660,
      );
      final List<PlanItemData> rows = await db.select(db.planItem).get();
      return rows
          .firstWhere(
            (PlanItemData row) =>
                row.date == _today &&
                row.sourceType == 'habit' &&
                row.sourceId == habitId &&
                row.deletedAt == null,
          )
          .id;
    }))!;
  }

  /// 造一份资料 + 一个周一计划 + 一条「已学」日程 + 一条学习回填行，
  /// 返回 (plan_item id, planId, sectionId)。
  ///
  /// 其中 `watchSections(...).first` 要先订阅库流再取首值，同样必须跑在
  /// `runAsync` 的真时钟里，否则永远等不到第一帧。
  Future<(String, String, String)> learningRow(WidgetTester tester) async {
    return (await tester.runAsync(() async {
      final String categoryId = await repos.learning.upsertCategory(name: '语言');
      final String materialId = await repos.learning.upsertMaterial(
        categoryId: categoryId,
        title: '100小词走天下',
      );
      await repos.learning.replaceSections(materialId, <LearningSectionDraft>[
        const LearningSectionDraft(title: '第1节', minutes: 15),
      ]);
      final List<LearningSectionData> sections =
          await repos.learning.watchSections(materialId).first;
      final String sectionId = sections.single.id;
      final String planId = await repos.learning.createPlan(
        materialId: materialId,
        weekdayMask: WeekdayMask.monday,
        dailyMinutes: 15,
        startDay: _today,
      );
      await repos.learning.markSectionDone(
        planId: planId,
        sectionId: sectionId,
        day: _today,
      );
      final String? id = await repos.planItem.createLearningBackfill(
        date: _today,
        materialId: materialId,
        sectionId: sectionId,
        title: '第1节',
        plannedStart: 660,
        plannedEnd: 675,
      );
      expect(id, isNotNull, reason: '学习回填行必须真的落库，否则断言无对象');
      return (id!, planId, sectionId);
    }))!;
  }

  Future<void> mount(WidgetTester tester) {
    return tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: l10nScope(
          MaterialApp(home: Scaffold(body: DayGrid(date: _today))),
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

/// 等真库流回来（禁用 `pumpAndSettle`：drift 流会挂到超时）。
Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
  );
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
}

/// 收尾：卸掉界面放掉 drift 流订阅。
Future<void> _flushTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1));
}

Key _chip(String id) => ValueKey<String>('day-grid-entry-$id');

/// 指针单击条目并推过手势竞技场（外层 `onDoubleTap` 会 hold 住竞技场）。
Future<void> _tapEntry(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(_chip(id)));
  await _settle(tester);
}

/// 走完整的删除通道：单击 → `Delete` → 二次确认。
Future<void> _deleteViaKeyboard(WidgetTester tester, String id) async {
  await _tapEntry(tester, id);
  await tester.sendKeyEvent(LogicalKeyboardKey.delete);
  await _settle(tester);
  expect(
    find.byKey(_confirmKey),
    findsOneWidget,
    reason: '键盘删除必须先弹二次确认',
  );
  await tester.tap(find.byKey(_confirmKey));
  await _settle(tester);
}

/// 某 plan_item 的墓碑时间（没写过 ⇒ `null`）。
Future<int?> _deletedAtOf(
  WidgetTester tester,
  _Harness harness,
  String id,
) async {
  // 显式 `runAsync<int?>`：闭包内部既返回墓碑时间也返回 null，
  // 不写类型实参会把 T 推成 `int`，`null` 分支就过不了类型检查。
  return (await tester.runAsync<int?>(() async {
    final List<PlanItemData> rows = await harness.db.select(harness.db.planItem).get();
    for (final PlanItemData row in rows) {
      if (row.id == id) {
        return row.deletedAt;
      }
    }
    return null;
  }))!;
}

/// 某习惯某天的活行打卡（`deleted_at IS NULL`）。
Future<List<HabitCheckinData>> _liveCheckins(
  WidgetTester tester,
  _Harness harness,
  String habitId,
) async {
  return (await tester.runAsync(() async {
    final List<HabitCheckinData> rows =
        await harness.db.select(harness.db.habitCheckin).get();
    return rows
        .where(
          (HabitCheckinData row) =>
              row.habitId == habitId &&
              row.date == _today &&
              row.deletedAt == null,
        )
        .toList(growable: false);
  }))!;
}

/// 某计划某分节的全部日程行（裸数据类，够用）。
Future<List<LearningSessionData>> _sessionsOf(
  WidgetTester tester,
  _Harness harness,
  String planId,
  String sectionId,
) async {
  return (await tester.runAsync(() async {
    final List<LearningSessionData> rows =
        await harness.db.select(harness.db.learningSession).get();
    return rows
        .where(
          (LearningSessionData row) =>
              row.planId == planId && row.sectionId == sectionId,
        )
        .toList(growable: false);
  }))!;
}

void main() {
  testWidgets('① 习惯行：单击 → Delete → 确认 ⇒ 打卡记录一并撤销', (WidgetTester tester) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    final String id = await harness.checkinHabit(tester, '晨跑');
    await harness.mount(tester);
    await _settle(tester);

    expect(find.byKey(_chip(id)), findsOneWidget, reason: '先确认条目真的在网格里');
    final PlanItemData row = (await tester.runAsync(
      () async => (await harness.db.select(harness.db.planItem).get())
          .firstWhere((PlanItemData r) => r.id == id),
    ))!;
    final String habitId = row.sourceId!;
    expect(
      await _liveCheckins(tester, harness, habitId),
      hasLength(1),
      reason: '前置条件：打卡记录确实存在',
    );

    await _deleteViaKeyboard(tester, id);

    expect(find.byKey(_chip(id)), findsNothing, reason: '删掉的条目不再渲染');
    expect(
      await _deletedAtOf(tester, harness, id),
      isNotNull,
      reason: 'R4：软删不物理删',
    );
    expect(
      await _liveCheckins(tester, harness, habitId),
      isEmpty,
      reason: 'B48：删掉回填行 = 撤销那次打卡，习惯侧不能再显示今天已打卡',
    );

    await _flushTimers(tester);
  }, timeout: _caseTimeout);

  testWidgets('② 学习行：同一条通道删除 ⇒ 学习日程回到未学', (WidgetTester tester) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    final (String id, String planId, String sectionId) =
        await harness.learningRow(tester);
    await harness.mount(tester);
    await _settle(tester);

    expect(find.byKey(_chip(id)), findsOneWidget, reason: '先确认条目真的在网格里');
    expect(
      (await _sessionsOf(tester, harness, planId, sectionId)).single.status,
      LearningSessionStatus.done.code,
      reason: '前置条件：该分节已标记为已学',
    );

    await _deleteViaKeyboard(tester, id);

    expect(
      await _deletedAtOf(tester, harness, id),
      isNotNull,
      reason: 'R4：软删不物理删',
    );
    final LearningSessionData session =
        (await _sessionsOf(tester, harness, planId, sectionId)).single;
    expect(
      session.status,
      LearningSessionStatus.planned.code,
      reason: 'B48：删掉学习回填行 = 这次学习没发生，进度要退回去',
    );
    expect(
      session.completedAt,
      isNull,
      reason: '「学完了」这件事一并撤销',
    );

    await _flushTimers(tester);
  }, timeout: _caseTimeout);
}