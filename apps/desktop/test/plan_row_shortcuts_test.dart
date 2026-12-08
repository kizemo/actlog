// apps/desktop/test/plan_row_shortcuts_test.dart
//
// Task 20（裁定 K4 / K5 / K6）守今日计划行的两个键：
//  - `Space` → **切勾选**（`plan_item.status`：`done ⇄ pending`），**不弹任何层**；
//  - `Enter` → 打开任务详情窗（Task 45 · W2 起；回填框已搬进该窗）。
//
// 两者的语义必须不同（A3 / A4 / A5）：`Space` 不是「打开回填」的另一个名字。
//
// 另外两条边界：
//  - 焦点在 `LedgerCheckbox` 上时 `Space` **只**切勾选，就近优先、行级不抢（A6）；
//  - Task 45 · W6 起未来日的行**可**聚焦、`Enter` 也能开详情窗（编辑 / 删除
//    必须可达），但 `Space` 仍零副作用、勾选框仍禁用（A7）。
//
// Task 46 · D-46-c 又推翻一条：指针单击计划行**会**把行级焦点交给该行（旧 A9 的
// 断言是「点击不夺焦」），于是「点击行 → 按 Space / Enter / Delete」都不再空转；
// Delete 的删除面另由 `test/b46_delete_key_test.dart` 判。
//
// 真实库往返：断言都读 `plan_item` 表，不用内存假态。
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxlog/src/widgets/timeline/timeline_store.dart';
import 'package:fluxlog/src/pages/today_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/widgets/ledger_checkbox.dart';
import 'package:fluxlog/src/widgets/outcome_composer.dart';
import 'package:fluxlog/src/widgets/shell/ledger_shell.dart';

import 'l10n_harness.dart';

const String _today = '2026-11-09';
const String _future = '2026-11-12';

/// 内存真库 + 真仓储 + 固定今天 / 可指定选中日。
final class _Harness {
  _Harness._(this.container, this.repos);

  final ProviderContainer container;
  final FluxLogRepositories repos;

  static _Harness create({String selected = _today}) {
    final db = openInMemoryFluxLogDatabase();
    final repos = FluxLogRepositories(db, deviceId: 'plan-row-shortcut-test');
    final container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
        selectedDateProvider.overrideWith((ref) => selected),
      ],
    );
    // `addTearDown` 按 LIFO 执行 ⇒ 先 dispose 容器、再 db.close。
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(container, repos);
  }

  /// 挂今日页内容体（外包 `LedgerShell`，与真机一致）。
  Future<void> mount(WidgetTester tester) {
    return tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: l10nScope(
          const MaterialApp(
            home: LedgerShell(content: TodayPage(), currentNavId: 'today'),
          ),
        ),
      ),
    );
  }

  /// 建一条计划条目，返回它的 id。
  Future<String> addPlanItem(String date, String title) {
    return TimelineStore(repos).createManual(
      date: date,
      title: title,
      startMinute: 9 * 60,
      endMinute: 10 * 60,
    );
  }
}

/// 撑高测试面：今日页整页竖排三段，默认 800×600 会溢出。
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

/// 把 finder 限定在「今日计划」卡片内（习惯区也有复选框，全局找会串味）。
Finder _inPlanCard(Finder matching) {
  return find.descendant(
    of: find.byKey(const ValueKey<String>('day-grid')),
    matching: matching,
  );
}

/// 计划行的行级焦点节点（`ValueKey('plan-row-focus-<id>')`）。
FocusNode _rowNode(WidgetTester tester, String itemId) {
  final Focus focus = tester.widget<Focus>(
    find.byKey(ValueKey<String>('plan-row-focus-$itemId')),
  );
  return focus.focusNode!;
}

/// 计划行里勾选框自己的焦点节点（`LedgerCheckbox` 自带）。
FocusNode _checkboxNode(WidgetTester tester) {
  final List<FocusNode> nodes = tester
      .widgetList<Focus>(
        _inPlanCard(
          find.descendant(
            of: find.byType(LedgerCheckbox),
            matching: find.byType(Focus),
          ),
        ),
      )
      .map((Focus focus) => focus.focusNode)
      .whereType<FocusNode>()
      .toList(growable: false);
  expect(nodes, isNotEmpty, reason: 'LedgerCheckbox 必须自带可请求焦点的 FocusNode');
  return nodes.first;
}

