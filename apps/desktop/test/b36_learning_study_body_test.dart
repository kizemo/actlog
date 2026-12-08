// apps/desktop/test/b36_learning_study_body_test.dart
//
// B36 W1 判别性测试：学习页「当前节」卡片下方内联讲义正文（`docs/b36-plan.md`
// D-36-a…e）。
//
// 锁四组（§4 验收判据 3）：
//  A. 片后缀剥离（3 例）：全角 `（1/2）` 剥掉、半角 + 尾部空格剥掉、`（无课件图片）`
//     / `（Part 1）` 这类说明括号**不**误剥；
//  B. 取文四级回退（11 例）：downloadedPath 命中 / source 绝对路径命中 / 注入
//     autoDownload 下载命中 / material 为空 / 文件丢失 / 下载失败（返回空、读完为空）
//     / 无匹配 / 空节 / 同 Day 两片同正文 / 错误层级标题不是节边界；
//  C. markdown 子集解析（3 例）：标题·段落·无序·有序（含全角 `1）`）·引用块；
//     行内加粗·代码·链接可见化；图片相对地址按 sourceUrl 解析；
//  D. widget（4 例）：读取中一行文案 → 正文；无匹配不给重试；文件丢失可重试；
//     整页顺序（节卡 → 正文 → 标记按钮）+ 进度头 / 上一节 / 下一节保留。
//
// 判别性（坏样本自证）：正文区从页面摘掉 ⇒ W4 红；标记按钮留在节卡里 ⇒ W4 红；
// 不剥片后缀 ⇒ S1 / L10 红；把 `###` 当节边界 ⇒ L11 红；
// 不读 `sourceUrl` ⇒ L3 红；`1）` 漏认 ⇒ P1 红。
import 'dart:async';

import 'package:fluxlog/src/l10n/app_localizations.dart';
import 'package:fluxlog/src/pages/learning_page.dart';
import 'package:fluxlog/src/providers.dart';
import 'package:fluxlog/src/theme/app_theme.dart';
import 'package:fluxlog/src/theme/density_profile.dart';
import 'package:fluxlog/src/widgets/learning/learning_rail_panels.dart';
import 'package:fluxlog/src/widgets/learning/learning_study_body.dart';
import 'package:fluxlog/src/widgets/learning/learning_study_body_markdown.dart';
import 'package:fluxlog/src/widgets/shell/tool_rail.dart';
import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` 只在 misc.dart 导出（3.5.0 起 flutter_riverpod.dart 不再带它）。
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'l10n_harness.dart';

const String _today = '2026-11-09';
const String _materialId = 'lmat-seed-100words';

/// 讲义夹具：标题**不带**片后缀（真实讲义 `## Day N｜…` 就是这个形状），
/// 片后缀只出现在计划的节标题里（`（1/2）` / `（2/2）`）。
const String _doc = '''
# 讲义

## Day 1｜小词 break

break 的核心意象是「断开」。

### 常见搭配

- break down 出故障
- break up 分手

## Day 2｜小词 turn

turn 的核心意象是「转向」。

## Day 7｜空节

## Day 8｜小词 other

别的。
''';

/// 只有 `###` 深度标题的坏样本：`###` 不是节边界（D-36-c 只认 2 级）。
const String _deepHeadingDoc = '''
## Day 5｜小词 send

正文 A。

### Day 6｜小词 other

伪正文 B。
''';

LearningMaterialData _material({
  String? source,
  String? sourceUrl,
  String? downloadedPath,
}) {
  return LearningMaterialData(
    id: 'mat-1',
    categoryId: 'cat-1',
    title: '测试资料',
    source: source,
    totalMinutes: 30,
    archived: 0,
    sortOrder: 0,
    createdAt: 0,
    updatedAt: 0,
    favorite: 0,
    sourceUrl: sourceUrl,
    downloadedPath: downloadedPath,
  );
}

/// 假读者：按路径查表，查不到返回 `null`（等价「文件不存在」）。
LearningBodyFileReader _reader(
  Map<String, String> files, {
  List<String>? reads,
}) {
  return (String path) async {
    reads?.add(path);
    return files[path];
  };
}

String _plainText(List<LearningMarkdownBlock> blocks) {
  return blocks.expand((LearningMarkdownBlock b) => b.lines).join('\n');
}

