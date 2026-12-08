// =============================================================================
// B30 · W2：`GoalRowActions.onEdit` 死参数清理（D-5）回归用例
// =============================================================================
// 守的口径（计划 `docs/b30-plan.md` §3 D-5 + §4 W2 行）：
//  1. `onEdit == null` ⇒ **即使** `showEditButton: true` 也不渲染铅笔。
//     旧实现只看开关（`if (showEditButton)`）⇒ 这条必红 —— 这正是死参数的形态：
//     调用方被迫传一个永不触发的回调。
//  2. `onEdit != null` + `showEditButton: true` ⇒ 铅笔渲染且点击真的回调一次
//     （周页 / 蓝图矩阵走这条分支，行为必须不变）。
//  3. `showEditButton: false` ⇒ 不渲染铅笔（`onEdit` 有没有值都一样），
//     且宽度收窄到只剩删除的 28。
//  4. 宽度口径**不变**：`width` / `doneWidth` / `widthFor` / `totalWidth` 仍只看
//     `showEditButton` 与 `onToggleDone`；回调是否为 null 不参与宽度计算
//     （否则表头预留列与行尾按钮组会错位）。
//  5. 月页守卫（真库渲染）：行尾 `GoalRowActions` 里**没有**铅笔图标，宽度 52，
//     而「方法和措施」文字格这个既有编辑入口仍在（B20 口径零改动）。
//
// ⚠️ 断言都带「对面」：判「没有铅笔」的同时判「删除按钮在」，否则组件整块没渲染
// 也能让 `findsNothing` 白过 —— 那种断言没有鉴别力。
// =============================================================================

import 'package:fluxlog/src/data/goal_store.dart';
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/pages/goals_month_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:fluxlog/src/widgets/goals/goal_form_dialog.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart'
    show FluxLogDatabase, openInMemoryFluxLogDatabase;
import 'package:core_domain/core_domain.dart' show GoalKind, GoalPeriod;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'l10n_harness.dart';

/// 操作列宽度口径的既有值（B17 / B20 契约，本批不得变）。
const double _expectedWidth = 56;

/// 完成单选的既有位宽。
const double _expectedDoneWidth = 24;

/// 宿主：只挂 `GoalRowActions` 本身 —— 判据落在组件级，不掺页面布局。
Widget _host({
  required VoidCallback? onEdit,
  bool showEditButton = true,
  VoidCallback? onToggleDone,
  VoidCallback? onDelete,
}) => MaterialApp(
  theme: AppTheme.light(DensityProfile.comfortable),
  home: l10nScope(
    Scaffold(
      body: Center(
        child: Builder(
          builder: (BuildContext context) => GoalRowActions(
            editKey: 'row-edit-g1',
            deleteKey: 'row-delete-g1',
            onEdit: onEdit,
            onDelete: onDelete ?? () {},
            t: AppLocalizations.of(context),
            goalId: 'g1',
            onToggleDone: onToggleDone,
            showEditButton: showEditButton,
          ),
        ),
      ),
    ),
    language: AppLanguage.zh,
  ),
);

/// 铅笔的 ValueKey（调用方给定的那个）。
const ValueKey<String> _editKey = ValueKey<String>('row-edit-g1');

/// 删除的 ValueKey（用来证明「组件确实渲染了」，避免 findsNothing 白过）。
const ValueKey<String> _deleteKey = ValueKey<String>('row-delete-g1');

/// 铅笔图标的 Finder（不依赖 key，防止键名漂移让用例假绿）。
final Finder _pencilIcon = find.byIcon(Icons.edit_outlined);

/// 月页挂起用的内存库。
FluxLogDatabase? _db;

/// 月页守卫用例：造一条本月目标（固定「今天」= 2026-11-25）。
Future<String> _seedMonthGoal(GoalStore store) {
  final GoalPeriod november = GoalPeriod.month(2026, 11);
  return store.createGoal(
    kind: GoalKind.monthly,
    title: '存下应急金',
    domain: 'wealth',
    periodStart: november.startMillis,
    periodEnd: november.endMillis,
  );
}

