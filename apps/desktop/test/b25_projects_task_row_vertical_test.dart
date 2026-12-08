// B25 · W1（F1 / D11）：项目页「新增任务」行 —— 标题输入框与起止日期框的**文字**
// 必须落在同一垂直位置。
//
// 锁两条判据：
//   ① 两个外框的 top / center.dy / bottom 差 ≤ 0.5px。改前即为 0 差，只能防回归；
//   ② 两处文字**墨迹**中心差 ≤ 1px。改前实测 1.50px（占位文案态）/ 1.50px（等宽日期
//      态），是本缺陷唯一有鉴别力的判据 —— 所以判据 ① 单独绿不代表修好了。
//
// 第 3 例是坏样本自证：把改前配置（`TextAlignVertical.center` + 对称内距 10/10）
// 原样重建，它必须判红，**且它的外框判据仍为绿** —— 证明本文件的判据 ② 抓得住这个
// 缺陷、判据 ① 抓不住。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:fluxlog/src/data/project_store.dart';
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/l10n/l10n_scope.dart';
import 'package:fluxlog/src/pages/projects_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:fluxlog/src/theme/theme_tokens.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart' hide Todo;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

const String _today = '2026-11-09';
const String _start = '2026-11-03';
const String _end = '2026-11-06';
const String _titleText = '写作周报';

/// 判据 ① 的容差：外框 top / center.dy / bottom 三项（逻辑像素）。
const double _frameTolerance = 0.5;

/// 判据 ② 的容差：两处文字墨迹中心的垂直差（逻辑像素）。
const double _inkTolerance = 1;

final AppLocalizations _t = AppLocalizations.zh;

/// 页面所需的容器 + 内存数据库（与 b24 的两个回归文件同构）。
final class _Harness {
  _Harness._(this.container, this.store);

  final ProviderContainer container;
  final ProjectStore store;

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b25-vertical',
    );
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
        selectedDateProvider.overrideWith((ref) => _today),
      ],
    );
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness._(container, ProjectStore(repos));
  }

  Future<void> mount(
    WidgetTester tester,
    GlobalKey boundaryKey, {
    Future<DateTimeRange?> Function(DateTimeRange? initial)? pickRange,
  }) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: L10nScope(
          localizations: _t,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(DensityProfile.comfortable),
            home: RepaintBoundary(
              key: boundaryKey,
              child: Scaffold(body: ProjectsPage(pickRange: pickRange)),
            ),
          ),
        ),
      ),
    );
  }
}

void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 等 drift 流把项目列表推上来；`pumpAndSettle` 会挂到超时，只能定时泵。
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 30));
  }
}

/// 卸载表单，让「停止输入」计时器在 `dispose` 里被撤掉（否则报 Timer 仍挂起）。
Future<void> _flushTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1));
}

Future<void> _registerFont(String family, List<String> assetPaths) async {
  final FontLoader loader = FontLoader(family);
  for (final String path in assetPaths) {
    loader.addFont(_fontBytes(path));
  }
  await loader.load();
}

Future<ByteData> _fontBytes(String assetPath) async {
  try {
    return await rootBundle.load(assetPath);
  } on Exception {
    final File file = File(assetPath);
    expect(file.existsSync(), isTrue, reason: '字体文件不存在：$assetPath');
    return ByteData.sublistView(file.readAsBytesSync());
  }
}

/// 一帧的像素快照（`RepaintBoundary.toImage` + rawRgba），坐标以边界左上角为原点。
final class _Shot {
  _Shot(this.raw, this.width, this.height, this.origin);

  final ByteData raw;
  final int width;
  final int height;
  final Offset origin;

  int _px(int x, int y) => raw.getUint32((y * width + x) * 4);

