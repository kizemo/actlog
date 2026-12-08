// B26 · D3（C12–C17）：项目页「就地改标题」—— 项目标题与任务行标题单击变输入框
// 并落库。
//
// 锁的判据（docs/b26-plan.md §5）：
//   ⑦ 项目标题回车 ⇒ 落库、恰好一条 oplog、卡片换上新值；
//   ⑧ 任务行标题回车 ⇒ `project_milestone` 恰好一条 oplog，不牵连别的表；
//   ⑨ 里程碑改名后，排期生成的那条待办标题同步（且不新增第二条待办）；
//   ⑫ 空 / 全空白 ⇒ 零写库 + 提示可见 + 旧标题仍在（项目名、任务名各一例）；
//   ⑬ Esc ⇒ 零写库、标题回到旧值；
//   C14 值未变回车 ⇒ 零写库。
//
// 「renameProject / renameMilestone 各调 1 次」用 **oplog 增量** 判：页面自己
// `ProjectStore(ref.read(repositoriesProvider))` 造 store（`projects_page.dart:136`），
// 没有注入点 ⇒ 数不了调用次数。两条通道都是一次成功改名写一条 oplog，oplog 增量
// 恒等于 1 与「只成功调 1 次」在可观测量上等价，而且能抓住真实风险——「回车提交 →
// 退出编辑态 → 失焦再提交一次」的二连击（那会变成 2 条）。
import 'package:fluxlog/src/data/project_store.dart';
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/l10n/l10n_scope.dart';
import 'package:fluxlog/src/pages/projects_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart' hide Todo;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

const String _today = '2026-11-09';
const String _projectName = '写一本书';
const String _milestoneTitle = '第一章';
const String _start = '2026-11-03';
const String _end = '2026-11-06';

/// 项目标题与任务行标题共用一套 key 契约（`_InlineTitle.keyPrefix`）。
const String _projectPrefix = 'project-title';
const String _milestonePrefix = 'project-milestone-title';

final AppLocalizations _t = AppLocalizations.zh;

/// 页面所需的容器 + 内存数据库（与 b24 / b25 的项目页回归文件同构）。
final class _Harness {
  _Harness._(this.db, this.container, this.store);

  final FluxLogDatabase db;
  final ProviderContainer container;
  final ProjectStore store;

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b26-inline-title',
    );
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
        selectedDateProvider.overrideWith((ref) => _today),
      ],
    );
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(db, container, ProjectStore(repos));
  }

  Future<void> mount(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: L10nScope(
          localizations: _t,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(DensityProfile.comfortable),
            home: const Scaffold(body: ProjectsPage()),
          ),
        ),
      ),
    );
  }
}

void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 2200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 等 drift 流把项目列表推上来；`pumpAndSettle` 会挂到超时，只能定时泵。
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 30));
  }
}

/// 卸载表单，让「停止输入」计时器在 `dispose` 里被撤掉（否则报 Timer 仍挂起）。
Future<void> _flushTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1));
}

/// 一个项目 + 一条任务；[scheduled] = 排上期（会同步落一条待办）。
Future<({String projectId, String milestoneId})> _seed(
  _Harness harness, {
  bool scheduled = false,
}) async {
  final String projectId = await harness.store.createProject(name: _projectName);
  final String milestoneId = await harness.store.createMilestone(
    projectId: projectId,
    title: _milestoneTitle,
  );
  if (scheduled) {
    await harness.store.setMilestoneRange(
      milestoneId: milestoneId,
      startDate: _start,
      targetDate: _end,
    );
  }
  return (projectId: projectId, milestoneId: milestoneId);
}

Future<int> _oplogCountOf(
  _Harness harness,
  String table,
  String entityId,
) async {
  final rows = await harness.db.select(harness.db.oplog).get();
  return rows
      .where((row) => row.entityTable == table && row.entityId == entityId)
      .length;
}

Future<int> _oplogTableCount(_Harness harness, String table) async {
  final rows = await harness.db.select(harness.db.oplog).get();
  return rows.where((row) => row.entityTable == table).length;
}

Future<String> _projectNameOf(_Harness harness, String id) async {
  final row = await (harness.db.select(harness.db.project)
        ..where((t) => t.id.equals(id)))
      .getSingle();
  return row.name;
}

Future<String> _milestoneTitleOf(_Harness harness, String id) async {
  final row = await (harness.db.select(harness.db.projectMilestone)
        ..where((t) => t.id.equals(id)))
      .getSingle();
  return row.title;
}

Future<List<String>> _todoTitles(_Harness harness) async {
  final rows = await harness.db.select(harness.db.todo).get();
  return <String>[for (final row in rows) row.title];
}

