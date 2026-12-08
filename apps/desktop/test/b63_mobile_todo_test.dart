// apps/desktop/test/b63_mobile_todo_test.dart
//
// B63 W2（A 组）判别性测试。锁七件事：
//  1. 默认只列 `open`；打开「显示已完成」才出现 `done`；
//  2. 新建待办真的写库，且默认同时捞入今日（`plan_item` 里查得到）；
//  3. 勾选圆圈把完成态写进库，且默认列表随即消失（不是只 setState）；
//  4. 空标题被挡住：库不变、弹层不关（不是「关了但没写」）；
//  5. 长按 → 操作单「捞入今日」真的写 `plan_item`；
//  6. 长按 → 操作单「删除」+ 二次确认真的写墓碑（`listWithDone` 查不到）；
//  7. 411 dp × 200% 字号，待办 tab 与更多 tab 都不 `RenderFlex overflowed`。
//
// 判别性样本（实测见 docs/b63-w2-report.md）：
//  * 把 `mobileTodosProvider` 改成恒走 `listOpen()` ⇒ 用例 1 红；
//  * 新建只 `create` 不 `pullToPlan` ⇒ 用例 2 红；
//  * 勾选只改本地状态 ⇒ 用例 3 红；
//  * 校验放行空标题 ⇒ 用例 4 红；
//  * 删除只从列表移除 ⇒ 用例 6 红；
//  * 卡片写死高度 ⇒ 用例 7 红。
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/l10n/l10n_scope.dart';
import 'package:fluxlog/src/mobile/mobile_home.dart';
import 'package:fluxlog/src/mobile/mobile_strings.dart';
import 'package:fluxlog/src/mobile_shell.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart' hide Todo;
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// 固定「今天」，与 seed 数据同一天。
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
      deviceId: 'b63-w2-todo-test',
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

/// 等真库流回来（禁用 `pumpAndSettle`：drift 的流会挂到超时）。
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

Future<void> _pumpTodoTab(WidgetTester tester, _Harness harness) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: harness.container,
      child: _app(const Scaffold(body: MobileTodoTab())),
    ),
  );
  await _settle(tester);
}

/// 点一个 key：先滚到可见再点（弹层是 `SingleChildScrollView`），点完等库。
Future<void> _tap(WidgetTester tester, String key) async {
  final Finder target = find.byKey(ValueKey<String>(key));
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await _settle(tester);
}

Future<String> _seed(WidgetTester tester, _Harness harness, String title) async {
  final String? id = await tester.runAsync(
    () => harness.repos.todo.create(title: title),
  );
  return id!;
}

