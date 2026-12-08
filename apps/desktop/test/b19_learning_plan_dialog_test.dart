// apps/desktop/test/b19_learning_plan_dialog_test.dart
//
// B32 W4 判别性测试：「加入学习计划」弹窗（`b19-plan` §14.9 M7）。
//
// 锁三件事：
//  1. 没选学习日 ⇒ 「确定」禁用（不是静默失败）；
//  2. 选日 + 默认时长（分节时长的第一项）⇒ 建计划成功，弹窗关掉、页面上出现
//     计划行与进度，且**落库值正确**（`weekdayMask` / `dailyMinutes` / `status`）；
//  3. 「取消」⇒ 一行都不写库。
//
// 判别性：把 `onPressed: null` 去掉 ⇒ 用例 1 红；把 `WeekdayMask.bitOf` 的位算错
// 或写死 `WeekdayMask.everyday` ⇒ 用例 2 的落库断言红；把取消改成写库 ⇒ 用例 3 红。
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxlog/src/pages/learning_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:fluxlog/src/widgets/learning/learning_rail_panels.dart';
import 'package:fluxlog/src/widgets/shell/tool_rail.dart';

import 'l10n_harness.dart';

const String _today = '2026-11-09';
const String _materialId = 'lmat-seed-100words';

final class _Harness {
  _Harness._(this.db, this.repos, this.container);

  final FluxLogDatabase db;
  final FluxLogRepositories repos;
  final ProviderContainer container;

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b19-learning-plan-dialog-test',
    );
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
      ],
    );
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(db, repos, container);
  }
}

void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
  );
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
}

Future<void> _flushTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1));
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await tester.pump();
}

