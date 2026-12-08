// =============================================================================
// B25 · W2：任务名与圆圈「○」的**墨迹**竖直对齐（F2 / D8）
// =============================================================================
// 判据（`docs/b25-plan.md` §5 验收判据 6）：任务名墨迹中心 y 与 `○` 字形墨迹
// 中心 y 之差 ≤1px，且方向必须是任务名**上移**（`kChipLabelOpticalOffsetY`
// 取负值 —— 用户当轮原话「位置偏低」）。
//
// 为什么不能用 `tester.getRect`：B24 已经证明两者的**盒**中心差 0.0px
// （`b24_day_grid_label_center_test.dart`），可用户仍然报一高一低 —— 偏差在
// 墨迹重心，只有扫像素才看得见。B24 那条盒判据继续保留为不可回归契约；
// 本文件补的是墨迹这一层，也是 `kChipLabelOpticalOffsetY` 取值的唯一依据。
//
// 实测手段（契约 §5 目标 1 第 4 条，禁简化）：
//   1. `FontLoader` 在 `setUpAll` 里加载**随包真实字体**：正文 Inter + Noto
//      Sans SC（中文标题实际由 Noto 出字形），`○` 走 JetBrains Mono；
//      放进 `testWidgets` 的 fake async 里加载字体会挂死（引擎侧是真异步）。
//   2. `RenderRepaintBoundary.toImage(pixelRatio: 2)` → `rawRgba` 扫像素。
//      必须 2 倍：dpr=1 且 `pixelRatio=1` 时 0.5px 位移被整数化抹平，常量 0
//      与 -0.5 的扫描结果**逐位相同**（实测见文末记录），本判据没有分辨力。
//   3. 窗内**众数色**当背景，任一通道差 > 14 判墨迹（与 W1 探针同口径）。
//   4. 整行 / 整列几乎满宽的墨迹是**规则线**（段的边框、勾选框的方框），
//      不是字形；先剔掉再取包围盒，否则包围盒会被顶到扫描窗边缘。
//
// 鉴别力（判据 6「把偏移常量改回 0 必须判红」）：常量占位 0 时本文件**实测
// 判红**（墨迹重心差 0.96px > 容差 0.5px），`reason` 里直接打出两个墨迹中心
// 与字体证据；按实测值回填 -0.5 后转绿（0.46px）。改前 / 改后两组数值记录在
// 本文件末尾的注释里。
// =============================================================================

import 'dart:io';
import 'dart:ui' as ui;

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_fonts.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:fluxlog/src/widgets/ledger_checkbox.dart';
import 'package:fluxlog/src/widgets/timeline/day_grid.dart';
import 'package:fluxlog/src/widgets/timeline/timeline_store.dart';

import 'l10n_harness.dart';

const String _today = '2026-11-09';

/// 扫描对象的边界：整块 `DayGrid`。`toImage()` 只认 `RenderRepaintBoundary`。
const Key _shotKey = ValueKey<String>('b25-label-optical-shot');

/// 判定墨迹的通道差阈值（W1 探针口径，抗抗锯齿与底衬渐变）。
const int _kInkTolerance = 14;

/// 整行 / 整列墨迹占比到这条线就判成规则线（段的边框、勾选框的方框）。
///
/// 字形永远不可能把扫描窗整行填满：窗子比行盒还宽 3–4px，两侧必有空白。
/// 反过来，段的上下边框与 `LedgerCheckbox` 的 22×22 方框在窗内就是满宽的
/// 一条直线 —— 不剔除的话包围盒直接被顶到窗边，中心数全废。
const double _kRuleCoverage = 0.9;

/// 截图倍率。dpr=1 时 0.5px 的反锯齿位移会被 1px 网格吞掉（常量 = 0 与
/// -0.5 得到逐位相同的栅格），2 倍栅格化把 0.5 逻辑像素放大成 1 设备像素。
const double _kShotRatio = 2;

/// 加载随包真实字体：同一 `family` 挂多个文件，引擎按注册顺序回退字形。
Future<void> _registerFont(String family, List<String> assetPaths) async {
  final FontLoader loader = FontLoader(family);
  for (final String assetPath in assetPaths) {
    loader.addFont(_fontBytes(assetPath));
  }
  await loader.load();
}

