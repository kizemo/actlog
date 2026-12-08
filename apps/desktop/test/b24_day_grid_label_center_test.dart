// =============================================================================
// B24 · W3（追加）：任务名文本与左侧勾选圆圈的**竖直中心对齐**
// =============================================================================
// 用户诉求：主页面时间轴任务条里，「任务名称」与左边那个单选框圆圈看起来一高一低。
//
// 实测（改前，`apps/desktop/test/b24_day_grid_label_center_test.dart` 临时探针
// 在 Ahem/真实字体加载后的同一套 harness 下取得，1400×3000、dpr=1）：
//   title = 143.0..159.0 c=151.0
//   glyph = 144.5..157.5 c=151.0   ← LedgerCheckbox 里的 '○'
//   box   = 140.0..162.0 c=151.0   ← LedgerCheckbox 的 22×22 方框
// 三者中心**完全一致**（差 0.0px）。错位并不在盒几何上：
//   · `day_grid.dart` 的 `_chipBody` 里 `Row` 用默认的 `CrossAxisAlignment.center`
//     （`Row` 构造处未显式写，默认值即 center）；
//   · `ledger_checkbox.dart` 的 22×22 方框 `alignment: Alignment.center`，
//     '○' 用 `TextStyle(fontSize: 13, height: 1)` ⇒ 行盒 13px，居中于 22px 方框。
// 因此本文件的作用是**把这条居中立为不可回归的契约**（改坏即判红），
// 而不是伪造一次「改了才对齐」的改动。
//
// 若真机截图仍显示视觉偏差，那是字形的**光学重心**（'○' 的墨迹在 em 方框内
// 偏上/偏下）而非盒中心 —— B25 · W2 已按这条线索用像素扫描实测：任务名墨迹
// 比 '○' 墨迹低 0.50px，并在绘制层加了 `kChipLabelOpticalOffsetY`
// （`day_grid.dart:137-157`，值 -0.5）。因此用例 ① 现在把这条偏移**算进去**
// 再判盒中心：`(title - box - kChipLabelOpticalOffsetY).abs() <= 1px`，
// 并额外要求常量 < 0。判据只收紧不放宽 —— 常量一旦被删/被改成正数即判红。
// =============================================================================

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/widgets/ledger_checkbox.dart';
import 'package:fluxlog/src/widgets/timeline/day_grid.dart';
import 'package:fluxlog/src/widgets/timeline/timeline_store.dart';

import 'l10n_harness.dart';

const String _today = '2026-11-09';

final class _Harness {
  _Harness._(this.container, this.repos);

  final ProviderContainer container;
  final FluxLogRepositories repos;

  static _Harness create() {
    final db = openInMemoryFluxLogDatabase();
    final repos = FluxLogRepositories(db, deviceId: 'b24-label-center-test');
    final container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
        selectedDateProvider.overrideWith((ref) => _today),
      ],
    );
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(container, repos);
  }

  Future<void> mount(WidgetTester tester) {
    return tester.pumpWidget(
      l10nScope(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(home: Scaffold(body: DayGrid(date: _today))),
        ),
      ),
    );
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

/// 任务名（`_chipBody` 里的 `Text(entry.title, …)`）。
Finder _titleOf(String text) => find.text(text);

/// `LedgerCheckbox` 自绘的圆圈字形。
Finder _glyphOf() => find.descendant(
  of: find.byType(LedgerCheckbox),
  matching: find.text('○'),
);

/// `LedgerCheckbox` 的 22×22 方框（它内部的第一个 `Container`）。
Finder _boxOf() => find
    .descendant(
      of: find.byType(LedgerCheckbox),
      matching: find.byType(Container),
    )
    .first;

void main() {
  testWidgets('① 任务名行盒中心与勾选框方框中心竖直差 ≤ 1px', (tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await TimelineStore(harness.repos).createTodoWithSlot(
      date: _today,
      title: '写周报',
      startMinute: 9 * 60,
      endMinute: 10 * 60,
    );
    await harness.mount(tester);
    await _settle(tester);

    final Finder title = _titleOf('写周报');
    expect(title, findsOneWidget, reason: '场景前提：任务名没渲染出来');
    expect(
      find.byType(LedgerCheckbox),
      findsOneWidget,
      reason: '场景前提：这一条没有前置勾选框',
    );

    final Rect titleRect = tester.getRect(title);
    final Rect boxRect = tester.getRect(_boxOf());
    // 扣掉 B25 加在绘制层的光学偏移再比盒中心：`getRect` 走 `localToGlobal`，
    // 会带上 `Transform.translate`，不扣掉就等于把「上移了半个像素」当成错位。
    final double dy =
        titleRect.center.dy - boxRect.center.dy - kChipLabelOpticalOffsetY;
    final double offset = dy.abs();

    expect(
      kChipLabelOpticalOffsetY,
      lessThan(0),
      reason:
          '光学偏移必须是**上移**（负值）：实测任务名墨迹比圆圈墨迹低 '
          '0.50px，改成 0 或正数会让偏差回来/反向',
    );
    expect(
      offset,
      lessThanOrEqualTo(1.0),
      reason:
          '任务名中心 y=${titleRect.center.dy} 与勾选框中心 y=${boxRect.center.dy} '
          '差 ${offset.toStringAsFixed(2)}px（已扣光学偏移 '
          '${kChipLabelOpticalOffsetY}px，判据 ≤1px）',
    );
    // 反向检查：两个盒子必须真的在竖直方向有交集，否则「中心相同」可以
    // 靠「一个在上面一个在下面」骗过去。（不能直接用 `Rect.overlaps`：
    // 两者水平方向本来就不重叠，`overlaps` 会一并判否。）
    expect(
      titleRect.top < boxRect.bottom && boxRect.top < titleRect.bottom,
      isTrue,
      reason: '任务名与勾选框在竖直方向没有交集，中心相同也无意义',
    );
  });

  testWidgets('② 圆圈字形在方框内居中（字形中心与方框中心差 ≤ 1px）', (
    tester,
  ) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    await TimelineStore(harness.repos).createTodoWithSlot(
      date: _today,
      title: '写周报',
      startMinute: 9 * 60,
      endMinute: 10 * 60,
    );
    await harness.mount(tester);
    await _settle(tester);

    final Finder glyph = _glyphOf();
    expect(glyph, findsOneWidget, reason: '场景前提：圆圈字形没渲染出来');

    final Rect glyphRect = tester.getRect(glyph);
    final Rect boxRect = tester.getRect(_boxOf());
    final double offset = (glyphRect.center.dy - boxRect.center.dy).abs();

    expect(
      offset,
      lessThanOrEqualTo(1.0),
      reason:
          '字形中心 y=${glyphRect.center.dy} 与方框中心 y=${boxRect.center.dy} '
          '差 ${offset.toStringAsFixed(2)}px（判据 ≤1px）；'
          '字形一旦在 22px 方框内偏移，任务名再怎么居中也会显得一高一低',
    );
  });
}