Future<({String id, String title})> _onlyTodo(_Harness harness) async {
  final rows = await harness.db.select(harness.db.todo).get();
  expect(rows.length, 1, reason: '排一次期只该生成一条待办');
  return (id: rows.single.id, title: rows.single.title);
}

String _textKey(String prefix, String id) => '$prefix-text-$id';

String _fieldKey(String prefix, String id) => '$prefix-field-$id';

/// 单击标题 ⇒ 就地进编辑态；返回输入框 finder。
Future<Finder> _clickTitle(
  WidgetTester tester,
  String prefix,
  String id,
) async {
  expect(
    find.byKey(ValueKey<String>(_fieldKey(prefix, id))),
    findsNothing,
    reason: '进编辑态之前不该已经有输入框',
  );
  await tester.tap(find.byKey(ValueKey<String>(_textKey(prefix, id))));
  // 第一帧把 `TextField` 挂进树，post-frame 回调再聚焦 + 全选。
  await tester.pump();
  await tester.pump();
  final Finder field = find.byKey(ValueKey<String>(_fieldKey(prefix, id)));
  expect(field, findsOneWidget, reason: '单击标题应就地变输入框');
  return field;
}

/// 回车提交一次并等落库 / 重读。
Future<void> _submit(WidgetTester tester, Finder field) async {
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
  await _settle(tester);
}

