// apps/desktop/test/b24_projects_task_autosubmit_test.dart
//
// B24 · 项目页任务表单「标题停止输入 700ms ⇒ 自动提交」（D2）的页面级判据。
// 契约：`docs/b24-projects-timeline-plan.md` §2（D2）/ §6（W2 验收判据 2–4）。
//
// 与既有测试的分工：`b23_projects_page_test.dart` T5 已锁「两端凑齐 ⇒ 自动提交」
// 这条主链路；本文件只锁 D2 新增的三件事——
//   · 逐字 `onChanged` **不**直接提交，停手满 700ms 才提交（T1）；
//   · 先填标题再选区间 ⇒ 当场提交，不等 700ms；重开表单两端复位（T2）；
//   · 只填标题不选区间 ⇒ 停手再久也不提交、不落库，回车仍报「请选择区间」（T3）；
//   · `dispose()` 必须释放计时器（T4）。
//
// 判定口径：读库真值（`ProjectStore.listProjects()`）+ 读 widget 属性（表单是否
// 还在 / 输入框 controller 文本 / 区间按钮文案），不看截图与启发式。
//
// 三条反例靶点：
//   ① `onChanged` 里直接调 `_submit()` ⇒ T1 红（第 1 个字符后表单就收起、
//      库里标题只剩一个字）；
//   ② `dispose()` 里不 cancel 计时器 ⇒ T4 红（卸载后 `setState` 报错）；
//   ③ 缺区间也排程计时器（或去掉 `_submit` 里的区间校验）⇒ T3 红。
import 'package:fluxlog/src/data/project_store.dart';
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/l10n/l10n_scope.dart';
import 'package:fluxlog/src/pages/projects_page.dart';
import 'package:fluxlog/src/providers.dart';
// `FluxLogRepositories` 在 core_data 里（core_db 只出 db 与 drift 行类）。
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

const String _today = '2026-11-09';
const String _start = '2026-11-03';
const String _end = '2026-11-06';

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
      deviceId: 'b24-projects-autosubmit-test',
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
///
/// 假时钟每轮推进 30ms，合计 360ms ⇒ **不到** 700ms 防抖，不会误触发自动提交。
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 30));
  }
}

/// 只给真库「跑完」的机会，几乎不推进假时钟（12 次 × 1ms = 12ms）。
///
/// 用来证「提交不是 700ms 防抖那条路径做的」：假时钟才走 12ms，任务却已落库。
Future<void> _settleFast(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 1));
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

/// 某项目的加任务表单（key = `project-task-form-<id>`）。
Finder _form(String projectId) =>
    find.byKey(ValueKey<String>('project-task-form-$projectId'));

/// 某项目的「＋」入口（key = `project-add-task-<id>`）。
Finder _addButton(String projectId) =>
    find.byKey(ValueKey<String>('project-add-task-$projectId'));

/// 表单里的区间选择按钮（key 是固定值）。
Finder _rangePicker() =>
    find.byKey(const ValueKey<String>('project-task-range-picker'));

DateTimeRange _range(String from, String to) => DateTimeRange(
      start: DateTime.parse(from),
      end: DateTime.parse(to),
    );

/// 注入式日历盘：按队列依次返回。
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

/// 读库里所有任务（跨项目摊平）—— 库真值，不是界面像素。
Future<List<MilestoneRow>> _tasks(
  WidgetTester tester,
  _Harness harness,
) async {
  final List<ProjectRow>? rows =
      await tester.runAsync(() => harness.store.listProjects());
  expect(rows, isNotNull, reason: 'listProjects 应返回值');
  final List<MilestoneRow> all = <MilestoneRow>[];
  for (final ProjectRow row in rows!) {
    all.addAll(row.milestones);
  }
  return all;
}

