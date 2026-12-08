// apps/desktop/test/b62_mobile_records_label_test.dart
//
// B62 P2 判别性测试：移动端记录页搜索框 `labelText` 视觉契约。
//
//  1. 接线：zh / en 空态可见标签分别为「搜索记录」/「Search records」。
//  2. 空态（未聚焦）：标签在框内，hint 渲染透明度 0（maintainHintSize 保留
//     widget，故不能用 `findsNothing`——见 w2-report 的偏离记录）。
//  3. 聚焦空态：标签浮起到框上方，hint 显示在框内（透明度 1）。
//  4. 非空态：标签浮起、清除按钮出现；按 Material 标准 hint 让位给输入文本
//     （透明度 0）；清除并失焦后回到空态契约。
//  5. 行为回归：输入关键词仍过滤列表（大小写不敏感）。
//
// 判别性：临时去掉 `labelText:` 一行 ⇒ 本文件标签断言与 b60 第三例同时红
// （证据 `reports\b62-w2\red-no-label.log`）。
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/l10n/l10n_scope.dart';
import 'package:fluxlog/src/mobile/mobile_home.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// 固定「今天」，与 `todayProvider` 的覆盖同一天。
const String _today = '2026-12-05';

/// 记录页搜索框的 key。
const ValueKey<String> _searchKey = ValueKey<String>('mobile-records-search');

/// 记录页搜索框右侧清除按钮的 key。
const ValueKey<String> _clearKey = ValueKey<String>(
  'mobile-records-search-clear',
);

/// 记录页列表的 key（行为回归只认记录页里的行）。
const ValueKey<String> _listKey = ValueKey<String>('mobile-records-list');

class _Harness {
  _Harness(this.db, this.repos, this.container);

  final FluxLogDatabase db;
  final FluxLogRepositories repos;
  final ProviderContainer container;

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b62-mobile-records-label-test',
    );
    final ProviderContainer container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        repositoriesProvider.overrideWithValue(repos),
        todayProvider.overrideWithValue(_today),
      ],
    );
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _Harness(db, repos, container);
  }
}

Widget _app(Widget home, {AppLanguage language = AppLanguage.zh}) => L10nScope(
      localizations: AppLocalizations.forLanguage(language),
      child: MaterialApp(
        theme: AppTheme.light(DensityProfile.comfortable),
        home: home,
      ),
    );

Future<void> _pumpHome(
  WidgetTester tester,
  _Harness harness, {
  AppLanguage language = AppLanguage.zh,
}) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: harness.container,
      child: _app(MobileShellHome(), language: language),
    ),
  );
}

/// 等真库流回来（禁用 `pumpAndSettle`：drift 的活流会把它挂到超时）。
Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 2; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    for (int j = 0; j < 10; j++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }
}

