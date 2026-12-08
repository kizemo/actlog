// apps/desktop/test/b63_mobile_review_test.dart
//
// B63 W5（A 组）判别性测试。锁十件事：
//  1. 「更多」tab 里有**真入口**（不是占位按钮），点得开复盘弹层；
//  2. 晨定计划的「昨日亮点」来自 `StandupBuilder`（昨天已完成的条目出现
//     在三段里）—— UI 层复刻逻辑不会产生这条，判别力成立；
//  3. 晚复盘三段写入真的落库，且写的是**今天**那一行；
//  4. 当日行已有内容被回填进输入框（不是空框）；
//  5. `controllable` / `uncontrollable` 存量值保存后**原样保留**
//     （传常量空串 ⇒ 红；这是本棒最易踩的静默数据损坏点）；
//  6. 三段各自可独立留白（填一段不清空另外两段）；
//  7. 411 dp × 200% 字号，「更多」tab 与复盘弹层都不 `RenderFlex overflowed`；
//  8. 关弹层时冲一次（防抖 700 ms 还没到也落库）；
//  9. 象限 / ABC 在 provider 映射里不丢，界面上有对应小标签；
// 10. 新增文案中英确实不同（不是单语硬编码）。
//
// 判别性坏样本（改产品代码即可复现红）：
//  * 入口改成假按钮（不弹层）⇒ 用例 1 红；
//  * 晨定计划改成 UI 自己挑「昨天 done 的」⇒ 用例 2 仍绿但用例 9 的映射
//    与「三段」口径会分叉，故 2 与 9 一起看；
//  * 三段不落库 / 只 setState ⇒ 用例 3 红；
//  * 不回填（空框）⇒ 用例 4 红；
//  * `ReviewDraft` 传常量空串的 controllable / uncontrollable ⇒ 用例 5 红；
//  * 写库时把没填的段清空 ⇒ 用例 6 红；
//  * 写死高度（不滚）⇒ 用例 7 红；
//  * `dispose()` 不冲一次 ⇒ 用例 8 红。
import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/l10n/l10n_scope.dart';
import 'package:fluxlog/src/mobile/mobile_data.dart';
import 'package:fluxlog/src/mobile/mobile_more_tab.dart';
import 'package:fluxlog/src/mobile/mobile_strings.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart' hide Todo;
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// 固定「今天」。
const String _today = '2026-12-07';

/// 固定「昨天」。
const String _yesterday = '2026-12-06';

class _Harness {
  _Harness(this.db, this.repos, this.container);

  final FluxLogDatabase db;
  final FluxLogRepositories repos;
  final ProviderContainer container;

  static _Harness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b63-w5-review-test',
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

Widget _app(Widget home) => L10nScope(
      localizations: AppLocalizations.forLanguage(AppLanguage.zh),
      child: MaterialApp(
        theme: AppTheme.light(DensityProfile.comfortable),
        home: home,
      ),
    );

/// 等真库流回来（禁用 `pumpAndSettle`：drift 的流会挂到超时，
/// 弹层里的 `LinearProgressIndicator` 也会一直有动画帧）。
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

/// 防抖 700 ms（`mobile_review_sheet.dart:_scheduleSave`）+ 一次真异步落库。
Future<void> _flushSave(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 800));
  await _settle(tester);
}

/// 收尾：卸掉界面放掉 drift 流订阅；弹层 `dispose()` 里还有一次落库，
/// 不等它跑完，tearDown 的 `db.close()` 会先关库。
Future<void> _flushTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1));
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
}

Future<void> _pumpMoreTab(WidgetTester tester, _Harness harness) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: harness.container,
      child: _app(const Scaffold(body: MobileMoreTab())),
    ),
  );
  await _settle(tester);
}

/// 点真入口，把复盘弹层打开（弹层动画走完 + 数据流回来）。
Future<void> _openSheet(WidgetTester tester) async {
  final Finder entry =
      find.byKey(const ValueKey<String>('mobile-more-review-entry'));
  await tester.ensureVisible(entry);
  await tester.pump();
  await tester.tap(entry);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await _settle(tester);
}

/// 往第 index 段输入框里打字。
Future<void> _enter(WidgetTester tester, int index, String text) async {
  final Finder field =
      find.byKey(ValueKey<String>('mobile-review-field-$index'));
  await tester.ensureVisible(field);
  await tester.pump();
  await tester.enterText(field, text);
  await tester.pump();
}

/// 读第 index 段输入框里的当前文本。
String _fieldText(WidgetTester tester, int index) =>
    tester
        .widget<TextField>(
          find.byKey(ValueKey<String>('mobile-review-field-$index')),
        )
        .controller!
        .text;