  /// 一片区域内**文字墨迹**的垂直中心（纯像素判据，与任何渲染盒无关）。
  ///
  /// 步骤：① 取窗内**众数色**当背景（同一块卡面、墨迹稀疏 ⇒ 众数即底色）；
  /// ② 逐通道差的最大值 > [tol] 记为墨迹，并以该差值作**权重**；
  /// ③ **整行墨迹占满行宽一半以上就整行丢掉** —— 卡片边缘的柔和阴影带会让整行
  /// 同时变一档颜色，不丢会污染结果；
  /// ④ 取**加权质心**而非 bbox 中点：bbox 只有整像素分辨率（13px 字高上 0.5px 一档），
  /// 而本缺陷的量级就在 1～3px，量化噪声会把「修好」和「没修」压到同一档里。
  ({double mid, int pixels}) inkCenter(Rect win, {int tol = 14}) {
    final int x0 = (win.left - origin.dx).round();
    final int x1 = (win.right - origin.dx).round();
    final int y0 = (win.top - origin.dy).round();
    final int y1 = (win.bottom - origin.dy).round();
    expect(x1 > x0 && y1 > y0, isTrue, reason: '扫描窗为空：$win');

    final Map<int, int> counts = <int, int>{};
    for (var y = y0; y < y1; y++) {
      for (var x = x0; x < x1; x++) {
        final int c = _px(x, y);
        counts[c] = (counts[c] ?? 0) + 1;
      }
    }
    int mode = 0;
    int best = -1;
    counts.forEach((int c, int n) {
      if (n > best) {
        best = n;
        mode = c;
      }
    });
    // `rawRgba` 在内存里按 R,G,B,A 排列，`getUint32` 小端读取 ⇒ 低字节是 R。
    final int mr = mode & 0xFF;
    final int mg = (mode >> 8) & 0xFF;
    final int mb = (mode >> 16) & 0xFF;

    var pixels = 0;
    var weight = 0.0;
    var weighted = 0.0;
    for (var y = y0; y < y1; y++) {
      var rowInk = 0;
      var rowWeight = 0.0;
      for (var x = x0; x < x1; x++) {
        final int c = _px(x, y);
        int diff = ((c & 0xFF) - mr).abs();
        final int dg = (((c >> 8) & 0xFF) - mg).abs();
        final int db = (((c >> 16) & 0xFF) - mb).abs();
        if (dg > diff) {
          diff = dg;
        }
        if (db > diff) {
          diff = db;
        }
        if (diff <= tol) {
          continue;
        }
        rowInk++;
        rowWeight += diff;
      }
      // 整行占满 ⇒ 是背景带而不是字，整行丢弃。
      if (rowInk == 0 || rowInk * 2 > x1 - x0) {
        continue;
      }
      pixels += rowInk;
      weight += rowWeight;
      // 像素中心在 `y + 0.5`；`diff` 越大墨迹越实、权重越高。
      weighted += rowWeight * (y + 0.5);
    }
    if (pixels == 0 || weight <= 0) {
      return (mid: double.nan, pixels: 0);
    }
    return (mid: weighted / weight + origin.dy, pixels: pixels);
  }
}

Future<_Shot> _shot(WidgetTester tester, GlobalKey key) async {
  final RenderRepaintBoundary boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.pump();
  late ByteData raw;
  late ui.Image image;
  await tester.runAsync(() async {
    image = await boundary.toImage(pixelRatio: 1);
    final ByteData? bytes =
        await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    expect(bytes, isNotNull, reason: 'toImage → rawRgba 返回 null');
    raw = bytes!;
  });
  final _Shot shot = _Shot(
    raw,
    image.width,
    image.height,
    boundary.globalToLocal(Offset.zero),
  );
  image.dispose();
  return shot;
}

/// 扫描窗：文本盒左右各扩 2px、上下各扩 3px。
///
/// 上下只扩 3px 是有意的：文本盒下方约 7px 处有一条整幅宽的柔和阴影带，扩太多会把
/// 它算进 bbox（`inkCenter` 里另有「整行占满即丢弃」的过滤，双保险）。
Rect _scanWindow(Rect box) =>
    Rect.fromLTRB(box.left - 2, box.top - 3, box.right + 2, box.bottom + 3);

Finder _titleField() => find.byWidgetPredicate(
      (Widget w) =>
          w is TextField && w.decoration?.hintText == _t.projectsTaskTitleHint,
      description: '新增任务行的标题输入框',
    );

Finder _rangePicker() =>
    find.byKey(const ValueKey<String>('project-task-range-picker'));

Finder _titleEditable() =>
    find.descendant(of: _titleField(), matching: find.byType(EditableText));

String _f(double v) => v.toStringAsFixed(2);

/// 量一帧：标题与日期两处文字的墨迹中心（全局坐标 y）。
Future<({double titleMid, double rangeMid, int titlePixels, int rangePixels})>
    _measureRow(
  WidgetTester tester,
  GlobalKey boundaryKey,
  Finder rangeText,
) async {
  final _Shot shot = await _shot(tester, boundaryKey);
  final Rect titleBox = tester.getRect(_titleEditable());
  final Rect rangeBox = tester.getRect(rangeText);
  final ({double mid, int pixels}) titleInk = shot.inkCenter(_scanWindow(titleBox));
  final ({double mid, int pixels}) rangeInk = shot.inkCenter(_scanWindow(rangeBox));
  expect(titleInk.pixels, greaterThan(0),
      reason: '标题扫描窗内没有墨迹：${_scanWindow(titleBox)}');
  expect(rangeInk.pixels, greaterThan(0),
      reason: '日期扫描窗内没有墨迹：${_scanWindow(rangeBox)}');
  return (
    titleMid: titleInk.mid,
    rangeMid: rangeInk.mid,
    titlePixels: titleInk.pixels,
    rangePixels: rangeInk.pixels,
  );
}