/// 等 label / hint 的浮起与淡入淡出动画走完（约 200ms 的固定推进）。
Future<void> _waitAnimations(WidgetTester tester) async {
  await tester.pump();
  for (int i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

/// B63 W3：记录页已退出底栏，改为从真实路由进入（断言不变弱：
/// 仍然是真的点进去、等一帧 + 过场动画后看到记录页）。
Future<void> _openRecords(WidgetTester tester) async {
  final BuildContext navContext = tester.element(
    find.byType(MobileTodayTab).first,
  );
  Navigator.of(navContext).push<void>(
    MaterialPageRoute<void>(
      builder: (BuildContext _) => const Scaffold(body: MobileRecordsTab()),
    ),
  );
  // B63 W3：记录页已退出底栏，这里走真路由。首页仍以 `maintainState` 留在树上，
  // 过场没走完时同名文本会被数到两次 —— 一帧帧 pump 到首页转入 offstage 再断言。
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (!tester.any(find.byType(MobileTodayTab))) break;
  }
}

Future<void> _seed(
  WidgetTester tester,
  _Harness harness, {
  required String title,
}) async {
  await tester.runAsync(() async {
    await harness.repos.planItem.create(date: _today, title: title);
  });
}

Rect _fieldRect(WidgetTester tester) =>
    tester.getRect(find.byKey(_searchKey));

Rect _labelRect(WidgetTester tester, String text) =>
    tester.getRect(find.text(text));

/// hint 最近一层 `FadeTransition` 的实际不透明度。
///
/// Flutter 的 `InputDecorator` 默认 `maintainHintSize: true`，hint 的 Text
/// 始终留在 widget 树里，只用透明度控制可见性；因此「hint 隐藏」的等价判据
/// 是这层动画的值等于 0。
double _hintOpacity(WidgetTester tester, String hint) {
  final Finder hintFinder = find.text(hint);
  expect(hintFinder, findsOneWidget);
  final FadeTransition fade = tester.widget<FadeTransition>(
    find.ancestor(of: hintFinder, matching: find.byType(FadeTransition)).first,
  );
  return fade.opacity.value;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('接线 zh：空态可见标签为「搜索记录」且在框内', (
    WidgetTester tester,
  ) async {
    final _Harness harness = _Harness.create();
    await _pumpHome(tester, harness);
    await _settle(tester);
    await _openRecords(tester);

    expect(find.text('搜索记录'), findsOneWidget);
    final Rect label = _labelRect(tester, '搜索记录');
    final Rect field = _fieldRect(tester);
    expect(label.top, greaterThan(field.top + 4));
    expect(label.bottom, lessThan(field.bottom - 4));
  });

  testWidgets('接线 en：空态可见标签为「Search records」', (
    WidgetTester tester,
  ) async {
    final _Harness harness = _Harness.create();
    await _pumpHome(tester, harness, language: AppLanguage.en);
    await _settle(tester);
    await _openRecords(tester);

    expect(find.text('Search records'), findsOneWidget);
    expect(find.text('搜索记录'), findsNothing);
  });

  testWidgets('空态（未聚焦）：hint 不可见（渲染透明度 0）', (
    WidgetTester tester,
  ) async {
    final _Harness harness = _Harness.create();
    await _pumpHome(tester, harness);
    await _settle(tester);
    await _openRecords(tester);

    expect(_hintOpacity(tester, '搜索标题或备注'), 0.0);
  });

  testWidgets('聚焦空态：标签浮起到框上方，hint 显示在框内', (
    WidgetTester tester,
  ) async {
    final _Harness harness = _Harness.create();
    await _pumpHome(tester, harness);
    await _settle(tester);
    await _openRecords(tester);

    await tester.tap(find.byKey(_searchKey));
    await _waitAnimations(tester);

    final Rect field = _fieldRect(tester);
    final Rect label = _labelRect(tester, '搜索记录');
    expect(label.top, lessThan(field.top));
    expect(label.bottom, greaterThan(field.top));
    final Rect hint = tester.getRect(find.text('搜索标题或备注'));
    expect(hint.top, greaterThanOrEqualTo(field.top));
    expect(hint.bottom, lessThanOrEqualTo(field.bottom));
    expect(_hintOpacity(tester, '搜索标题或备注'), 1.0);
  });

  testWidgets('非空态：标签浮起、清除出现；清除并失焦后回到空态契约', (
    WidgetTester tester,
  ) async {
    final _Harness harness = _Harness.create();
    await _pumpHome(tester, harness);
    await _settle(tester);
    await _openRecords(tester);

    await tester.enterText(find.byKey(_searchKey), 'alpha');
    await _waitAnimations(tester);

    final Rect field = _fieldRect(tester);
    expect(_labelRect(tester, '搜索记录').top, lessThan(field.top));
    // Material 标准：有输入文本时 hint 让位（w2-report 记录的 brief 偏离）。
    expect(_hintOpacity(tester, '搜索标题或备注'), 0.0);
    expect(find.byKey(_clearKey), findsOneWidget);

    await tester.tap(find.byKey(_clearKey));
    await _waitAnimations(tester);

    expect(
      tester.widget<TextField>(find.byKey(_searchKey)).controller!.text,
      isEmpty,
    );
    expect(find.byKey(_clearKey), findsNothing);

    FocusManager.instance.primaryFocus?.unfocus();
    await _waitAnimations(tester);

    final Rect resetField = _fieldRect(tester);
    expect(
      _labelRect(tester, '搜索记录').top,
      greaterThan(resetField.top + 4),
    );
    expect(_hintOpacity(tester, '搜索标题或备注'), 0.0);
  });

  testWidgets('行为回归：输入关键词仍过滤列表（大小写不敏感）', (
    WidgetTester tester,
  ) async {
    final _Harness harness = _Harness.create();
    await _seed(tester, harness, title: 'Alpha 周报');
    await _seed(tester, harness, title: 'Beta 复盘');

    await _pumpHome(tester, harness);
    await _settle(tester);
    await _openRecords(tester);

    await tester.enterText(find.byKey(_searchKey), 'aLpHa');
    await tester.pump();

    expect(find.text('Alpha 周报'), findsOneWidget);
    expect(find.text('Beta 复盘'), findsNothing);
    expect(
      find
          .descendant(
            of: find.byKey(_listKey),
            matching: find.byType(MobileEntryRow),
          )
          .evaluate(),
      hasLength(1),
    );
  });
}