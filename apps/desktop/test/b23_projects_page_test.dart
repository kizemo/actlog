// apps/desktop/test/b23_projects_page_test.dart
//
// B23 · 项目页排版重构与甘特联动的**页面级**判据（契约：
// `docs/b23-projects-timeline-plan.md` §2 / §7；本节只覆盖 W2 负责的
// D1 / D2 / D3.1 / D3.2 第 3 点 / D4 / D5，D6 / D7 归 W3）。
//
// 与既有测试的分工：
//   · `task56_gantt_test.dart` 锁甘特图**默认参数**下的几何口径（块宽 = 跨度、
//     块 key / 横条 key 的 rect）—— 本文件不重复，只测新的点选与拖拽；
//   · `task56_todo_pool_refresh_test.dart` 锁「排期 ⇒ 待办池当场重查」；
//   · `b22_projects_page_test.dart` 锁新建项目 / 加任务 / 改期的主链路；
//   · 本文件锁 B23 新长出来的那些**排版与联动**：骨架定序与分隔线（D1）、
//     任务行收成一行且区间列固定宽右对齐（D2）、「排进今天」下线（D3.1）、
//     勾选完成 ⇒ `achieved_at` + 待办池那条消失（D3.2 第 3 点）、
//     加任务表单一行等高且两端齐了自动提交（D4）、甘特点选 ⇄ 任务行高亮与
//     拖左右把手改期（D5）。
//
// 断言口径一律**读库真值**（`ProjectStore`）或**读被测 widget 的属性**，
// 不靠截图与启发式；像素只用来判「是否同一行 / 是否固定宽」这类排版事实。
//
// 三条判红自证（写入 `reports/b23-w2-red-*.txt`）的靶点在本文件里：
//   ① 去掉 `_MilestoneLine` 区间列的固定宽 `SizedBox(width:)` ⇒ T2 红；
//   ② 去掉 `_TaskForm` 的 `_maybeAutoSubmit()` 两处调用 ⇒ T5 红；
//   ③ 让 `_GanttChartState._endDrag` 提前 return（不回调） ⇒ T7 红。
import 'package:fluxlog/src/data/project_store.dart';
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/l10n/l10n_scope.dart';
import 'package:fluxlog/src/pages/projects_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/providers_p1.dart';
import 'package:fluxlog/src/theme/theme_tokens.dart';
import 'package:fluxlog/src/widgets/gantt_chart.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart' hide Todo;
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

const String _today = '2026-11-09';
const String _start = '2026-11-03';
const String _end = '2026-11-06';

/// `GanttChart.dayWidth` 的默认值（页面不覆写；拖拽像素换算要用它）。
const double _dayWidth = 26;

/// 区间列的固定宽（`_MilestoneLine` 里 `scale(168)`，本测试 scale = 1）。
const double _rangeWidth = 168;

/// 内存真库 + 真仓储 + 真 `ProjectStore` + 可切日的 ProviderContainer。
final class _Harness {
  _Harness._(this.container, this.db, this.repos, this.store);

  final ProviderContainer container;
  final FluxLogDatabase db;
  final FluxLogRepositories repos;
  final ProjectStore store;

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b23-projects-page-test',
    );
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
        selectedDateProvider.overrideWith((ref) => _today),
      ],
    );
    // LIFO ⇒ 先 dispose 容器、再 db.close。
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(container, db, repos, ProjectStore(repos));
  }

  Future<void> mount(
    WidgetTester tester, {
    Future<DateTimeRange?> Function(DateTimeRange? initial)? pickRange,
  }) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: L10nScope(
          localizations: AppLocalizations.zh,
          child: MaterialApp(
            home: Scaffold(body: ProjectsPage(pickRange: pickRange)),
          ),
        ),
      ),
    );
  }
}

/// 撑高测试面：甘特图 + 项目卡在 800×600 下会被挤。
void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 等真库流回来（禁用 `pumpAndSettle`：drift 流会挂到超时）。
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 30));
  }
}

/// 收尾：卸掉界面放掉 drift 流订阅。
Future<void> _flushTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1));
}

/// 按提示文案找输入框（项目页的输入框没有 key）。
Finder _fieldByHint(String hint) => find.byWidgetPredicate(
      (Widget w) => w is TextField && w.decoration?.hintText == hint,
      description: 'TextField(hint: $hint)',
    );

