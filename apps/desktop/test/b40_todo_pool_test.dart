// apps/desktop/test/b40_todo_pool_test.dart
//
// B40 批次验收：待办池四项调整（`docs/b40-plan.md` §3 C1–C18）。
//
// 钉子：
//   A. 表单动作改「确认」+「取消」：dense 小按钮、宽裕时与到期/芯片同行靠右，
//      不够宽时整组换行居中，任何宽度都不许溢出；标题提示改「待办内容（必填）」；
//   B. 点到期输入框弹全站唯一日历盘（`DatePickerSheet`），选定日期写回输入框；
//   C. 已完成的 ✅ 可再点一次回到 open（行内换回勾选框、仓储 completed_at 清空）；
//   D. 行内「捞入」退场改「删除」：先确认、取消不动数据、确认后软删且行与右栏
//      同时消失，已排进计划的行原样保留；列表列改「重要性 / 紧急性」。
//
// 判别性（旧实现必红）：把动作塞回一个不换行的 `Row` ⇒ A 的窄宽断言红；
// 日期框不给 `onTap` ⇒ B 红；✅ 只是静态文本 ⇒ C 红；删除直接物理删 ⇒ D 红。
import 'package:core_data/core_data.dart';
// drift 也导出同名 `Todo` 表类；本文件用域实体，故隐藏表类（L110 的面板清单来自 app.dart）。
import 'package:core_db/core_db.dart' hide Todo;
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxlog/src/app.dart';
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/pages/todo_pool_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:fluxlog/src/widgets/shell/ledger_shell.dart';
import 'package:fluxlog/src/widgets/shell/tool_rail.dart';

import 'l10n_harness.dart';

const String _today = '2026-11-09';

const ValueKey<String> _kTitle = ValueKey<String>('todo-new-title');
const ValueKey<String> _kDue = ValueKey<String>('todo-new-due');
const ValueKey<String> _kSubmit = ValueKey<String>('todo-new-submit');
const ValueKey<String> _kCancel = ValueKey<String>('todo-new-cancel');
const ValueKey<String> _kError = ValueKey<String>('todo-pool-error');
const ValueKey<String> _kMonthGrid = ValueKey<String>('month-grid');
const ValueKey<String> _kDialogConfirm = ValueKey<String>('confirm-dialog-confirm');
const ValueKey<String> _kDialogCancel = ValueKey<String>('confirm-dialog-cancel');

ValueKey<String> _rowKey(String id) => ValueKey<String>('todo-row-$id');

ValueKey<String> _doneKey(String id) => ValueKey<String>('todo-done-$id');

ValueKey<String> _markKey(String id) => ValueKey<String>('todo-done-mark-$id');

ValueKey<String> _planKey(String id) => ValueKey<String>('todo-plan-$id');

ValueKey<String> _deleteKey(String id) => ValueKey<String>('todo-delete-$id');

/// 内存真库 + 真仓储 + 固定今天 / 选中日。
final class _Harness {
  _Harness._(this.container, this.repos);

  final ProviderContainer container;
  final FluxLogRepositories repos;

  static _Harness create() {
    final db = openInMemoryFluxLogDatabase();
    final repos = FluxLogRepositories(db, deviceId: 'b40-todo-pool-test');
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
    return _Harness._(container, repos);
  }