/// 改前配置的复制行：`TextAlignVertical.center` + 对称内距 10/10。
///
/// 与 `projects_page.dart` 的 `_TaskForm` / `_fieldDecoration` 逐字一致，只把本行现在
/// 的两条改动（`bottom` + 13/7 内距）退回改前值 —— 用来证明判据 ② 抓得住缺陷。
Widget _preFixRow(TextEditingController title) {
  return Builder(
    builder: (BuildContext context) {
      final ThemeTokens tokens = context.tokens;
      final double fieldHeight =
          MediaQuery.textScalerOf(context).scale(13) + 24;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: SizedBox(
              height: fieldHeight,
              child: TextField(
                key: const ValueKey<String>('b25-prefix-title'),
                controller: title,
                style: TextStyle(fontSize: 13, height: 1, color: tokens.ink),
                textAlignVertical: TextAlignVertical.center,
                decoration: InputDecoration(
                  hintText: _t.projectsTaskTitleHint,
                  isDense: true,
                  hintStyle: const TextStyle(fontSize: 12.5),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            key: const ValueKey<String>('b25-prefix-range'),
            onPressed: () {},
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: Size(456, fieldHeight),
              maximumSize: Size(456, fieldHeight),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              alignment: Alignment.centerLeft,
            ),
            child: Text(
              _t.projectsTaskRangePlaceholder,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: tokens.faint),
            ),
          ),
        ],
      );
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // 裸 `MaterialApp()` 走 Ahem 等宽方块字体，墨迹判据会失去鉴别力 ⇒ 必须挂真字体。
    await _registerFont('Inter', <String>['assets/fonts/Inter-400.ttf']);
    await _registerFont(
      'Noto Sans SC',
      <String>['assets/fonts/NotoSansSC-Regular.ttf'],
    );
    await _registerFont(
      'JetBrains Mono',
      <String>['assets/fonts/JetBrainsMono-400.ttf'],
    );
  });

  testWidgets('b25 新增任务行：标题框与起止日期框外框同高同位', (WidgetTester tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String? projectId = await tester.runAsync(
      () => harness.store.createProject(name: '外框判据'),
    );
    expect(projectId, isNotNull);
    await harness.mount(
      tester,
      GlobalKey(),
      pickRange: (DateTimeRange? initial) async => DateTimeRange(
        start: DateTime.parse(_start),
        end: DateTime.parse(_end),
      ),
    );
    await _settle(tester);
    await tester.tap(find.byKey(ValueKey<String>('project-add-task-$projectId')));
    await tester.pump();
    expect(_titleField(), findsOneWidget);
    expect(_rangePicker(), findsOneWidget);

    final Rect field = tester.getRect(_titleField());
    final Rect button = tester.getRect(_rangePicker());
    expect(field.height, moreOrLessEquals(button.height, epsilon: 0.01),
        reason: '标题框与日期框必须等高：${_f(field.height)} vs ${_f(button.height)}');
    expect((field.top - button.top).abs(), lessThanOrEqualTo(_frameTolerance),
        reason: '上边缘错位 ${_f((field.top - button.top).abs())}px');
    expect((field.center.dy - button.center.dy).abs(),
        lessThanOrEqualTo(_frameTolerance),
        reason: '中心线错位 ${_f((field.center.dy - button.center.dy).abs())}px');
    expect((field.bottom - button.bottom).abs(),
        lessThanOrEqualTo(_frameTolerance),
        reason: '下边缘错位 ${_f((field.bottom - button.bottom).abs())}px');

    await _flushTimers(tester);
  });

  testWidgets('b25 新增任务行：标题与日期文字墨迹中心差 ≤1px（占位/日期两态）',
      (WidgetTester tester) async {
    _useTallSurface(tester);
    final _Harness harness = _Harness.create();
    final String? projectId = await tester.runAsync(
      () => harness.store.createProject(name: '墨迹判据'),
    );
    expect(projectId, isNotNull);
    final GlobalKey boundaryKey = GlobalKey();
    var picks = 0;
    await harness.mount(
      tester,
      boundaryKey,
      pickRange: (DateTimeRange? initial) async {
        picks++;
        return DateTimeRange(
          start: DateTime.parse(_start),
          end: DateTime.parse(_end),
        );
      },
    );
    await _settle(tester);
    await tester.tap(find.byKey(ValueKey<String>('project-add-task-$projectId')));
    await tester.pump();
    expect(_titleField(), findsOneWidget);

    // 状态 A：标题有字、区间仍是占位文案（body 字体、faint 色）。
    await tester.enterText(_titleField(), _titleText);
    await tester.pump();
    // 光标会画在自己那一行上、污染墨迹 bbox ⇒ 量之前先失焦。
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    expect(find.text(_t.projectsTaskRangePlaceholder), findsOneWidget);

    final ({double titleMid, double rangeMid, int titlePixels, int rangePixels})
        placeholderState = await _measureRow(
      tester,
      boundaryKey,
      find.text(_t.projectsTaskRangePlaceholder),
    );
    expect(
      (placeholderState.titleMid - placeholderState.rangeMid).abs(),
      lessThanOrEqualTo(_inkTolerance),
      reason: '占位文案态：标题墨迹中心 ${_f(placeholderState.titleMid)} / '
          '日期 ${_f(placeholderState.rangeMid)}，'
          '差 ${_f((placeholderState.titleMid - placeholderState.rangeMid).abs())}px',
    );

    // 状态 B：先清空标题再选区间（标题非空会触发 700ms 自动提交、表单收起），
    // 选完再填标题；此后只 `pump()` 单帧，绝不推进 ≥700ms。
    await tester.enterText(_titleField(), '');
    await tester.pump();
    await tester.tap(_rangePicker());
    await tester.pump();
    await tester.pump();
    expect(picks, 1);
    final Finder rangeLabel = find.text('2026-11-03 → 2026-11-06');
    expect(rangeLabel, findsOneWidget, reason: '区间文案应换成等宽日期');
    await tester.enterText(_titleField(), _titleText);
    await tester.pump();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();

    final ({double titleMid, double rangeMid, int titlePixels, int rangePixels})
        rangedState = await _measureRow(tester, boundaryKey, rangeLabel);
    expect(
      (rangedState.titleMid - rangedState.rangeMid).abs(),
      lessThanOrEqualTo(_inkTolerance),
      reason: '等宽日期态：标题墨迹中心 ${_f(rangedState.titleMid)} / '
          '日期 ${_f(rangedState.rangeMid)}，'
          '差 ${_f((rangedState.titleMid - rangedState.rangeMid).abs())}px',
    );

    await _flushTimers(tester);
  });

  testWidgets('b25 新增任务行：改前配置（居中 + 对称内距）必须判红', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final GlobalKey boundaryKey = GlobalKey();
    final TextEditingController title = TextEditingController();
    addTearDown(title.dispose);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(DensityProfile.comfortable),
        home: RepaintBoundary(
          key: boundaryKey,
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(12),
              child: Center(child: _preFixRow(title)),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final Finder field = find.byKey(const ValueKey<String>('b25-prefix-title'));
    final Finder button = find.byKey(const ValueKey<String>('b25-prefix-range'));
    await tester.enterText(field, _titleText);
    await tester.pump();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();

    // 自证 ①：改前的外框本来就是 0 差 —— 外框判据看不见这个缺陷。
    final Rect fieldRect = tester.getRect(field);
    final Rect buttonRect = tester.getRect(button);
    expect((fieldRect.top - buttonRect.top).abs(),
        lessThanOrEqualTo(_frameTolerance));
    expect((fieldRect.center.dy - buttonRect.center.dy).abs(),
        lessThanOrEqualTo(_frameTolerance));
    expect((fieldRect.bottom - buttonRect.bottom).abs(),
        lessThanOrEqualTo(_frameTolerance));

    // 自证 ②：改前配置的墨迹中心差必须 > 1px（实测 1.50px），否则判据 ② 没有鉴别力。
    final _Shot shot = await _shot(tester, boundaryKey);
    final Rect titleBox = tester.getRect(
      find.descendant(of: field, matching: find.byType(EditableText)),
    );
    final Rect rangeBox = tester.getRect(find.text(_t.projectsTaskRangePlaceholder));
    final ({double mid, int pixels}) titleInk =
        shot.inkCenter(_scanWindow(titleBox));
    final ({double mid, int pixels}) rangeInk =
        shot.inkCenter(_scanWindow(rangeBox));
    expect(titleInk.pixels, greaterThan(0), reason: '改前样本：标题墨迹为空');
    expect(rangeInk.pixels, greaterThan(0), reason: '改前样本：日期墨迹为空');
    expect(
      (titleInk.mid - rangeInk.mid).abs(),
      greaterThan(_inkTolerance),
      reason: '改前配置本应判红：标题墨迹中心 ${_f(titleInk.mid)} / '
          '日期 ${_f(rangeInk.mid)}，'
          '差 ${_f((titleInk.mid - rangeInk.mid).abs())}px',
    );

  });

}
