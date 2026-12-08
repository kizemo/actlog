// apps/desktop/test/b24_todo_rail_grouping_test.dart
//
// B24 · W1 界面层：右轨「待办列表」按 `due_date` 分组（契约
// docs\b24-projects-timeline-plan.md §2 D1）。
//
// 本文件钉四条：
//   ① 组头只按**日期变化**出现一次（同日期两条待办共用 1 个组头）；
//   ② 组间按 `due_date` 升序，无日期的归入末尾一组；
//   ③ 右栏是待办池的**全量**视图：不按主页选中日过滤，5 条一条都不许丢；
//   ④ 重新 pump（流再推一次）后顺序与坐标不抖动。
//
// 另外钉一条防回归：组头文案必须是**裸** `YYYY-MM-DD`，不许带「截止」前缀 ——
// `b23_timeline_test.dart` 用例⑦ 断言 `find.textContaining('截止')` 只有一个
// （= 条目尾部的 `截止 YYYY-MM-DD`），组头若带同样前缀会把它顶成 2 个。
//
// 渲染的是真实 `TodoRailPanel`（不套 `LedgerShell` / `ToolRail`：那会引入
// 同名文案与额外面板）。等流的手法抄 `rail_todo_list_test.dart`：禁用
// `pumpAndSettle`（drift 流会挂到超时），改用 `runAsync` + 定量 `pump`。
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:fluxlog/src/widgets/timeline/todo_rail_panel.dart';

import 'l10n_harness.dart';

/// 选定日固定为 2026-11-09：**没有任何一条种子待办的 due_date 等于它**，
/// 于是「5 条全都渲染出来」本身就证明右栏没有按选中日过滤。
const String _today = '2026-11-09';

/// 早组（2026-11-15）两条 —— 先建的排在后面，用来顺带验证「组内保持原序」。
const String _lateTitle = '晚交付丙';
const String _earlyA = '早交付甲';
const String _earlyB = '早交付乙';
const String _undatedA = '未排期甲';
const String _undatedB = '未排期乙';

/// 内存真库 + 真仓储 + 固定今天 / 选中日。
final class _Harness {
  _Harness._(this.container, this.repos);

  final ProviderContainer container;
  final FluxLogRepositories repos;

  static _Harness create() {
    final db = openInMemoryFluxLogDatabase();
    final repos = FluxLogRepositories(db, deviceId: 'b24-rail-grouping-test');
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

  /// 五条待办：`晚交付丙`(12-01) 建得最早，随后是同一日期(11-15)的两条，
  /// 最后两条没有 `due_date`。每条之间隔 5ms —— `listOpen()` 按
  /// `created_at, id` 升序，固定住「原序」才好断言组内顺序。
  Future<void> seed(WidgetTester tester) async {
    await tester.runAsync(() async {
      const Duration gap = Duration(milliseconds: 5);
      await repos.todo.create(title: _lateTitle, dueDate: '2026-12-01');
      await Future<void>.delayed(gap);
      await repos.todo.create(title: _earlyA, dueDate: '2026-11-15');
      await Future<void>.delayed(gap);
      await repos.todo.create(title: _earlyB, dueDate: '2026-11-15');
      await Future<void>.delayed(gap);
      await repos.todo.create(title: _undatedA);
      await Future<void>.delayed(gap);
      await repos.todo.create(title: _undatedB);
    });
  }

  /// 只挂待办面板本体，宽度按右栏（240）收窄 —— 窄才是真实工况。
  Future<void> mountPanel(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        // 面板文案走 `appLocalizationsProvider`，缺 `L10nScope` 会抛错；
        // 显式钉中文态，与本文件的 zh 文案断言一字不变。
        child: l10nScope(
          MaterialApp(
            theme: AppTheme.light(DensityProfile.comfortable),
            home: const Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(width: 240, child: TodoRailPanel()),
              ),
            ),
          ),
          language: AppLanguage.zh,
        ),
      ),
    );
    await _settle(tester);
  }
}

