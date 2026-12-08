// apps/desktop/test/b24_projects_task_row_alignment_test.dart
//
// B24 · W2 的**排版**判据（契约：`docs/b24-projects-timeline-plan.md` §2 D5 / D6、
// §6「目标 1」「目标 3」与验收判据 1）。
//
// 锁三件事，全部读 widget 几何或 widget 属性，不看截图：
//   T1 有 / 无 `target_date`（含超长标题）三条任务 ⇒ 区间文本右边缘 x 一致
//      （容差 ≤1px），且区间列仍是定宽 168（不参与挤压）；
//   T2 「改期」落在**动作列**右端；无 `target_date` 的行既不渲染按钮、也不渲染
//      文本占位，但动作列**宽度不变**（不塌陷）⇒ `find.text` 计数也不翻倍；
//   T3 项目卡去掉 1px 描边、改用 `tokens.card` 底色（与页面 `paper` 可辨）。
//
// 判红靶点（控制器可自证）：
//   ① 把动作列换回 `if (end != null) _GhostButton(...)`（无占位）⇒ T1 / T2 红；
//   ② 把卡片 `Container` 的 `color: tokens.card` 换回
//      `border: Border.all(color: tokens.hairSoft, width: 1)` ⇒ T3 红。
import 'package:fluxlog/src/data/project_store.dart';
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/l10n/l10n_scope.dart';
import 'package:fluxlog/src/pages/projects_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/theme_tokens.dart';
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

/// 区间列的固定宽（`_MilestoneLine` 里 `scale(168)`；本测试 scale = 1）。
const double _rangeWidth = 168;

