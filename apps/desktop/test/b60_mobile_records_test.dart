// apps/desktop/test/b60_mobile_records_test.dart
//
// B60 W1 判别性测试。锁四件事：
//
//  1. 拆分契约：`mobile_home.dart` 单点导出四个拆出的文件；五个源文件行数
//     （主文件 ≤ 400，其余每个 ≤ 500）。
//  2. T2 搜索框无障碍标签：读屏节点上必须出现**专用文案**「搜索记录」，它与
//     hint（「搜索标题或备注」）是两个不同字符串；B62 起标签改为可见 labelText：
//     空态标签在框内、hint 隐藏，聚焦/非空时浮起（控制器裁决，否决即随代码回退）。
//  3. T3 惰性渲染：列表 delegate 必须是按需回调的 `SliverChildBuilderDelegate`，
//     不再是持有一整份 children 的 `SliverChildListDelegate`；同时 key /
//     padding / physics / 日期分组 / 滚动到底都不回归。
//  4. T4 键盘可达性：viewInsets.bottom=300、411×891 视口下，弹层按键盘高度
//     整体抬高，四个操作按钮全部落在可视区内且可命中。
//
// 判别性（改前写法会不会红）：
//  · 去掉 `Semantics(label: ...)` ⇒ 语义节点 label 变回 hint，「含搜索记录」红；
//  · 列表改回 `ListView(children: ...)` ⇒ delegate 判据红（见文末对照用例）；
//  · 弹层去掉 `padding: viewInsets.bottom` ⇒ 按钮 bottom 落到 591 以下，红。
//
// 说明：元素级惰性（屏幕外的行不挂载 element）在拆前的 `ListView(children:)`
// 下也已成立，因此「屏幕外 finder 找不到」不是 T3 的判别点；T3 的判别点是
// **widget 实例化**：builder 只在需要时回调，`children:` 一次性把 30 行都造出来。
import 'dart:io';

import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/l10n/l10n_scope.dart';
import 'package:fluxlog/src/mobile/mobile_home.dart';
import 'package:fluxlog/src/mobile/mobile_strings.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// 固定「今天」，与 `todayProvider` 的覆盖同一天。
const String _today = '2026-12-05';

/// 记录页 30 天窗口里的另一天（用来验日期分组）。
const String _yesterday = '2026-12-04';

/// 记录页列表的 key（拆分前后必须一致）。
const ValueKey<String> _listKey = ValueKey<String>('mobile-records-list');

/// 记录页搜索框的 key。
const ValueKey<String> _searchKey = ValueKey<String>('mobile-records-search');

/// 五个拆分文件的文件名（顺序固定：主文件在前）。
const List<String> _splitFiles = <String>[
  'mobile_home.dart',
  'mobile_today_tab.dart',
  'mobile_records_tab.dart',
  'mobile_entry_detail_sheet.dart',
  'mobile_capture_tab.dart',
];

class _Harness {
  _Harness(this.db, this.repos, this.container);

  final FluxLogDatabase db;
  final FluxLogRepositories repos;
  final ProviderContainer container;

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b60-mobile-records-test',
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

/// 把 home 套上中文 L10n 与真实主题。
///
/// [keyboardInset] > 0 时通过 `MaterialApp.builder` 注入 `viewInsets.bottom`：
/// 路由（bottom sheet）建在 builder 之下，因此弹层拿到的就是同一份键盘高度。
Widget _app(Widget home, {double keyboardInset = 0}) => L10nScope(
      localizations: AppLocalizations.forLanguage(AppLanguage.zh),
      child: MaterialApp(
        theme: AppTheme.light(DensityProfile.comfortable),
        builder: (BuildContext context, Widget? child) {
          if (keyboardInset <= 0) return child!;
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              viewInsets: EdgeInsets.only(bottom: keyboardInset),
            ),
            child: child!,
          );
        },
        home: home,
      ),
    );

Future<void> _pumpHome(
  WidgetTester tester,
  _Harness harness, {
  double keyboardInset = 0,
}) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: harness.container,
      child: _app(MobileShellHome(), keyboardInset: keyboardInset),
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