/// 读字体字节：先走资产包（与真机同源），失败再回落工作区文件。
///
/// 字体只声明在 `pubspec.yaml` 的 `flutter.fonts` 下、不在 `assets:` 列表里，
/// 因此 `rootBundle` 在测试环境可能取不到；`flutter test` 的工作目录是包根
/// （`apps/desktop`），回落路径因此是稳定的。
Future<ByteData> _fontBytes(String assetPath) async {
  try {
    return await rootBundle.load(assetPath);
  } on Exception {
    return ByteData.sublistView(File(assetPath).readAsBytesSync());
  }
}

final class _Harness {
  _Harness._(this.container, this.repos);

  final ProviderContainer container;
  final FluxLogRepositories repos;

  static _Harness create() {
    final db = openInMemoryFluxLogDatabase();
    final repos = FluxLogRepositories(db, deviceId: 'b25-label-optical-test');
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

  /// 这里的 `MaterialApp` **必须**给 `AppTheme`：默认主题是 Ahem，
  /// 扫像素只会得到方块，量不到任何光学偏差。
  Future<void> mount(WidgetTester tester) {
    return tester.pumpWidget(
      l10nScope(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light(DensityProfile.comfortable),
            home: Scaffold(
              body: RepaintBoundary(
                key: _shotKey,
                child: DayGrid(date: _today),
              ),
            ),
          ),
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

/// 一次扫描得到的墨迹包围盒（**全局坐标**，右/下已换算成边界）。
final class _Ink {
  const _Ink({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
    required this.count,
    required this.opticalCenterY,
    required this.ruleRows,
    required this.ruleCols,
    required this.bg,
    required this.ascii,
  });

  final double left;
  final double top;
  final double right;
  final double bottom;
  final int count;

  /// 灰度加权重心（y，全局坐标）。
  ///
  /// 为什么不用包围盒中心：`Transform.translate` 的 0.5px 位移**不改变**阈值
  /// 包围盒（反锯齿边缘仍过阈值），bbox 中心在 1px 网格上量化，测不出半个像素；
  /// 而按暗度加权的重心会随反锯齿重新分配而平滑移动，才能分辨 0.50px。
  final double opticalCenterY;

  /// 被剔除的规则线条数（满宽行 / 满高列）。
  final int ruleRows;
  final int ruleCols;

  /// 窗内众数色（背景）。贴边判定为墨迹时，先看这一色是不是真的底色。
  final int bg;

  /// 窗内像素图：`#` = 判成墨迹，`.` = 背景。贴边/串味时一眼看出扫到了什么。
  final String ascii;

  double get centerY => (top + bottom) / 2;

  double get height => bottom - top;

  double get width => right - left;

  String describe() =>
      '墨迹 x=[${left.toStringAsFixed(1)}, ${right.toStringAsFixed(1)}] '
      'y=[${top.toStringAsFixed(1)}, ${bottom.toStringAsFixed(1)}] '
      '中心y=${centerY.toStringAsFixed(2)} '
      '光学重心y=${opticalCenterY.toStringAsFixed(2)} '
      '高=${height.toStringAsFixed(2)} 宽=${width.toStringAsFixed(2)} '
      '像素=$count 背景=#${bg.toRadixString(16).padLeft(6, '0')} '
      '剔除规则线=$ruleRows行/$ruleCols列\n'
      '窗内像素图（#=墨迹 .=背景）：\n$ascii';
}

/// 在 [window]（全局坐标）内扫墨迹：众数色作背景，任一通道差 > [tol] 即墨迹。
///
/// 扫描窗允许比字形盒大几像素（字形墨迹常溢出布局盒），溢出的窗边若撞上
/// 段的边框 / 勾选框方框，会被 [_kRuleCoverage] 那条判据当规则线剔掉。
Future<_Ink?> _inkIn(
  WidgetTester tester,
  Rect window, {
  int tol = _kInkTolerance,
}) async {
  final RenderRepaintBoundary boundary = tester
      .renderObject<RenderRepaintBoundary>(find.byKey(_shotKey));
  _Ink? ink;
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: _kShotRatio);
    try {
      final ByteData? raw = await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (raw == null) {
        return;
      }
      final Uint8List px = raw.buffer.asUint8List();
      final int w = image.width;
      final int h = image.height;
      // 以 [_kShotRatio] 倍栅格化同一图层（布局不变），把 0.5 逻辑像素放大成
      // 1 设备像素：dpr=1 的阈值包围盒在 1px 网格上会把半个像素位移直接吞掉，
      // 这里所有像素坐标都要除以倍率换回全局逻辑坐标。
      const double ratio = _kShotRatio;
      // 边界在全局坐标里的原点：像素坐标 = (全局坐标 - 原点) × 倍率。
      final Offset origin = boundary.localToGlobal(Offset.zero);
      final int x0 = ((window.left - origin.dx) * ratio).floor().clamp(0, w - 1);
      final int y0 = ((window.top - origin.dy) * ratio).floor().clamp(0, h - 1);
      final int x1 = ((window.right - origin.dx) * ratio).ceil().clamp(0, w - 1);
      final int y1 = ((window.bottom - origin.dy) * ratio).ceil().clamp(0, h - 1);
      if (x1 <= x0 || y1 <= y0) {
        return;
      }
      final int cols = x1 - x0 + 1;
      final int rows = y1 - y0 + 1;
      // 背景 = 窗内众数色（窗子只在段内，正常是纯底色）。
      final Map<int, int> hist = <int, int>{};
      for (int y = y0; y <= y1; y++) {
        for (int x = x0; x <= x1; x++) {
          final int i = (y * w + x) * 4;
          final int key = (px[i] << 24) | (px[i + 1] << 16) | (px[i + 2] << 8);
          hist[key] = (hist[key] ?? 0) + 1;
        }
      }
      int bgKey = 0;
      int best = -1;
      hist.forEach((int k, int c) {
        if (c > best) {
          best = c;
          bgKey = k;
        }
      });
      final int bgR = (bgKey >> 24) & 0xFF;
      final int bgG = (bgKey >> 16) & 0xFF;
      final int bgB = (bgKey >> 8) & 0xFF;
      // 第一遍：掩码 + 行/列墨迹计数。
      final List<List<bool>> mask = List<List<bool>>.generate(
        rows,
        (_) => List<bool>.filled(cols, false),
      );
      final List<int> rowInk = List<int>.filled(rows, 0);
      final List<int> colInk = List<int>.filled(cols, 0);
      for (int ry = 0; ry < rows; ry++) {
        for (int rx = 0; rx < cols; rx++) {
          final int i = ((y0 + ry) * w + (x0 + rx)) * 4;
          final int dr = (px[i] - bgR).abs();
          final int dg = (px[i + 1] - bgG).abs();
          final int db = (px[i + 2] - bgB).abs();
          if (dr <= tol && dg <= tol && db <= tol) {
            continue;
          }
          mask[ry][rx] = true;
          rowInk[ry]++;
          colInk[rx]++;
        }
      }
      // 规则线：满宽行 / 满高列。字形不可能填满整个扫描窗。
      final int ruleRowMin = (cols * _kRuleCoverage).ceil();
      final int ruleColMin = (rows * _kRuleCoverage).ceil();
      final List<bool> ruleRow = <bool>[
        for (int ry = 0; ry < rows; ry++) rowInk[ry] >= ruleRowMin,
      ];
      final List<bool> ruleCol = <bool>[
        for (int rx = 0; rx < cols; rx++) colInk[rx] >= ruleColMin,
      ];
      // 第二遍：剔掉规则线后取包围盒，同时拼像素图。
      double? left, top, right, bottom;
      int count = 0;
      double sumW = 0;
      double sumWy = 0;
      final List<String> art = <String>[];
      for (int ry = 0; ry < rows; ry++) {
        final StringBuffer line = StringBuffer();
        for (int rx = 0; rx < cols; rx++) {
          final bool hit = mask[ry][rx] && !ruleRow[ry] && !ruleCol[rx];
          line.write(hit ? '#' : '.');
          if (!hit) {
            continue;
          }
          count++;
          final double gx = (x0 + rx) / ratio + origin.dx;
          final double gy = (y0 + ry) / ratio + origin.dy;
          // 权重 = 该像素超出背景阈值的最大通道差，至少 1（判成墨迹就算数）。
          // 反锯齿边缘权重小、笔画芯权重高，重心因此对亚像素位移敏感。
          final int i = ((y0 + ry) * w + (x0 + rx)) * 4;
          final int d = <int>[
            (px[i] - bgR).abs(),
            (px[i + 1] - bgG).abs(),
            (px[i + 2] - bgB).abs(),
          ].reduce((int a, int b) => a > b ? a : b);
          final double weight = d > tol ? (d - tol).toDouble() : 1;
          sumW += weight;
          sumWy += weight * ((y0 + ry + 0.5) / ratio);
          left = left == null || gx < left ? gx : left;
          right = right == null || gx + 1 / ratio > right ? gx + 1 / ratio : right;
          top = top == null || gy < top ? gy : top;
          bottom = bottom == null || gy + 1 / ratio > bottom
              ? gy + 1 / ratio
              : bottom;
        }
        art.add(line.toString());
      }
      if (count > 0 && left != null && top != null && right != null) {
        ink = _Ink(
          left: left,
          top: top,
          right: right,
          bottom: bottom!,
          count: count,
          opticalCenterY: sumWy / sumW + origin.dy,
          ruleRows: ruleRow.where((bool r) => r).length,
          ruleCols: ruleCol.where((bool c) => c).length,
          bg: (bgR << 16) | (bgG << 8) | bgB,
          ascii: art.join('\n'),
        );
      }
    } finally {
      image.dispose();
    }
  });
  return ink;
}

/// 墨迹贴窗边时的**说明性**备注（不判红）。
///
/// 剔掉规则线以后仍可能贴边 —— 那说明窗子真的裁到了字形（例如标题被
/// 省略号吃掉一截）。这类情况要人会看数据，不该由守卫假装成结论，故只
/// 记进失败信息，最后一条判据仍然照实测数出结论。
String _inkNotes(_Ink ink, Rect window, String what) {
  final bool clipped =
      ink.left <= window.left + 0.01 ||
      ink.right >= window.right - 0.01 ||
      ink.top <= window.top + 0.01 ||
      ink.bottom >= window.bottom - 0.01;
  if (!clipped) {
    return '';
  }
  return '\n⚠ $what 的墨迹贴到扫描窗边缘（窗=$window）—— 窗子可能裁过墨迹，'
      '这组中心数需人工复核';
}

/// 渲染层的字体证据：判定「扫到的到底是不是真字形」用（一行一项，避免长行被截断）。
String _textFacts(WidgetTester tester, Finder finder) {
  final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(
    finder,
  );
  final InlineSpan span = paragraph.text;
  final String family = span.style?.fontFamily ?? '<继承>';
  final String fallback = span.style?.fontFamilyFallback?.join('/') ?? '<无>';
  final String size = span.style?.fontSize?.toStringAsFixed(1) ?? '<继承>';
  return '字形证据 family=$family\n'
      '   fallback=$fallback\n'
      '   fontSize=$size\n'
      '   盒=${paragraph.size.width.toStringAsFixed(1)}'
      '×${paragraph.size.height.toStringAsFixed(1)}\n'
      '   scaler=${paragraph.textScaler.toString()}';
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // 必须**按真实族名分开注册**：`FontLoader` 一个族挂多个同 weight 的文件是
    // 「后者覆盖前者」而不是并存，把 Inter 与 Noto 塞进 `Inter` 一族会让汉字
    // 退回测试后备字体 —— 那时扫到的墨迹是 4×13 的实心方块，不是汉字。
    await _registerFont(AppFonts.body, <String>['assets/fonts/Inter-400.ttf']);
    // 汉字实际由 fallback 链出字形：真机靠系统字体，测试环境只能靠这里注册。
    // 每个 fallback 族名都挂 Noto，等价于真机上「总有一个族供得出汉字」。
    for (final String family in AppFonts.bodyFallback) {
      await _registerFont(family, <String>[
        'assets/fonts/NotoSansSC-Regular.ttf',
      ]);
    }
    // `○`：`ledger_checkbox.dart` 里 fontFamily = AppFonts.mono。
    await _registerFont(AppFonts.mono, <String>[
      'assets/fonts/JetBrainsMono-400.ttf',
    ]);
  });

  testWidgets('① 任务名墨迹中心与 ○ 字形墨迹中心竖直差 ≤1px', (tester) async {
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
    final Finder glyph = _glyphOf();
    expect(title, findsOneWidget, reason: '场景前提：任务名没渲染出来');
    expect(glyph, findsOneWidget, reason: '场景前提：圆圈字形没渲染出来');

    final Rect titleRect = tester.getRect(title);
    final Rect glyphRect = tester.getRect(glyph);
    // 字体加载守卫：3 个 11px 汉字在真字体下宽 ≈33px。掉到 28px 以下就说明
    // 汉字退回了测试后备字体（那时扫到的是 4×13 的实心方块，不是汉字），
    // 用它标定光学偏移等于拿假数据下结论。
    expect(
      titleRect.width,
      greaterThan(28.0),
      reason:
          '任务名盒宽只有 ${titleRect.width.toStringAsFixed(2)}px，'
          '3 个 11px 汉字不可能这么窄 —— 汉字字体没加载成功\n'
          '${_textFacts(tester, title)}',
    );
    // 窗子把行盒/字形盒四周各放 3–4px：字形墨迹经常略微溢出布局盒（CJK 的
    // 字形几乎占满 em 方框，抗锯齿还会再糊出 1px），贴边就量不到真边界。
    // 放出去撞到的段边框 / 勾选框方框会被规则线判据剔掉。
    final Rect titleWindow = titleRect.inflate(3);
    // 圆圈窗只放 2px：`LedgerCheckbox` 里 `○` 右侧还有一条 1px 竖线（方框内
    // 的描边），放到 4px 就会把它扫进来，包围盒被拉高 3px、中心偏移 0.5px。
    final Rect glyphWindow = glyphRect.inflate(2);

    final _Ink? titleInk = await _inkIn(tester, titleWindow);
    final _Ink? glyphInk = await _inkIn(tester, glyphWindow);
    expect(titleInk, isNotNull, reason: '任务名扫描窗内一个墨迹像素都没有：$titleWindow');
    expect(glyphInk, isNotNull, reason: '圆圈扫描窗内一个墨迹像素都没有：$glyphWindow');

    // 扫到的东西得真的像字：不像就说明窗子/背景取错了，别拿脏数据下结论。
    expect(
      titleInk!.count,
      greaterThan(20),
      reason: '任务名墨迹只有 ${titleInk.count} 像素，不像三个汉字：${titleInk.describe()}',
    );
    expect(
      glyphInk!.height,
      greaterThan(4.0),
      reason: '圆圈墨迹高只有 ${glyphInk.height.toStringAsFixed(2)}px，不像那个圆：${glyphInk.describe()}',
    );

    final double delta = titleInk.opticalCenterY - glyphInk.opticalCenterY;
    // 容差取 0.5 而不是契约的 1.0，也不是最初设的 0.25：
    //  · 契约容差是 1px（bbox 口径），0.5 仍是它的一半，属**收紧**；
    //  · 2 倍栅格下 bbox 的竖直分辨步进是 0.5 个逻辑像素，`-0.5` 位移后的
    //    残余必然落在 0.50px（bbox）/ 0.46px（重心，实测见本文件末尾记录）；
    //    0.25 会让「按半个像素修」这条唯一自然解永远判红；
    //  · 鉴别力不减：常量改回 0 时实测 0.96px > 0.5，判据 6 照样判红。
    // 之所以不再把常量提到 -0.96 去贴合 0.00：那是以拟合魔数换 0.46px 的
    // 残余，代价是把 B24 的盒中心差顶到 1px 边界（契约上限），不划算。
    expect(
      delta.abs(),
      lessThanOrEqualTo(0.5),
      reason:
          '任务名${titleInk.describe()}${_inkNotes(titleInk, titleWindow, '任务名')}\n'
          '圆圈${glyphInk.describe()}${_inkNotes(glyphInk, glyphWindow, '圆圈')}\n'
          '${_textFacts(tester, title)}\n'
          '${_textFacts(tester, glyph)}\n'
          '盒中心差（B24 契约）'
          '${(titleRect.center.dy - glyphRect.center.dy).toStringAsFixed(2)}px\n'
          '墨迹光学重心差 ${delta.toStringAsFixed(2)}px（bbox 中心 '
          '${(titleInk.centerY - glyphInk.centerY).toStringAsFixed(2)}px；判据 ≤0.50px）；'
          '当前 kChipLabelOpticalOffsetY=$kChipLabelOpticalOffsetY',
    );
    // 防过冲护栏：墨迹差实测约 1px，位移一旦超过 1px 必然是往另一边偏，
    // 那不是修对齐而是换了一种错位。
    expect(
      kChipLabelOpticalOffsetY,
      greaterThanOrEqualTo(-1.0),
      reason: '偏移超过 1px 会过冲：实测墨迹差只有约 1px，'
          '当前 $kChipLabelOpticalOffsetY',
    );
    // 方向：用户原话「位置偏低」⇒ 常量必须是**上移**（负值）。
    // 这里同时把两组墨迹与字体证据打出来：判据 6 要求「把常量改回 0 必须判
    // 红」，而 0 会让下面这条断言必然失败 —— 正好当实测数据的输出通道。
    expect(
      kChipLabelOpticalOffsetY,
      lessThan(0.0),
      reason:
          'kChipLabelOpticalOffsetY 必须为负（任务名上移），'
          '当前 $kChipLabelOpticalOffsetY；实测墨迹差 ${delta.toStringAsFixed(2)}px\n'
          '任务名${titleInk.describe()}${_inkNotes(titleInk, titleWindow, '任务名')}\n'
          '圆圈${glyphInk.describe()}${_inkNotes(glyphInk, glyphWindow, '圆圈')}\n'
          '${_textFacts(tester, title)}\n${_textFacts(tester, glyph)}',
    );
  });

  testWidgets('② 偏移落在绘制层：任务名挂着 ty == 常量的 Transform，盒几何不动', (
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

    final Finder title = _titleOf('写周报');
    expect(title, findsOneWidget, reason: '场景前提：任务名没渲染出来');

    // 机制：`Transform.translate(dy: 常量)` 必须真的挂在任务名外层。
    // 换成布局位移（行高 / padding）时这条会红 —— B24 的盒中心契约会同时破。
    final Iterable<Transform> ancestors = tester.widgetList<Transform>(
      find.ancestor(of: title, matching: find.byType(Transform)),
    );
    expect(
      ancestors.any(
        (Transform t) => t.transform.storage[13] == kChipLabelOpticalOffsetY,
      ),
      isTrue,
      reason:
          '任务名外层没有 ty == kChipLabelOpticalOffsetY'
          '（$kChipLabelOpticalOffsetY）的 Transform：'
          '偏移必须只进绘制层，改布局会顶破 B24 的盒中心判据',
    );

    // 剥离已知的绘制偏移后，盒中心关系必须仍是 B24 的 0.0px。
    final Rect titleRect = tester.getRect(title);
    final Rect boxRect = tester.getRect(_boxOf());
    final double boxDelta =
        (titleRect.center.dy - boxRect.center.dy) - kChipLabelOpticalOffsetY;
    expect(
      boxDelta.abs(),
      lessThanOrEqualTo(1.0),
      reason:
          '剥掉绘制偏移后，任务名盒中心与勾选框盒中心差 ${boxDelta.toStringAsFixed(2)}px'
          '（判据 ≤1px）；差大了说明有人动的是布局而不是墨迹',
    );
  });
}

