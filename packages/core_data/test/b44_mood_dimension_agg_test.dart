// ignore_for_file: public_member_api_docs
// =============================================================================
// core_data · 心态维度走势聚合门禁（B44 / 用户意见 1）
// =============================================================================
// 钉住四件事：
//   1. 周桶按 **ISO 周（周一为界）** 对齐，跨月 / 跨年不错位；
//   2. 日桶 = 区间内每个日历日一个桶，没有 `day_log` 行的那天占位且全 `null`
//      （画图处据此断线，绝不补 0）；
//   3. 周桶 = 该周**已评**那几天的算术平均：未评的天不进分母，整周未评 ⇒ `null`；
//   4. 分数沿用写入面口径（单维 0..10），不在这里归一化。
// =============================================================================

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

/// 2026-11-09 是周一，作为「同一 ISO 周」的锚点。
const String _monday = '2026-11-09';

void main() {
  group('moodWeekStartOf', () {
    test('周一返回自己', () {
      expect(moodWeekStartOf('2026-11-09'), '2026-11-09');
    });

    test('周中（周四）回到本周周一', () {
      expect(moodWeekStartOf('2026-11-12'), '2026-11-09');
    });

    test('周日仍在同一周', () {
      expect(moodWeekStartOf('2026-11-15'), '2026-11-09');
    });

    test('跨年不错位：2026-01-01 属 2025-12-29 那一周', () {
      expect(moodWeekStartOf('2026-01-01'), '2025-12-29');
    });

    test('非法日期抛 ArgumentError（不静默返回原串）', () {
      // 解析层本身宽松（`2026-1-9` 会被接受并归一化），这里只钉「真非法」：
      // 段数不对、非数字、以及 `2026-02-30` 这种会被 DateTime 静默进位的日期。
      expect(() => moodWeekStartOf(''), throwsArgumentError);
      expect(() => moodWeekStartOf('2026-11'), throwsArgumentError);
      expect(() => moodWeekStartOf('not-a-date'), throwsArgumentError);
      expect(() => moodWeekStartOf('2026-02-30'), throwsArgumentError);
    });
  });

  group('moodDimensionKeysOf', () {
    test('日组 3 条、周组 2 条，顺序同 moodDimensionDefs', () {
      expect(moodDimensionKeysOf(MoodPeriod.day), <String>[
        'fulfillment',
        'efficiency',
        'positiveMind',
      ]);
      expect(moodDimensionKeysOf(MoodPeriod.week), <String>[
        'selfEfficacy',
        'contribution',
      ]);
    });
  });

  group('day_log 行聚合', () {
    late FluxLogDatabase db;
    late FluxLogRepositories repos;

    setUp(() {
      db = openInMemoryFluxLogDatabase();
      repos = FluxLogRepositories(db, deviceId: 'b44-agg-test');
    });

    tearDown(() async {
      await db.close();
    });

    Future<void> rate(String date, Map<MoodDimension, int> scores) async {
      final DayLogData row = await repos.dayLog.ensureByDate(date);
      await repos.dayLog.saveMood(
        row.id,
        MoodRules.summarize(scores: scores, requestedFailed: false),
      );
    }

    Future<List<DayLogData>> logsBetween(String start, String end) =>
        repos.dayLog.listRange(start, end);

    test('日桶：逐日一个桶，缺行那天全 null 且不计分', () async {
      await rate(_monday, <MoodDimension, int>{MoodDimension.keepPromise: 8});
      await rate('2026-11-11', <MoodDimension, int>{MoodDimension.diligent: 6});

      final List<DayLogData> logs = await logsBetween('2026-11-08', '2026-11-12');
      final List<MoodDimensionPoint> points = moodDailyDimensionPoints(
        logs: logs,
        startDate: '2026-11-08',
        endDate: '2026-11-12',
      );

      // 5 个日历日 → 5 个桶，日期连续（中间没有行的那天也占位）。
      expect(
        points.map((MoodDimensionPoint p) => p.bucket),
        <String>[
          '2026-11-08',
          '2026-11-09',
          '2026-11-10',
          '2026-11-11',
          '2026-11-12',
        ],
      );
      // 没有行的两天：三维全 null，`rated == false`。
      expect(points[0].rated, isFalse);
      expect(points[0].scoreOf('fulfillment'), isNull);
      // 2026-11-09：只评了「履约负责」（mood_3）。
      expect(points[1].scoreOf('fulfillment'), 8);
      expect(points[1].scoreOf('efficiency'), isNull);
      expect(points[1].rated, isTrue);
      // 2026-11-11：只评了「高效高质」（mood_1）。
      expect(points[3].scoreOf('efficiency'), 6);
      expect(points[3].scoreOf('fulfillment'), isNull);
      expect(points[4].rated, isFalse);
    });

    test('日桶：区间倒置返回空列表', () {
      expect(
        moodDailyDimensionPoints(
          logs: const <DayLogData>[],
          startDate: '2026-11-12',
          endDate: '2026-11-09',
        ),
        isEmpty,
      );
    });

    test('周桶：已评天求均值，未评天不进分母', () async {
      // 同一 ISO 周（2026-11-09 起）里：自我效能 8 与 6 → 7；利他贡献只有 4。
      await rate(_monday, <MoodDimension, int>{
        MoodDimension.confident: 8,
        MoodDimension.loveAndDedication: 4,
      });
      await rate('2026-11-11', <MoodDimension, int>{MoodDimension.confident: 6});
      // 下一周：只评了利他贡献。
      await rate('2026-11-17', <MoodDimension, int>{
        MoodDimension.loveAndDedication: 9,
      });

      final List<DayLogData> logs = await logsBetween('2026-11-09', '2026-11-22');
      final List<MoodDimensionPoint> points = moodWeeklyDimensionPoints(
        logs: logs,
        startDate: '2026-11-09',
        endDate: '2026-11-22',
      );

      expect(
        points.map((MoodDimensionPoint p) => p.bucket),
        <String>['2026-11-09', '2026-11-16'],
      );
      // (8 + 6) / 2 = 7 —— 不是 (8 + 6 + 0) / 3。
      expect(points[0].scoreOf('selfEfficacy'), 7);
      expect(points[0].scoreOf('contribution'), 4);
      expect(points[0].rated, isTrue);
      // 第二周：自我效能整周没评 ⇒ null（断线），利他贡献 9。
      expect(points[1].scoreOf('selfEfficacy'), isNull);
      expect(points[1].scoreOf('contribution'), 9);
    });

    test('周桶：整周无行 ⇒ 该周存在但二维全 null', () async {
      await rate(_monday, <MoodDimension, int>{MoodDimension.confident: 5});

      final List<DayLogData> logs = await logsBetween('2026-11-09', '2026-11-15');
      final List<MoodDimensionPoint> points = moodWeeklyDimensionPoints(
        logs: logs,
        startDate: '2026-11-09',
        endDate: '2026-11-29',
      );

      expect(points.length, 3);
      expect(points[1].rated, isFalse);
      expect(points[1].scoreOf('selfEfficacy'), isNull);
      expect(points[2].rated, isFalse);
    });

    test('周桶：区间跨到的那几周都出桶（含起止周）', () async {
      final List<MoodDimensionPoint> points = moodWeeklyDimensionPoints(
        logs: const <DayLogData>[],
        startDate: '2026-11-11',
        endDate: '2026-11-18',
      );

      // 2026-11-11 属 11-09 那周；2026-11-18 属 11-16 那周。
      expect(
        points.map((MoodDimensionPoint p) => p.bucket),
        <String>['2026-11-09', '2026-11-16'],
      );
      expect(points.every((MoodDimensionPoint p) => !p.rated), isTrue);
    });

    test('周桶：区间倒置返回空列表', () {
      expect(
        moodWeeklyDimensionPoints(
          logs: const <DayLogData>[],
          startDate: '2026-11-18',
          endDate: '2026-11-11',
        ),
        isEmpty,
      );
    });
  });
}