/// 等一个模态路由（bottom sheet / dialog）的过场动画走完。
Future<void> _settleRoute(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

/// 造一条真库记录，返回 id。非默认状态会再落一次 `setStatus`。
Future<String> _seed(
  WidgetTester tester,
  _Harness harness, {
  required String title,
  String detail = '',
  String date = _today,
  PlanStatus status = PlanStatus.pending,
}) async {
  final String? id = await tester.runAsync(() async {
    final String created = await harness.repos.planItem.create(
      date: date,
      title: title,
      detail: detail,
    );
    if (status != PlanStatus.pending) {
      await harness.repos.planItem.setStatus(created, status);
    }
    return created;
  });
  return id!;
}

Future<void> _openSheet(WidgetTester tester, String id) async {
  await tester.tap(
    find.byKey(ValueKey<String>('mobile-records-entry-$id')),
  );
  await _settleRoute(tester);
}

/// 只数记录页列表里挂载的条目行（今日 tab 也建行，但它是 Offstage，不能算进来）。
Finder _recordsRows() => find.descendant(
      of: find.byKey(_listKey),
      matching: find.byType(MobileEntryRow),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('五文件拆分契约', () {
    test('mobile_home.dart 单点导出四个拆分文件，类可直接使用', () {
      // 本文件只 import mobile_home.dart；下面这些符号能编译通过，
      // 就说明四个 export 都在（缺一个即本文件编译失败）。
      expect(MobileTodayTab.new, isNotNull);
      expect(MobileRecordsTab.new, isNotNull);
      expect(MobileCaptureTab.new, isNotNull);
      expect(MobileEntryDetailSheet.new, isNotNull);

      expect(const MobileTodayTab(), isA<Widget>());
      expect(const MobileRecordsTab(), isA<Widget>());
      expect(const MobileCaptureTab(), isA<Widget>());
      // 壳自己还在原文件里。
      expect(const MobileShellHome(), isA<Widget>());
    });

    test('行数约束：mobile_home ≤ 400，其余拆分文件每个 ≤ 500', () {
      for (final String name in _splitFiles) {
        final File file = File('lib/src/mobile/$name');
        expect(file.existsSync(), isTrue, reason: '缺少 $name');
        final int lines = file.readAsLinesSync().length;
        final int limit = name == 'mobile_home.dart' ? 400 : 500;
        expect(
          lines,
          lessThanOrEqualTo(limit),
          reason: '$name 有 $lines 行，超过上限 $limit',
        );
      }
    });
  });

  group('T2 搜索框无障碍标签', () {
    test('新标签与 hint 是两个不同文案（中 / 英），既有 getter 未被改动', () {
      final AppLocalizations zh =
          AppLocalizations.forLanguage(AppLanguage.zh);
      final AppLocalizations en =
          AppLocalizations.forLanguage(AppLanguage.en);

      expect(zh.mobileRecordsSearchLabel, '搜索记录');
      expect(zh.mobileRecordsSearchHint, '搜索标题或备注');
      // 两条判据互相独立：文案相同就证明不了「标签真的挂上去了」。
      expect(zh.mobileRecordsSearchLabel, isNot(zh.mobileRecordsSearchHint));

      expect(en.mobileRecordsSearchLabel, 'Search records');
      expect(en.mobileRecordsSearchHint, 'Search title or note');
      expect(en.mobileRecordsSearchLabel, isNot(en.mobileRecordsSearchHint));

      // 追加型改动：既有那条「清除搜索」的文案必须原样。
      expect(zh.mobileRecordsSearchClear, '清除搜索');
      expect(en.mobileRecordsSearchClear, 'Clear search');
    });

    testWidgets('搜索框语义节点报出专用标签「搜索记录」，不是 hint', (
      WidgetTester tester,
    ) async {
      // 必须在测试体内显式 dispose：addTearDown 跑得比框架的
      // 「测试结束仍持有 SemanticsHandle」自检更晚，会误报失败。
      final SemanticsHandle handle = tester.ensureSemantics();

      final _Harness harness = _Harness.create();
      await _pumpHome(tester, harness);
      await _settle(tester);
      await _openRecords(tester);

      final SemanticsNode node = tester.getSemantics(find.byKey(_searchKey));
      expect(
        node.label,
        contains('搜索记录'),
        reason: '语义 label 实测为「${node.label}」',
      );
      // 改前只有 hint ⇒ 这条会挂。
      expect(
        node.label,
        isNot(
          AppLocalizations.forLanguage(AppLanguage.zh).mobileRecordsSearchHint,
        ),
      );
      handle.dispose();
    });

    testWidgets('标签视觉契约：空态标签可见且在框内、hint 隐藏', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      await _pumpHome(tester, harness);
      await _settle(tester);
      await _openRecords(tester);

      // B62：labelText 让「搜索记录」成为可见标签，空态停在输入框内。
      final Finder label = find.text('搜索记录');
      expect(label, findsOneWidget);
      final Rect fieldRect = tester.getRect(find.byKey(_searchKey));
      expect(tester.getRect(label).top, greaterThan(fieldRect.top + 4));
      // hint 受 maintainHintSize 影响仍留在 widget 树里，但渲染透明度为 0
      // （页面上不可见）——B62 以该等价判据替代「findsNothing」。
      final Finder hint = find.text('搜索标题或备注');
      expect(hint, findsOneWidget);
      final FadeTransition hintFade = tester.widget<FadeTransition>(
        find
            .ancestor(of: hint, matching: find.byType(FadeTransition))
            .first,
      );
      expect(hintFade.opacity.value, 0.0);
      // 搜索框本身仍在记录页列表里（拆分后位置没变）。
      expect(
        find.descendant(
          of: find.byKey(_listKey),
          matching: find.byKey(_searchKey),
        ),
        findsOneWidget,
      );
    });
  });

  group('T3 惰性渲染', () {
    testWidgets('列表委托是按需回调的 builder；key / padding / physics 不变', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      await _seed(tester, harness, title: '第一条');
      await _pumpHome(tester, harness);
      await _settle(tester);
      await _openRecords(tester);

      final ListView list = tester.widget<ListView>(find.byKey(_listKey));
      expect(
        list.childrenDelegate,
        isA<SliverChildBuilderDelegate>(),
        reason: '实测 delegate 类型：${list.childrenDelegate.runtimeType}',
      );
      // 只有 builder 会这样：delegate 里没有一整份预造好的 children。
      expect(list.childrenDelegate, isNot(isA<SliverChildListDelegate>()));
      expect(list.padding, const EdgeInsets.fromLTRB(16, 16, 16, 24));
      expect(list.physics, isA<AlwaysScrollableScrollPhysics>());

      // 头部控件是列表的前几个 item（不是列表外的固定头），
      // 所以标题一定在 ListView 的子树里。
      expect(
        find.descendant(of: find.byKey(_listKey), matching: find.text('记录')),
        findsOneWidget,
      );
    });

    testWidgets('30 条时只为可见范围挂载行，滚动到底能看到末条且不抛异常', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      final List<String> ids = <String>[];
      for (int i = 0; i < 30; i++) {
        ids.add(
          await _seed(
            tester,
            harness,
            title: '批量条目 ${i.toString().padLeft(2, '0')}',
          ),
        );
      }

      await _pumpHome(tester, harness);
      await _settle(tester);
      await _openRecords(tester);

      final ValueKey<String> lastKey =
          ValueKey<String>('mobile-records-entry-${ids.last}');
      // 注意判据边界：`ListView(children:)` 的元素挂载本来就是惰性的，
      // 「离屏行 finder 找不到」对两种写法都成立、没有鉴别力（见 T3 对照组）。
      // 有鉴别力的是「实际挂载了多少行」——列表写法会一次造出全部 30 个行
      // widget，builder 只造视口 + cacheExtent 覆盖到的那几行。
      final int mountedFirst = _recordsRows().evaluate().length;
      expect(
        mountedFirst,
        lessThan(30),
        reason: '记录页不该一次挂满 30 行，实测挂了 $mountedFirst 行',
      );

      await tester.dragUntilVisible(
        find.byKey(lastKey),
        find.byKey(_listKey),
        const Offset(0, -300),
      );
      await tester.pump();

      expect(find.byKey(lastKey), findsOneWidget);
      expect(find.text('批量条目 29'), findsOneWidget);
      // 滚到底时早先那几行会随视口退出而卸载，所以任意时刻同时挂载的
      // 行数都远小于 30 —— 这正是一次性造 30 个行 widget 的写法做不到的。
      final int mountedLast = _recordsRows().evaluate().length;
      expect(
        mountedLast,
        lessThan(30),
        reason: '滚到底时同时挂载的行数仍应小于 30，实测 $mountedLast 行',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('日期分组头不因惰性列表丢失：两天各一个头、行在头下面', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      await _seed(tester, harness, title: '昨天条目', date: _yesterday);
      await _seed(tester, harness, title: '今天条目');

      await _pumpHome(tester, harness);
      await _settle(tester);
      await _openRecords(tester);

      // 日期头的 Text 是裸日期串；行副标题是「日期 · 状态」整串，不会撞。
      expect(find.text(_yesterday), findsOneWidget);
      expect(find.text(_today), findsOneWidget);
      // 倒序：今天那组在上。
      expect(
        tester.getTopLeft(find.text(_today)).dy,
        lessThan(tester.getTopLeft(find.text(_yesterday)).dy),
      );
      expect(find.text('今天条目'), findsOneWidget);
      expect(find.text('昨天条目'), findsOneWidget);
    });

    testWidgets('回归：搜索仍生效（大小写不敏感），惰性列表跟着过滤', (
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
      expect(_recordsRows().evaluate(), hasLength(1));
    });

    testWidgets('回归：「无匹配」与「窗口内空」仍是两条文案', (
      WidgetTester tester,
    ) async {
      final _Harness harness = _Harness.create();
      await _seed(tester, harness, title: 'Alpha 周报');
      await _pumpHome(tester, harness);
      await _settle(tester);
      await _openRecords(tester);

      await tester.enterText(find.byKey(_searchKey), '不存在的词');
      await tester.pump();

      expect(find.text('当前搜索 / 筛选没有匹配的记录'), findsOneWidget);
      expect(find.text('近 30 天还没有条目'), findsNothing);
    });

    testWidgets('回归：窗口内零条时仍是窗口空态', (WidgetTester tester) async {
      final _Harness harness = _Harness.create();
      await _pumpHome(tester, harness);
      await _settle(tester);
      await _openRecords(tester);

      expect(find.text('近 30 天的真实条目'), findsOneWidget);
      expect(find.text('近 30 天还没有条目'), findsOneWidget);
      expect(find.text('当前搜索 / 筛选没有匹配的记录'), findsNothing);
      // 空态下列表依然是 ListView（可下拉刷新），不是被替换成别的结构。
      expect(find.byKey(_listKey), findsOneWidget);
    });
  });

  group('T4 键盘可达性', () {
    testWidgets('键盘顶起 300 时弹层整体抬高，四个按钮都在可视区且可命中', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(411, 891);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      const double keyboardInset = 300;
      const double keyboardTop = 891 - keyboardInset;

      final _Harness harness = _Harness.create();
      final String id = await _seed(tester, harness, title: '键盘用例');

      await _pumpHome(tester, harness, keyboardInset: keyboardInset);
      await _settle(tester);
      await _openRecords(tester);
      await _openSheet(tester, id);

      // 弹层必须按键盘高度整体抬高（改前没有这层 padding ⇒ 按钮被键盘压住）。
      final Padding sheet = tester.widget<Padding>(
        find.byKey(const ValueKey<String>('mobile-entry-sheet')),
      );
      expect(sheet.padding, const EdgeInsets.only(bottom: keyboardInset));

      const List<String> buttons = <String>[
        'mobile-entry-save',
        'mobile-entry-mark-done',
        'mobile-entry-mark-dropped',
        'mobile-entry-delete',
      ];
      for (final String key in buttons) {
        final Finder button = find.byKey(ValueKey<String>(key));
        expect(button, findsOneWidget, reason: key);
        final Rect rect = tester.getRect(button);
        expect(
          rect.top,
          greaterThanOrEqualTo(0.0),
          reason: '$key top=${rect.top}',
        );
        expect(
          rect.bottom,
          lessThanOrEqualTo(keyboardTop + 0.5),
          reason: '$key bottom=${rect.bottom} 越过键盘上沿 $keyboardTop',
        );
        expect(button.hitTestable(), findsOneWidget, reason: '$key 不可命中');
      }
      expect(tester.takeException(), isNull);
    });
  });

  group('T3 鉴别力对照', () {
    // 这不是产品路径，只是把「改前写法」摆出来，用与主用例**同一条判据**
    // 断言一次，证明判据对两种写法确实给出不同结论。
    testWidgets('非惰性写法（ListView(children:)）下同一判据不成立', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: ListView(
              key: const ValueKey<String>('b60-control-list'),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              physics: const AlwaysScrollableScrollPhysics(),
              children: <Widget>[
                for (int i = 0; i < 30; i++)
                  SizedBox(
                    key: ValueKey<String>('b60-control-row-$i'),
                    height: 72,
                  ),
              ],
            ),
          ),
        ),
      );

      final ListView list = tester.widget<ListView>(
        find.byKey(const ValueKey<String>('b60-control-list')),
      );
      // 对照结论：改前写法用的是「持有一整份 children 的」列表委托，
      // 30 个行 widget 在建树时就全部实例化；而它的元素挂载同样是惰性的，
      // 所以「离屏行找不到」这条判据两边都成立，没有鉴别力。
      final SliverChildListDelegate delegate =
          list.childrenDelegate as SliverChildListDelegate;
      expect(delegate.children.length, 30);
      expect(find.byKey(const ValueKey<String>('b60-control-row-29')),
          findsNothing);
    });
  });

  // B70 W1：壳文件拆出兜底页 / 底栏 / 条目行三份。上面那条用例的 400 / 500
  // 上限逐字不动（本组只**追加**更紧的壳文件上限与「拆出文件仍在」的判据）。
  group('B70 壳拆分契约：mobile_home ≤ 250，拆出文件每个 ≤ 500', () {
    test('mobile_home.dart 收敛到 ≤ 250 行，拆出的三个文件都存在且 ≤ 500 行', () {
      // 取行数复用上面「行数约束」的同一条代码路径（readAsLinesSync），
      // 免得两处判据对「什么算一行」有不同口径。
      const List<String> splitFiles = <String>[
        'mobile_bottom_bar.dart',
        'mobile_offline_shell.dart',
        'mobile_entry_row.dart',
      ];

      final File home = File('lib/src/mobile/mobile_home.dart');
      expect(home.existsSync(), isTrue, reason: '缺少 mobile_home.dart');
      final int homeLines = home.readAsLinesSync().length;
      expect(
        homeLines,
        lessThanOrEqualTo(250),
        reason: 'mobile_home.dart 有 $homeLines 行，超过 B70 上限 250',
      );

      for (final String name in splitFiles) {
        final File file = File('lib/src/mobile/$name');
        expect(file.existsSync(), isTrue, reason: '缺少 $name（搬走了但没建文件）');
        final int lines = file.readAsLinesSync().length;
        expect(
          lines,
          lessThanOrEqualTo(500),
          reason: '$name 有 $lines 行，超过上限 500',
        );
      }
    });

    test('搬运后公开面不丢：三个拆出文件的公开类仍可从 mobile_home.dart 拿到', () {
      // 本文件只 import mobile_home.dart；下面三行能编译通过，就说明
      // export 'mobile_bottom_bar.dart' / 'mobile_offline_shell.dart' /
      // 'mobile_entry_row.dart' 都还在（缺一个即本文件编译失败）。
      expect(MobileBottomBar.new, isNotNull);
      expect(MobileShellOffline.new, isNotNull);
      expect(MobileEntryRow.new, isNotNull);

      // 壳自己仍在原文件里。
      expect(const MobileShellHome(), isA<Widget>());
    });
  });
}