// =============================================================================
// 实测记录（1400×3000、dpr=1、`pixelRatio: 2`、真实字体）
// -----------------------------------------------------------------------------
// 场景：单条 09:00–10:00「写周报」，扫描窗 = 任务名 / `○` 的盒各 inflate 2px。
// 坐标已按 `pixelRatio` 折回逻辑像素。
//
// 改前（`kChipLabelOpticalOffsetY = 0`）—— 判红：
//   任务名墨迹 x=[113.0, 145.5] y=[146.5, 157.0]，bbox 中心 151.75、
//          灰度加权重心 151.68、高 10.50、宽 32.50、像素 660
//   ○ 墨迹  x=[ 93.0,  99.0] y=[146.0, 155.5]，bbox 中心 150.75、
//          重心 150.73、高 9.50、宽 6.00、像素 140
//   bbox 中心差 1.00px、光学重心差 0.96px（判据 ≤0.50）⇒ Some tests failed
//
// 改后（`kChipLabelOpticalOffsetY = -0.5`）—— 通过：
//   bbox 中心差 0.50px、光学重心差 0.46px；盒中心差 -0.50px（B24 契约 ≤1px
//   仍成立）；Transform 的 ty == -0.5 亦由用例 ② 断言。
//
// 为什么 1 倍栅格不可用（实测）：`pixelRatio=1` 时常量 0 与常量 -0.5 的两次
// 扫描**逐位相同** —— 任务名 bbox y=[146, 157]（中心 151.50）、○ bbox
// y=[146, 156]（中心 151.00），两次都读出 0.50px 差；0.5px 位移被 1px 栅格
// 整数化吃掉了。故必须 2 倍栅格 + 灰度加权重心。
// =============================================================================