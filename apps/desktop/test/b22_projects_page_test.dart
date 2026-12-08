// apps/desktop/test/b22_projects_page_test.dart
//
// B22 · 项目页改造的**页面级**判据（契约：`docs/b22-projects-plan.md` D1–D6）。
//
// 与既有测试的分工：
//   · `task56_gantt_test.dart` 锁甘特图的几何口径（含 G7 块宽 = 跨度）；
//   · `task56_todo_pool_refresh_test.dart` 锁「排期 ⇒ 待办池当场重查」；
//   · `task57` / `task59` / `task60` 锁领域面板与增量区**下线**；
//   · 本文件锁 B22 新长出来的那条主链路：
//     新建项目只要名称 ⇒ 「＋」展开内联表单 ⇒ 起止日期走日历盘 ⇒ 双日期落库
//     ⇒ 项目起止由任务派生 ⇒ 改期两端都更新。
//
// 断言口径一律**读库真值**（`ProjectStore`），不靠像素猜测；界面侧只断言
// 用户能看见的那几个字符串 / 控件是否存在。
//
// 覆盖：
//   B1：新建项目表单只有名称（零日期字段、零领域芯片）⇒ 落地后两端为空、卡片显示「未排期」；
//   B2：「＋」`ValueKey('project-add-task-<id>')` 点开 / 收起内联表单；
//   B3：两条校验 —— 任务名为空 ⇒ `projectsTaskTitleRequired`；未选日期 ⇒ `projectsTaskRangeRequired`；
//   B4：选区间提交 ⇒ `start_date` / `target_date` 双写，派生区间 == 该区间（判红 ② 靶点）；
//   B5：改期 ⇒ 两列都更新，且日历盘回填既有区间；
//   B6：领域面板 / 增量区零渲染（页面级负控）；
//   B7：第 5 个错误码 `project.date_range.invalid` 的中英对照。
import 'package:fluxlog/src/data/project_store.dart';
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/l10n/l10n_scope.dart';
import 'package:fluxlog/src/pages/projects_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/widgets/chip_row.dart';
import 'package:fluxlog/src/widgets/gantt_chart.dart';
import 'package:fluxlog/src/widgets/project_domain_stats_panel.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart' hide Todo;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

