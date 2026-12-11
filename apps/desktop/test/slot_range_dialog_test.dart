// apps/desktop/test/slot_range_dialog_test.dart
//
// B80 ②：起止弹窗「数字本身即下拉」。
//
// 判别性（每条都能被一个坏样本打红）：
//  1. 点小时弹 24 档、点分钟只 4 档 —— 证明是真下拉，不是 `showTimePicker`
//     （那个弹窗会出现 `TimePickerDialog`，且分钟档位不可控）；
//  2. 下拉改值仍守两条不变量：整 15 分钟格线、结束严格大于起始；
//  3. `+` / `-` 步进器没被下拉挤掉，且与下拉同口径（改完还能继续步进）；
//  4. 确认按钮带出的是**下拉改过的**值，不是初始值。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/widgets/timeline/slot_range_dialog.dart';

import 'l10n_harness.dart';

const ValueKey<String> _kStart = ValueKey<String>('slot-range-start');
const ValueKey<String> _kEnd = ValueKey<String>('slot-range-end');

/// 起止格里显示的钟点：小时数字 + `:` + 分钟数字拼回 `HH:mm`。
String _clock(WidgetTester tester, ValueKey<String> key) {
  final String raw = tester
      .widgetList<Text>(
        find.descendant(of: find.byKey(key), matching: find.byType(Text)),
      )
      .map((Text text) => text.data ?? '')
      .join();
  expect(
    RegExp(r'^\d{2}:\d{2}$').hasMatch(raw),
    isTrue,
    reason: '起止格应显示 HH:mm，实际是 "$raw"',
  );
  return raw;
}

/// 起止格里第 [index] 个下拉按钮（0 = 小时、1 = 分钟）。
Finder _picker(ValueKey<String> key, int index) => find
    .descendant(
      of: find.byKey(key),
      matching: find.byType(PopupMenuButton<int>),
    )
    .at(index);

/// 当前展开的菜单里的数字文本（顺序即菜单顺序）。
List<String> _menuLabels(WidgetTester tester) => tester
    .widgetList<PopupMenuItem<int>>(find.byType(PopupMenuItem<int>))
    .map((PopupMenuItem<int> item) => (item.child! as Text).data!)
    .toList();

Future<void> _pump(WidgetTester tester, {int start = 540, int? end}) {
  return pumpL10n(
    tester,
    Scaffold(
      body: SlotRangeDialog(
        date: '2026-11-24',
        initialStart: start,
        initialEnd: end,
      ),
    ),
  );
}

/// 分钟永远只能落在 15 分钟格线上。
void _expectOnGrid(String clock) {
  final List<String> parts = clock.split(':');
  expect(parts[1], isIn(<String>['00', '15', '30', '45']));
}

