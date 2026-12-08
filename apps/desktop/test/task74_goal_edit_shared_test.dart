// =============================================================================
// Task 74 · 批次 B8 · W2：共享目标表单 / 删除确认 / 行尾操作列 用例
// =============================================================================
// 判据（派工书 `docs/b82-dispatch-w2.md`）：
//  1. 共享组件 `goal_form_dialog.dart` 的 8 个 ValueKey 与 W1 契约逐字一致；
//  2. 新建态空标题 ⇒ 「保存」置灰（不写库，也不允许提交空标题）；
//  3. 取消 ⇒ 返回 null（调用方不得写库）；
//  4. 编辑态按库里既有值预填，保存回传的是毫秒而不是字符串；
//  5. 删除确认框：取消 = false，确认 = true；
//  6. 行尾操作列两个键由调用方给定、回调各自独立。
// =============================================================================

import 'package:fluxlog/src/data/goal_store.dart';
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:fluxlog/src/widgets/goals/goal_form_dialog.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'l10n_harness.dart';

/// 仍必须渲染的表单键（共享化后逐字保留；B21 只摘掉已下线的两栏）。
const List<String> _formKeys = <String>[
  'goal-blueprint-form-title',
  'goal-blueprint-form-note',
  'goal-blueprint-form-domain',
  'goal-blueprint-form-horizon',
  'goal-blueprint-form-cancel',
  'goal-blueprint-form-save',
];

/// B21 下线的两栏（关键词 / 期限）：键名留在文档与源码注释里，但**不再渲染**。
///
/// 不删名字是因为**保存语义还在**：编辑态仍要把既有 `keywords` / `dueDate`
/// 原样回传（见「编辑态」用例的 result 断言），否则用户改个标题就会把库里
/// 已有的值抹掉。
const List<String> _hiddenFormKeys = <String>[
  'goal-blueprint-form-keywords',
  'goal-blueprint-form-due',
];

/// 编辑用例的既有目标：六个字段全给值，用来验预填。
final GoalRow _existing = GoalRow(
  id: 'goal-existing-1',
  kind: GoalKind.monthly,
  title: '旧标题',
  status: GoalStatus.active,
  periodStart: 1761955200000,
  createdAt: 1761955200000,
  updatedAt: 1761955200000,
  note: '旧备注',
  keywords: 'a,b',
  domain: 'career',
  horizon: GoalHorizon.mid,
  dueDate: DateTime(2026, 12, 31).millisecondsSinceEpoch,
);

/// 把共享组件挂起来的宿主：两个按钮各自打开一个对话框，把结果写到 Text 上。
class _Host extends StatefulWidget {
  const _Host({this.existing});

  final GoalRow? existing;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  GoalFormResult? _form;
  bool? _deleted;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations t = AppLocalizations.of(context);
    return Scaffold(
      body: Column(
        children: <Widget>[
          TextButton(
            key: const ValueKey<String>('host-open'),
            onPressed: () async {
              final GoalFormResult? form = await showGoalFormDialog(
                context,
                t: t,
                existing: widget.existing,
              );
              setState(() => _form = form);
            },
            child: const Text('open'),
          ),
          TextButton(
            key: const ValueKey<String>('host-confirm'),
            onPressed: () async {
              final bool confirmed = await confirmDeleteGoal(context, t);
              setState(() => _deleted = confirmed);
            },
            child: const Text('confirm'),
          ),
          Text(_formText, key: const ValueKey<String>('host-result')),
          Text(
            'deleted:${_deleted ?? 'none'}',
            key: const ValueKey<String>('host-deleted'),
          ),
        ],
      ),
    );
  }

  String get _formText {
    final GoalFormResult? form = _form;
    if (form == null) {
      return 'result:null';
    }
    return 'result:${form.title}|${form.note}|${form.keywords}|'
        '${form.domain}|${form.horizon.name}|${form.dueDate}|'
        '${form.category}|${form.periodStart?.millisecondsSinceEpoch}|'
        '${form.periodEnd?.millisecondsSinceEpoch}';
  }
}