const String _today = '2026-11-09';
const String _start = '2026-11-03';
const String _end = '2026-11-06';
const String _newStart = '2026-11-04';
const String _newEnd = '2026-11-09';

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
      deviceId: 'b22-projects-page-test',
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

  /// 读库里唯一那个项目的派生区间（`null` = 一端都没有）。
  Future<ProjectRow> readProject(WidgetTester tester) async {
    final List<ProjectRow> rows =
        await tester.runAsync(() => store.listProjects()) ?? <ProjectRow>[];
    expect(rows, hasLength(1), reason: '用例只种一个项目');
    return rows.single;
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

/// 按提示文案找输入框。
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

DateTimeRange _range(String from, String to) => DateTimeRange(
      start: DateTime.parse(from),
      end: DateTime.parse(to),
    );

/// 注入式日历盘：按队列依次返回，并记下每次收到的 `initial`。
Future<DateTimeRange?> Function(DateTimeRange? initial) _picker(
  List<DateTimeRange> queue, {
  List<DateTimeRange?>? seenInitial,
}) {
  var index = 0;
  return (DateTimeRange? initial) async {
    seenInitial?.add(initial);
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

/// 点「＋」展开内联表单。
Future<void> _openTaskForm(WidgetTester tester) async {
  await tester.tap(_keyPrefix('project-add-task-'));
  await tester.pump();
}

void main() {
  testWidgets('B1：新建项目只填名称 ⇒ 两端为空、卡片显示「未排期」', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await harness.mount(tester);
    await _settle(tester);

    final AppLocalizations t = AppLocalizations.zh;

    // 新建表单里只有名称一个输入框：B22 把日期字段与领域芯片整体撤了。
    expect(find.byType(TextField), findsOneWidget);
    expect(
      find.byType(ChipRow),
      findsNothing,
      reason: 'B22 D1：新建项目不再选领域，芯片行必须消失',
    );
    expect(
      _fieldByHint(t.projectsNameHint),
      findsOneWidget,
      reason: '唯一的输入框就是名称',
    );

    await _createProject(tester, '甲');

    final ProjectRow row = await harness.readProject(tester);
    expect(row.startDate, isNull, reason: '项目自己没有日期 —— 由任务派生');
    expect(row.endDate, isNull);
    expect(row.effectiveStartDate, isNull, reason: '没有任务 ⇒ 派生区间为空');
    expect(row.effectiveEndDate, isNull);

    expect(find.text(t.projectsNoDateRange), findsOneWidget);
    expect(find.text('甲'), findsWidgets);
    expect(find.byType(GanttChart), findsOneWidget);

    await _flushTimers(tester);
  });

  testWidgets('B2：「＋」点开 / 收起内联新建任务表单', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await harness.mount(tester);
    await _settle(tester);
    await _createProject(tester, '甲');

    final ProjectRow row = await harness.readProject(tester);
    final Finder form = find.byKey(ValueKey<String>('project-task-form-${row.id}'));

    expect(form, findsNothing, reason: '默认收起');
    expect(find.byKey(ValueKey<String>('project-add-task-${row.id}')), findsOneWidget);

    await _openTaskForm(tester);
    expect(form, findsOneWidget, reason: '点「＋」展开内联表单（B22 D3）');
    expect(_fieldByHint(AppLocalizations.zh.projectsTaskTitleHint), findsOneWidget);

    // 再点一次「＋」⇒ 收起（同一个入口，不改文案）。
    await _openTaskForm(tester);
    expect(form, findsNothing);

    await _flushTimers(tester);
  });

  testWidgets('B3：任务名为空 / 未选日期 ⇒ 两条校验文案各自出现', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await harness.mount(tester, pickRange: _picker(<DateTimeRange>[]));
    await _settle(tester);
    await _createProject(tester, '甲');
    await _openTaskForm(tester);

    final AppLocalizations t = AppLocalizations.zh;

    // ① 名称为空 ⇒ 先说名称（B23 D4 去掉了提交按钮，回车仍走两条校验）。
    await tester.showKeyboard(_fieldByHint(t.projectsTaskTitleHint));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text(t.projectsTaskTitleRequired), findsOneWidget);
    expect(find.text(t.projectsTaskRangeRequired), findsNothing);

    // ② 名称有了、日期没选 ⇒ 说日期。
    await tester.enterText(_fieldByHint(t.projectsTaskTitleHint), '写文档');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text(t.projectsTaskRangeRequired), findsOneWidget);

    // 校验拦在写库之前 ⇒ 库里仍然没有任务。
    final ProjectRow row = await harness.readProject(tester);
    expect(row.milestones, isEmpty);
    expect(row.effectiveStartDate, isNull);

    await _flushTimers(tester);
  });

  testWidgets('B4：选起止区间提交 ⇒ 库里双日期 + 派生区间 == 该区间', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await harness.mount(
      tester,
      pickRange: _picker(<DateTimeRange>[_range(_start, _end)]),
    );
    await _settle(tester);
    await _createProject(tester, '甲');
    await _openTaskForm(tester);

    final AppLocalizations t = AppLocalizations.zh;
    await tester.enterText(_fieldByHint(t.projectsTaskTitleHint), '写文档');
    await tester.pump();

    // B23 D4：选完区间即自动提交（没有提交按钮），表单随即收起，区间落到
    // 卡片头部与任务行两处。
    await tester.tap(find.byKey(const ValueKey<String>('project-task-range-picker')));
    await _settle(tester);
    expect(find.text('$_start → $_end'), findsWidgets);
    expect(find.text(t.projectsTaskRangePlaceholder), findsNothing);

    final ProjectRow row = await harness.readProject(tester);
    expect(row.milestones, hasLength(1));
    final MilestoneRow milestone = row.milestones.single;
    expect(milestone.title, '写文档');
    expect(
      milestone.startDate,
      _start,
      reason: 'B22：任务必须有开始日（不是只写 target_date）',
    );
    expect(milestone.targetDate, _end);

    // 项目起止由任务派生（契约 D2）。
    expect(row.effectiveStartDate, _start);
    expect(row.effectiveEndDate, _end);

    // 界面上两处都显示这个区间（卡片头部 + 任务行），所以用 findsWidgets。
    expect(find.text('$_start → $_end'), findsWidgets);
    expect(find.text(t.projectsNoDateRange), findsNothing);

    await _flushTimers(tester);
  });

  testWidgets('B5：改期 ⇒ 库里两列都更新，日历盘回填既有区间', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final List<DateTimeRange?> seenInitial = <DateTimeRange?>[];
    await harness.mount(
      tester,
      pickRange: _picker(
        <DateTimeRange>[_range(_start, _end), _range(_newStart, _newEnd)],
        seenInitial: seenInitial,
      ),
    );
    await _settle(tester);
    await _createProject(tester, '甲');
    await _openTaskForm(tester);

    final AppLocalizations t = AppLocalizations.zh;
    await tester.enterText(_fieldByHint(t.projectsTaskTitleHint), '写文档');
    await tester.pump();
    // B23 D4：选完区间即自动提交创建任务（不再点提交按钮）。
    await tester.tap(find.byKey(const ValueKey<String>('project-task-range-picker')));
    await _settle(tester);

    expect(find.text(t.projectsRescheduleAction), findsOneWidget);
    await tester.tap(find.text(t.projectsRescheduleAction));
    await _settle(tester);

    // 改期要把既有区间回填给日历盘，而不是让用户从空白重选。
    // 第一次调用来自新建表单（无区间可回填 ⇒ initial 为 null）；第二次才是改期。
    // 口径按 `GanttChart.formatDay` 比日字符串：`parseDay` 产出 UTC 零点，与
    // `DateTime.parse('2026-11-03')`（本地时区）直接 `==` 会假红。
    expect(seenInitial, hasLength(2));
    expect(seenInitial.first, isNull, reason: '新建任务时没有既有区间可回填');
    final DateTimeRange? initial = seenInitial.last;
    expect(initial, isNotNull);
    expect(GanttChart.formatDay(initial!.start), _start);
    expect(GanttChart.formatDay(initial.end), _end);

    final ProjectRow row = await harness.readProject(tester);
    final MilestoneRow milestone = row.milestones.single;
    expect(milestone.startDate, _newStart, reason: '改期两端一起改');
    expect(milestone.targetDate, _newEnd);
    expect(row.effectiveStartDate, _newStart);
    expect(row.effectiveEndDate, _newEnd);
    expect(find.text('$_newStart → $_newEnd'), findsWidgets);
    expect(find.text('$_start → $_end'), findsNothing);

    await _flushTimers(tester);
  });

  testWidgets('B6：领域面板与增量区零渲染（页面级负控）', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();

    // 库里有领域值 + 一条增量正文 —— 页面若还渲染旧 UI，必然露出来。
    await tester.runAsync(() async {
      final String projectId = await harness.store.createProject(
        name: '甲',
        domain: 'legacy-x',
      );
      await harness.store.createMilestone(
        projectId: projectId,
        title: '写文档',
        startDate: _start,
        targetDate: _end,
      );
      await harness.store.appendIncrement(
        projectId: projectId,
        date: _today,
        progress: '把导入跑通',
      );
    });

    await harness.mount(tester);
    await _settle(tester);

    final AppLocalizations t = AppLocalizations.zh;

    // 自证页面真的渲染了（否则下面的「零」是空跑出来的假绿）。
    expect(find.byType(GanttChart), findsOneWidget);
    expect(find.text('甲'), findsWidgets);
    expect(find.text('写文档'), findsWidgets);
    expect(find.text('$_start → $_end'), findsWidgets);

    // 领域面板 / 芯片行 / 领域值：一律不出现。
    expect(find.byType(ProjectDomainStatsPanel), findsNothing);
    expect(find.byType(ChipRow), findsNothing);
    expect(find.text(t.projectsDomainStatsTitle), findsNothing);
    expect(find.text(t.projectsDomainFieldLabel), findsNothing);
    expect(find.text('legacy-x'), findsNothing);

    // 增量区（摘录 / 查看原文 / 正文）：一律不出现。
    expect(find.text(t.projectsIncrementExcerptTag), findsNothing);
    expect(find.text(t.projectsIncrementOpenOriginalAction), findsNothing);
    expect(find.text('把导入跑通'), findsNothing);

    await _flushTimers(tester);
  });

  test('B7：`project.date_range.invalid` 的中英对照', () {
    final ProjectValidationError error = ProjectValidationError(
      ProjectValidationError.dateRangeInvalid,
      invalidValue: '$_end..$_start',
      name: 'dateRange',
    );

    final String zh = projectErrorMessage(AppLocalizations.zh, error);
    final String en = projectErrorMessage(AppLocalizations.en, error);

    expect(zh, '开始日期不能晚于结束日期');
    expect(zh, AppLocalizations.zh.projectsDateRangeInvalid);
    expect(en, AppLocalizations.en.projectsDateRangeInvalid);
    expect(
      en,
      isNot(zh),
      reason: '英文态必须有自己的文案，不能复用中文',
    );
    expect(
      RegExp(r'[\u4e00-\u9fff]').hasMatch(en),
      isFalse,
      reason: '英文文案里不许出现汉字',
    );
  });
}