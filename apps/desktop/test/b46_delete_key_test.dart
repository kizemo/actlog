// apps/desktop/test/b46_delete_key_test.dart
//
// Task 46 · D-46-c 的判别性用例：**不手工夺焦**也能键盘删行。
//
// 旧契约（B43 · C5 ①）是「点选 → 手工把焦点送到行 → Delete」，实测那意味着
// 用户点完一行再按 Delete 是空转的 —— D-46-c 推翻它：指针单击计划行时
// `_onTapEntry` 自己把行级焦点交给该行，于是「点一行 → 按 Delete」直接成立。
//
// 本文件判验收判据 ①–④（`docs/b46-plan.md` §4 W1）：
//   ① 单击（**不手工夺焦**）→ Delete ⇒ 弹二次确认 ⇒ 确认 ⇒ 软删
//      （行消失 + `deleted_at` 非空）；
//   ② 取消 ⇒ 不写库（墓碑为空、行还在）；
//   ③ 点空白清选中 ⇒ Delete ⇒ 无弹窗无写入（负控）；
//   ④ 「习惯行」「学习行」与计划行走同一通道。
// ⑤（习惯行无尾字形）在 `test/timeline_day_grid_test.dart` 与
// `test/task53_chip_glyph_test.dart`；⑥⑦ 在 `test/shell_ledger_shell_test.dart`；
// ⑧ 在 `test/shell_nav_rail_test.dart` + `test/b30_week_table_no_word_break_test.dart`。
//
// 判别性：把 `_onTapEntry` 里的 `requestFocus()` 去掉 ⇒ ① / ④ 全红；
// 把 `_deleteSelected` 的「无选中直接 return」去掉 ⇒ ③ 红；
// 把 `_confirmDelete` 换成直接软删 ⇒ ① 的「确认前不许落墓碑」红。
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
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

/// 二次确认层的按钮 key（与 `showConfirmDialog` 一致）。
const ValueKey<String> _confirmKey = ValueKey<String>('confirm-dialog-confirm');
const ValueKey<String> _cancelKey = ValueKey<String>('confirm-dialog-cancel');

/// seed 出来的学习材料 / 小节（`seedLearningModule` 的固定 id）。
const String _materialId = 'lmat-seed-actlog-guide';
const String _sectionId = 'lsec-seed-fluxlog-2';

final class _Harness {
  _Harness._(this.container, this.repos, this.db);

  final ProviderContainer container;
  final FluxLogRepositories repos;
  final FluxLogDatabase db;

  static _Harness create() {
    final db = openInMemoryFluxLogDatabase();
    final repos = FluxLogRepositories(db, deviceId: 'b46-delete-key');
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

  /// 普通计划行（有时刻 ⇒ 落在网格里）。
  Future<String> addScheduled(String title, {int start = 540, int end = 570}) {
    return repos.planItem.createScheduled(
      date: _today,
      title: title,
      plannedStart: start,
      plannedEnd: end,
    );
  }

  /// 习惯回填行（来源 = 习惯，`origin_ref` 非空）。
  Future<String> addHabitRow(String name, {int start = 600, int end = 615}) async {
    final String habitId = await repos.habit.create(name: name, startDate: _today);
    return repos.planItem.createHabitRef(
      date: _today,
      habitId: habitId,
      title: name,
      plannedStart: start,
      plannedEnd: end,
    );
  }

  /// 学习回填行（来源 = 学习材料小节）。
  Future<String> addLearningRow({int start = 660, int end = 675}) async {
    await seedLearningModule(db);
    final String? id = await repos.planItem.createLearningBackfill(
      date: _today,
      materialId: _materialId,
      sectionId: _sectionId,
      title: '用日志帮助精进 —— FluxLog必读',
      plannedStart: start,
      plannedEnd: end,
    );
    expect(id, isNotNull, reason: '学习回填行必须真的落库，否则下面的断言无对象');
    return id!;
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
Key _ring(String id) => ValueKey<String>('day-grid-selected-ring-$id');

/// 库里那一行的墓碑时间（epoch ms）：行没被写过时返回 `null`。
Future<int?> _deletedAtOf(_Harness harness, String id) async {
  final rows = await harness.db.select(harness.db.planItem).get();
  for (final row in rows) {
    if (row.id == id) {
      return row.deletedAt;
    }
  }
  return null;
}

/// 指针单击条目（**不**手工夺焦）并推过手势竞技场。
///
/// 首段外面挂着 `onDoubleTap`，它 hold 住竞技场，内层 `InkWell.onTap` 要等
/// 超时才结算 —— 这与 `b43_plan_delete_and_todo_sync_test.dart` 的
/// `_tapEntry` + `_settle` 同一口径。
Future<void> _tapEntry(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(_chip(id)));
  await _settle(tester);
}

/// 行级 `Focus` 节点在 `_liveBody` 里以 `plan-row-focus-<id>` 挂出。
FocusNode? _rowNode(WidgetTester tester, String id) {
  final Finder f = find.byKey(ValueKey<String>('plan-row-focus-$id'));
  if (f.evaluate().isEmpty) {
    return null;
  }
  return tester.widget<Focus>(f).focusNode;
}

void main() {
  testWidgets('① 单击行（不手工夺焦）→ Delete → 确认 ⇒ 软删', (WidgetTester tester) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    final String id = await harness.addScheduled('写周报');
    await harness.mount(tester);
    await _settle(tester);

    expect(find.byKey(_chip(id)), findsOneWidget, reason: '先确认条目真的在网格里');

    await _tapEntry(tester, id);

    // D-46-c 的关键副作用：单击就把行级焦点交给该行（旧契约在此为空转）。
    expect(
      find.byKey(_ring(id)),
      findsOneWidget,
      reason: '单击只负责选中',
    );
    expect(
      FocusManager.instance.primaryFocus,
      _rowNode(tester, id),
      reason: 'D-46-c：单击必须把行级焦点交给该行，否则 Delete 全空转',
    );

    // 不调 `_focusRow`：只靠上面那次单击。
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await _settle(tester);

    expect(
      find.byKey(_confirmKey),
      findsOneWidget,
      reason: '键盘删除必须先弹二次确认，不许一按就删',
    );
    expect(
      await _deletedAtOf(harness, id),
      isNull,
      reason: '确认之前不许落墓碑',
    );

    await tester.tap(find.byKey(_confirmKey));
    await _settle(tester);

    expect(find.byKey(_chip(id)), findsNothing, reason: '删掉的条目不再渲染');
    expect(
      await _deletedAtOf(harness, id),
      isNotNull,
      reason: 'R4：软删不许物理删除行；墓碑必须写上',
    );

    await _flushTimers(tester);
  });

  testWidgets('② 同一条路径点取消 ⇒ 不写库、行还在', (WidgetTester tester) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    final String id = await harness.addScheduled('改需求');
    await harness.mount(tester);
    await _settle(tester);

    await _tapEntry(tester, id);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await _settle(tester);

    expect(find.byKey(_cancelKey), findsOneWidget, reason: '确认层必须给取消出口');

    await tester.tap(find.byKey(_cancelKey));
    await _settle(tester);

    expect(find.byKey(_confirmKey), findsNothing, reason: '取消后确认层必须收起');
    expect(find.byKey(_chip(id)), findsOneWidget, reason: '取消 ⇒ 行照旧渲染');
    expect(
      await _deletedAtOf(harness, id),
      isNull,
      reason: '取消 ⇒ 完全不动库（墓碑为空）',
    );

    await _flushTimers(tester);
  });