void main() {
  testWidgets('A3：行上按 Space 切勾选（pending ⇄ done），再按一次回 pending', (
    tester,
  ) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    final String itemId = await harness.addPlanItem(_today, '键盘勾我');
    await harness.mount(tester);
    await _settle(tester);

    expect(_inPlanCard(find.text('键盘勾我')), findsOneWidget);

    // 焦点落在**行**上（不是勾选框上）。
    final FocusNode row = _rowNode(tester, itemId);
    row.requestFocus();
    await tester.pump();
    expect(FocusManager.instance.primaryFocus, row);

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await _settle(tester);

    PlanItemData row0 = (await harness.repos.planItem.listByDate(_today))
        .firstWhere((PlanItemData item) => item.id == itemId);
    expect(row0.status, PlanStatus.done.code);
    expect(row0.doneAt, isNotNull, reason: '置 done 必须同时写 done_at');

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await _settle(tester);

    PlanItemData row1 = (await harness.repos.planItem.listByDate(_today))
        .firstWhere((PlanItemData item) => item.id == itemId);
    expect(row1.status, PlanStatus.pending.code);
    expect(row1.doneAt, isNull, reason: '回 pending 必须清 done_at');

    await _flushTimers(tester);
  });

  testWidgets('A4：行上按 Enter 打开任务详情窗', (tester) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    final String itemId = await harness.addPlanItem(_today, '回填我');
    await harness.mount(tester);
    await _settle(tester);

    final FocusNode row = _rowNode(tester, itemId);
    row.requestFocus();
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // W2 起 Enter 的落点是任务详情窗（不再是「成果 / 进展」回填弹层）。
    expect(
      find.byKey(const ValueKey<String>('plan-detail-title')),
      findsOneWidget,
      reason: 'Enter 没有打开任务详情窗',
    );
    expect(find.text('任务详情'), findsOneWidget);
    expect(find.byType(OutcomeComposer), findsNothing);

    await _flushTimers(tester);
  });

  testWidgets('A5：行上按 Space 不弹回填弹层（Space 与 Enter 语义不同）', (
    tester,
  ) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    final String itemId = await harness.addPlanItem(_today, '别弹层');
    await harness.mount(tester);
    await _settle(tester);

    final FocusNode row = _rowNode(tester, itemId);
    row.requestFocus();
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(OutcomeComposer), findsNothing);
    expect(find.text('成果 / 进展'), findsNothing);

    await _flushTimers(tester);
  });

  testWidgets('A6：勾选框上按 Space 只切勾选，行级动作不跟着来一次', (tester) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    final String itemId = await harness.addPlanItem(_today, '就近优先');
    await harness.mount(tester);
    await _settle(tester);

    // 焦点落在**勾选框**上。
    final FocusNode box = _checkboxNode(tester);
    box.requestFocus();
    await tester.pump();
    expect(FocusManager.instance.primaryFocus, box);

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await _settle(tester);

    final PlanItemData item = (await harness.repos.planItem.listByDate(_today))
        .firstWhere((PlanItemData row) => row.id == itemId);
    // 行级 `Space` 与勾选框 `Space` 都是「切一次」：如果两级都响应，
    // 状态会被切两次又回到 pending。所以这里是 done ⇒ 只响应了一次。
    expect(item.status, PlanStatus.done.code);
    expect(find.byType(OutcomeComposer), findsNothing);

    await _flushTimers(tester);
  });

  testWidgets('A7：未来日可聚焦、Enter 开详情窗，Space 仍零副作用', (tester) async {
    _useTallSurface(tester);
    final harness = _Harness.create(selected: _future);
    final String itemId = await harness.addPlanItem(_future, '预排一条');
    await harness.mount(tester);
    await _settle(tester);

    expect(_inPlanCard(find.text('预排一条')), findsOneWidget);

    // Task 45 · W6 起口径改为「未来日可开详情窗」（编辑 / 删除都要能进去），
    // 所以行级焦点**可**请求；拦的是「完成」这一件事。
    final Focus focus = tester.widget<Focus>(
      find.byKey(ValueKey<String>('plan-row-focus-$itemId')),
    );
    expect(focus.canRequestFocus, isTrue, reason: '未来日也要能用键盘开详情窗');
    final FocusNode row = focus.focusNode!;
    row.requestFocus();
    await tester.pump();
    expect(FocusManager.instance.primaryFocus, row, reason: '未来日的行应能拿到焦点');

    // 打勾入口仍锁死：勾选框 `onChanged` 为 null（不可点、不可聚焦）。
    final List<LedgerCheckbox> boxes = tester
        .widgetList<LedgerCheckbox>(_inPlanCard(find.byType(LedgerCheckbox)))
        .toList(growable: false);
    expect(boxes, hasLength(1));
    expect(boxes.single.onChanged, isNull, reason: '未来日不可打勾');

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await _settle(tester);

    final PlanItemData item = (await harness.repos.planItem.listByDate(_future))
        .firstWhere((PlanItemData row) => row.id == itemId);
    expect(item.status, PlanStatus.pending.code, reason: '未来日 Space 零写入');
    expect(item.doneAt, isNull);
    expect(find.byType(OutcomeComposer), findsNothing);
    expect(find.text('任务详情'), findsNothing, reason: 'Space 不该开详情窗');

    // `Enter` 与左键同路：未来日也必须能打开详情窗（否则级别 / 内容 / 删除
    // 三件事在预排日全部无入口）。
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await _settle(tester);
    expect(find.text('任务详情'), findsOneWidget, reason: '未来日 Enter 没有开详情窗');
    expect(
      find.byKey(const ValueKey<String>('plan-detail-title')),
      findsOneWidget,
    );
    expect(find.byType(OutcomeComposer), findsNothing);

    await _flushTimers(tester);
  });

  // ---------------------------------------------------------------------------
  // A8 / A9（Task 21 补测）：A3–A7 全部用 `requestFocus()` 手工把焦点**放**到行上，
  // 因此从来没有回答「真实键盘遍历能不能走到行」。真机 v3 探针（`reports\task21-key3.ps1`）
  // 30 次 `Tab` + `Space` 全部未命中种入行，必须先分清是
  //   ① Tab 遍历根本到不了行级焦点，还是 ② 到了但 Space 没派发。
  // 这两条用例就是该判别：A8 走真实遍历路径，A9 否掉「先点一下行再 Tab」的补测配方。
  // ---------------------------------------------------------------------------

  testWidgets('A8：Tab 遍历能连续走到计划行的行级焦点，落上后 Space 即切勾选', (
    tester,
  ) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    final String firstId = await harness.addPlanItem(_today, '遍历一号');
    final String secondId = await harness.addPlanItem(_today, '遍历二号');
    await harness.mount(tester);
    await _settle(tester);

    expect(_inPlanCard(find.text('遍历一号')), findsOneWidget);
    final FocusNode first = _rowNode(tester, firstId);
    final FocusNode second = _rowNode(tester, secondId);
    // 冷启动：焦点不在任何计划行上（不在 ⇒ Tab 才有意义）。
    expect(FocusManager.instance.primaryFocus, isNot(first));
    expect(FocusManager.instance.primaryFocus, isNot(second));

    // 逐枚 Tab，直到行级焦点命中。上限 80 用来区分「走不到」与「走得慢」：
    // 今日页可聚焦节点远少于 80，超过就是真走不到，不是次数不够。
    int reachedAt = 0;
    FocusNode? hitNode;
    for (var i = 1; i <= 80; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final FocusNode? now = FocusManager.instance.primaryFocus;
      if (now == first || now == second) {
        reachedAt = i;
        hitNode = now;
        break;
      }
    }
    expect(
      reachedAt,
      greaterThan(0),
      reason: '真实 Tab 遍历必须能走到计划行的行级焦点（v3 真机 30 次未命中即此处不成立）',
    );

    // 走到了就必须能用：Space 切勾选。
    final String hitId = hitNode == first ? firstId : secondId;
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await _settle(tester);

    final PlanItemData hit = (await harness.repos.planItem.listByDate(_today))
        .firstWhere((PlanItemData row) => row.id == hitId);
    expect(hit.status, PlanStatus.done.code, reason: '遍历落点上的 Space 必须真的切勾选');
    expect(find.byType(OutcomeComposer), findsNothing);

    await _flushTimers(tester);
  });

  testWidgets('A9：指针单击计划行 ⇒ 行级焦点落到该行（Task 46 · D-46-c 推翻旧契约）', (
    tester,
  ) async {
    _useTallSurface(tester);
    final harness = _Harness.create();
    final String itemId = await harness.addPlanItem(_today, '点我开层');
    await harness.mount(tester);
    await _settle(tester);

    final FocusNode row = _rowNode(tester, itemId);
    expect(FocusManager.instance.primaryFocus, isNot(row));

    // 全局 `find.text` 会命中 2 个同名 Text（外层宿主 Roboto/14.0 与行标题 Inter/13.5），
    // 故先限定在「今日计划」卡片内再取第一个，保证点击落在行标题上。
    final Finder rowTitle = _inPlanCard(find.text('点我开层'));
    expect(rowTitle, findsWidgets, reason: '计划卡片内必须能找到行标题作为点击目标');

    // 只击一次：第一击是「选中」，已选中的条再击一次才开详情窗。
    //
    // Task 46 · D-46-c **推翻**了本条旧断言：以前要求「点击不建立行级焦点」（于是
    // 「点击行 → 按 Space」在真机上必然空转），现在 `_onTapEntry` 写完
    // `_selectedPlanItemId` 后把焦点交给该行的行级 `FocusNode` ⇒ 点击之后的
    // Space / Enter / Delete 都作用在这一行上。谁把这行 `requestFocus()` 删掉，
    // 这里立刻红。
    await tester.tap(rowTitle.first);
    await _settle(tester);

    expect(
      FocusManager.instance.primaryFocus,
      row,
      reason: '单击后行级焦点没落上去 ⇒ 「点击行 → 按 Delete」的配方仍然空转',
    );
    // 单击的后果仍只是**选中**：详情窗不开、回填层不弹。
    expect(
      find.byKey(const ValueKey<String>('plan-detail-title')),
      findsNothing,
      reason: '第一击不该开详情窗（开层是第二击）',
    );
    expect(find.byType(OutcomeComposer), findsNothing);

    await _flushTimers(tester);
  });
}