/// 超长标题：远超卡片可用宽度，用来验证「标题不得挤压区间列」。
final String _longTitle = '超长标题' * 40;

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
      deviceId: 'b24-row-alignment-test',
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

  Future<void> mount(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: L10nScope(
          localizations: AppLocalizations.zh,
          child: MaterialApp(
            home: Scaffold(body: ProjectsPage(pickRange: null)),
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

/// 一条任务行（`_MilestoneLine` 的 key 挂在行 widget 上）。
Finder _row(String milestoneId) =>
    find.byKey(ValueKey<String>('project-milestone-$milestoneId'));

/// 区间列的 Text（固定宽、右对齐、等宽字体）。
Finder _rangeCell(String milestoneId) => find.byKey(
      ValueKey<String>('project-milestone-range-$milestoneId'),
    );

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

/// 写库（种子数据）：建任务，返回 id。`targetDate` 不传 = 无改期按钮的行。
Future<String> _seedTask(
  WidgetTester tester,
  _Harness harness, {
  required String projectId,
  required String title,
  String? startDate,
  String? targetDate,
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

void main() {
  final AppLocalizations t = AppLocalizations.zh;
  final ThemeTokens tokens = ThemeTokens.light;

  testWidgets('T1（D5）：有/无 target_date（含超长标题）三条任务 ⇒ 区间右边缘 x 一致', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String projectId = await _seedProject(tester, harness, '对齐项目');
    final String ranged = await _seedTask(
      tester,
      harness,
      projectId: projectId,
      title: '有改期',
      startDate: _start,
      targetDate: _end,
    );
    final String single = await _seedTask(
      tester,
      harness,
      projectId: projectId,
      title: '只有开始日',
      startDate: _start,
    );
    final String longTitled = await _seedTask(
      tester,
      harness,
      projectId: projectId,
      title: _longTitle,
      startDate: _start,
    );
    await harness.mount(tester);
    await _settle(tester);

    // 三行都在（按 key 找，不靠位置）。
    expect(_row(ranged), findsOneWidget, reason: '有 target_date 的行应在');
    expect(_row(single), findsOneWidget, reason: '无 target_date 的行应在');
    expect(_row(longTitled), findsOneWidget, reason: '超长标题的行应在');

    final Rect a = tester.getRect(_rangeCell(ranged));
    final Rect b = tester.getRect(_rangeCell(single));
    final Rect c = tester.getRect(_rangeCell(longTitled));

    // 区间列定宽（scale = 1）⇒ 168；超长标题也不许挤压它。
    expect(a.width, closeTo(_rangeWidth, 0.5), reason: 'D5：区间列定宽 168');
    expect(b.width, closeTo(_rangeWidth, 0.5), reason: 'D5：无改期行区间列仍定宽');
    expect(c.width, closeTo(_rangeWidth, 0.5),
        reason: 'D5：超长标题不得挤压区间列');

    // 判据 1：两两右边缘 x 坐标一致，容差 ≤1px。
    expect((a.right - b.right).abs(), lessThanOrEqualTo(1.0),
        reason: 'D5：有无「改期」不影响区间右边缘');
    expect((a.right - c.right).abs(), lessThanOrEqualTo(1.0),
        reason: 'D5：超长标题不影响区间右边缘');

    // 长标题仍是被省略号收住，而不是把行撑破。
    final Text longText = tester.widget<Text>(
      find.descendant(of: _row(longTitled), matching: find.text(_longTitle)),
    );
    expect(longText.overflow, TextOverflow.ellipsis,
        reason: 'D5：长标题走省略号，不挤压尾列');

    await _flushTimers(tester);
  });

  testWidgets('T2（D5）：「改期」在动作列右端；无 target_date 行动作列等宽不塌陷', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String projectId = await _seedProject(tester, harness, '动作列项目');
    final String ranged = await _seedTask(
      tester,
      harness,
      projectId: projectId,
      title: '有改期',
      startDate: _start,
      targetDate: _end,
    );
    final String single = await _seedTask(
      tester,
      harness,
      projectId: projectId,
      title: '只有开始日',
      startDate: _start,
    );
    await harness.mount(tester);
    await _settle(tester);

    // 占位必须无文本：既有 b22 / task56 用 `find.text(改期)` 且期望唯一。
    final Finder label = find.text(t.projectsRescheduleAction);
    expect(label, findsOneWidget, reason: 'D5：无 target_date 行不留文本占位');

    final Finder button = find.ancestor(
      of: label,
      matching: find.byType(TextButton),
    );
    expect(button, findsOneWidget, reason: '「改期」仍是一个 TextButton');

    final Rect buttonRect = tester.getRect(button);
    final Rect rowRect = tester.getRect(_row(ranged));
    final Rect rangeRect = tester.getRect(_rangeCell(ranged));
    expect(buttonRect.left, greaterThanOrEqualTo(rangeRect.right),
        reason: 'D5：按钮在区间列右侧（动作列），不侵入区间列');
    expect(rowRect.right - buttonRect.right, inInclusiveRange(0, 8),
        reason: 'D5：动作列贴行右缘、按钮在列内右对齐（余量 ≤8）');

    // 无改期行：区间右缘到行右缘的距离与有改期行**相同** ⇒ 动作列等宽占位。
    final Rect rowB = tester.getRect(_row(single));
    final Rect rangeB = tester.getRect(_rangeCell(single));
    expect(
      ((rowRect.right - rangeRect.right) - (rowB.right - rangeB.right)).abs(),
      lessThanOrEqualTo(1.0),
      reason: 'D5：无按钮行的动作列仍是等宽空位（不塌陷）',
    );
    expect(
      find.descendant(of: _row(single), matching: find.byType(TextButton)),
      findsNothing,
      reason: 'D5：占位不是隐藏按钮（不可点）',
    );

    await _flushTimers(tester);
  });

  testWidgets('T3（D6）：项目卡去 1px 描边、改用卡片底色（与页面 paper 可辨）', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await _seedProject(tester, harness, '区隔项目');
    await harness.mount(tester);
    await _settle(tester);

    // 项目卡 = 全页唯一一个 `padding: EdgeInsets.all(12)` 的 `Container`
    // （`projects_page.dart` 里该内距只出现在卡片外层）。
    final Finder card = find.byWidgetPredicate(
      (Widget w) => w is Container && w.padding == const EdgeInsets.all(12),
      description: '项目卡外层 Container(padding: all(12))',
    );
    expect(card, findsOneWidget, reason: '一个项目 ⇒ 恰好一个卡片外层容器');

    final Container container = tester.widget<Container>(card);
    final BoxDecoration decoration = container.decoration! as BoxDecoration;
    expect(decoration.border, isNull, reason: 'D6：卡片不再 1px 描边');
    expect(decoration.color, tokens.card, reason: 'D6：卡片改用 tokens.card 底色');
    expect(decoration.color, isNot(tokens.paper),
        reason: 'D6：卡片底色与页面背景 paper 可辨');

    await _flushTimers(tester);
  });
}