/// 撑高测试面：五条待办 + 三个组头，默认 800×600 够用但仍留余量。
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
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await tester.pump();
}

/// 组头 key：有日期用 `rail-todo-group-<date>`，无日期组用固定 key。
Finder _groupHeader(String key) => find.byKey(ValueKey<String>(key));

double _topOfText(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text)).dy;

double _topOfKey(WidgetTester tester, String key) =>
    tester.getTopLeft(_groupHeader(key)).dy;

void main() {
  testWidgets('① 组头按日期变化各出现一次，组间升序、无日期组在末尾',
      (WidgetTester tester) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    await harness.seed(tester);
    await harness.mountPanel(tester);

    // 三个组头，各一个 —— 同日期两条待办不许各带一个组头。
    expect(_groupHeader('rail-todo-group-2026-11-15'), findsOneWidget);
    expect(_groupHeader('rail-todo-group-2026-12-01'), findsOneWidget);
    expect(_groupHeader('rail-todo-group-undated'), findsOneWidget);

    // 组头文案是裸日期：`find.text('2026-11-15')` 只命中组头，不命中条目
    // （条目是 `截止 2026-11-15`，另一个字符串）。
    expect(find.text('2026-11-15'), findsOneWidget);
    expect(find.text('2026-12-01'), findsOneWidget);

    // 防回归：三条带日期的条目各有一个 `截止 …`，组头一个都没有。
    expect(
      find.textContaining('截止'),
      findsNWidgets(3),
      reason: '组头不许带「截止」前缀（b23_timeline_test 用例⑦ 只允许 1 个'
          '「截止 2026-11-20」，这里是同一处冲突的另一面）',
    );

    // ③ 全量可见：一条都不许被选中日过滤掉。
    for (final String title in <String>[
      _earlyA,
      _earlyB,
      _lateTitle,
      _undatedA,
      _undatedB,
    ]) {
      expect(find.text(title), findsOneWidget, reason: '右栏是全量视图：$title');
    }

    // ①② 纵向顺序：11-15 组头 → 甲 → 乙 → 12-01 组头 → 丙 → 无日期组头 →
    // 无日期甲 → 无日期乙。
    final List<double> ys = <double>[
      _topOfKey(tester, 'rail-todo-group-2026-11-15'),
      _topOfText(tester, _earlyA),
      _topOfText(tester, _earlyB),
      _topOfKey(tester, 'rail-todo-group-2026-12-01'),
      _topOfText(tester, _lateTitle),
      _topOfKey(tester, 'rail-todo-group-undated'),
      _topOfText(tester, _undatedA),
      _topOfText(tester, _undatedB),
    ];
    for (var i = 1; i < ys.length; i++) {
      expect(
        ys[i] > ys[i - 1],
        isTrue,
        reason: '第 $i 段必须严格下移：${ys[i - 1]} -> ${ys[i]}（组头在前、'
            '组内保持 created_at 原序、无日期组排最后）',
      );
    }

    await _flushTimers(tester);
  });

  testWidgets('② 重新 pump 后分组顺序与坐标不抖动', (WidgetTester tester) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    await harness.seed(tester);
    await harness.mountPanel(tester);

    List<double> snapshot() => <double>[
          _topOfKey(tester, 'rail-todo-group-2026-11-15'),
          _topOfText(tester, _earlyA),
          _topOfText(tester, _earlyB),
          _topOfKey(tester, 'rail-todo-group-2026-12-01'),
          _topOfText(tester, _lateTitle),
          _topOfKey(tester, 'rail-todo-group-undated'),
          _topOfText(tester, _undatedA),
          _topOfText(tester, _undatedB),
        ];

    final List<double> before = snapshot();
    await _settle(tester);
    await _settle(tester);
    final List<double> after = snapshot();

    expect(after, equals(before), reason: '同一份数据两次渲染必须逐像素同序');
    expect(_groupHeader('rail-todo-group-2026-11-15'), findsOneWidget);
    expect(_groupHeader('rail-todo-group-undated'), findsOneWidget);

    await _flushTimers(tester);
  });
}