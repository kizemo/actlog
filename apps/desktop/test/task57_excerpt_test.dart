// apps/desktop/test/task57_excerpt_test.dart
//
// Task 57 · G（判据 57.4g）：项目页的增量行曾是**摘要（摘录）**而不是原文，
// 因此当时要求 ① 自证「摘录」、② 给一条回当天 `day_log` 原文的路。
//
// B22 契约（`docs/b22-projects-plan.md`）把「领域面板 + 增量区」整体下线：
// 项目页只剩「甘特图 + 项目/任务起止日期」。本文件因此改成**负控**：
// 增量数据仍躺在库里，但页面上不许再出现任何增量渲染（标注、回原文入口、
// 正文、Tooltip），也不许偷偷改选中日 / 请壳层跳页。
//
// 负控最容易假绿（页面根本没渲染也算「零命中」），所以每个用例都先自证
// 页面**真渲染**（项目名 + 甘特图都在），再做零断言。
import 'package:fluxlog/src/data/project_store.dart';
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/l10n/l10n_scope.dart';
import 'package:fluxlog/src/pages/projects_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/widgets/gantt_chart.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

const String _today = '2026-11-09';
const String _logDate = '2026-11-05';

/// 内存真库 + 真仓储 + 真项目页。
final class _Harness {
  _Harness._(this.container, this.repos, this.store);

  final ProviderContainer container;
  final FluxLogRepositories repos;
  final ProjectStore store;

  /// 种一条项目 + 一条 11-05 的增量（增量正文 = 「把导入跑通」）。
  Future<void> seedIncrement() async {
    projectId = await store.createProject(name: '甲');
    incrementId = await store.appendIncrement(
      projectId: projectId!,
      date: _logDate,
      progress: '把导入跑通',
    );
  }

  String? projectId;
  String? incrementId;

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'task57-excerpt-test',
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
    return _Harness._(container, repos, ProjectStore(repos));
  }

  /// 项目页是内容体，Scaffold 由调用方给；`onOpenDayLog` 由壳层注入。
  Future<void> mount(
    WidgetTester tester, {
    VoidCallback? onOpenDayLog,
  }) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: L10nScope(
          localizations: AppLocalizations.zh,
          child: MaterialApp(
            home: Scaffold(body: ProjectsPage(onOpenDayLog: onOpenDayLog)),
          ),
        ),
      ),
    );
  }
}

/// 撑高测试面：项目卡 + 甘特图在 800×600 下会被挤。
void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 3000);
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

/// 按 key 前缀找 widget（旧增量区的 key 前缀是 `increment-`）。
Finder _keyPrefix(String prefix) => find.byWidgetPredicate(
      (Widget w) {
        final Key? key = w.key;
        return key is ValueKey<String> && key.value.startsWith(prefix);
      },
      description: 'ValueKey 前缀 $prefix',
    );

/// 按 Tooltip 文案找（项目页现在只有「＋」那一个 Tooltip，文案不同）。
Finder _tooltipWith(String message) => find.byWidgetPredicate(
      (Widget w) => w is Tooltip && w.message == message,
      description: 'Tooltip($message)',
    );

void main() {
  testWidgets('G1（负控）：库里有增量，但页面上零增量渲染', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await harness.seedIncrement();
    await harness.mount(tester);
    await _settle(tester);

    final AppLocalizations t = AppLocalizations.zh;

    // 先自证页面真渲染 —— 否则下面全是「什么都没画」的假绿。
    expect(find.text('甲'), findsWidgets, reason: '项目卡已渲染，负控才有意义');
    expect(find.byType(GanttChart), findsOneWidget, reason: '甘特图在页面顶部');

    // 增量的四种痕迹必须一个不剩。
    expect(
      find.text(t.projectsIncrementExcerptTag),
      findsNothing,
      reason: 'B22 下线增量区 ⇒ 不再有「摘录」标注',
    );
    expect(
      find.text(t.projectsIncrementOpenOriginalAction),
      findsNothing,
      reason: '增量区没了 ⇒ 回当天日志原文的入口也没了',
    );
    expect(
      find.text('把导入跑通'),
      findsNothing,
      reason: '增量正文不许再渲染到项目页（数据仍在库里）',
    );
    expect(
      _tooltipWith(t.projectsIncrementExcerptHint),
      findsNothing,
      reason: '「原文在哪」的悬停说明随增量区一起下线',
    );
    expect(
      _keyPrefix('increment-'),
      findsNothing,
      reason: '旧增量行的所有定位 key 前缀都不许再出现',
    );
  });

  testWidgets('G2（负控）：多推几帧后选中日仍是今天，跳页回调零次', (
    WidgetTester tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await harness.seedIncrement();
    var opened = 0;
    await harness.mount(tester, onOpenDayLog: () => opened++);
    await _settle(tester);

    // 自证页面真渲染（同 G1）。
    expect(find.text('甲'), findsWidgets);
    expect(find.byType(GanttChart), findsOneWidget);

    // 多推几帧：防「初始化时就偷偷改了一次日期」被 G1 的静态零断言放过。
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(
      harness.container.read(selectedDateProvider),
      _today,
      reason: '项目页不许再借增量行把选中日改到 11-05',
    );
    expect(
      opened,
      0,
      reason: '没有回原文入口 ⇒ 壳层跳页回调一次都不该被调用',
    );
  });
}