  /// 只挂池子页本身（不套壳层）：宽度断言要的是池子页自己的布局。
  Future<void> mountBare(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.zh,
  }) {
    return tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: l10nScope(
          MaterialApp(
            theme: AppTheme.light(DensityProfile.comfortable),
            home: const Scaffold(body: TodoPoolPage()),
          ),
          language: language,
        ),
      ),
    );
  }

  /// 池子页 + 生产右轨并排挂：验证删除后「该条从右栏消失」。
  Future<void> mountWithRail(WidgetTester tester) {
    return tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: l10nScope(
          MaterialApp(
            theme: AppTheme.light(DensityProfile.comfortable),
            home: Builder(
              builder: (BuildContext context) => Scaffold(
                body: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    ToolRail(panels: todayRailPanels(context)),
                    const Expanded(
                      child: LedgerShell(
                        content: TodoPoolPage(),
                        currentNavId: 'inbox',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

void _useSurface(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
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

/// 收尾：卸掉界面放掉 drift 流订阅。
Future<void> _flushTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1));
}

String _fieldText(WidgetTester tester, ValueKey<String> key) {
  return tester.widget<TextField>(find.byKey(key)).controller!.text;
}

void main() {
  testWidgets('A · 表单：确认/取消同行靠右，窄时换行居中，均不溢出', (tester) async {
    _useSurface(tester, const Size(1200, 2000));
    final harness = _Harness.create();
    await harness.mountBare(tester);
    await _settle(tester);

    // 文案：确认 / 取消 + 标题提示改「内容」口径（C2 / C3 / C4）。
    expect(find.text('确认'), findsOneWidget);
    expect(find.text('取消'), findsOneWidget);
    expect(find.text('待办内容（必填）'), findsOneWidget);
    expect(find.text('待办标题（必填）'), findsNothing, reason: 'C2：旧提示必须撤场');

    final Rect submit = tester.getRect(find.byKey(_kSubmit));
    final Rect cancel = tester.getRect(find.byKey(_kCancel));
    final Rect due = tester.getRect(find.byKey(_kDue));
    expect(submit.top, moreOrLessEquals(cancel.top, epsilon: 0.5),
        reason: '确认与取消必须同一行');
    expect(submit.left, greaterThan(due.right), reason: '按钮组靠右，不挤到期框');
    expect(submit.width, lessThan(80), reason: 'C3：按钮要窄，不许铺满整行');
    expect(tester.takeException(), isNull);

    // 窄宽：整组换到下一行并居中（字号缩放铁律的兜底）。
    _useSurface(tester, const Size(380, 1800));
    await tester.pump();
    await _settle(tester);

    final Rect narrowSubmit = tester.getRect(find.byKey(_kSubmit));
    final Rect narrowCancel = tester.getRect(find.byKey(_kCancel));
    final Rect narrowDue = tester.getRect(find.byKey(_kDue));
    expect(narrowSubmit.top, greaterThan(narrowDue.bottom),
        reason: '不够宽 ⇒ 按钮组换行');
    expect(narrowSubmit.top, moreOrLessEquals(narrowCancel.top, epsilon: 0.5));
    final double groupMid = (narrowSubmit.left + narrowCancel.right) / 2;
    final double pageMid =
        tester.getRect(find.byType(TodoPoolPage)).center.dx;
    expect(groupMid, moreOrLessEquals(pageMid, epsilon: 2),
        reason: '换行后按钮组居中');
    expect(tester.takeException(), isNull);

    await _flushTimers(tester);
  });

  testWidgets('A · 取消：清空输入、焦点回标题、不落库也不报错', (tester) async {
    _useSurface(tester, const Size(1200, 2000));
    final harness = _Harness.create();
    await harness.mountBare(tester);
    await _settle(tester);

    await tester.enterText(find.byKey(_kTitle), '要放弃的待办');
    await tester.enterText(find.byKey(_kDue), '2026-11-20');
    await tester.tap(find.byKey(_kCancel));
    await _settle(tester);

    expect(find.byKey(_kError), findsNothing, reason: 'C4：取消不是错误路径');
    expect(_fieldText(tester, _kTitle), isEmpty);
    expect(_fieldText(tester, _kDue), isEmpty);
    expect(
      tester.widget<TextField>(find.byKey(_kTitle)).focusNode!.hasFocus,
      isTrue,
      reason: 'C4：取消后焦点回标题，接着敲键盘就能重来',
    );
    expect(await tester.runAsync(() => harness.repos.todo.listOpen()), isEmpty);
    expect(
      await tester.runAsync(() => harness.repos.planItem.listByDate(_today)),
      isEmpty,
    );

    await _flushTimers(tester);
  });

  testWidgets('B · 点到期框弹日历盘，选定日期写回输入框', (tester) async {
    _useSurface(tester, const Size(1200, 2000));
    final harness = _Harness.create();
    await harness.mountBare(tester);
    await _settle(tester);

    expect(_fieldText(tester, _kDue), isEmpty);
    await tester.tap(find.byKey(_kDue));
    await _settle(tester);
    expect(find.byKey(_kMonthGrid), findsOneWidget, reason: 'C6：必须弹日历盘');

    await tester.tap(find.byKey(const ValueKey<String>('day-2026-11-20')));
    await tester.pump();
    await tester.tap(find.text('确定'));
    await _settle(tester);

    expect(find.byKey(_kMonthGrid), findsNothing, reason: '选定后盘子要收起');
    expect(_fieldText(tester, _kDue), '2026-11-20');

    await _flushTimers(tester);
  });

  testWidgets('C · 已完成的 ✅ 可再点回头：回到 open，行内换回勾选框', (tester) async {
    _useSurface(tester, const Size(1200, 2000));
    final harness = _Harness.create();
    final String todoId = (await tester.runAsync(
      () => harness.repos.todo.create(title: '点回去'),
    ))!;
    await tester.runAsync(() => harness.repos.todo.markDone(todoId));
    await harness.mountBare(tester);
    await _settle(tester);

    expect(find.byKey(_markKey(todoId)), findsOneWidget);
    expect(find.byKey(_doneKey(todoId)), findsNothing);
    // 已完成行不给「加入计划」，但删除仍在（C10 / C14）。
    expect(find.byKey(_planKey(todoId)), findsNothing);
    expect(find.byKey(_deleteKey(todoId)), findsOneWidget);

    await tester.tap(find.byKey(_markKey(todoId)));
    await _settle(tester);

    expect(find.byKey(_doneKey(todoId)), findsOneWidget, reason: 'C13：点 ✅ 回到未完成');
    expect(find.byKey(_markKey(todoId)), findsNothing);
    final Todo row =
        (await tester.runAsync(() => harness.repos.todo.listWithDone()))!.single;
    expect(row.status, TodoStatus.open);
    expect(row.completedAt, isNull, reason: 'C13：completed_at 必须清回 NULL');

    await _flushTimers(tester);
  });

  testWidgets('D · 删除：确认框可取消；确认后软删，行与右栏同时消失', (tester) async {
    _useSurface(tester, const Size(1600, 2400));
    final harness = _Harness.create();
    final String todoId = (await tester.runAsync(
      () => harness.repos.todo.create(title: '删掉我', dueDate: '2026-11-12'),
    ))!;
    await tester.runAsync(() => harness.repos.todo.pullToPlan(todoId, _today));
    await harness.mountWithRail(tester);
    await _settle(tester);

    final railText = find.descendant(
      of: find.byType(ToolRail),
      matching: find.text('删掉我'),
    );
    expect(railText, findsOneWidget, reason: '前置：右栏看得见');
    // 列表列：Q1 之外一律按 quadrant 推导，这条没填象限 ⇒ 两格都是 '—'。
    expect(find.text('重要性'), findsOneWidget, reason: 'C9：表头换成重要性');

    // 第一次：取消 ⇒ 数据一动不动。
    await tester.tap(find.byKey(_deleteKey(todoId)));
    await _settle(tester);
    expect(find.byKey(_kDialogConfirm), findsOneWidget, reason: 'C12：删除必须先确认');
    await tester.tap(find.byKey(_kDialogCancel));
    await _settle(tester);

    expect(find.byKey(_rowKey(todoId)), findsOneWidget);
    expect(
      await tester.runAsync(() => harness.repos.todo.listWithDone()),
      hasLength(1),
      reason: '取消删除不许动数据',
    );

    // 第二次：确认 ⇒ 软删，行与右栏一起消失，计划行保留。
    await tester.tap(find.byKey(_deleteKey(todoId)));
    await _settle(tester);
    await tester.tap(find.byKey(_kDialogConfirm));
    await _settle(tester);

    expect(find.byKey(_rowKey(todoId)), findsNothing);
    expect(railText, findsNothing, reason: '软删后右栏不再列出');
    expect(
      await tester.runAsync(() => harness.repos.todo.listWithDone()),
      isEmpty,
      reason: 'C12：软删走 deleted_at，listWithDone 也要排除',
    );
    expect(
      await tester.runAsync(() => harness.repos.planItem.listByDate(_today)),
      hasLength(1),
      reason: 'C12：不级联 plan_item',
    );

    await _flushTimers(tester);
  });

  testWidgets('D · en 态：表头 Importance / Urgency，动作 Confirm / Cancel',
      (tester) async {
    _useSurface(tester, const Size(1200, 2000));
    final harness = _Harness.create();
    await tester.runAsync(() async {
      final repos = harness.container.read(repositoriesProvider);
      await repos.todo.create(title: 'already here', quadrant: 'Q1');
    });
    await harness.mountBare(tester, language: AppLanguage.en);
    await _settle(tester);

    for (final head in <String>[
      'Done',
      'Title',
      'Importance',
      'Urgency',
      'Due',
      'Action',
    ]) {
      expect(find.text(head), findsOneWidget, reason: 'en 表头缺列：$head');
    }
    expect(
      find.descendant(
        of: find.byKey(_kSubmit),
        matching: find.text('Confirm'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(_kCancel),
        matching: find.text('Cancel'),
      ),
      findsOneWidget,
    );
    // Q1 ⇒ 重要性 / 紧急性两格都是肯定态。
    expect(find.text('Important'), findsWidgets);
    expect(find.text('Urgent'), findsWidgets);

    await _flushTimers(tester);
  });
}