/// 读某一天的日志行。
Future<DayLogData?> _readLog(
  WidgetTester tester,
  _Harness harness,
  String date,
) async {
  late DayLogData? row;
  await tester.runAsync(() async {
    row = await harness.repos.dayLog.findByDate(date);
  });
  return row;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('「更多」tab 有真入口：点得开复盘弹层', (WidgetTester tester) async {
    final _Harness harness = _Harness.create();
    await _pumpMoreTab(tester, harness);

    final AppLocalizations zh = AppLocalizations.forLanguage(AppLanguage.zh);
    expect(
      find.byKey(const ValueKey<String>('mobile-more-review-entry')),
      findsOneWidget,
      reason: '复盘入口必须真的在「更多」tab 里（不是占位）',
    );
    expect(find.text(zh.mobileReviewOpen), findsOneWidget);

    await _openSheet(tester);
    expect(
      find.byKey(const ValueKey<String>('mobile-review-title')),
      findsOneWidget,
      reason: '入口必须真的打开复盘弹层',
    );
    expect(tester.takeException(), isNull);

    await _flushTimers(tester);
  });

  testWidgets('晨定计划：昨天已完成的条目出现在「昨日亮点」段里', (
    WidgetTester tester,
  ) async {
    final _Harness harness = _Harness.create();
    await tester.runAsync(() async {
      final String id = await harness.repos.planItem.create(
        date: _yesterday,
        title: 'B63 昨日亮点',
        quadrant: Quadrant.q1,
        priorityAbc: PriorityAbc.a,
      );
      await harness.repos.planItem.setStatus(
        id,
        PlanStatus.done,
        resultNote: 'B63 成果备注',
      );
    });

    await _pumpMoreTab(tester, harness);
    await _openSheet(tester);

    expect(find.text('B63 昨日亮点'), findsOneWidget);
    expect(find.text('B63 成果备注'), findsOneWidget);
    expect(
      find.text(
        AppLocalizations.forLanguage(AppLanguage.zh).quadrantQ1ShortLabel,
      ),
      findsOneWidget,
      reason: '行尾小标签要显示象限短名',
    );
    expect(tester.takeException(), isNull);

    await _flushTimers(tester);
  });

  testWidgets('晚复盘三段写入真的落库，且写的是今天那一行', (
    WidgetTester tester,
  ) async {
    final _Harness harness = _Harness.create();
    await tester.runAsync(() async {
      final DayLogData yesterday = await harness.repos.dayLog.ensureByDate(
        _yesterday,
      );
      await harness.repos.dayLog.saveReview(
        yesterday.id,
        const ReviewDraft(learning: 'B63 昨日收获'),
      );
    });

    await _pumpMoreTab(tester, harness);
    await _openSheet(tester);

    await _enter(tester, 0, 'B63 学到了');
    await _enter(tester, 1, 'B63 做得好');
    await _enter(tester, 2, 'B63 待改进');
    await _flushSave(tester);

    final DayLogData? todayRow = await _readLog(tester, harness, _today);
    expect(todayRow, isNotNull);
    expect(todayRow!.date, _today);
    expect(todayRow.learning, 'B63 学到了');
    expect(todayRow.good, 'B63 做得好');
    expect(todayRow.improve, 'B63 待改进');

    final DayLogData? yesterdayRow = await _readLog(tester, harness, _yesterday);
    expect(
      yesterdayRow!.learning,
      'B63 昨日收获',
      reason: '只写今天那一行，昨天的行不受影响',
    );

    await _flushTimers(tester);
  });

  testWidgets('当日行已有内容回填进输入框（不是空框）', (
    WidgetTester tester,
  ) async {
    final _Harness harness = _Harness.create();
    await tester.runAsync(() async {
      final DayLogData row = await harness.repos.dayLog.ensureByDate(_today);
      await harness.repos.dayLog.saveReview(
        row.id,
        const ReviewDraft(learning: 'B63 旧收获', good: 'B63 旧做法'),
      );
    });

    await _pumpMoreTab(tester, harness);
    await _openSheet(tester);

    expect(_fieldText(tester, 0), 'B63 旧收获');
    expect(_fieldText(tester, 1), 'B63 旧做法');

    await _flushTimers(tester);
  });

  testWidgets('删控件不等于删数据：controllable / uncontrollable 存量值原样保留', (
    WidgetTester tester,
  ) async {
    final _Harness harness = _Harness.create();
    await tester.runAsync(() async {
      final DayLogData row = await harness.repos.dayLog.ensureByDate(_today);
      await harness.repos.dayLog.saveReview(
        row.id,
        const ReviewDraft(
          learning: 'B63 旧收获',
          controllable: 'B63 自控段',
          uncontrollable: 'B63 不可控段',
        ),
      );
    });

    await _pumpMoreTab(tester, harness);
    await _openSheet(tester);

    await _enter(tester, 0, 'B63 新收获');
    await _flushSave(tester);

    final DayLogData? row = await _readLog(tester, harness, _today);
    expect(row, isNotNull);
    expect(row!.learning, 'B63 新收获', reason: '改的那一段必须真的落库');
    expect(
      row.controllable,
      'B63 自控段',
      reason: '界面不再编辑这一列，存量数据必须原值保留（删 UI 不等于删数据）',
    );
    expect(
      row.uncontrollable,
      'B63 不可控段',
      reason: '界面不再编辑这一列，存量数据必须原值保留（删 UI 不等于删数据）',
    );

    await _flushTimers(tester);
  });

  testWidgets('三段各自可独立留白：填一段不清空另外两段', (
    WidgetTester tester,
  ) async {
    final _Harness harness = _Harness.create();
    await tester.runAsync(() async {
      final DayLogData row = await harness.repos.dayLog.ensureByDate(_today);
      await harness.repos.dayLog.saveReview(
        row.id,
        const ReviewDraft(learning: 'B63 旧收获'),
      );
    });

    await _pumpMoreTab(tester, harness);
    await _openSheet(tester);

    await _enter(tester, 1, 'B63 新做得好');
    await _flushSave(tester);

    final DayLogData? row = await _readLog(tester, harness, _today);
    expect(row, isNotNull);
    expect(row!.good, 'B63 新做得好');
    expect(row.learning, 'B63 旧收获', reason: '没动的那一段不能被清空');
    expect(row.improve, '', reason: '留白就是留白，不许拿别人的内容顶');

    await _flushTimers(tester);
  });

  testWidgets('411 dp × 200% 字号：「更多」tab 与复盘弹层都不溢出', (
    WidgetTester tester,
  ) async {
    final _Harness harness = _Harness.create();
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: harness.container,
        child: L10nScope(
          localizations: AppLocalizations.forLanguage(AppLanguage.zh),
          child: MaterialApp(
            theme: AppTheme.light(DensityProfile.comfortable),
            builder: (BuildContext context, Widget? child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(2.0),
              ),
              child: child ?? const SizedBox.shrink(),
            ),
            home: const Scaffold(body: MobileMoreTab()),
          ),
        ),
      ),
    );
    await _settle(tester);
    expect(tester.takeException(), isNull);

    await _openSheet(tester);
    expect(tester.takeException(), isNull);

    await _flushTimers(tester);
  });

  testWidgets('关弹层时冲一次：防抖 700 ms 还没到也落库', (
    WidgetTester tester,
  ) async {
    final _Harness harness = _Harness.create();
    await _pumpMoreTab(tester, harness);
    await _openSheet(tester);

    await _enter(tester, 0, 'B63 关弹层也要存');

    // 不等防抖，直接把整棵树卸掉 ⇒ 触发弹层 `dispose()` 里那次落库。
    await _flushTimers(tester);

    final DayLogData? row = await _readLog(tester, harness, _today);
    expect(row, isNotNull);
    expect(row!.learning, 'B63 关弹层也要存');
  });

  test('计划行映射保号：象限与 ABC 原样带过', () async {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    addTearDown(db.close);
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b63-w5-map-test',
    );
    final String id = await repos.planItem.create(
      date: _today,
      title: 'B63 映射',
      quadrant: Quadrant.q1,
      priorityAbc: PriorityAbc.a,
    );
    final List<PlanItemData> items = await repos.planItem.listByDate(_today);
    final StandupPlanRow row = mobileToStandupPlanRow(
      items.firstWhere((PlanItemData item) => item.id == id),
    );
    expect(row.quadrant, Quadrant.q1);
    expect(row.priorityAbc, PriorityAbc.a);
  });

  test('新增文案中英确实不同（不是单语硬编码）', () {
    final AppLocalizations zh = AppLocalizations.forLanguage(AppLanguage.zh);
    final AppLocalizations en = AppLocalizations.forLanguage(AppLanguage.en);
    expect(zh.mobileReviewOpen, isNot(en.mobileReviewOpen));
    expect(zh.mobileReviewSheetTitle, isNot(en.mobileReviewSheetTitle));
    expect(zh.mobileReviewEntrySubtitle, isNot(en.mobileReviewEntrySubtitle));
  });
}
