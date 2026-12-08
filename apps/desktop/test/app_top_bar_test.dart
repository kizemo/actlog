import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxlog/src/theme/app_tokens.dart';
import 'package:fluxlog/src/widgets/shell/app_top_bar.dart';

/// 挂一个只含顶栏的最小宿主。
///
/// 关键点：这里**不**碰 `window_manager` —— 顶栏只吃注入的回调（T5），
/// 所以本文件在纯 widget 环境里就能跑，不需要任何插件。
///
/// `brightness` 非空时只翻 `ThemeData.brightness`（品牌位按它选黑 / 白字标资产）；
/// 色板仍由 `ThemeTokens` 扩展给，这里**不**顺带换色板 —— 所以既有用例（不传）
/// 拿到的仍是浅色主题，无一变。
Future<void> _pumpTopBar(
  WidgetTester tester, {
  ValueNotifier<bool>? maximized,
  VoidCallback? onMinimize,
  VoidCallback? onToggleMaximize,
  VoidCallback? onClose,
  VoidCallback? onDragStart,
  double textScale = 1,
  Brightness? brightness,
}) async {
  final Widget bar = AppTopBar(
    isMaximized: maximized ?? ValueNotifier<bool>(false),
    onMinimize: onMinimize,
    onToggleMaximize: onToggleMaximize,
    onClose: onClose,
    onDragStart: onDragStart,
  );
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (BuildContext context) {
            Widget child = bar;
            if (brightness != null) {
              child = Theme(
                data: Theme.of(context).copyWith(brightness: brightness),
                child: child,
              );
            }
            // 文本缩放只放大**文字**，不放 `SizedBox` / 图片盒 ⇒ 顶栏几何必须按像素量。
            return MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: child,
            );
          },
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('顶栏高 32、底色是纸色、渲染三钮且**无**英文品牌字', (WidgetTester tester) async {
    await _pumpTopBar(tester);

    // 英文 `fluxlog` 已从顶栏移除（中文名「FluxLog」在左导航品牌块里，
    // 那是 `nav_rail.dart` 的另一棵树，不在本文件断言范围内）。
    expect(find.text('fluxlog'), findsNothing);
    expect(find.text('fluxlog').evaluate().length, 0);
    expect(find.byKey(AppTopBar.minimizeButtonKey), findsOneWidget);
    expect(find.byKey(AppTopBar.maximizeButtonKey), findsOneWidget);
    expect(find.byKey(AppTopBar.closeButtonKey), findsOneWidget);

    // 高度写死 32：这是系统窗口控件的尺寸，不跟字号缩放走。
    expect(tester.getSize(find.byType(AppTopBar)).height, kTopBarHeight);
    // 三钮命中区 44×32。
    for (final Key key in <Key>[
      AppTopBar.minimizeButtonKey,
      AppTopBar.maximizeButtonKey,
      AppTopBar.closeButtonKey,
    ]) {
      expect(
        tester.getSize(find.byKey(key)),
        const Size(kTopBarButtonWidth, kTopBarHeight),
      );
    }

    // 底色 --paper：与账页同底无缝融合（顶栏自己不画分隔线、不加阴影）。
    final Material bar = tester.widget<Material>(
      find.descendant(of: find.byType(AppTopBar), matching: find.byType(Material)).first,
    );
    expect(bar.color, ThemeTokens.light.paper);
    expect(bar.elevation, 0);
    expect(
      find.descendant(of: find.byType(AppTopBar), matching: find.byType(Divider)),
      findsNothing,
    );
  });

  testWidgets('品牌位渲染正方形方块 asset，顶栏不再有旧账页自绘', (WidgetTester tester) async {
    await _pumpTopBar(tester);

    final Finder mark = find.byKey(AppTopBar.brandMarkKey);
    expect(mark, findsOneWidget);

    final Image image = tester.widget<Image>(mark);
    expect(image.image, isA<AssetImage>());
    // 浅色主题用**深褐底**那份（用户 2026-12-08 当轮要求：与任务栏 / exe 图标
    // `app_icon.ico` 同款 ⇒ `brand_tile_dark.png`）。
    expect((image.image as AssetImage).assetName, 'assets/brand_tile_dark.png');
    // 正方形 32×32（像素盒，不随字号缩放）：用户要求「宽度和高度扩大一倍」。
    expect(image.width, 32);
    expect(image.height, 32);
    final Size painted = tester.getSize(mark);
    expect(painted, const Size(32, 32));

    // 左缘 = 20（nav_rail 容器 padding 14 + 品牌块 padding 6）⇒ 与下方
    // 「知行日志」同一条竖直基准线。判别性：旧的 16 会让本断言红。
    final Rect bar = tester.getRect(find.byType(AppTopBar));
    final Rect rect = tester.getRect(mark);
    expect(kBrandMarkLeftInset, 20);
    expect(rect.left - bar.left, closeTo(kBrandMarkLeftInset, 0.01));

    // 旧实现是第 4 个 `CustomPaint`（品牌位自绘）；现在顶栏里只剩三钮的 3 个。
    expect(
      find.descendant(of: find.byType(AppTopBar), matching: find.byType(CustomPaint)),
      findsNWidgets(3),
    );

    // 品牌位在拖拽区之外：不得吞掉拖拽手势。
    expect(
      find.ancestor(of: mark, matching: find.byKey(AppTopBar.dragAreaKey)),
      findsNothing,
    );
  });

  // 品牌位按主题亮暗选资产（Task 48）：浅色一支已被上一条用例锁死，
  // 这里补暗色一支 —— 分支被删掉或两个资产名写反，本用例必红。
  testWidgets('暗色主题下品牌位换成浅褐底方块资产，几何与顶边距不变', (WidgetTester tester) async {
    await _pumpTopBar(tester, brightness: Brightness.dark);

    final Finder mark = find.byKey(AppTopBar.brandMarkKey);
    expect(mark, findsOneWidget);

    final Image image = tester.widget<Image>(mark);
    expect(image.image, isA<AssetImage>());
    expect(
      (image.image as AssetImage).assetName,
      'assets/brand_tile.png',
      reason: '暗色主题必须用浅褐底（米底深褐标）那份；写反 / 丢分支都会落回深褐底方块',
    );
    expect(image.width, 32);
    expect(image.height, 32);

    // 换资产只换 RGB：几何（高 32、顶边距 0、底边距 0）必须与浅色一致。
    final Rect bar = tester.getRect(find.byType(AppTopBar));
    final Rect rect = tester.getRect(mark);
    expect(rect.height, 32);
    expect(rect.top - bar.top, closeTo(kBrandMarkTopGap, 0.01));
    expect(bar.bottom - rect.bottom, closeTo(0, 0.01));
  });

  // B68（用户 2026-12-08 当轮要求「浅色主题用深色背景图标、深色主题用浅色背景
  // 图标」）的判别性用例：映射**整体反转**，两条都写死具体资产名。
  // 把 `brightness == dark` 的三元写反、或者把两份资产名互换，本用例必红。
  testWidgets('B68 配色反转：浅色主题 ⇒ 深褐底 brand_tile_dark.png，暗色主题 ⇒ 浅褐底 brand_tile.png', (
    WidgetTester tester,
  ) async {
    // 浅色主题 → 深褐底那份（= 任务栏 exe 图标 `app_icon.ico` 的配色）。
    await _pumpTopBar(tester);
    final Image light = tester.widget<Image>(find.byKey(AppTopBar.brandMarkKey));
    expect(
      (light.image as AssetImage).assetName,
      'assets/brand_tile_dark.png',
      reason: '浅色主题必须用深褐底那份（与任务栏图标一致）',
    );

    // 暗色主题 → 浅褐底那份。
    await _pumpTopBar(tester, brightness: Brightness.dark);
    final Image dark = tester.widget<Image>(find.byKey(AppTopBar.brandMarkKey));
    expect(
      (dark.image as AssetImage).assetName,
      'assets/brand_tile.png',
      reason: '暗色主题必须用浅褐底那份',
    );

    // 两支必须是**两个不同**的资产（否则「反转」退化成「两个主题同图」）。
    expect(
      (light.image as AssetImage).assetName,
      isNot((dark.image as AssetImage).assetName),
    );
  });

  testWidgets('品牌方块 32×32 铺满顶栏高：顶边距 0、底边距 0（不再垂直居中）', (WidgetTester tester) async {
    await _pumpTopBar(tester);

    final Rect bar = tester.getRect(find.byType(AppTopBar));
    final Rect mark = tester.getRect(find.byKey(AppTopBar.brandMarkKey));

    final double topGap = mark.top - bar.top;
    final double bottomGap = bar.bottom - mark.bottom;

    // 判别性断言：32×32 的方块已经占满 32 高的顶栏 ⇒ 上下留白只能是 0；
    // 留白 > 0 就会超出 32 触发 RenderFlex overflow，居中实现则是 0 / 0 之外的
    // 其它组合（16×16 时代是 12 / 4）。
    expect(topGap, closeTo(0, 0.01), reason: '顶边距实测 $topGap');
    expect(bottomGap, closeTo(0, 0.01), reason: '底边距实测 $bottomGap');
    // 上下边距之和 = 顶栏高 − 标记高，说明标记没被压扁、也没超出顶栏。
    expect(topGap + bottomGap, kTopBarHeight - 32);

    // 常量与实测互证：改了 `Padding` 忘改常量（或反过来）都会在这里红。
    expect(kBrandMarkTopGap, 0);
    expect(topGap, closeTo(kBrandMarkTopGap, 0.01));

    // 顶栏高仍是 32（系统窗口控件尺寸，不许跟着字号走）。
    expect(bar.height, kTopBarHeight);
    expect(mark.height, 32);
    expect(mark.width, 32);
    expect(mark.width, mark.height, reason: '必须仍是正方形');
  });

  testWidgets('200% 文本缩放下顶边距不变（间距是像素盒，不随字号走）', (WidgetTester tester) async {
    await _pumpTopBar(tester, textScale: 2);

    final Rect bar = tester.getRect(find.byType(AppTopBar));
    final Rect mark = tester.getRect(find.byKey(AppTopBar.brandMarkKey));

    expect(bar.height, kTopBarHeight);
    expect(mark.height, 32);
    expect(mark.top - bar.top, closeTo(0, 0.01));
    expect(bar.bottom - mark.bottom, closeTo(0, 0.01));
  });

  testWidgets('brand_tile.png 是合法正方形 PNG（128×128 RGBA，亮暗各一份）', (WidgetTester tester) async {
    // 刻意**不解码**：widget 测试里真去解码 PNG 会挂住等待真实 asset 通道。
    // 这里只读字节校验 PNG 结构（`flutter test` 的工作目录就是 package 根）。
    for (final String name in <String>[
      'assets/brand_tile.png',
      'assets/brand_tile_dark.png',
    ]) {
      final File file = File(name);
      expect(file.existsSync(), isTrue, reason: name);

      final List<int> bytes = file.readAsBytesSync();
      expect(bytes.length, greaterThan(24), reason: name);
      // PNG 签名 89 50 4E 47 0D 0A 1A 0A。
      expect(
        bytes.sublist(0, 8),
        <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A],
        reason: name,
      );
      // IHDR 块：长度(4) + 类型(4) + 宽(4) + 高(4) + 位深(1) + 颜色型(1) …
      expect(bytes.sublist(12, 16), <int>[0x49, 0x48, 0x44, 0x52], reason: name);
      final int width =
          (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19];
      final int height =
          (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23];
      // 正方形 128×128：宽高必须相等，且等于脚本的 BRAND_TILE_SIZE。
      expect(width, 128, reason: '$name 宽 $width');
      expect(height, 128, reason: '$name 高 $height');
      // 颜色类型 6 = RGBA（透明底纯形）。
      expect(bytes[25], 6, reason: name);
    }
  });

  testWidgets('app_top_bar.dart 里不再有旧账页自绘、也不再有英文品牌字', (WidgetTester tester) async {
    final File source = File('lib/src/widgets/shell/app_top_bar.dart');
    expect(source.existsSync(), isTrue);
    final String text = source.readAsStringSync();
    // 旧自绘类名写成两段拼接：源码里（含本用例）**不得**出现这个词的完整拼写，
    // 否则「旧账页自绘已消失」这条 grep 判据会被本用例自己污染。
    const String oldPainter = 'BrandMark' 'Painter';
    expect(text.contains(oldPainter), isFalse);
    // 顶栏已换正方形方块资产：旧的 136×76 横向字标不得再被引用。
    expect(text.contains('brand_tile.png'), isTrue);
    expect(text.contains('brand_mark.png'), isFalse);

    // 品牌字常量与那行 `Text('fluxlog')` 已删（同样拼接，避免判据被本用例污染）。
    expect(text.contains('_brand' 'Style'), isFalse);
    expect(text.contains("Text('act" "log')"), isFalse);
    // 品牌字连带删掉后 `app_fonts.dart` 不该再被这个文件引用（否则 analyze 报 unused import）。
    expect(text.contains('app_fonts.dart'), isFalse);
  });

  testWidgets('点关闭钮只触发注入的 onClose', (WidgetTester tester) async {
    int minimize = 0;
    int toggle = 0;
    int close = 0;
    await _pumpTopBar(
      tester,
      onMinimize: () => minimize++,
      onToggleMaximize: () => toggle++,
      onClose: () => close++,
    );

    await tester.tap(find.byKey(AppTopBar.closeButtonKey));
    await tester.pump();

    expect(close, 1);
    expect(minimize, 0);
    expect(toggle, 0);
  });

  testWidgets('点最小化钮触发 onMinimize', (WidgetTester tester) async {
    int minimize = 0;
    int close = 0;
    await _pumpTopBar(
      tester,
      onMinimize: () => minimize++,
      onClose: () => close++,
    );

    await tester.tap(find.byKey(AppTopBar.minimizeButtonKey));
    await tester.pump();

    expect(minimize, 1);
    expect(close, 0);
  });

  testWidgets('最大化钮：未最大化画「最大化」、点击触发切换', (WidgetTester tester) async {
    int toggle = 0;
    final ValueNotifier<bool> maximized = ValueNotifier<bool>(false);
    addTearDown(maximized.dispose);
    await _pumpTopBar(
      tester,
      maximized: maximized,
      onToggleMaximize: () => toggle++,
    );

    expect(
      tester.widget<TopBarButton>(find.byKey(AppTopBar.maximizeButtonKey)).glyph,
      TopBarGlyph.maximize,
    );

    await tester.tap(find.byKey(AppTopBar.maximizeButtonKey));
    await tester.pump();

    expect(toggle, 1);
  });

  testWidgets('最大化状态为 true 时图标是还原态，状态变更会跟着换', (WidgetTester tester) async {
    final ValueNotifier<bool> maximized = ValueNotifier<bool>(true);
    addTearDown(maximized.dispose);
    await _pumpTopBar(tester, maximized: maximized);

    TopBarGlyph glyphNow() => tester
        .widget<TopBarButton>(find.byKey(AppTopBar.maximizeButtonKey))
        .glyph;

    expect(glyphNow(), TopBarGlyph.restore);

    // 状态真身在原生窗口，Dart 侧只是镜像 ⇒ 镜像变了顶栏必须立刻跟着换图标。
    maximized.value = false;
    await tester.pump();

    expect(glyphNow(), TopBarGlyph.maximize);
  });

  // 判别性用例（W-2 返工核心）：旧实现在 `onPointerDown` 就调 `startDragging()`，
  // 真机上系统模态移动循环吞掉第二次按下，双击永远到不了框架
  // （`reports/task30-btn3.log`：`DBLCLICK_MAXIMIZE VERDICT=NO_EFFECT`）。
  // 本条断言打在**触发时机**上：轻点/双击都不得启动拖拽。
  testWidgets('空白区快速两次轻点：恰好 1 次最大化切换、0 次拖拽', (WidgetTester tester) async {
    int toggle = 0;
    int drag = 0;
    await _pumpTopBar(
      tester,
      onToggleMaximize: () => toggle++,
      onDragStart: () => drag++,
    );

    final Finder blank = find.byKey(AppTopBar.dragAreaKey);

    await tester.tap(blank);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(blank);
    await tester.pumpAndSettle();

    expect(toggle, 1);
    expect(drag, 0);
  });

  testWidgets('空白区单次轻点（按下 + 极小位移 + 抬起）不触发拖拽', (WidgetTester tester) async {
    int toggle = 0;
    int drag = 0;
    await _pumpTopBar(
      tester,
      onToggleMaximize: () => toggle++,
      onDragStart: () => drag++,
    );

    final TestGesture gesture =
        await tester.startGesture(tester.getCenter(find.byKey(AppTopBar.dragAreaKey)));
    await tester.pump(const Duration(milliseconds: 16));
    // 2px 远小于 `kTouchSlop`：手抖不该被当成拖动。
    await gesture.moveBy(const Offset(0, 2));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 400));

    expect(drag, 0);
    expect(toggle, 0);
  });

  testWidgets('空白区拖动超过手势阈值触发一次拖拽', (WidgetTester tester) async {
    int toggle = 0;
    int drag = 0;
    await _pumpTopBar(
      tester,
      onToggleMaximize: () => toggle++,
      onDragStart: () => drag++,
    );

    final TestGesture gesture =
        await tester.startGesture(tester.getCenter(find.byKey(AppTopBar.dragAreaKey)));
    await tester.pump(const Duration(milliseconds: 16));
    // 越过 `kPanSlop` 才在 arena 里取胜 ⇒ 恰好触发一次拖拽（不是每次 move 一次）。
    await gesture.moveBy(const Offset(0, kPanSlop + 8));
    await tester.pump();
    expect(drag, 1);

    await gesture.moveBy(const Offset(0, 40));
    await tester.pump();
    expect(drag, 1);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(toggle, 0);
  });

  testWidgets('三钮轻点各自回调 1 次且不触发拖拽', (WidgetTester tester) async {
    int minimize = 0;
    int toggle = 0;
    int close = 0;
    int drag = 0;
    await _pumpTopBar(
      tester,
      onMinimize: () => minimize++,
      onToggleMaximize: () => toggle++,
      onClose: () => close++,
      onDragStart: () => drag++,
    );

    await tester.tap(find.byKey(AppTopBar.minimizeButtonKey));
    await tester.pump();
    await tester.tap(find.byKey(AppTopBar.maximizeButtonKey));
    await tester.pump();
    await tester.tap(find.byKey(AppTopBar.closeButtonKey));
    await tester.pumpAndSettle();

    expect(minimize, 1);
    expect(toggle, 1);
    expect(close, 1);
    expect(drag, 0);
  });

  testWidgets('hover 底是 --sunken（禁红、禁赭石）', (WidgetTester tester) async {
    // 必须给上回调：没有动作的按钮不画 hover 底（禁用态不该有反馈）。
    await _pumpTopBar(tester, onClose: () {});

    final TestGesture gesture =
        await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await tester.pump();

    await gesture.moveTo(tester.getCenter(find.byKey(AppTopBar.closeButtonKey)));
    await tester.pumpAndSettle();

    final ColoredBox surface = tester.widget<ColoredBox>(
      find
          .descendant(
            of: find.byKey(AppTopBar.closeButtonKey),
            matching: find.byType(ColoredBox),
          )
          .first,
    );
    expect(surface.color, ThemeTokens.light.sunken);
    expect(surface.color, isNot(ThemeTokens.light.accent));
  });
}