/// 挂起宿主（真 MaterialApp + l10nScope，与页面用例同一套壳）。
Future<void> _pumpHost(WidgetTester tester, {GoalRow? existing}) async {
  tester.view.physicalSize = const Size(1200, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(DensityProfile.comfortable),
      home: l10nScope(_Host(existing: existing), language: AppLanguage.zh),
    ),
  );
  await tester.pumpAndSettle();
}

/// 读一个 TextField 的当前文本（表单预填的判据）。
String _fieldText(WidgetTester tester, String key) =>
    tester.widget<TextField>(find.byKey(ValueKey<String>(key))).controller!.text;

/// 读宿主导出的结果串。
String _resultText(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const ValueKey<String>('host-result'))).data!;

void main() {
  testWidgets('新建态：仍在的键齐备、下线的两栏不渲染，空标题时保存置灰，取消不产出结果', (
    WidgetTester tester,
  ) async {
    await _pumpHost(tester);

    await tester.tap(find.byKey(const ValueKey<String>('host-open')));
    await tester.pumpAndSettle();

    for (final String key in _formKeys) {
      expect(
        find.byKey(ValueKey<String>(key)),
        findsOneWidget,
        reason: 'W1 契约键 $key 必须仍然存在（共享化不得撕毁既有用例）',
      );
    }
    for (final String key in _hiddenFormKeys) {
      expect(
        find.byKey(ValueKey<String>(key)),
        findsNothing,
        reason: 'B21：$key 已下线渲染（四页面视觉一致），不得被加回来',
      );
    }

    // B17 波 B：两个新行默认渲染 —— 旧调用点一行不改也能用（向后兼容）。
    expect(
      find.byKey(const ValueKey<String>('goal-form-category-field')),
      findsOneWidget,
      reason: '类别行默认渲染，且不改动旧 8 键',
    );
    expect(
      find.byKey(const ValueKey<String>('goal-form-date-range')),
      findsOneWidget,
      reason: '起止日期行默认渲染，且不改动旧 8 键',
    );

    // 空标题 ⇒ 保存不可点。
    final TextButton save = tester.widget<TextButton>(
      find.byKey(const ValueKey<String>('goal-blueprint-form-save')),
    );
    expect(save.onPressed, isNull, reason: '标题为空时不允许提交表单');

    await tester.enterText(
      find.byKey(const ValueKey<String>('goal-blueprint-form-title')),
      '写周报',
    );
    await tester.pump();
    expect(
      tester
          .widget<TextButton>(
            find.byKey(const ValueKey<String>('goal-blueprint-form-save')),
          )
          .onPressed,
      isNotNull,
      reason: '标题非空后保存必须恢复可点',
    );

    // 取消 ⇒ null（调用方据此不写库）。
    await tester.tap(
      find.byKey(const ValueKey<String>('goal-blueprint-form-cancel')),
    );
    await tester.pumpAndSettle();
    expect(_resultText(tester), 'result:null');
  });

  testWidgets('编辑态：既有值全部预填，保存回传毫秒与档位', (WidgetTester tester) async {
    await _pumpHost(tester, existing: _existing);

    await tester.tap(find.byKey(const ValueKey<String>('host-open')));
    await tester.pumpAndSettle();

    expect(_fieldText(tester, 'goal-blueprint-form-title'), '旧标题');
    expect(_fieldText(tester, 'goal-blueprint-form-note'), '旧备注');
    // B21：关键词 / 期限两栏已下线渲染（用户反馈：期限与「起止日期」重复）。
    // 断言强度不降：从「字段里能看见」改判「字段不在树上，但保存后既有值
    // 原样回传」—— 下面 result 的 parts[2] / parts[5] 仍逐字钉死 `a,b` 与
    // 既有 due 毫秒。
    for (final String key in _hiddenFormKeys) {
      expect(
        find.byKey(ValueKey<String>(key)),
        findsNothing,
        reason: 'B21：$key 已下线渲染',
      );
    }
    expect(
      tester
          .widget<DropdownButtonFormField<String>>(
            find.byKey(const ValueKey<String>('goal-blueprint-form-domain')),
          )
          .initialValue,
      'career',
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('goal-blueprint-form-save')),
    );
    await tester.pumpAndSettle();

    final List<String> parts = _resultText(tester)
        .substring('result:'.length)
        .split('|');
    expect(parts[0], '旧标题');
    expect(parts[1], '旧备注');
    expect(
      parts[2],
      'a,b',
      reason: 'B21：关键词栏看不见 ⇒ 保存更不许把既有 keywords 清空',
    );
    expect(parts[3], 'career');
    expect(parts[4], 'mid');
    expect(
      parts[5],
      '${DateTime(2026, 12, 31).millisecondsSinceEpoch}',
      reason: 'B21：期限栏看不见 ⇒ 保存更不许把既有 due 清成 null 或改写成今天',
    );
    // B17 波 B：三个新字段一并回传。
    // `_existing.domain == 'career'` 不是五个预设类别之一 ⇒ 类别回 null，
    // 不得把旧 domain 值硬塞进类别列。
    expect(
      parts[6],
      'null',
      reason: '非预设类别的旧 domain 不得被当成类别写回',
    );
    expect(
      parts[7],
      '${_existing.periodStart}',
      reason: '编辑态起止必须由库里既有毫秒预填并原样回传',
    );
    expect(parts[8], 'null', reason: '库里无终点 ⇒ 回 null，不得编造');
  });

  testWidgets('删除确认框：取消返回 false，确认返回 true', (WidgetTester tester) async {
    await _pumpHost(tester);

    // ① 取消。
    await tester.tap(find.byKey(const ValueKey<String>('host-confirm')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('goal-blueprint-delete-cancel')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('goal-blueprint-delete-confirm')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('goal-blueprint-delete-cancel')),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey<String>('host-deleted')))
          .data,
      'deleted:false',
    );

    // ② 确认。
    await tester.tap(find.byKey(const ValueKey<String>('host-confirm')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('goal-blueprint-delete-confirm')),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey<String>('host-deleted')))
          .data,
      'deleted:true',
    );
  });

  testWidgets('行尾操作列：两个键由调用方给定，回调各自独立', (WidgetTester tester) async {
    int edits = 0;
    int deletes = 0;

    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(DensityProfile.comfortable),
        home: l10nScope(
          Scaffold(
            body: Builder(
              builder: (BuildContext context) => Center(
                child: GoalRowActions(
                  editKey: 'row-edit-1',
                  deleteKey: 'row-delete-1',
                  onEdit: () => edits += 1,
                  onDelete: () => deletes += 1,
                  t: AppLocalizations.of(context),
                ),
              ),
            ),
          ),
          language: AppLanguage.zh,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(GoalRowActions.width, 56, reason: '表头预留列与行尾按钮组必须同宽');
    expect(
      GoalRowActions.doneWidth,
      24,
      reason: 'B17 完成按钮位宽单独给常量，不改既有 56 的语义',
    );
    expect(
      find.byKey(const ValueKey<String>('goal-row-done')),
      findsNothing,
      reason: 'onToggleDone == null 时不渲染完成按钮（旧调用点视觉零变化）',
    );

    await tester.tap(find.byKey(const ValueKey<String>('row-edit-1')));
    await tester.pumpAndSettle();
    expect(edits, 1);
    expect(deletes, 0);

    await tester.tap(find.byKey(const ValueKey<String>('row-delete-1')));
    await tester.pumpAndSettle();
    expect(deletes, 1);
    expect(edits, 1);
  });
}