void main() {
  testWidgets(
    'T1（D2）：先选区间、再逐字输入，停手 700ms 才自动添加一条（标题是全文）',
    (WidgetTester tester) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      final String projectId = await _seedProject(tester, harness, '甲项目');
      await harness.mount(
        tester,
        pickRange: _picker(<DateTimeRange>[_range(_start, _end)]),
      );
      await _settle(tester);

      final AppLocalizations t = AppLocalizations.zh;
      final Finder form = _form(projectId);
      final Finder field = _fieldByHint(t.projectsTaskTitleHint);

      await tester.tap(_addButton(projectId));
      await tester.pump();
      expect(form, findsOneWidget, reason: '「＋」应展开加任务表单');

      // ① 标题还空着就先选区间：区间落位，但不得提交（标题必填）。
      await tester.tap(_rangePicker());
      await tester.pump();
      await tester.pump();
      expect(
        find.text(t.projectsTaskRangePlaceholder),
        findsNothing,
        reason: 'D2：区间已选定，按钮文案应换成日期区间',
      );
      expect(form, findsOneWidget, reason: 'D2：标题为空时不得提交');
      expect(await _tasks(tester, harness), isEmpty);

      // ② 逐字输入（中文 + emoji）：每一步都不提交，表单一字不丢。
      const String full = '写周报📝并发送';
      final List<int> runes = full.runes.toList();
      expect(runes.length, greaterThan(4), reason: '用例要真的「逐字」输入');
      for (var i = 1; i <= runes.length; i++) {
        await tester.enterText(field, String.fromCharCodes(runes.take(i)));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          form,
          findsOneWidget,
          reason: 'D2 反例：逐字 onChanged 直接提交会让表单在第 $i 个字符后消失',
        );
        expect(
          tester.widget<TextField>(field).controller?.text,
          String.fromCharCodes(runes.take(i)),
          reason: 'D2：输入过程中标题框不得被清空或截断',
        );
      }
      // 最后一次输入后只推进了 200ms ⇒ 计时器仍未到点。
      await tester.pump(const Duration(milliseconds: 400)); // 累计 600ms
      expect(form, findsOneWidget, reason: 'D2：停手 600ms 不得提交');
      expect(await _tasks(tester, harness), isEmpty, reason: 'D2：停手 600ms 不得落库');
      await tester.pump(const Duration(milliseconds: 99)); // 累计 699ms
      expect(form, findsOneWidget, reason: 'D2：停手 699ms 不得提交');

      // ③ 满 700ms ⇒ 自动提交：表单收起、库里恰一条、标题是停手时的全文。
      await tester.pump(const Duration(milliseconds: 1));
      await _settle(tester);
      expect(form, findsNothing, reason: 'D2：满 700ms 自动提交后表单应收起');
      final List<MilestoneRow> tasks = await _tasks(tester, harness);
      expect(tasks, hasLength(1), reason: 'D2：一次填写只提交一条');
      expect(
        tasks.single.title,
        full,
        reason: 'D2：标题必须是停手时的全文，不能只剩首个字符',
      );
      expect(tasks.single.startDate, _start, reason: '区间左端进 startDate');
      expect(tasks.single.targetDate, _end, reason: '区间右端进 targetDate');

      await _flushTimers(tester);
    },
  );

  testWidgets(
    'T2（D2）：先填标题再选区间 ⇒ 当场提交（不等 700ms）；重开表单两端复位',
    (WidgetTester tester) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      final String projectId = await _seedProject(tester, harness, '甲项目');
      await harness.mount(
        tester,
        pickRange: _picker(<DateTimeRange>[_range(_start, _end)]),
      );
      await _settle(tester);

      final AppLocalizations t = AppLocalizations.zh;
      final Finder form = _form(projectId);
      const String title = '先写标题再选日子';

      await tester.tap(_addButton(projectId));
      await tester.pump();
      await tester.enterText(_fieldByHint(t.projectsTaskTitleHint), title);
      await tester.pump();

      // 只有标题、没有区间：停手再久也不该自己走。
      await tester.pump(const Duration(seconds: 2));
      expect(form, findsOneWidget, reason: 'D2：缺区间时不排程计时器');
      expect(await _tasks(tester, harness), isEmpty, reason: 'D2：缺区间不得落库');

      // 选区间 ⇒ 两端凑齐 ⇒ 区间回调里当场提交。`_settleFast` 只推进 12ms 假
      // 时钟，远小于 700ms ⇒ 此事能成只可能是区间回调这条路径。
      await tester.tap(_rangePicker());
      await tester.pump();
      await tester.pump();
      await _settleFast(tester);
      expect(
        form,
        findsNothing,
        reason: 'D2：区间选定后应当场提交（假时钟只走了 12ms，防抖没机会到点）',
      );
      final List<MilestoneRow> tasks = await _tasks(tester, harness);
      expect(tasks, hasLength(1), reason: 'D2：一次填写只提交一条');
      expect(tasks.single.title, title);

      // 重开表单：标题框空、区间按钮回到占位文案。
      await tester.tap(_addButton(projectId));
      await tester.pump();
      expect(form, findsOneWidget, reason: '「＋」应能再次展开表单');
      expect(
        tester
            .widget<TextField>(_fieldByHint(t.projectsTaskTitleHint))
            .controller
            ?.text,
        isEmpty,
        reason: 'D2：重开表单时标题框必须复位',
      );
      expect(
        find.text(t.projectsTaskRangePlaceholder),
        findsOneWidget,
        reason: 'D2：重开表单时区间选择器必须复位',
      );

      await _flushTimers(tester);
    },
  );

  testWidgets(
    'T3（D2）反例：只填标题不选区间 ⇒ 停手 2s 也不提交；回车仍报「请选择区间」',
    (WidgetTester tester) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      final String projectId = await _seedProject(tester, harness, '甲项目');
      // 队列空 ⇒ 一旦误触日历盘，`_picker` 里的 expect 会当场报红。
      await harness.mount(tester, pickRange: _picker(<DateTimeRange>[]));
      await _settle(tester);

      final AppLocalizations t = AppLocalizations.zh;
      final Finder form = _form(projectId);
      final Finder field = _fieldByHint(t.projectsTaskTitleHint);

      await tester.tap(_addButton(projectId));
      await tester.pump();
      await tester.enterText(field, '只有标题');
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await _settle(tester);

      expect(form, findsOneWidget, reason: 'D2：缺区间不得自动提交');
      expect(await _tasks(tester, harness), isEmpty, reason: 'D2：缺区间不得落库');

      // 回车路径没被防抖吞掉：仍走 `_submit` 的区间校验。
      await tester.showKeyboard(field);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(
        find.text(t.projectsTaskRangeRequired),
        findsOneWidget,
        reason: 'D2：回车提交缺区间应报「请选择区间」',
      );
      expect(await _tasks(tester, harness), isEmpty);

      await _flushTimers(tester);
    },
  );

  testWidgets(
    'T4（D2）：计时器在 dispose() 释放——输入后立刻卸载整页，1s 后无异常、无落库',
    (WidgetTester tester) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      final String projectId = await _seedProject(tester, harness, '甲项目');
      await harness.mount(
        tester,
        pickRange: _picker(<DateTimeRange>[_range(_start, _end)]),
      );
      await _settle(tester);

      final AppLocalizations t = AppLocalizations.zh;
      final Finder form = _form(projectId);

      await tester.tap(_addButton(projectId));
      await tester.pump();
      // 先有区间、再打字 ⇒ 计时器真的起表了（T1 已证 700ms 后会自动提交）。
      await tester.tap(_rangePicker());
      await tester.pump();
      await tester.pump();
      await tester.enterText(_fieldByHint(t.projectsTaskTitleHint), '半途而废');
      await tester.pump();

      // 只推进 500ms：离到点还差 200ms，此刻卸载。若 `dispose()` 没 cancel，
      // 未释放的计时器会在下面的 1s 里对已卸载的 State 调 `setState`。
      await tester.pump(const Duration(milliseconds: 500));
      expect(form, findsOneWidget, reason: 'D2：500ms 时还不该提交');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(
        tester.takeException(),
        isNull,
        reason: 'D2：dispose() 必须释放计时器（否则这里报 setState after dispose）',
      );
      expect(
        await _tasks(tester, harness),
        isEmpty,
        reason: 'D2：卸载后不得再落库',
      );
    },
  );
}