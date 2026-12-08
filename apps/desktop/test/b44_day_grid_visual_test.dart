// =============================================================================
// B44 · 网格侧视觉契约
//
// 用户意见 3（单圆圈）：网格条目的勾选位从「方框 + 内部圆圈」改为**一个圆**。
// 用户意见 2（来源可辨）：打卡回填 / 循环任务 / 学习计划三种来源各有专属底色，
//   与普通计划、已完成区分开；「习惯回填」徽标已删除（裁决 C4）。
//
// 本文件只钉两件事：
//   ① 圆形态**不画方框装饰**，且仍保留 `○` / `✓` 字形（既有几何契约 b24/b25 依赖它）；
//   ② `fillOfSlot` 的来源优先级：habit → learning → recurring → completed → 四态。
//
// 判据是「来源先于完成态」——已完成的学习/循环行也必须看得见自己的来源色，
// 否则用户勾完就再也分不出这行是从哪来的。
// =============================================================================

import 'package:fluxlog/src/theme/theme_tokens.dart';
import 'package:fluxlog/src/widgets/ledger_checkbox.dart';
import 'package:fluxlog/src/widgets/timeline/day_grid.dart';
import 'package:fluxlog/src/widgets/timeline/slot_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

GridEntry _entry({
  int start = 600,
  SlotKind kind = SlotKind.plannedOpen,
  bool? isDone,
  GridOrigin? origin,
}) {
  return GridEntry(
    id: 'e-$start-${kind.name}-${origin?.name}',
    title: '样例',
    startMinute: start,
    endMinute: start + 15,
    kind: kind,
    isDone: isDone,
    origin: origin,
  );
}

void main() {
  group('B44 · origin_ref → GridOrigin', () {
    test('recurring / learning 前缀能解析，其余一律 null', () {
      expect(originOfRef('recurring:task-1'), GridOrigin.recurring);
      expect(originOfRef('learning:m-1:s-2'), GridOrigin.learning);
      expect(originOfRef(null), isNull);
      expect(originOfRef(''), isNull);
      // 未识别前缀不猜：宁可无来源（按四态上色），也不误染成循环色。
      expect(originOfRef('manual:whatever'), isNull);
    });
  });

  group('B44 · 格底来源色优先级', () {
    final ThemeTokens t = ThemeTokens.light;

    test('网格里的习惯回填用专用底，不再复用 slotHabit', () {
      final Color habit = fillOfSlot(_entry(kind: SlotKind.habit), t);
      expect(habit, t.slotHabitCheckin);
      expect(
        habit,
        isNot(t.slotHabit),
        reason: 'slotHabit 仍归心情页 / 习惯管理页，网格必须换专用底',
      );
    });

    test('循环 / 学习来源各有专属底，且与普通计划不同', () {
      final Color plan = fillOfSlot(_entry(), t);
      expect(
        fillOfSlot(_entry(origin: GridOrigin.recurring), t),
        t.slotRecurring,
      );
      expect(fillOfSlot(_entry(origin: GridOrigin.learning), t), t.slotLearning);
      expect(t.slotRecurring, isNot(plan));
      expect(t.slotLearning, isNot(plan));
      expect(t.slotRecurring, isNot(t.slotLearning));
    });

    test('来源优先于完成态：勾完之后来源色仍然可见', () {
      expect(
        fillOfSlot(
          _entry(kind: SlotKind.backfill, isDone: true, origin: GridOrigin.recurring),
          t,
        ),
        t.slotRecurring,
      );
      expect(
        fillOfSlot(
          _entry(kind: SlotKind.backfill, isDone: true, origin: GridOrigin.learning),
          t,
        ),
        t.slotLearning,
      );
      // 反证：无来源的已完成行仍然退到 slotDone，没被来源分支误吞。
      expect(
        fillOfSlot(_entry(kind: SlotKind.backfill, isDone: true), t),
        t.slotDone,
      );
    });

    test('深色档三色两两不等，且未与既有四态撞色', () {
      final ThemeTokens d = ThemeTokens.dark;
      final List<Color> news = <Color>[
        d.slotHabitCheckin,
        d.slotRecurring,
        d.slotLearning,
      ];
      expect(news.toSet().length, 3);
      for (final Color c in news) {
        expect(
          <Color>[d.slotPlan, d.slotDone, d.slotBackfill, d.slotHabit],
          isNot(contains(c)),
        );
      }
    });
  });

  group('B44 · 勾选框单圆圈形态（意见 3）', () {
    Future<void> pumpShape(
      WidgetTester tester,
      LedgerCheckboxShape shape, {
      bool value = false,
    }) {
      return tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            extensions: <ThemeExtension<dynamic>>[ThemeTokens.light],
          ),
          home: Scaffold(
            body: Center(
              child: LedgerCheckbox(
                value: value,
                onChanged: (_) {},
                shape: shape,
              ),
            ),
          ),
        ),
      );
    }

    Container boxOf(WidgetTester tester) => tester.widget<Container>(
      find
          .descendant(
            of: find.byType(LedgerCheckbox),
            matching: find.byType(Container),
          )
          .first,
    );

    testWidgets('圆形态不画方框，但 ○ 字形仍在（既有居中契约不破）', (tester) async {
      await pumpShape(tester, LedgerCheckboxShape.circle);
      expect(
        boxOf(tester).decoration,
        isNull,
        reason: '圆形态要的是「一个圆」，再画方框就退回「方框里套圆圈」',
      );
      expect(
        find.descendant(
          of: find.byType(LedgerCheckbox),
          matching: find.text('○'),
        ),
        findsOneWidget,
        reason: '未完成态由这一个圆表达，字形不能被抹掉',
      );
    });

    testWidgets('方形是默认形态，渲染逐字不变（回归护栏）', (tester) async {
      await pumpShape(tester, LedgerCheckboxShape.square);
      final BoxDecoration? deco = boxOf(tester).decoration as BoxDecoration?;
      expect(deco, isNotNull, reason: '方形默认形态必须保留方框');
      expect(deco!.border, isNotNull);
      expect(deco.borderRadius, BorderRadius.circular(3));
    });

    testWidgets('已完成 = 同形实心圆 + 反白 ✓（AC1 的 filled 一路）', (tester) async {
      await pumpShape(tester, LedgerCheckboxShape.circle, value: true);
      final BoxDecoration? deco = boxOf(tester).decoration as BoxDecoration?;
      expect(deco, isNotNull, reason: '已完成必须是 filled 圆，不是空心');
      expect(deco!.shape, BoxShape.circle);
      expect(deco.color, ThemeTokens.light.ink);
      expect(
        find.descendant(
          of: find.byType(LedgerCheckbox),
          matching: find.text('✓'),
        ),
        findsOneWidget,
        reason: '形状之外还要有 ✓ 这条第二通道',
      );
    });
  });
}