  testWidgets('③ 点空白清选中 ⇒ Delete ⇒ 无弹窗、无写入（负控）', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    final String id = await harness.addScheduled('写周报');
    await harness.mount(tester);
    await _settle(tester);

    await _tapEntry(tester, id);
    expect(find.byKey(_ring(id)), findsOneWidget, reason: '先真的选中它');

    // 网格底色上的点击只走 `_clearSelection`（day_grid.dart:505-506），
    // 取网格底部（≈23 点，条目在 9 点）保证落在空白处。
    final Rect grid = tester.getRect(find.byKey(const ValueKey<String>('day-grid')));
    await tester.tapAt(Offset(grid.center.dx, grid.bottom - 24));
    await _settle(tester);

    expect(find.byKey(_ring(id)), findsNothing, reason: '点空白必须清掉选中环');
    // 牙齿：焦点仍留在行上 ⇒ Delete 真的会被送进 DayGrid 的快捷键层，
    // 此时「什么都不发生」才证明是「无选中就不响应」在兜，而非快捷键没接通。
    expect(
      FocusManager.instance.primaryFocus,
      _rowNode(tester, id),
      reason: '清选中不动焦点，负控才有牙',
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await _settle(tester);

    expect(find.byKey(_confirmKey), findsNothing, reason: '无选中 ⇒ 不许弹确认层');
    expect(find.byKey(_chip(id)), findsOneWidget, reason: '无选中 ⇒ 行不许消失');
    expect(
      await _deletedAtOf(harness, id),
      isNull,
      reason: '无选中 ⇒ 一个字节都不许写',
    );

    await _flushTimers(tester);
  });

  testWidgets('④ 习惯行与学习行走同一删除通道', (WidgetTester tester) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    final String habitRow = await harness.addHabitRow('晨跑');
    final String learningRow = await harness.addLearningRow();
    await harness.mount(tester);
    await _settle(tester);

    for (final String id in <String>[habitRow, learningRow]) {
      expect(find.byKey(_chip(id)), findsOneWidget, reason: '两类条目都要先进网格');

      await _tapEntry(tester, id);
      expect(
        FocusManager.instance.primaryFocus,
        _rowNode(tester, id),
        reason: 'D-46-c 不按 kind / origin 分支，两类行同样可聚焦',
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await _settle(tester);
      expect(find.byKey(_confirmKey), findsOneWidget, reason: '两类行都要二次确认');

      await tester.tap(find.byKey(_confirmKey));
      await _settle(tester);

      expect(find.byKey(_chip(id)), findsNothing, reason: '两类行都要真的消失');
      expect(
        await _deletedAtOf(harness, id),
        isNotNull,
        reason: '习惯 / 学习行同样只软删，不许物理删',
      );
    }

    await _flushTimers(tester);
  });
}