/// 每节 15 分钟，标题照真实形状带片后缀。
const List<LearningSectionDraft> _drafts = <LearningSectionDraft>[
  LearningSectionDraft(id: 'sec-1', title: 'Day 1｜小词 break（1/2）', minutes: 15),
  LearningSectionDraft(id: 'sec-2', title: 'Day 1｜小词 break（2/2）', minutes: 15),
  LearningSectionDraft(id: 'sec-3', title: 'Day 2｜小词 turn（1/2）', minutes: 15),
  LearningSectionDraft(id: 'sec-4', title: 'Day 2｜小词 turn（2/2）', minutes: 15),
];

/// 整页用例的取文夹具：固定两段正文，不碰磁盘。
Future<LearningStudyBodyResult> _fixedBodyLoader(
  LearningMaterialData? material,
  String sectionTitle, {
  void Function(LearningStudyBodyPhase phase)? onPhase,
}) async {
  return LearningStudyBodyLoaded(
    blocks: parseLearningMarkdown('正文第一段。\n\n正文第二段。'),
  );
}

/// 内存真库 + 真仓储 + 固定今天 + 固定取文。
final class _PageHarness {
  _PageHarness._(this.db, this.repos, this.container);

  final FluxLogDatabase db;
  final FluxLogRepositories repos;
  final ProviderContainer container;

  static _PageHarness create() {
    final FluxLogDatabase db = openInMemoryFluxLogDatabase();
    final FluxLogRepositories repos = FluxLogRepositories(
      db,
      deviceId: 'b36-study-body-test',
    );
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWithValue(_today),
        repositoriesProvider.overrideWithValue(repos),
        learningSectionBodyLoaderProvider.overrideWithValue(_fixedBodyLoader),
      ],
    );
    addTearDown(db.close);
    addTearDown(container.dispose);
    return _PageHarness._(db, repos, container);
  }
}

Future<void> _seedPlan(_PageHarness harness) async {
  await seedLearningModule(harness.db);
  await harness.repos.learning.replaceSections(_materialId, _drafts);
  await harness.repos.learning.createPlan(
    materialId: _materialId,
    weekdayMask: WeekdayMask.workdays,
    dailyMinutes: 30,
    startDay: _today,
  );
}

/// 撑高测试面：真右轨 + 真页面比默认 800×600 高。
void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1600, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 等真库流回来（禁用 `pumpAndSettle`：drift 流会挂到超时）。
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

Finder _key(String value) => find.byKey(ValueKey<String>(value));

Finder _richTextContaining(String needle) => find.byWidgetPredicate(
  (Widget w) =>
      w is Text && (w.textSpan?.toPlainText().contains(needle) ?? false),
  description: '含「$needle」的富文本',
);