Future<void> _longPressCard(WidgetTester tester, String id) async {
  await tester.longPress(
    find.byKey(ValueKey<String>('mobile-todo-card-$id')),
  );
  await _settle(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('默认只列 open：done 必须打开「显示已完成」才出现', (
    WidgetTester tester,
  ) async {
    final _Harness harness = _Harness.create();
    await _seed(tester, harness, 'B63 待办·未完成');
    const String doneTitle = 'B63 待办·已完成';
    final String doneId = await _seed(tester, harness, doneTitle);
    await tester.runAsync(() => harness.repos.todo.markDone(doneId));

    await _pumpTodoTab(tester, harness);
    expect(find.text('B63 待办·未完成'), findsOneWidget);
    expect(find.text(doneTitle), findsNothing);

    await _tap(tester, 'mobile-todo-show-done');
    expect(find.text(doneTitle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('新建待办：写库 + 默认同时捞入今日', (WidgetTester tester) async {
    final _Harness harness = _Harness.create();
    await _pumpTodoTab(tester, harness);

    await _tap(tester, 'mobile-todo-new');
    await tester.enterText(
      find.byKey(const ValueKey<String>('mobile-todo-title')),
      'B63 新建待办',
    );
    await tester.pump();
    await _tap(tester, 'mobile-todo-save');

    final List<Todo> todos =
        (await tester.runAsync(() => harness.repos.todo.listWithDone()))!;
    expect(todos.map((Todo todo) => todo.title), contains('B63 新建待办'));

    final plan =
        (await tester.runAsync(() => harness.repos.planItem.listByDate(_today)))!;
    expect(plan.map((item) => item.title), contains('B63 新建待办'));

    expect(find.byKey(const ValueKey<String>('mobile-todo-create-sheet')),
        findsNothing);
    expect(find.text('B63 新建待办'), findsOneWidget);
  });

  testWidgets('勾选圆圈：完成态写库，默认列表里随即消失', (WidgetTester tester) async {
    final _Harness harness = _Harness.create();
    final String id = await _seed(tester, harness, 'B63 勾选我');
    await _pumpTodoTab(tester, harness);
    expect(find.text('B63 勾选我'), findsOneWidget);

    await _tap(tester, 'mobile-todo-check-$id');

    final List<Todo> todos =
        (await tester.runAsync(() => harness.repos.todo.listWithDone()))!;
    expect(
      todos.firstWhere((Todo todo) => todo.id == id).status,
      TodoStatus.done,
    );
    expect(find.text('B63 勾选我'), findsNothing);
  });

  testWidgets('空标题挡住保存：不写库、弹层留在原地', (WidgetTester tester) async {
    final _Harness harness = _Harness.create();
    await _pumpTodoTab(tester, harness);

    await _tap(tester, 'mobile-todo-new');
    await _tap(tester, 'mobile-todo-save');

    final List<Todo> todos =
        (await tester.runAsync(() => harness.repos.todo.listWithDone()))!;
    expect(todos, isEmpty);
    expect(find.byKey(const ValueKey<String>('mobile-todo-create-sheet')),
        findsOneWidget);
  });

  testWidgets('长按操作单「捞入今日」真的写 plan_item', (WidgetTester tester) async {
    final _Harness harness = _Harness.create();
    final String id = await _seed(tester, harness, 'B63 捞我进今日');
    await _pumpTodoTab(tester, harness);

    await _longPressCard(tester, id);
    await _tap(tester, 'mobile-todo-action-plan');

    final plan =
        (await tester.runAsync(() => harness.repos.planItem.listByDate(_today)))!;
    expect(plan.map((item) => item.title), contains('B63 捞我进今日'));
  });

  testWidgets('长按操作单「删除」+ 二次确认真的写墓碑', (WidgetTester tester) async {
    final _Harness harness = _Harness.create();
    final String id = await _seed(tester, harness, 'B63 删掉我');
    await _pumpTodoTab(tester, harness);

    await _longPressCard(tester, id);
    await _tap(tester, 'mobile-todo-action-delete');
    await _tap(tester, 'mobile-todo-delete-confirm');

    final List<Todo> todos =
        (await tester.runAsync(() => harness.repos.todo.listWithDone()))!;
    expect(todos.any((Todo todo) => todo.id == id), isFalse);
    expect(find.text('B63 删掉我'), findsNothing);
  });

  testWidgets('411 dp × 200% 字号：待办 tab 与更多 tab 都不溢出', (
    WidgetTester tester,
  ) async {
    final _Harness harness = _Harness.create();
    await tester.runAsync(() async {
      await harness.repos.todo.create(
        title: '一个非常长的待办标题'.padRight(80, '长'),
        detail: '很长的内容' * 10,
        estMinutes: 1440,
        dueDate: _today,
        quadrant: 'Q1',
      );
    });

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

    await tester.tap(find.byKey(const ValueKey<String>('mobile-tab-todo')));
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey<String>('mobile-tab-more')));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  test('新增文案中英确实不同（不是单语硬编码）', () {
    final AppLocalizations zh = AppLocalizations.forLanguage(AppLanguage.zh);
    final AppLocalizations en = AppLocalizations.forLanguage(AppLanguage.en);
    expect(zh.mobileNavTodo, isNot(en.mobileNavTodo));
    expect(zh.mobileNavMore, isNot(en.mobileNavMore));
    expect(zh.mobileTodoTitle, isNot(en.mobileTodoTitle));
    expect(zh.mobileTodoShowDone, isNot(en.mobileTodoShowDone));
    expect(zh.mobileTodoEmpty, isNot(en.mobileTodoEmpty));
  });
}