void main() {
  testWidgets('判据 7 / C12：项目标题单击就地变输入框，回车落库恰好一条 oplog',
      (WidgetTester tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final ids = await _seed(harness);
    await harness.mount(tester);
    await _settle(tester);

    // 文本态：稳定 key 挂在 `Text` 上，且此时没有输入框。
    expect(
      find.byKey(ValueKey<String>(_textKey(_projectPrefix, ids.projectId))),
      findsOneWidget,
    );

    final int before = await _oplogCountOf(harness, 'project', ids.projectId);

    final Finder field =
        await _clickTitle(tester, _projectPrefix, ids.projectId);

    // C12：全选 + 已聚焦（全选才符合「就地改名」而不是「在尾部续写」）。
    final TextField widget = tester.widget<TextField>(field);
    expect(
      widget.controller!.selection,
      TextSelection(baseOffset: 0, extentOffset: _projectName.length),
    );
    expect(widget.focusNode!.hasFocus, isTrue);

    await tester.enterText(field, '写一本书（二版）');
    await _submit(tester, field);

    expect(await _projectNameOf(harness, ids.projectId), '写一本书（二版）');
    // 「renameProject 恰好 1 次」的可观测等价物：一条 oplog，不多不少。
    expect(
      await _oplogCountOf(harness, 'project', ids.projectId),
      before + 1,
    );

    // 回到文本态，并换上新值（父级重读后回灌）。
    expect(
      find.byKey(ValueKey<String>(_fieldKey(_projectPrefix, ids.projectId))),
      findsNothing,
    );
    expect(
      find.byKey(ValueKey<String>(_textKey(_projectPrefix, ids.projectId))),
      findsOneWidget,
    );
    expect(find.text('写一本书（二版）'), findsWidgets);

    await _flushTimers(tester);
  });

  testWidgets('判据 8 / C13：任务行标题单击就地编辑，回车只改这一张表',
      (WidgetTester tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final ids = await _seed(harness);
    await harness.mount(tester);
    await _settle(tester);

    final int milestoneBefore =
        await _oplogCountOf(harness, 'project_milestone', ids.milestoneId);
    final int projectBefore =
        await _oplogCountOf(harness, 'project', ids.projectId);

    final Finder field =
        await _clickTitle(tester, _milestonePrefix, ids.milestoneId);
    await tester.enterText(field, '第二章');
    await _submit(tester, field);

    expect(await _milestoneTitleOf(harness, ids.milestoneId), '第二章');
    expect(
      await _oplogCountOf(harness, 'project_milestone', ids.milestoneId),
      milestoneBefore + 1,
    );
    // C13：改名不触发别的写库（项目名没被顺手改掉）。
    expect(
      await _oplogCountOf(harness, 'project', ids.projectId),
      projectBefore,
    );
    expect(await _projectNameOf(harness, ids.projectId), _projectName);

    await _flushTimers(tester);
  });

  testWidgets('判据 9：里程碑改名后，排期生成的关联待办标题同步',
      (WidgetTester tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final ids = await _seed(harness, scheduled: true);
    await harness.mount(tester);
    await _settle(tester);

    final ({String id, String title}) todo = await _onlyTodo(harness);
    expect(todo.title, _milestoneTitle);
    final int todoOplogBefore = await _oplogCountOf(harness, 'todo', todo.id);

    final Finder field =
        await _clickTitle(tester, _milestonePrefix, ids.milestoneId);
    await tester.enterText(field, '第二章');
    await _submit(tester, field);

    expect(await _milestoneTitleOf(harness, ids.milestoneId), '第二章');
    // 同步的是**同一条**待办：标题换新，且没有第二条被插进来。
    final ({String id, String title}) after = await _onlyTodo(harness);
    expect(after.id, todo.id);
    expect(await _todoTitles(harness), <String>['第二章']);
    expect(
      await _oplogCountOf(harness, 'todo', todo.id),
      todoOplogBefore + 1,
    );

    await _flushTimers(tester);
  });

  testWidgets('判据 12 / C16：项目名留空 ⇒ 零写库、旧名仍在、提示可见',
      (WidgetTester tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final ids = await _seed(harness);
    await harness.mount(tester);
    await _settle(tester);

    final int before = await _oplogCountOf(harness, 'project', ids.projectId);
    final int projectTableBefore = await _oplogTableCount(harness, 'project');

    final Finder field =
        await _clickTitle(tester, _projectPrefix, ids.projectId);
    await tester.enterText(field, '   ');
    await _submit(tester, field);

    // 零写库：库里名字没变，oplog 一条都没多。
    expect(await _projectNameOf(harness, ids.projectId), _projectName);
    expect(await _oplogCountOf(harness, 'project', ids.projectId), before);
    expect(await _oplogTableCount(harness, 'project'), projectTableBefore);

    // 提示可见（复用 `projectsNameRequired`，没有新增 l10n 键）。
    expect(find.textContaining(_t.projectsNameRequired), findsOneWidget);

    // 退出输入态，旧标题还在。
    expect(
      find.byKey(ValueKey<String>(_fieldKey(_projectPrefix, ids.projectId))),
      findsNothing,
    );
    expect(find.text(_projectName), findsWidgets);

    await _flushTimers(tester);
  });

  testWidgets('判据 12 / C16：任务标题留空 ⇒ 零写库、旧标题仍在、提示可见',
      (WidgetTester tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final ids = await _seed(harness);
    await harness.mount(tester);
    await _settle(tester);

    final int before =
        await _oplogCountOf(harness, 'project_milestone', ids.milestoneId);

    final Finder field =
        await _clickTitle(tester, _milestonePrefix, ids.milestoneId);
    await tester.enterText(field, '');
    await _submit(tester, field);

    expect(await _milestoneTitleOf(harness, ids.milestoneId), _milestoneTitle);
    expect(
      await _oplogCountOf(harness, 'project_milestone', ids.milestoneId),
      before,
    );
    expect(find.textContaining(_t.projectsTaskTitleRequired), findsOneWidget);
    expect(find.text(_milestoneTitle), findsWidgets);

    await _flushTimers(tester);
  });

  testWidgets('判据 13 / C15：Esc 放弃输入 ⇒ 零写库、标题回到旧值',
      (WidgetTester tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final ids = await _seed(harness);
    await harness.mount(tester);
    await _settle(tester);

    final int before = await _oplogCountOf(harness, 'project', ids.projectId);

    final Finder field =
        await _clickTitle(tester, _projectPrefix, ids.projectId);
    await tester.enterText(field, '不该落库的名字');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await _settle(tester);

    expect(await _projectNameOf(harness, ids.projectId), _projectName);
    expect(await _oplogCountOf(harness, 'project', ids.projectId), before);
    // 输入态已经退出，旧标题重新可见。
    expect(
      find.byKey(ValueKey<String>(_fieldKey(_projectPrefix, ids.projectId))),
      findsNothing,
    );
    expect(find.text(_projectName), findsWidgets);

    await _flushTimers(tester);
  });

  testWidgets('C14：值未变就回车 ⇒ 零写库，且不留在输入态',
      (WidgetTester tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final ids = await _seed(harness);
    await harness.mount(tester);
    await _settle(tester);

    final int before =
        await _oplogCountOf(harness, 'project_milestone', ids.milestoneId);

    final Finder field =
        await _clickTitle(tester, _milestonePrefix, ids.milestoneId);
    // 原值回车（连 trim 都一样）⇒ 直接早退，不碰数据库。
    await tester.enterText(field, _milestoneTitle);
    await _submit(tester, field);

    expect(
      await _oplogCountOf(harness, 'project_milestone', ids.milestoneId),
      before,
    );
    expect(await _milestoneTitleOf(harness, ids.milestoneId), _milestoneTitle);
    expect(
      find.byKey(ValueKey<String>(_fieldKey(_milestonePrefix, ids.milestoneId))),
      findsNothing,
    );

    await _flushTimers(tester);
  });
}