/// 按 key 前缀找 widget（「＋」入口 key = `project-add-task-<id>`）。
Finder _keyPrefix(String prefix) => find.byWidgetPredicate(
      (Widget w) {
        final Key? key = w.key;
        return key is ValueKey<String> && key.value.startsWith(prefix);
      },
      description: 'ValueKey 前缀 $prefix',
    );

/// 一条任务行（`_MilestoneLine` 的 key 挂在行 widget 上）。
Finder _row(String milestoneId) =>
    find.byKey(ValueKey<String>('project-milestone-$milestoneId'));

/// 区间列的 Text（固定宽、右对齐、等宽字体）。
Finder _rangeCell(String milestoneId) => find.byKey(
      ValueKey<String>('project-milestone-range-$milestoneId'),
    );

/// 选中竖条（选中态才存在）。
Finder _selectedBar(String milestoneId) => find.byKey(
      ValueKey<String>('project-milestone-selected-$milestoneId'),
    );

/// 完成勾选框。
Finder _doneBox(String milestoneId) => find.byKey(
      ValueKey<String>('project-milestone-done-$milestoneId'),
    );

DateTimeRange _range(String from, String to) => DateTimeRange(
      start: DateTime.parse(from),
      end: DateTime.parse(to),
    );

/// 注入式日历盘：按队列依次返回，并记下每次收到的 `initial`。
Future<DateTimeRange?> Function(DateTimeRange? initial) _picker(
  List<DateTimeRange> queue,
) {
  var index = 0;
  return (DateTimeRange? initial) async {
    expect(
      index,
      lessThan(queue.length),
      reason: '日历盘被调用的次数超出预期（队列只有 ${queue.length} 个区间）',
    );
    return queue[index++];
  };
}

/// 建项目（走真界面：填名称 + 点新建）。
Future<void> _createProject(WidgetTester tester, String name) async {
  final AppLocalizations t = AppLocalizations.zh;
  await tester.enterText(_fieldByHint(t.projectsNameHint), name);
  await tester.pump();
  await tester.tap(find.text(t.projectsNewProjectAction));
  await _settle(tester);
}

/// 写库（种子数据）：建项目，返回 id。
Future<String> _seedProject(
  WidgetTester tester,
  _Harness harness,
  String name,
) async {
  final String? id =
      await tester.runAsync(() => harness.store.createProject(name: name));
  expect(id, isNotNull, reason: '建项目应返回 id');
  return id!;
}

/// 写库（种子数据）：建任务，返回 id。
Future<String> _seedTask(
  WidgetTester tester,
  _Harness harness, {
  required String projectId,
  required String title,
  String? startDate,
  required String targetDate,
}) async {
  final String? id = await tester.runAsync(
    () => harness.store.createMilestone(
      projectId: projectId,
      title: title,
      startDate: startDate,
      targetDate: targetDate,
    ),
  );
  expect(id, isNotNull, reason: '建任务应返回 id');
  return id!;
}

/// 读库里唯一那个项目（含任务）。
Future<ProjectRow> _readProject(WidgetTester tester, _Harness harness) async {
  final List<ProjectRow>? rows =
      await tester.runAsync(() => harness.store.listProjects());
  expect(rows, isNotNull, reason: 'listProjects 应返回值');
  expect(rows!, hasLength(1), reason: '用例只种一个项目');
  return rows.single;
}

/// 按标题取任务（库里真值）。
MilestoneRow _byTitle(ProjectRow project, String title) {
  return project.milestones.firstWhere(
    (MilestoneRow m) => m.title == title,
    orElse: () => throw StateError('库里没有标题为 $title 的任务'),
  );
}

/// 读待办池 provider 的真值（不是界面像素）。
Future<List<Todo>> _readPool(WidgetTester tester, _Harness harness) async {
  final List<Todo>? pool = await tester.runAsync(
    () => harness.container.read(todoPoolProvider.future),
  );
  return pool ?? const <Todo>[];
}

/// 任务块的颜色（选中 = `accent`，未选中 = `accentWash`）。
Color _blockColor(WidgetTester tester, String milestoneId) {
  final DecoratedBox box =
      tester.widget<DecoratedBox>(find.byKey(GanttChart.blockKey(milestoneId)));
  final BoxDecoration decoration = box.decoration as BoxDecoration;
  final Color? color = decoration.color;
  expect(color, isNotNull, reason: '任务块必须有底色');
  return color!;
}