Future<void> _pumpPage(WidgetTester tester, _Harness harness) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: harness.container,
      child: l10nScope(
        MaterialApp(
          theme: AppTheme.light(DensityProfile.comfortable),
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) => Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Expanded(
                    child: SingleChildScrollView(child: LearningPage()),
                  ),
                  SizedBox(
                    width: ToolRail.railWidth,
                    child: ToolRail(panels: learningRailPanels(context)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await _settle(tester);
}

/// 打开弹窗（资料卡上的「＋」按钮；B34 起 key 从 `learning-plan-add-*` 迁到
/// `learning-material-add-*`）。
Future<void> _openDialog(WidgetTester tester) async {
  await tester.tap(
    find.byKey(const ValueKey<String>('learning-material-add-$_materialId')),
  );
  await _settle(tester);
  expect(
    find.byKey(const ValueKey<String>('learning-plan-dialog')),
    findsOneWidget,
  );
}

Finder _weekday(int iso) =>
    find.byKey(ValueKey<String>('learning-plan-weekday-$iso'));

TextButton _confirmButton(WidgetTester tester) => tester.widget<TextButton>(
  find.byKey(const ValueKey<String>('learning-plan-confirm')),
);

void main() {
  group('B32 W4 加入学习计划弹窗', () {
    testWidgets('没选学习日 ⇒ 「确定」禁用；选日后启用', (WidgetTester tester) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      await tester.runAsync(() => seedLearningModule(harness.db));
      await _pumpPage(tester, harness);
      await _openDialog(tester);

      // 七个学习日按钮全在（`domainWeekdayFull` 长度 7）。
      for (var iso = 1; iso <= 7; iso++) {
        expect(_weekday(iso), findsOneWidget);
      }
      // 未选日 ⇒ 禁用（`onPressed == null`，直接读实现）。
      expect(_confirmButton(tester).onPressed, isNull);

      await tester.tap(_weekday(1));
      await _settle(tester);
      expect(_confirmButton(tester).onPressed, isNotNull);
      // 选中日按钮走选中态（w600）。
      expect(
        tester
            .widget<TextButton>(_weekday(1))
            .style!
            .textStyle!
            .resolve(<WidgetState>{})!
            .fontWeight,
        FontWeight.w600,
      );

      // 再点一次取消选中 ⇒ 又禁用。
      await tester.tap(_weekday(1));
      await _settle(tester);
      expect(_confirmButton(tester).onPressed, isNull);

      await _flushTimers(tester);
    });

    testWidgets('选周一 + 默认时长 ⇒ 建计划成功、页面出现计划行、落库值正确', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      await tester.runAsync(() => seedLearningModule(harness.db));
      // B43 起种子自带一条生效计划（`learningSeedFluxLogPlanId`）⇒ 先收尾，
      // 本用例的「新建 1 条计划」才对应库里的唯一一条（不删数据）。
      await tester.runAsync(
        () => harness.repos.learning.setPlanStatus(
          learningSeedFluxLogPlanId,
          LearningPlanStatus.done,
        ),
      );
      await _pumpPage(tester, harness);
      await _openDialog(tester);

      // 默认时长 = 分节时长的第一项。v7 起「一节」= 15 分钟的时间片
      // （种子 50 个源 Day × 30 分钟 ⇒ 100 片 × 15 分钟）⇒ 默认值 15。
      final DropdownButton<int> dropdown = tester.widget<DropdownButton<int>>(
        find.byKey(const ValueKey<String>('learning-plan-daily-minutes')),
      );
      expect(dropdown.value, 15);

      await tester.tap(_weekday(1));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey<String>('learning-plan-confirm')));
      await _settle(tester);

      // 弹窗关掉。
      expect(
        find.byKey(const ValueKey<String>('learning-plan-dialog')),
        findsNothing,
      );
      // 上部「学习计划」不再是空态，出现计划行与进度。
      expect(
        find.byKey(const ValueKey<String>('learning-plan-empty')),
        findsNothing,
      );
      expect(
        find.byWidgetPredicate(
          (Widget w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('learning-plan-item-'),
        ),
        findsOneWidget,
      );
      final Finder progressText = find.byWidgetPredicate(
        (Widget w) =>
            w is Text &&
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith(
              'learning-plan-progress-',
            ),
      );
      expect(progressText, findsOneWidget);
      expect((tester.widget<Text>(progressText)).data, startsWith('已学 0/'));
      // 资料卡上也标记「已加入计划」。
      expect(
        find.byKey(const ValueKey<String>('learning-material-in-plan-$_materialId')),
        findsOneWidget,
      );

      // 直接读库核对落库值（不看界面）。
      await tester.runAsync(() async {
        final List<LearningPlanData> plans =
            await harness.repos.learning.listActivePlans();
        expect(plans, hasLength(1));
        final LearningPlanData plan = plans.single;
        expect(plan.materialId, _materialId);
        expect(plan.weekdayMask, WeekdayMask.monday);
        expect(plan.dailyMinutes, 15);
        // drift 数据类的 `status` 是落库字符串（写入侧才用枚举）。
        expect(plan.status, 'active');
        expect(plan.startDay, '2026-11-09');
      });

      expect(tester.takeException(), isNull);

      await _flushTimers(tester);
    });

    testWidgets('「取消」⇒ 一行都不写库', (WidgetTester tester) async {
      _useTallSurface(tester);
      final _Harness harness = _Harness.create();
      await tester.runAsync(() => seedLearningModule(harness.db));
      // 同上：种子计划先收尾，否则「取消」后 `learning-plan-empty` 被它占掉。
      await tester.runAsync(
        () => harness.repos.learning.setPlanStatus(
          learningSeedFluxLogPlanId,
          LearningPlanStatus.done,
        ),
      );
      await _pumpPage(tester, harness);
      await _openDialog(tester);

      await tester.tap(_weekday(2));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey<String>('learning-plan-cancel')));
      await _settle(tester);

      expect(
        find.byKey(const ValueKey<String>('learning-plan-dialog')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('learning-plan-empty')),
        findsOneWidget,
      );

      await tester.runAsync(() async {
        final List<LearningPlanData> plans =
            await harness.repos.learning.listActivePlans();
        expect(plans, isEmpty);
      });

      await _flushTimers(tester);
    });
  });
}