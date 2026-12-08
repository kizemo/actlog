// apps/desktop/test/task39_todo_pool_test.dart
//
// Task 39 · W2 回归：「添加待办」后待办列表看不到。
//
// 根因在数据层：`TodoRepository.pullToPlan` 曾顺带把 todo 置 `done`，
// 而待办池只查 `status='open'`，于是「同时捞入今天」的待办一提交就从池子消失。
// 这里走真实面板提交，钉住：
//   1. 默认勾选「同时捞入今天」时，提交后待办**仍**在待办池（`todoPoolProvider` 有它）；
//   2. 今天计划里同时出现该条（plan_item 一条，来源是 todo）。
import 'package:core_data/core_data.dart';
// core_db 也导出同名 Todo（drift 表类）；这里要的是 core_domain 的实体。
import 'package:core_db/core_db.dart' hide Todo;
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/providers_p1.dart';
import 'package:fluxlog/src/pages/todo_pool_page.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:fluxlog/src/widgets/quick_todo_dialog.dart';

import 'l10n_harness.dart';

const String _today = '2026-11-09';
const ValueKey<String> _openKey = ValueKey<String>('test-open-todo-dialog');

final class _Harness {
  _Harness._(this.container, this.db);

  final ProviderContainer container;
  final FluxLogDatabase db;

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'task39-todo-pool-test',
    );
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
      ],
    );
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(container, db);
  }

  Future<void> mount(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        // 手写面板与池子页都走 `AppLocalizations.of(context)`。
        child: l10nScope(
          MaterialApp(
            theme: AppTheme.light(DensityProfile.comfortable),
            home: Scaffold(
              body: Builder(
                builder: (BuildContext context) => Center(
                  child: TextButton(
                    key: _openKey,
                    onPressed: () => showQuickTodoDialog(context),
                    child: const Text('手写一条'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  /// 挂载**待办池页**本身（不走手写面板）：验证池子页自己的新建入口。
  Future<void> mountPool(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: l10nScope(
          MaterialApp(
            theme: AppTheme.light(DensityProfile.comfortable),
            home: const Scaffold(
              body: SingleChildScrollView(child: TodoPoolPage()),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }
}

void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 等真库流回来（禁用 `pumpAndSettle`：drift 流会挂到超时）。
Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
}

Future<void> _flushTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1));
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await tester.pump();
}

void main() {
  testWidgets('同时捞入今天 ⇒ 提交后待办仍在待办池，且今日计划多一条', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await harness.mount(tester);

    await tester.tap(find.byKey(_openKey));
    await _settle(tester);

    // 标题字段是面板里第一个 TextField；「同时捞入今天」默认已勾选。
    await tester.enterText(find.byType(TextField).first, '给客户回信');
    await tester.pump();
    await tester.tap(find.text('保存'));
    await _settle(tester);

    final List<Todo>? pool = await tester.runAsync(
      () => harness.container.read(todoPoolProvider.future),
    );
    expect(
      (pool ?? const <Todo>[]).map((Todo t) => t.title),
      contains('给客户回信'),
      reason: '待办池必须仍能看到刚添加的这条',
    );

    final List<PlanItemData>? rows = await tester.runAsync(
      () => harness.db.select(harness.db.planItem).get(),
    );
    final List<PlanItemData> items = rows ?? const <PlanItemData>[];
    expect(items, hasLength(1), reason: '默认勾选 ⇒ 今日计划恰好一条');
    expect(items.single.sourceType, PlanSourceType.todo.code);
    expect(items.single.title, '给客户回信');

    await _flushTimers(tester);
  });

  testWidgets('池子页新建入口：预估/单位控件已撤场 ⇒ 落库 estMinutes 为 null 且仍 open', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await harness.mountPool(tester);
    await _settle(tester);

    // B39 C2：预估输入与单位选择器整条撤场，表单只剩标题 / 到期 / 两轴。
    expect(
      find.byKey(const ValueKey<String>('todo-new-est')),
      findsNothing,
      reason: '预估输入必须已撤场',
    );
    expect(
      find.byKey(const ValueKey<String>('todo-pool-est-unit-hour')),
      findsNothing,
      reason: '单位选择器必须已撤场',
    );

    await tester.enterText(
      find.byKey(const ValueKey<String>('todo-new-title')),
      '读一章书',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('todo-new-submit')));
    await _settle(tester);

    final List<TodoData>? rows = await tester.runAsync(
      () => harness.db.select(harness.db.todo).get(),
    );
    final List<TodoData> created = (rows ?? const <TodoData>[])
        .where((TodoData row) => row.title == '读一章书')
        .toList();
    expect(created, hasLength(1), reason: '点一次新建只写一条');
    expect(
      created.single.estMinutes,
      isNull,
      reason: '预估已撤场 ⇒ 落库必须是 null，不能凭空补数',
    );
    expect(created.single.status, 'open', reason: '新建不排期 ⇒ 不该顺手置 done');

    await _flushTimers(tester);
  });

  testWidgets('两个输入点 chip 前缀互不串台：池子页预估芯片已撤场、手写面板仍接线', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await harness.mountPool(tester);
    await _settle(tester);
    // B39 C2：池子页的预估芯片整条撤场，但「不串台」的阴性对照仍然成立。
    expect(
      find.byKey(const ValueKey<String>('todo-pool-est-unit-hour')),
      findsNothing,
      reason: '池子页的预估芯片必须已撤场',
    );
    expect(
      find.byKey(const ValueKey<String>('quick-todo-est-unit-hour')),
      findsNothing,
      reason: '池子页不该混进手写面板的前缀',
    );

    await harness.mount(tester);
    await tester.tap(find.byKey(_openKey));
    await _settle(tester);
    expect(
      find.byKey(const ValueKey<String>('quick-todo-est-unit-hour')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('todo-pool-est-unit-hour')),
      findsNothing,
      reason: '手写面板不该混进池子页的前缀',
    );

    await _flushTimers(tester);
  });
}