/// 走真界面加一条任务：点「＋」→ 填标题 → 点日期按钮（注入的日历盘给区间）。
///
/// D4 起没有提交按钮：区间选定、标题非空 ⇒ 自动提交 ⇒ 表单收起。
Future<void> _addTask(WidgetTester tester, String title) async {
  final AppLocalizations t = AppLocalizations.zh;
  await tester.tap(_keyPrefix('project-add-task-'));
  await tester.pump();
  await tester.enterText(_fieldByHint(t.projectsTaskTitleHint), title);
  await tester.pump();
  await tester.tap(
    find.byKey(const ValueKey<String>('project-task-range-picker')),
    warnIfMissed: false,
  );
  await tester.pump();
  await _settle(tester);
}

void main() {
  final AppLocalizations t = AppLocalizations.zh;
  final ThemeTokens tokens = ThemeTokens.light;

  testWidgets('T1（D1）：骨架定序 标题→副标题→甘特图→项目卡→新建表单，卡间 1px 发丝线', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await harness.mount(tester);
    await _settle(tester);

    await _createProject(tester, '甲项目');
    await _createProject(tester, '乙项目');

    // 页面只有一处甘特图，且它在标题 / 副标题之下。
    final Finder gantt = find.byType(GanttChart);
    expect(gantt, findsOneWidget);
    // `projectsTitle` 同时是甘特图的表头文案 ⇒ 取第一个（页面标题在树里更靠前）。
    final double titleY = tester.getTopLeft(find.text(t.projectsTitle).first).dy;
    final double subtitleY =
        tester.getTopLeft(find.text(t.projectsSubtitle)).dy;
    final double ganttY = tester.getTopLeft(gantt).dy;
    expect(titleY, lessThan(subtitleY), reason: 'D1：标题在副标题之上');
    expect(subtitleY, lessThan(ganttY), reason: 'D1：副标题在甘特图之上');

    // 两张项目卡都在甘特图之下（用「＋」按钮当卡内锚点：它在卡里唯一）。
    final Finder pluses = _keyPrefix('project-add-task-');
    expect(pluses, findsNWidgets(2), reason: '两个项目各一个「＋」');
    final double plusAY = tester.getTopLeft(pluses.at(0)).dy;
    final double plusBY = tester.getTopLeft(pluses.at(1)).dy;
    expect(ganttY, lessThan(plusAY), reason: 'D1：甘特图在项目卡之上');

    // 新建项目表单收在最底。
    final double nameFieldY =
        tester.getTopLeft(_fieldByHint(t.projectsNameHint)).dy;
    expect(plusAY, lessThan(nameFieldY), reason: 'D1：新建表单在项目卡之下');
    expect(plusBY, lessThan(nameFieldY));

    // 卡与卡之间：一条 1px 发丝线（颜色取 tokens.hairSoft），不是第二条描边框。
    final Finder divider = find.byType(Divider);
    expect(divider, findsOneWidget, reason: '两个项目 ⇒ 恰好一条分隔线');
    final Divider widget = tester.widget<Divider>(divider);
    expect(widget.height, 1, reason: 'D1：发丝线高度 1');
    expect(widget.color, tokens.hairSoft, reason: 'D1：线色取 hairSoft');
    final double dividerY = tester.getTopLeft(divider).dy;
    expect(dividerY, greaterThan(plusAY), reason: '线在甲卡之后');
    expect(dividerY, lessThan(plusBY), reason: '线在乙卡之前');

    await _flushTimers(tester);
  });

  testWidgets('T2（D2）：任务行收成一行，区间列固定宽 168、右对齐、两端对齐', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await harness.mount(
      tester,
      pickRange: _picker(<DateTimeRange>[
        _range(_start, _end),
        _range(_start, '2026-11-04'),
      ]),
    );
    await _settle(tester);

    await _createProject(tester, '排版项目');
    await _addTask(tester, '甲任务');
    await _addTask(tester, '乙任务');

    final ProjectRow project = await _readProject(tester, harness);
    expect(project.milestones, hasLength(2));
    final MilestoneRow a = _byTitle(project, '甲任务');
    final MilestoneRow b = _byTitle(project, '乙任务');

    final Rect rangeA = tester.getRect(_rangeCell(a.id));
    final Rect rangeB = tester.getRect(_rangeCell(b.id));

    // 固定宽（缩放 1 下的 168）：不随文案长短变化。
    expect(rangeA.width, closeTo(_rangeWidth, 0.5),
        reason: 'D2：区间列固定宽');
    expect(rangeB.width, closeTo(_rangeWidth, 0.5));
    // 两行的区间列左右边界一致 ⇒ 换行扫读时数字位不跳。
    expect(rangeA.right, closeTo(rangeB.right, 0.5),
        reason: 'D2：区间列右边界一致');
    expect(rangeA.left, closeTo(rangeB.left, 0.5),
        reason: 'D2：区间列左边界一致');

    // 右对齐（读的是被测 Text 的属性）。
    final Text cellText = tester.widget<Text>(_rangeCell(a.id));
    expect(cellText.textAlign, TextAlign.right, reason: 'D2：区间列右对齐');
    expect(cellText.data, '$_start → $_end');

    // 同一行：标题 / 勾选框 / 区间列的垂直中心对齐。
    final Rect titleA =
        tester.getRect(find.descendant(of: _row(a.id), matching: find.text('甲任务')));
    final Rect boxA = tester.getRect(_doneBox(a.id));
    expect((titleA.center.dy - rangeA.center.dy).abs(), lessThan(2),
        reason: 'D2：标题与区间在同一行');
    expect((boxA.center.dy - rangeA.center.dy).abs(), lessThan(2),
        reason: 'D2：勾选框与区间在同一行');
    // 顺序：勾选框 → 标题 → 区间列（区间列在标题右侧）。
    expect(boxA.center.dx, lessThan(titleA.center.dx));
    expect(titleA.center.dx, lessThan(rangeA.center.dx));
    // 改期入口仍在行内（区间有结束日 ⇒ 有改期按钮）。
    expect(
      find.descendant(of: _row(a.id), matching: find.text(t.projectsRescheduleAction)),
      findsOneWidget,
    );

    await _flushTimers(tester);
  });

  testWidgets('T3（D3.1）：「排进今天」按钮下线，「已排 {date}」仍作事实陈述保留', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();

    // 种子：一个项目 + 一条排了期的任务 + 一条真的计划行（这样「已排」才该出现）。
    final String projectId = await _seedProject(tester, harness, '排期项目');
    await _seedTask(
      tester,
      harness,
      projectId: projectId,
      title: '写方案',
      startDate: _start,
      targetDate: _end,
    );
    final String? planId = await tester.runAsync(
      () => harness.store.scheduleToDay(
        date: '2026-11-04',
        sourceType: PlanSourceType.project,
        sourceId: projectId,
        title: '写方案',
      ),
    );
    expect(planId, isNotNull, reason: '计划行应落库');

    await harness.mount(tester);
    await _settle(tester);

    // D3.1：卡片上不再有「排进今天」这个动作。
    expect(find.text(t.projectsScheduleTodayAction), findsNothing,
        reason: 'D3.1：项目卡不再有「排进今天」按钮');
    expect(find.textContaining('排进今天'), findsNothing,
        reason: 'D3.1：整页零「排进今天」文案');

    // 事实陈述保留：排期仍显示在卡片上。
    expect(
      find.text(t.projectsScheduledOn.replaceAll('{date}', '2026-11-04')),
      findsOneWidget,
      reason: 'D3.1：「已排 {date}」保留',
    );
    // 任务本身照常渲染（下线按钮不等于下线任务行）。
    expect(find.text('写方案'), findsWidgets);
    expect(
      tester.widget<Text>(_rangeCell(_byTitle(
        await _readProject(tester, harness),
        '写方案',
      ).id)).data,
      '$_start → $_end',
    );

    await _flushTimers(tester);
  });

  testWidgets('T4（D3.2③）：勾选完成 ⇒ achieved_at + 待办池那条消失；取消勾选反向', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await harness.mount(
      tester,
      pickRange: _picker(<DateTimeRange>[_range(_start, _end)]),
    );
    await _settle(tester);

    await _createProject(tester, '完成项目');
    await _addTask(tester, '写周报');

    ProjectRow project = await _readProject(tester, harness);
    final MilestoneRow task = _byTitle(project, '写周报');

    // D3.2①：待办的 due_date 取 start_date（不是 target_date）。
    List<Todo> pool = await _readPool(tester, harness);
    expect(pool, hasLength(1), reason: '排了期 ⇒ 池里一条待办');
    expect(pool.single.dueDate, _start, reason: 'D3.2①：due_date = start_date');
    expect(pool.single.projectId, project.id);

    // 勾选 ⇒ 写 achieved_at。
    expect(tester.widget<Checkbox>(_doneBox(task.id)).value, isFalse);
    await tester.tap(_doneBox(task.id));
    await _settle(tester);

    project = await _readProject(tester, harness);
    expect(_byTitle(project, '写周报').achievedAt, isNotNull,
        reason: 'D3.2：勾选写 achieved_at');
    // 待办那条变为 done ⇒ 从 open 池里消失。
    pool = await _readPool(tester, harness);
    expect(pool, isEmpty, reason: 'D3.2③：完成后从待办池消失');
    // 界面：勾上 + 「已完成」徽标。
    expect(tester.widget<Checkbox>(_doneBox(task.id)).value, isTrue);
    expect(
      find.descendant(
        of: _row(task.id),
        matching: find.text(t.projectsTaskAchievedBadge),
      ),
      findsOneWidget,
      reason: 'D3.2：完成后显示「已完成」徽标',
    );

    // 取消勾选 ⇒ 反向恢复。
    await tester.tap(_doneBox(task.id));
    await _settle(tester);

    project = await _readProject(tester, harness);
    expect(_byTitle(project, '写周报').achievedAt, isNull,
        reason: 'D3.2：取消勾选清空 achieved_at');
    pool = await _readPool(tester, harness);
    expect(pool, hasLength(1), reason: 'D3.2③：取消完成后回到待办池');
    expect(tester.widget<Checkbox>(_doneBox(task.id)).value, isFalse);
    expect(
      find.descendant(
        of: _row(task.id),
        matching: find.text(t.projectsTaskAchievedBadge),
      ),
      findsNothing,
    );

    await _flushTimers(tester);
  });

  testWidgets('T5(a)（D4）：先写标题、再选区间 ⇒ 自动提交并收起；表单一行等高', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await harness.mount(
      tester,
      pickRange: _picker(<DateTimeRange>[_range(_start, _end)]),
    );
    await _settle(tester);

    await _createProject(tester, '表单项目');
    final String projectId = (await _readProject(tester, harness)).id;
    final Finder form =
        find.byKey(ValueKey<String>('project-task-form-$projectId'));

    // 展开表单。
    await tester.tap(_keyPrefix('project-add-task-'));
    await tester.pump();
    expect(form, findsOneWidget);

    // 一行：标题框与日期按钮**等高**（D4 的排版判据）。
    final Finder titleField = find.descendant(
      of: form,
      matching: _fieldByHint(t.projectsTaskTitleHint),
    );
    final Finder picker =
        find.byKey(const ValueKey<String>('project-task-range-picker'));
    expect(titleField, findsOneWidget);
    expect(picker, findsOneWidget);
    final Rect fieldRect = tester.getRect(titleField);
    final Rect pickerRect = tester.getRect(picker);
    expect(pickerRect.height, closeTo(fieldRect.height, 0.5),
        reason: 'D4：日期按钮与标题框等高');
    expect(pickerRect.height, closeTo(37, 0.5),
        reason: 'D4：行高 = 13 + 24（缩放 1）');
    expect(pickerRect.width, greaterThanOrEqualTo(fieldRect.width / 3),
        reason: 'D4：按钮不窄于标题框的 1/3');
    expect((pickerRect.center.dy - fieldRect.center.dy).abs(), lessThan(1.5),
        reason: 'D4：同一行');
    // 没有单独的提交按钮：表单里不出现「添加任务」文案（它只作「＋」的 tooltip）。
    expect(
      find.descendant(of: form, matching: find.text(t.projectsAddTaskAction)),
      findsNothing,
      reason: 'D4：表单内没有提交按钮',
    );

    // 只写标题、还没选区间 ⇒ 不提交（区间是必需的第二端）。
    await tester.enterText(titleField, '先写标题');
    await tester.pump();
    await _settle(tester);
    expect(form, findsOneWidget, reason: 'D4：缺区间不提交');
    expect((await _readProject(tester, harness)).milestones, isEmpty);

    // 区间选定（完成信号 A）⇒ 两端齐了 ⇒ 自动提交 ⇒ 表单收起。
    await tester.tap(picker);
    await tester.pump();
    await _settle(tester);
    expect(form, findsNothing, reason: 'D4：提交成功后表单收起');
    final ProjectRow project = await _readProject(tester, harness);
    expect(project.milestones, hasLength(1), reason: 'D4：自动提交落库一条');
    final MilestoneRow task = project.milestones.single;
    expect(task.title, '先写标题');
    expect(task.startDate, _start);
    expect(task.targetDate, _end);

    await _flushTimers(tester);
  });

  testWidgets('T5(b)（D4）：先选区间、再逐字输入 ⇒ 不提交；回车 ⇒ 完整标题落库一次', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await harness.mount(
      tester,
      pickRange: _picker(<DateTimeRange>[_range(_start, _end)]),
    );
    await _settle(tester);

    await _createProject(tester, '逐字项目');
    final String projectId = (await _readProject(tester, harness)).id;
    final Finder form =
        find.byKey(ValueKey<String>('project-task-form-$projectId'));

    await tester.tap(_keyPrefix('project-add-task-'));
    await tester.pump();
    expect(form, findsOneWidget);

    final Finder titleField = find.descendant(
      of: form,
      matching: _fieldByHint(t.projectsTaskTitleHint),
    );
    final Finder picker =
        find.byKey(const ValueKey<String>('project-task-range-picker'));
    expect(titleField, findsOneWidget);
    expect(picker, findsOneWidget);

    // 只选区间、标题为空 ⇒ 不提交（既有两条校验仍然生效）。
    await tester.tap(picker);
    await tester.pump();
    await _settle(tester);
    expect(form, findsOneWidget, reason: 'D4：标题为空不许提交');
    expect((await _readProject(tester, harness)).milestones, isEmpty);
    // 选完区间后按钮显示区间文案（等宽字体）。
    expect(
      find.descendant(of: picker, matching: find.text('$_start → $_end')),
      findsOneWidget,
    );

    // 逐字输入：每个字符都会触发 `onChanged`，但**不得**触发提交。
    const List<String> typed = <String>['逐', '逐字', '逐字输', '逐字输入'];
    for (final String text in typed) {
      await tester.enterText(titleField, text);
      await tester.pump();
      await _settle(tester);
      expect(form, findsOneWidget, reason: 'D4：逐字输入过程中不提交（$text）');
      expect((await _readProject(tester, harness)).milestones, isEmpty,
          reason: 'D4：逐字输入过程中不落库（$text）');
    }

    // 回车（完成信号 B）⇒ 提交；标题是完整字符串，任务数恰好 1。
    await tester.showKeyboard(titleField);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await _settle(tester);

    expect(form, findsNothing, reason: 'D4：回车提交后表单收起');
    final ProjectRow project = await _readProject(tester, harness);
    expect(project.milestones, hasLength(1), reason: 'D4：回车只落一条');
    final MilestoneRow task = project.milestones.single;
    expect(task.title, '逐字输入',
        reason: 'D4：标题是完整字符串，未被首个字符截断');
    expect(task.startDate, _start);
    expect(task.targetDate, _end);

    await _flushTimers(tester);
  });

  testWidgets('T6（D5）：点甘特块 ⇄ 高亮任务行；再点同一条取消选中', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String projectId = await _seedProject(tester, harness, '联动项目');
    final String aId = await _seedTask(
      tester,
      harness,
      projectId: projectId,
      title: '甲任务',
      startDate: _start,
      targetDate: _end,
    );
    final String bId = await _seedTask(
      tester,
      harness,
      projectId: projectId,
      title: '乙任务',
      startDate: '2026-11-05',
      targetDate: _end,
    );
    await harness.mount(tester);
    await _settle(tester);

    expect(_selectedBar(aId), findsNothing);
    expect(_blockColor(tester, aId), tokens.accentWash,
        reason: '默认未选中 = accentWash');

    // 点甘特图上的甲块 ⇒ 甲行出现选中竖条、块换成强调色。
    await tester.tap(find.byKey(GanttChart.blockKey(aId)));
    await tester.pump();
    expect(_selectedBar(aId), findsOneWidget, reason: 'D5：点块 ⇒ 任务行高亮');
    expect(_selectedBar(bId), findsNothing);
    expect(_blockColor(tester, aId), tokens.accent,
        reason: 'D5：选中块换成 accent');

    // 点乙行的区间列（行内非控件区）⇒ 选中转到乙，甲复原。
    await tester.tap(_rangeCell(bId));
    await tester.pump();
    expect(_selectedBar(bId), findsOneWidget, reason: 'D5：点行 ⇒ 选中');
    expect(_selectedBar(aId), findsNothing, reason: 'D5：选中是单一持有');
    expect(_blockColor(tester, bId), tokens.accent);
    expect(_blockColor(tester, aId), tokens.accentWash, reason: 'D5：甲复原');

    // 再点乙块 ⇒ toggle 取消。
    await tester.tap(find.byKey(GanttChart.blockKey(bId)));
    await tester.pump();
    expect(_selectedBar(bId), findsNothing, reason: 'D5：再点同一条取消选中');
    expect(_blockColor(tester, bId), tokens.accentWash);

    await _flushTimers(tester);
  });

  testWidgets('T7（D5）：拖右把手 +3 天 ⇒ target_date 跟着走，start_date 不动', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String projectId = await _seedProject(tester, harness, '拖拽项目');
    final String taskId = await _seedTask(
      tester,
      harness,
      projectId: projectId,
      title: '拖我',
      startDate: _start,
      targetDate: _end,
    );
    await harness.mount(tester);
    await _settle(tester);

    final Finder handle = find.byKey(GanttChart.handleEndKey(taskId));
    expect(handle, findsOneWidget, reason: 'D5：区间任务有右把手');

    await tester.drag(handle, const Offset(_dayWidth * 3, 0));
    await _settle(tester);

    final ProjectRow project = await _readProject(tester, harness);
    final MilestoneRow task = _byTitle(project, '拖我');
    expect(task.startDate, _start, reason: 'D5：右把手不动开始日');
    expect(task.targetDate, '2026-11-09', reason: 'D5：右把手 +3 天改结束日');
    // 拖完顺手选中（让用户看见改的是哪一条）。
    expect(_selectedBar(taskId), findsOneWidget);

    await _flushTimers(tester);
  });

  testWidgets('T8（D5）：左把手夹取到结束日；单日任务只有右把手', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String projectId = await _seedProject(tester, harness, '夹取项目');
    final String rangeId = await _seedTask(
      tester,
      harness,
      projectId: projectId,
      title: '区间任务',
      startDate: _start,
      targetDate: _end,
    );
    final String singleId = await _seedTask(
      tester,
      harness,
      projectId: projectId,
      title: '单日任务',
      targetDate: '2026-11-08',
    );
    await harness.mount(tester);
    await _settle(tester);

    // 单日任务（`start_date` 为空）：只有右把手。
    expect(find.byKey(GanttChart.handleStartKey(singleId)), findsNothing,
        reason: 'D5：单日任务没有左把手');
    expect(find.byKey(GanttChart.handleEndKey(singleId)), findsOneWidget);

    // 左把手往右拖 5 天（越过结束日）⇒ 夹到结束日。
    await tester.drag(
      find.byKey(GanttChart.handleStartKey(rangeId)),
      const Offset(_dayWidth * 5, 0),
    );
    await _settle(tester);

    ProjectRow project = await _readProject(tester, harness);
    MilestoneRow task = _byTitle(project, '区间任务');
    expect(task.startDate, _end, reason: 'D5：左把手不越过右端（夹到结束日）');
    expect(task.targetDate, _end);

    // 单日任务拖右把手 +2 天 ⇒ 仍是单日，`start_date` 继续为空。
    await tester.drag(
      find.byKey(GanttChart.handleEndKey(singleId)),
      const Offset(_dayWidth * 2, 0),
    );
    await _settle(tester);

    project = await _readProject(tester, harness);
    task = _byTitle(project, '单日任务');
    expect(task.targetDate, '2026-11-10', reason: 'D5：右把手 +2 天');
    expect(task.startDate, isNull, reason: 'D5：拖完仍是单日，不凭空造开始日');

    await _flushTimers(tester);
  });
}