void main() {
  testWidgets('点小时弹 24 档、点分钟只弹 4 档，且从不走 showTimePicker', (tester) async {
    await _pump(tester, start: 540, end: 600);
    expect(_clock(tester, _kStart), '09:00');
    expect(_clock(tester, _kEnd), '10:00');

    // 小时：0–23 全量。
    await tester.tap(_picker(_kStart, 0));
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsNothing, reason: '不允许走 showTimePicker');
    expect(_menuLabels(tester).length, 24);
    expect(_menuLabels(tester).first, '00');
    expect(_menuLabels(tester).last, '23');

    await tester.tap(find.text('11'));
    await tester.pumpAndSettle();
    expect(_clock(tester, _kStart), '11:00');
    // 起点 11:00 压过原终点 10:00 ⇒ 结束必须顺延一格到 11:15。
    expect(_clock(tester, _kEnd), '11:15');

    // 分钟：只有 00 / 15 / 30 / 45。
    await tester.tap(_picker(_kStart, 1));
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsNothing);
    expect(_menuLabels(tester), <String>['00', '15', '30', '45']);

    await tester.tap(find.text('45'));
    await tester.pumpAndSettle();
    expect(_clock(tester, _kStart), '11:45');
    _expectOnGrid(_clock(tester, _kStart));
    _expectOnGrid(_clock(tester, _kEnd));

    // 起始越过结束 ⇒ 结束顺延一格（15 分钟），不产生零长 / 反向区间。
    expect(_clock(tester, _kEnd), '12:00');
    expect(
      find.text(AppLocalizations.zh.timelineTotalMinutes(15)),
      findsOneWidget,
    );
  });

  testWidgets('下拉改值仍守「结束严格大于起始」与 15 分钟格线', (tester) async {
    await _pump(tester, start: 540, end: 570); // 09:00–09:30

    // 起始小时改到 10 ⇒ 起点压过终点，终点顺延到 10:15。
    await tester.tap(_picker(_kStart, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10'));
    await tester.pumpAndSettle();
    expect(_clock(tester, _kStart), '10:00');
    expect(_clock(tester, _kEnd), '10:15');
    expect(
      find.text(AppLocalizations.zh.timelineTotalMinutes(15)),
      findsOneWidget,
    );

    // 起始分钟改到 45 ⇒ 10:45，终点顺延到 11:00。
    await tester.tap(_picker(_kStart, 1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('45'));
    await tester.pumpAndSettle();
    expect(_clock(tester, _kStart), '10:45');
    expect(_clock(tester, _kEnd), '11:00');

    // 终点小时改回 09 ⇒ 09:00 不大于 10:45 ⇒ 被拉回 11:00。
    await tester.tap(_picker(_kEnd, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('09'));
    await tester.pumpAndSettle();
    expect(_clock(tester, _kEnd), '11:00');
    _expectOnGrid(_clock(tester, _kEnd));
  });

  testWidgets('`+` / `-` 步进器仍在，且与下拉同口径', (tester) async {
    final AppLocalizations t = AppLocalizations.zh;
    await _pump(tester, start: 540); // initialEnd 缺省 ⇒ 一格 09:00–09:15
    expect(_clock(tester, _kStart), '09:00');
    expect(_clock(tester, _kEnd), '09:15');

    await tester.tap(find.byTooltip(t.timelineStepUp(t.timelineStartLabel)));
    await tester.pump();
    expect(_clock(tester, _kStart), '09:15');
    // 起点贴上终点 ⇒ 终点自动顺延一格（与 `_bumpStart` 既有口径一致）。
    expect(_clock(tester, _kEnd), '09:30');

    await tester.tap(find.byTooltip(t.timelineStepDown(t.timelineStartLabel)));
    await tester.pump();
    expect(_clock(tester, _kStart), '09:00');
    expect(_clock(tester, _kEnd), '09:30');

    // 步进之后紧接着用下拉，值仍在格线上。
    await tester.tap(_picker(_kEnd, 1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15'));
    await tester.pumpAndSettle();
    expect(_clock(tester, _kEnd), '09:15');
    _expectOnGrid(_clock(tester, _kEnd));
    expect(
      find.text(t.timelineTotalMinutes(15)),
      findsOneWidget,
    );
  });

  testWidgets('确认回传下拉改过的起止，不是初始值', (tester) async {
    late Future<SlotRange?> pending;
    await pumpL10n(
      tester,
      Builder(
        builder: (BuildContext context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () {
                pending = SlotRangeDialog.show(
                  context,
                  date: '2026-11-24',
                  initialStart: 540,
                  initialEnd: 570,
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // 终点小时改成 12 ⇒ 分钟沿用现值 30，落成 12:30。
    await tester.tap(_picker(_kEnd, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('12'));
    await tester.pumpAndSettle();
    expect(_clock(tester, _kEnd), '12:30');

    await tester.tap(find.byKey(const ValueKey<String>('slot-range-confirm')));
    await tester.pumpAndSettle();

    final SlotRange? range = await pending;
    expect(range, isNotNull);
    expect(range!.startMinute, 540);
    expect(range.endMinute, 750);
    // 提醒通道默认都不勾（B79 既有口径，B80 未改动）。
    expect(range.notifyPc, isFalse);
    expect(range.notifyMobile, isFalse);
  });
}