/// 只挂正文区：覆写整条取文链路，不碰库也不碰磁盘。
Future<void> _pumpBody(
  WidgetTester tester, {
  required LearningSectionBodyLoader loader,
  LearningMaterialData? material,
  String sectionTitle = 'Day 1｜小词 break',
}) async {
  final ProviderContainer container = ProviderContainer(
    overrides: <Override>[
      learningSectionBodyLoaderProvider.overrideWithValue(loader),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: l10nScope(
        MaterialApp(
          theme: AppTheme.light(DensityProfile.comfortable),
          home: Scaffold(
            body: SingleChildScrollView(
              child: LearningStudyBody(
                material: material,
                sectionId: 'sec-1',
                sectionTitle: sectionTitle,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  final AppLocalizations zh = AppLocalizations.zh;

  group('B36 W1 片后缀剥离', () {
    test('::B36-S1:: 全角片后缀 `（1/2）` 被剥掉', () {
      expect(
        stripLearningSectionSliceSuffix('Day 1｜小词 break（1/2）'),
        'Day 1｜小词 break',
      );
      expect(
        stripLearningSectionSliceSuffix('Day 1｜小词 break（2/2）'),
        'Day 1｜小词 break',
      );
    });

    test('::B36-S2:: 半角片后缀与尾部空格被剥掉', () {
      expect(
        stripLearningSectionSliceSuffix('Day 1｜小词 break (2/2)  '),
        'Day 1｜小词 break',
      );
    });

    test('::B36-S3:: 说明性括号不误剥（`（无课件图片）` / `（Part 1）`）', () {
      expect(
        stripLearningSectionSliceSuffix('Day 30｜（无课件图片）'),
        'Day 30｜（无课件图片）',
      );
      expect(
        stripLearningSectionSliceSuffix('Day 3｜小词 give（Part 1）'),
        'Day 3｜小词 give（Part 1）',
      );
    });
  });

  group('B36 W1 取文四级回退', () {
    test('::B36-L1:: 第一级：downloadedPath 命中即用，不再看其它候选', () async {
      final List<String> reads = <String>[];
      final LearningStudyBodyResult result = await loadLearningSectionBody(
        material: _material(
          source: 'G:/study/不会读到.md',
          downloadedPath: 'C:/dl/day1.md',
        ),
        sectionTitle: 'Day 1｜小词 break（1/2）',
        readFile: _reader(<String, String>{'C:/dl/day1.md': _doc}, reads: reads),
      );

      expect(result, isA<LearningStudyBodyLoaded>());
      final List<LearningMarkdownBlock> blocks =
          (result as LearningStudyBodyLoaded).blocks;
      expect(_plainText(blocks), contains('break 的核心意象'));
      expect(_plainText(blocks), isNot(contains('turn 的核心意象')));
      expect(reads, <String>['C:/dl/day1.md']);
    });

    test('::B36-L2:: 第二级：source 是绝对路径时直接读', () async {
      final List<String> reads = <String>[];
      final LearningStudyBodyResult result = await loadLearningSectionBody(
        material: _material(source: 'G:/study/100小词走天下·学习文档.md'),
        sectionTitle: 'Day 2｜小词 turn',
        readFile: _reader(<String, String>{
          'G:/study/100小词走天下·学习文档.md': _doc,
        }, reads: reads),
      );

      expect(result, isA<LearningStudyBodyLoaded>());
      expect(reads, <String>['G:/study/100小词走天下·学习文档.md']);
    });

    test('::B36-L3:: 第三级：本机没有则按 sourceUrl 自动下载后读', () async {
      final List<LearningStudyBodyPhase> phases = <LearningStudyBodyPhase>[];
      int downloads = 0;
      final LearningStudyBodyResult result = await loadLearningSectionBody(
        material: _material(
          downloadedPath: 'C:/gone/day1.md',
          sourceUrl: 'https://example.com/study/doc.md',
        ),
        sectionTitle: 'Day 1｜小词 break',
        readFile: _reader(<String, String>{'C:/dl/new.md': _doc}),
        autoDownload: () async {
          downloads += 1;
          return 'C:/dl/new.md';
        },
        onPhase: phases.add,
      );

      expect(downloads, 1);
      expect(result, isA<LearningStudyBodyLoaded>());
      expect(phases, <LearningStudyBodyPhase>[
        LearningStudyBodyPhase.loading,
        LearningStudyBodyPhase.downloading,
      ]);
    });

    test('::B36-L4:: 资料为空 / 没有任何来源 ⇒ noSource', () async {
      final LearningStudyBodyResult noMaterial = await loadLearningSectionBody(
        material: null,
        sectionTitle: 'Day 1｜小词 break',
        readFile: _reader(const <String, String>{}),
      );
      expect(
        noMaterial,
        isA<LearningStudyBodyFailed>().having(
          (LearningStudyBodyFailed f) => f.kind,
          'kind',
          LearningStudyBodyFailureKind.noSource,
        ),
      );

      final LearningStudyBodyResult bare = await loadLearningSectionBody(
        material: _material(),
        sectionTitle: 'Day 1｜小词 break',
        readFile: _reader(const <String, String>{}),
      );
      expect(
        bare,
        isA<LearningStudyBodyFailed>().having(
          (LearningStudyBodyFailed f) => f.kind,
          'kind',
          LearningStudyBodyFailureKind.noSource,
        ),
      );
    });

    test('::B36-L5:: 声称有本机文件但读不到 ⇒ fileMissing（不给下载）', () async {
      final List<LearningStudyBodyPhase> phases = <LearningStudyBodyPhase>[];
      int downloads = 0;
      final LearningStudyBodyResult result = await loadLearningSectionBody(
        material: _material(downloadedPath: 'C:/gone/day1.md'),
        sectionTitle: 'Day 1｜小词 break',
        readFile: _reader(const <String, String>{}),
        autoDownload: () async {
          downloads += 1;
          return 'C:/dl/new.md';
        },
        onPhase: phases.add,
      );

      expect(downloads, 0, reason: '没有 sourceUrl 就不该尝试下载');
      expect(
        result,
        isA<LearningStudyBodyFailed>().having(
          (LearningStudyBodyFailed f) => f.kind,
          'kind',
          LearningStudyBodyFailureKind.fileMissing,
        ),
      );
      expect(phases, isNot(contains(LearningStudyBodyPhase.downloading)));
    });

    test('::B36-L6:: 自动下载返回空 ⇒ downloadFailed', () async {
      final LearningStudyBodyResult result = await loadLearningSectionBody(
        material: _material(sourceUrl: 'https://example.com/study/doc.md'),
        sectionTitle: 'Day 1｜小词 break',
        readFile: _reader(const <String, String>{}),
        autoDownload: () async => null,
      );

      expect(
        result,
        isA<LearningStudyBodyFailed>().having(
          (LearningStudyBodyFailed f) => f.kind,
          'kind',
          LearningStudyBodyFailureKind.downloadFailed,
        ),
      );
    });

    test('::B36-L7:: 下载给出路径但文件读不出来 ⇒ downloadFailed', () async {
      final LearningStudyBodyResult result = await loadLearningSectionBody(
        material: _material(sourceUrl: 'https://example.com/study/doc.md'),
        sectionTitle: 'Day 1｜小词 break',
        readFile: _reader(const <String, String>{}),
        autoDownload: () async => 'C:/dl/broken.md',
      );

      expect(
        result,
        isA<LearningStudyBodyFailed>().having(
          (LearningStudyBodyFailed f) => f.kind,
          'kind',
          LearningStudyBodyFailureKind.downloadFailed,
        ),
      );
    });

    test('::B36-L8:: 文件读到了但讲义里没这一节 ⇒ noMatch（不是 fileMissing）', () async {
      final LearningStudyBodyResult result = await loadLearningSectionBody(
        material: _material(downloadedPath: 'C:/dl/day1.md'),
        sectionTitle: 'Day 99｜不存在的节',
        readFile: _reader(<String, String>{'C:/dl/day1.md': _doc}),
      );

      expect(
        result,
        isA<LearningStudyBodyFailed>().having(
          (LearningStudyBodyFailed f) => f.kind,
          'kind',
          LearningStudyBodyFailureKind.noMatch,
        ),
      );
    });

    test('::B36-L9:: 标题在但节内没有正文 ⇒ emptySection', () async {
      final LearningStudyBodyResult result = await loadLearningSectionBody(
        material: _material(downloadedPath: 'C:/dl/day1.md'),
        sectionTitle: 'Day 7｜空节',
        readFile: _reader(<String, String>{'C:/dl/day1.md': _doc}),
      );

      expect(
        result,
        isA<LearningStudyBodyFailed>().having(
          (LearningStudyBodyFailed f) => f.kind,
          'kind',
          LearningStudyBodyFailureKind.emptySection,
        ),
      );
    });

    test('::B36-L10:: 同一个 Day 的两片映射到同一段正文', () async {
      final LearningBodyFileReader reader = _reader(<String, String>{
        'C:/dl/day1.md': _doc,
      });
      final LearningStudyBodyResult first = await loadLearningSectionBody(
        material: _material(downloadedPath: 'C:/dl/day1.md'),
        sectionTitle: 'Day 1｜小词 break（1/2）',
        readFile: reader,
      );
      final LearningStudyBodyResult second = await loadLearningSectionBody(
        material: _material(downloadedPath: 'C:/dl/day1.md'),
        sectionTitle: 'Day 1｜小词 break（2/2）',
        readFile: reader,
      );

      expect(first, isA<LearningStudyBodyLoaded>());
      expect(second, isA<LearningStudyBodyLoaded>());
      final String a = _plainText((first as LearningStudyBodyLoaded).blocks);
      final String b = _plainText((second as LearningStudyBodyLoaded).blocks);
      expect(a, contains('break 的核心意象'));
      expect(b, a);
    });

    test('::B36-L11:: 错误层级的 `###` 标题不是节边界', () async {
      final LearningBodyFileReader reader = _reader(<String, String>{
        'C:/dl/deep.md': _deepHeadingDoc,
      });

      // `###` 开头的标题不算节起点 ⇒ 找不到这一节。
      final LearningStudyBodyResult deep = await loadLearningSectionBody(
        material: _material(downloadedPath: 'C:/dl/deep.md'),
        sectionTitle: 'Day 6｜小词 other',
        readFile: reader,
      );
      expect(
        deep,
        isA<LearningStudyBodyFailed>().having(
          (LearningStudyBodyFailed f) => f.kind,
          'kind',
          LearningStudyBodyFailureKind.noMatch,
        ),
      );

      // 但它仍留在上一节的正文里（节只在 1~2 级标题处结束）。
      final LearningStudyBodyResult upper = await loadLearningSectionBody(
        material: _material(downloadedPath: 'C:/dl/deep.md'),
        sectionTitle: 'Day 5｜小词 send',
        readFile: reader,
      );
      expect(upper, isA<LearningStudyBodyLoaded>());
      expect(
        _plainText((upper as LearningStudyBodyLoaded).blocks),
        contains('正文 A'),
      );
    });
  });

  group('B36 W1 markdown 子集解析', () {
    test('::B36-P1:: 标题 / 段落 / 无序 / 有序（含全角 `1）`）/ 引用', () {
      final List<LearningMarkdownBlock> blocks = parseLearningMarkdown('''
# 一级

## 二级

### 三级

段落一
段落二

- 甲
- 乙

1. 第一
2） 第二

> 引用一行
''');

      expect(
        blocks.map((LearningMarkdownBlock b) => b.kind).toList(),
        <LearningMarkdownBlockKind>[
          LearningMarkdownBlockKind.heading,
          LearningMarkdownBlockKind.heading,
          LearningMarkdownBlockKind.heading,
          LearningMarkdownBlockKind.paragraph,
          LearningMarkdownBlockKind.bulletList,
          LearningMarkdownBlockKind.orderedList,
          LearningMarkdownBlockKind.quote,
        ],
      );
      expect(blocks[0].level, 1);
      expect(blocks[1].level, 2);
      expect(blocks[2].level, 3);
      expect(blocks[0].lines, <String>['一级']);
      expect(blocks[3].lines, <String>['段落一', '段落二']);
      expect(blocks[4].lines, <String>['甲', '乙']);
      expect(blocks[5].lines, <String>['1. 第一', '2） 第二']);
      expect(blocks[6].lines, <String>['引用一行']);
    });

    test('::B36-P2:: 行内加粗 / 代码 / 链接（链接展开成可见文本）', () {
      const TextStyle base = TextStyle(fontSize: 13);
      const TextStyle strong = TextStyle(fontWeight: FontWeight.w700);
      const TextStyle code = TextStyle(fontFamily: 'mono');
      final List<InlineSpan> spans = buildLearningInlineSpans(
        '普通 **加粗** `代码` [链接](https://x.y)',
        base: base,
        strong: strong,
        code: code,
      );

      final String flat = spans
          .whereType<TextSpan>()
          .map((TextSpan s) => s.text ?? '')
          .join();
      expect(flat, '普通 加粗 代码 链接（https://x.y）');
      expect(
        spans.whereType<TextSpan>().any(
          (TextSpan s) =>
              s.text == '加粗' && s.style?.fontWeight == FontWeight.w700,
        ),
        isTrue,
        reason: '加粗必须是独立 span，不能退化成普通文字',
      );
      expect(
        spans.whereType<TextSpan>().any((TextSpan s) => s.text == '代码'),
        isTrue,
      );
      expect(
        flat,
        isNot(contains('**')),
        reason: '标记符号不该原样漏到界面上',
      );
    });

    test('::B36-P3:: 图片相对地址按资料地址解析，绝对地址原样保留', () {
      final List<LearningMarkdownBlock> blocks = parseLearningMarkdown(
        '![示意图](img/a.png)\n\n![绝对](https://cdn.example.com/x.png)',
        baseUri: Uri.parse('https://example.com/study/docs/lesson.md'),
      );

      expect(blocks.length, 2);
      expect(blocks[0].kind, LearningMarkdownBlockKind.image);
      expect(blocks[0].imageAlt, '示意图');
      expect(blocks[0].imageUrl, 'https://example.com/study/docs/img/a.png');
      expect(blocks[1].imageUrl, 'https://cdn.example.com/x.png');
    });
  });

  group('B36 W1 正文区三态', () {
    testWidgets('::B36-W1:: 先给「正在读取」一行文案，取到后渲染正文', (
      WidgetTester tester,
    ) async {
      final Completer<LearningStudyBodyResult> pending =
          Completer<LearningStudyBodyResult>();
      await _pumpBody(
        tester,
        loader:
            (
              LearningMaterialData? material,
              String sectionTitle, {
              void Function(LearningStudyBodyPhase phase)? onPhase,
            }) => pending.future,
      );

      expect(_key('learning-study-body-loading'), findsOneWidget);
      expect(find.text(zh.learningStudyBodyLoading), findsOneWidget);
      expect(_key('learning-study-body-markdown'), findsNothing);

      pending.complete(
        LearningStudyBodyLoaded(blocks: parseLearningMarkdown('正文一行。')),
      );
      await tester.pump();
      await tester.pump();

      expect(_key('learning-study-body-loading'), findsNothing);
      expect(_key('learning-study-body-markdown'), findsOneWidget);
      expect(_richTextContaining('正文一行。'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('::B36-W2:: 找不到这一节 ⇒ 提示态，且不给「重试」', (
      WidgetTester tester,
    ) async {
      await _pumpBody(
        tester,
        loader:
            (
              LearningMaterialData? material,
              String sectionTitle, {
              void Function(LearningStudyBodyPhase phase)? onPhase,
            }) async => const LearningStudyBodyFailed(
              LearningStudyBodyFailureKind.noMatch,
            ),
      );

      expect(_key('learning-study-body-message'), findsOneWidget);
      expect(find.text(zh.learningStudyBodyNoMatch), findsOneWidget);
      expect(_key('learning-study-body-retry'), findsNothing);
      expect(_key('learning-study-body-markdown'), findsNothing);
    });

    testWidgets('::B36-W3:: 文件丢失 ⇒ 给「重试」，点一下会重新取文', (
      WidgetTester tester,
    ) async {
      int calls = 0;
      await _pumpBody(
        tester,
        loader:
            (
              LearningMaterialData? material,
              String sectionTitle, {
              void Function(LearningStudyBodyPhase phase)? onPhase,
            }) async {
              calls += 1;
              if (calls == 1) {
                return const LearningStudyBodyFailed(
                  LearningStudyBodyFailureKind.fileMissing,
                );
              }
              return LearningStudyBodyLoaded(
                blocks: parseLearningMarkdown('重试后的正文。'),
              );
            },
      );

      expect(calls, 1);
      expect(find.text(zh.learningStudyBodyFileMissing), findsOneWidget);
      expect(_key('learning-study-body-retry'), findsOneWidget);

      await tester.tap(_key('learning-study-body-retry'));
      await tester.pump();
      await tester.pump();

      expect(calls, 2);
      expect(_key('learning-study-body-markdown'), findsOneWidget);
      expect(_richTextContaining('重试后的正文。'), findsOneWidget);
    });
  });

  group('B36 W1 学习页整页顺序', () {
    testWidgets('::B36-W4:: 正文在节卡下方、标记按钮在正文下方，进度头与上下节保留', (
      WidgetTester tester,
    ) async {
      _useTallSurface(tester);
      final _PageHarness harness = _PageHarness.create();
      await tester.runAsync(() => _seedPlan(harness));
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

      await tester.tap(_key('learning-tab-study'));
      await _settle(tester);

      // 三块都在（正向前提：不是在被裁剪的空列表里找 0 个）。
      expect(_key('learning-study-progress-text'), findsOneWidget);
      expect(_key('learning-study-section'), findsOneWidget);
      expect(_key('learning-study-body-markdown'), findsOneWidget);
      expect(_key('learning-study-mark-done'), findsOneWidget);
      expect(_key('learning-study-prev'), findsOneWidget);
      expect(_key('learning-study-next'), findsOneWidget);
      expect(_richTextContaining('正文第一段。'), findsOneWidget);

      final double cardDy = tester.getTopLeft(_key('learning-study-section')).dy;
      final double bodyDy = tester
          .getTopLeft(_key('learning-study-body-markdown'))
          .dy;
      final double markDy = tester.getTopLeft(_key('learning-study-mark-done')).dy;
      expect(cardDy, lessThan(bodyDy), reason: '正文必须在当前节卡片下方');
      expect(bodyDy, lessThan(markDy), reason: '「标记本节已学」必须在正文下方');
      expect(tester.takeException(), isNull);

      await _flushTimers(tester);
    });
  });
}