/// 挂起月目标页（页面自带 MaterialApp / ProviderScope，只补一层 l10n）。
Future<void> _pumpMonthPage(
  WidgetTester tester,
  FluxLogRepositories repos,
  GoalStore store,
) async {
  tester.view.physicalSize = const Size(1400, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(DensityProfile.comfortable),
      home: l10nScope(
        ProviderScope(
          overrides: <Override>[
            currentPreferencesProvider.overrideWithValue(
              AppPreferences.defaults,
            ),
            todayProvider.overrideWithValue('2026-11-25'),
            repositoriesProvider.overrideWithValue(repos),
            goalStoreProvider.overrideWithValue(store),
          ],
          child: const Scaffold(
            body: SingleChildScrollView(child: GoalsMonthPage()),
          ),
        ),
        language: AppLanguage.zh,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    _db = openInMemoryFluxLogDatabase();
  });

  tearDown(() async {
    await _db?.close();
    _db = null;
  });

  testWidgets('onEdit 为 null 且 showEditButton: true ⇒ 铅笔不渲染（死参数判据）', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // 只给开关、不给回调：D-5 之前这里会渲染出一个「点了没反应」的铅笔。
    await tester.pumpWidget(_host(onEdit: null, showEditButton: true));
    await tester.pumpAndSettle();

    expect(
      find.byKey(_editKey),
      findsNothing,
      reason: 'onEdit == null ⇒ 铅笔不得渲染，哪怕 showEditButton 是 true（B30 D-5）',
    );
    expect(
      _pencilIcon,
      findsNothing,
      reason: '按图标再判一次：键名漂移也不能让本用例假绿',
    );
    // 对面：删除按钮必须还在 —— 否则「组件整块没渲染」也能让上面两条白过。
    expect(
      find.byKey(_deleteKey),
      findsOneWidget,
      reason: '删除按钮仍在 ⇒ 上面两条 findsNothing 不是组件未渲染造成的假阳性',
    );
    expect(
      find.byType(IconButton),
      findsOneWidget,
      reason: '整条操作列只剩删除一个图标按钮（56 宽里只占 28）',
    );
  });

  testWidgets('onEdit 有值且 showEditButton: true ⇒ 铅笔渲染且点击回调一次', (
    WidgetTester tester,
  ) async {
    int edits = 0;
    int deletes = 0;

    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _host(
        onEdit: () => edits += 1,
        onDelete: () => deletes += 1,
        showEditButton: true,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(_editKey),
      findsOneWidget,
      reason: '开关打开 + 回调非 null ⇒ 铅笔必须渲染（周页 / 蓝图矩阵走这条）',
    );
    expect(_pencilIcon, findsOneWidget);
    expect(find.byKey(_deleteKey), findsOneWidget);

    await tester.tap(find.byKey(_editKey));
    await tester.pumpAndSettle();

    expect(edits, 1, reason: '铅笔真的把回调传出去了（不是「渲染了但空转」）');
    expect(deletes, 0, reason: '点的不是删除');
  });

  testWidgets('showEditButton: false ⇒ 铅笔不渲染（onEdit 有值也一样），宽度 28', (
    WidgetTester tester,
  ) async {
    int edits = 0;

    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // 月 / 年页形态：回调照旧给着，但开关关掉 ⇒ 不得渲染铅笔。
    await tester.pumpWidget(
      _host(onEdit: () => edits += 1, showEditButton: false),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(_editKey),
      findsNothing,
      reason: 'showEditButton: false ⇒ 铅笔不渲染（B20 起的既有行为，B30 不动）',
    );
    expect(_pencilIcon, findsNothing);
    expect(
      find.byKey(_deleteKey),
      findsOneWidget,
      reason: '对面：删除仍在，证明操作列渲染了',
    );
    expect(
      tester.getSize(find.byType(GoalRowActions)).width,
      28,
      reason: '关掉铅笔后操作列只剩删除的 28（widthFor(showEditButton: false)）',
    );
    expect(edits, 0);
  });

  testWidgets('宽度口径回归：widthFor / width / totalWidth 语义不变', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // ① 常量口径（表头预留列与行尾按钮组必须用同一个值）。
    expect(GoalRowActions.width, _expectedWidth);
    expect(GoalRowActions.doneWidth, _expectedDoneWidth);
    expect(GoalRowActions.widthFor(showEditButton: true), _expectedWidth);
    expect(GoalRowActions.widthFor(showEditButton: false), 28);

    // ② 实测宽度 = 公式宽度（逐组合量，防止「getter 没变但布局变了」）。
    final List<({bool showEdit, bool withDone, double expected})> cases =
        <({bool showEdit, bool withDone, double expected})>[
          (showEdit: true, withDone: false, expected: 56),
          (showEdit: false, withDone: false, expected: 28),
          (showEdit: true, withDone: true, expected: 80),
          // 月 / 年页的真实形态：铅笔关掉 + 带完成单选 ⇒ 52
          // （表头 `widthFor(showEditButton: false) + doneWidth` 同一个值）。
          (showEdit: false, withDone: true, expected: 52),
        ];

    for (final ({bool showEdit, bool withDone, double expected}) c in cases) {
      await tester.pumpWidget(
        _host(
          onEdit: () {},
          showEditButton: c.showEdit,
          onToggleDone: c.withDone ? () {} : null,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(GoalRowActions)).width,
        c.expected,
        reason:
            'showEditButton: ${c.showEdit} / onToggleDone != null: ${c.withDone} '
            '⇒ 操作列宽必须是 ${c.expected}',
      );
    }

    // ③ `onEdit == null` **不参与**宽度计算：开关打开时宽度仍是 56。
    //    这条钉住 D-5 的边界 —— 收窄宽度靠 `showEditButton`，不靠丢回调。
    await tester.pumpWidget(_host(onEdit: null, showEditButton: true));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(GoalRowActions)).width,
      _expectedWidth,
      reason: '宽度只看 showEditButton / onToggleDone（对外契约不变）',
    );
  });

  testWidgets('月页守卫：行尾无铅笔、宽 52，且「方法和措施」编辑入口仍在', (
    WidgetTester tester,
  ) async {
    final FluxLogRepositories repos = FluxLogRepositories(
      _db!,
      deviceId: 'b30-row-actions-dead-param-test',
    );
    final GoalStore store = GoalStore(repos);
    final String goalId = await _seedMonthGoal(store);

    await _pumpMonthPage(tester, repos, store);

    expect(
      find.byType(GoalRowActions),
      findsWidgets,
      reason: '本月目标行带了行尾操作列（下面两条判据的前提）',
    );
    // 判据：操作列**内部**没有铅笔图标（不依赖 key，也不受页面其它卡的编辑图标干扰）。
    expect(
      find.descendant(
        of: find.byType(GoalRowActions),
        matching: _pencilIcon,
      ),
      findsNothing,
      reason: '月页 B20 起关掉行尾铅笔；B30 只是把 onEdit 也摘掉，渲染结果不变',
    );
    expect(
      find.descendant(
        of: find.byType(GoalRowActions),
        matching: find.byIcon(Icons.delete_outline),
      ),
      findsWidgets,
      reason: '对面：删除仍在，证明操作列渲染了（findsNothing 不是空渲染白过）',
    );

    // 行尾实宽 == 表头预留列宽（两者都走 widthFor(false) + doneWidth = 52）。
    final int actionCount = find.byType(GoalRowActions).evaluate().length;
    for (int i = 0; i < actionCount; i++) {
      expect(
        tester.getSize(find.byType(GoalRowActions).at(i)).width,
        52,
        reason: '第 $i 个操作列宽必须 == widthFor(false) + doneWidth（表头同值）',
      );
    }

    // 既有编辑入口零改动：`goal-month-row-edit-<id>` 仍是文字格上的
    // `GestureDetector`（不是行尾铅笔）。
    final ValueKey<String> methodsKey = ValueKey<String>(
      'goal-month-row-edit-$goalId',
    );
    expect(
      find.byWidgetPredicate(
        (Widget w) => w is GestureDetector && w.key == methodsKey,
      ),
      findsOneWidget,
      reason: '「方法和措施」格的既有编辑入口必须原样保留（D-5 明令不动）',
    );
    expect(
      find.byWidgetPredicate((Widget w) => w is IconButton && w.key == methodsKey),
      findsNothing,
      reason: '同名的行尾铅笔不得复活（复活就会与文字格抢同一个 key）',
    );
  });
}