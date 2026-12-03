// =============================================================================
// core_data · 心态维度映射（需求 6 / Task 40 A1.4）
// =============================================================================
// 零 schema 变更：这里**不新增列**，只把既有 `mood_1..mood_8` 重新归组成
// 「3 个日维度 + 2 个周维度」，8 个 legacy 列全部仍被引用 ⇒ 老数据零丢失。
//
// 主存列 / 佐证列一律从 `core_domain` 的 `MoodDimension` 枚举取 `.column`，
// 不在本文件另造一套列名，避免两处口径漂移。分数合法区间沿用 `MoodRules`
// 的 `moodScoreMin..moodScoreMax`；越界值与 NULL 一律按「未评」处理。
// =============================================================================

import 'package:core_db/core_db.dart' show DayLogData;
import 'package:core_domain/core_domain.dart';

import 'mood.dart';
import 'support.dart';

/// 心态维度的统计周期。
enum MoodPeriod {
  /// 日维度：每天更新（3 项：履约负责 / 高效高质 / 积极思维）。
  day('日'),

  /// 周维度：每周补充（2 项：自我效能 / 利他贡献）。
  week('周');

  const MoodPeriod(this.label);

  /// 中文标签（UI 上标注周期用）。
  final String label;
}

/// 单个维度得分的来源。
enum MoodScoreSource {
  /// 主存列有合法值，直接采用。
  primary,

  /// 主存列缺失，由佐证列的合法值均值回退得出。
  supporting,

  /// 主存列与佐证列都没有合法值 —— 视为未评。
  none,
}

/// 一个心态维度的定义（key / 标签 / 文案 / 周期 / 主存列 / 佐证列）。
final class MoodDimensionDef {
  /// 创建维度定义。
  const MoodDimensionDef({
    required this.key,
    required this.label,
    required this.description,
    required this.period,
    required this.primary,
    this.supporting = const <MoodDimension>[],
  });

  /// 稳定标识（英文，落盘与测试用，不随文案变动）。
  final String key;

  /// 中文标签。
  final String label;

  /// 一行以内的提示文案。
  final String description;

  /// 统计周期（日 / 周）。
  final MoodPeriod period;

  /// 主存列对应的 legacy 维度。
  final MoodDimension primary;

  /// 佐证子项对应的 legacy 维度（可为空）。
  final List<MoodDimension> supporting;

  /// 主存列名（如 `mood_3`）。
  String get primaryColumn => primary.column;

  /// 佐证列名列表（可能为空）。
  List<String> get supportingColumns => <String>[
    for (final MoodDimension dimension in supporting) dimension.column,
  ];

  /// 主存列 + 佐证列（该维度会读到的全部 legacy 列）。
  List<String> get allColumns => <String>[primaryColumn, ...supportingColumns];
}

/// 5 个心态维度定义：3 个日维度在前、2 个周维度在后（即 UI 展示顺序）。
const List<MoodDimensionDef> moodDimensionDefs = <MoodDimensionDef>[
  MoodDimensionDef(
    key: 'fulfillment',
    label: '履约负责',
    description: '说到就做到：先守住已经答应的交付。',
    period: MoodPeriod.day,
    primary: MoodDimension.keepPromise,
    supporting: <MoodDimension>[
      MoodDimension.finishTask,
      MoodDimension.noExcuses,
    ],
  ),
  MoodDimensionDef(
    key: 'efficiency',
    label: '高效高质',
    description: '要事优先：先把可支配的时间给最重要的那件事。',
    period: MoodPeriod.day,
    primary: MoodDimension.diligent,
    supporting: <MoodDimension>[MoodDimension.fast],
  ),
  MoodDimensionDef(
    key: 'positiveMind',
    label: '积极思维',
    description: '积极主动：把注意力放在自己能影响的部分。',
    period: MoodPeriod.day,
    primary: MoodDimension.optimistic,
  ),
  MoodDimensionDef(
    key: 'selfEfficacy',
    label: '自我效能',
    description: '以终为始：这周是否完成了自己认定的关键一步。',
    period: MoodPeriod.week,
    primary: MoodDimension.confident,
  ),
  MoodDimensionDef(
    key: 'contribution',
    label: '利他贡献',
    description: '贡献而非努力：这一周为别人解决了什么具体问题。',
    period: MoodPeriod.week,
    primary: MoodDimension.loveAndDedication,
  ),
];

/// 按 [key] 取维度定义；未知 key 抛 [ArgumentError]。
MoodDimensionDef moodDimensionDefOf(String key) {
  for (final MoodDimensionDef definition in moodDimensionDefs) {
    if (definition.key == key) {
      return definition;
    }
  }
  throw ArgumentError.value(key, 'key', '未知的心态维度 key');
}

/// 8 个 legacy 心态列名（与 `MoodDimension.all` 一一对应，顺序同为 `mood_1..8`）。
final List<String> legacyMoodColumns = <String>[
  for (final MoodDimension dimension in MoodDimension.all) dimension.column,
];

/// 「明日改进点」落库列名（该列现在归心态侧所有）。
const String moodNextActionColumn = 'next_action';

/// 「明日改进点」的中文标签。
const String moodNextActionLabel = '明日改进点';

/// 从 `day_log` 的一行取出 8 个 legacy 心态值，键为列名。
Map<String, int?> moodColumnsOfDayLog(DayLogData row) {
  return <String, int?>{
    MoodDimension.diligent.column: row.mood1,
    MoodDimension.fast.column: row.mood2,
    MoodDimension.keepPromise.column: row.mood3,
    MoodDimension.finishTask.column: row.mood4,
    MoodDimension.optimistic.column: row.mood5,
    MoodDimension.confident.column: row.mood6,
    MoodDimension.loveAndDedication.column: row.mood7,
    MoodDimension.noExcuses.column: row.mood8,
  };
}

/// 单个维度的得分结果。
final class MoodDimensionScore {
  /// 创建得分结果。
  const MoodDimensionScore({
    required this.definition,
    required this.score,
    required this.source,
  });

  /// 对应的维度定义。
  final MoodDimensionDef definition;

  /// 0–10 的得分；未评为 `null`。
  final double? score;

  /// 得分来源。
  final MoodScoreSource source;

  /// 是否已评（[score] 非空）。
  bool get rated => score != null;
}

/// 按列名 → 分数映射算出 5 个维度的得分（顺序同 [moodDimensionDefs]）。
///
/// 规则：主存列有合法值 ⇒ 用它（[MoodScoreSource.primary]）；
/// 否则取佐证列合法值的均值（[MoodScoreSource.supporting]）；
/// 都没有 ⇒ `score == null`、未评（[MoodScoreSource.none]）。
List<MoodDimensionScore> scoreMoodDimensions(Map<String, int?> columns) {
  return <MoodDimensionScore>[
    for (final MoodDimensionDef definition in moodDimensionDefs)
      _scoreOneDimension(definition, columns),
  ];
}

/// 直接从 `day_log` 的一行算出 5 个维度的得分。
List<MoodDimensionScore> scoreMoodDimensionsOfDayLog(DayLogData row) {
  return scoreMoodDimensions(moodColumnsOfDayLog(row));
}

/// 已评维度的均分；未评维度不参与分母。
///
/// [period] 为 `null` 时统计全部 5 个维度，否则只统计该周期的维度。
/// 没有任何已评维度时返回 `null`。
double? meanMoodScore(
  Iterable<MoodDimensionScore> scores, {
  MoodPeriod? period,
}) {
  double sum = 0;
  int count = 0;
  for (final MoodDimensionScore score in scores) {
    if (!_matchesPeriod(score, period)) {
      continue;
    }
    sum += score.score ?? 0;
    count += 1;
  }
  if (count == 0) {
    return null;
  }
  return sum / count;
}

/// 已评维度计数（[period] 为 `null` 时统计全部 5 个维度）。
int ratedMoodDimensionCount(
  Iterable<MoodDimensionScore> scores, {
  MoodPeriod? period,
}) {
  int count = 0;
  for (final MoodDimensionScore score in scores) {
    if (_matchesPeriod(score, period)) {
      count += 1;
    }
  }
  return count;
}

MoodDimensionScore _scoreOneDimension(
  MoodDimensionDef definition,
  Map<String, int?> columns,
) {
  final int? primary = _validScore(columns[definition.primaryColumn]);
  if (primary != null) {
    return MoodDimensionScore(
      definition: definition,
      score: primary.toDouble(),
      source: MoodScoreSource.primary,
    );
  }
  final List<int> supporting = <int>[];
  for (final String column in definition.supportingColumns) {
    final int? value = _validScore(columns[column]);
    if (value != null) {
      supporting.add(value);
    }
  }
  if (supporting.isEmpty) {
    return MoodDimensionScore(
      definition: definition,
      score: null,
      source: MoodScoreSource.none,
    );
  }
  int sum = 0;
  for (final int value in supporting) {
    sum += value;
  }
  return MoodDimensionScore(
    definition: definition,
    score: sum / supporting.length,
    source: MoodScoreSource.supporting,
  );
}

/// 越界值与 `null` 一律视为「没有值」。
int? _validScore(int? value) {
  if (value == null) {
    return null;
  }
  if (value < moodScoreMin || value > moodScoreMax) {
    return null;
  }
  return value;
}

// =============================================================================
// 走势聚合（B44 / 用户意见 1：日组 3 条线 + 周组 2 条线）
// =============================================================================
// 数据只有一张 `day_log`（`mood_1..mood_8` 按**日**存），没有「周」表，也没有
// 单独的周维度列。所以「周维度」不是另一种存储，而是**同一批日行按周聚合**：
//
//   **周桶 = 该 ISO 周（周一 00:00 起 7 天）；桶内该维度的值 = 这一周内
//   `scoreMoodDimensionsOfDayLog` 已评出分的那几天的算术平均。**
//
// 三条口径都写死在这里（测试 `b44_mood_dimension_agg_test.dart` 钉住）：
// 1. **未评的天不参与分母**（绝不把「没打分」当 0 —— 那会把没记录画成最低分）；
// 2. 整周该维度都没评 ⇒ 该点为 `null`，画图处**断线**；
// 3. 桶按**周一**对齐，与 `learning.dart` 的 `weekStartDay`、`GoalPeriod` 的
//    ISO 周口径一致，避免「同一周在两张表里起点不同」。
//
// 分数口径沿用 [scoreMoodDimensionsOfDayLog]（单维 0..10，即写入页 11 档
// ChoiceChip 的真实落库范围），不在这里做归一化。
// =============================================================================

/// 某个周期的维度 key 列表（顺序同 [moodDimensionDefs]）。
List<String> moodDimensionKeysOf(MoodPeriod period) => <String>[
  for (final MoodDimensionDef definition in moodDimensionDefs)
    if (definition.period == period) definition.key,
];

/// 一条走势曲线上的一个点（一个日桶 / 一个周桶）。
final class MoodDimensionPoint {
  /// 创建一个桶。
  const MoodDimensionPoint({required this.bucket, required this.scores});

  /// 桶的起点：日桶 = `YYYY-MM-DD`；周桶 = 该周**周一**的 `YYYY-MM-DD`。
  final String bucket;

  /// 维度 key → 得分；`null` = 该桶内这个维度未评（画图断线，不补 0）。
  final Map<String, double?> scores;

  /// 取某维度在该桶的得分；未评返回 `null`。
  double? scoreOf(String key) => scores[key];

  /// 该桶是否至少有一个已评维度。
  bool get rated => scores.values.any((double? value) => value != null);
}

/// [date] 所在 ISO 周的周一（`YYYY-MM-DD`）。
///
/// 非法日期抛 [ArgumentError]：这里不沿用「解析层不崩溃」的宽松约定，
/// 因为静默返回原串会让走势桶悄悄错位一周。
String moodWeekStartOf(String date) {
  final DateTime? parsed = parseIsoDate(date);
  if (parsed == null) {
    throw ArgumentError.value(date, 'date', '必须是 YYYY-MM-DD');
  }
  // `DateTime.weekday`：周一 = 1 … 周日 = 7；减掉偏移即回到本周周一。
  return isoDate(
    DateTime(parsed.year, parsed.month, parsed.day - (parsed.weekday - 1)),
  );
}

/// 日维度走势：`[startDate, endDate]` 内**每个日历日**一个桶。
///
/// 没有 `day_log` 行的那天也占一个桶（全 `null`），这样横轴是连续日期，
/// 断线位置与「哪天没记录」严格对齐。
List<MoodDimensionPoint> moodDailyDimensionPoints({
  required Iterable<DayLogData> logs,
  required String startDate,
  required String endDate,
}) {
  final DateTime? start = parseIsoDate(startDate);
  final DateTime? end = parseIsoDate(endDate);
  if (start == null || end == null) {
    throw ArgumentError('startDate / endDate 必须是 YYYY-MM-DD');
  }
  final int span = end.difference(start).inDays;
  if (span < 0) {
    return const <MoodDimensionPoint>[];
  }
  final Map<String, Map<String, double?>> byDate =
      <String, Map<String, double?>>{
        for (final DayLogData log in logs) log.date: _scoresByDimensionKey(log),
      };
  final List<String> keys = moodDimensionKeysOf(MoodPeriod.day);
  final List<MoodDimensionPoint> points = <MoodDimensionPoint>[];
  for (var offset = 0; offset <= span; offset++) {
    final String date = shiftIsoDate(startDate, offset);
    final Map<String, double?>? scored = byDate[date];
    points.add(
      MoodDimensionPoint(
        bucket: date,
        scores: <String, double?>{
          for (final String key in keys) key: scored?[key],
        },
      ),
    );
  }
  return List<MoodDimensionPoint>.unmodifiable(points);
}

/// 周维度走势：`[startDate, endDate]` 覆盖到的**每个 ISO 周**一个桶。
///
/// 聚合口径见本段开头注释：桶内已评分那几天的均值，未评天不进分母，
/// 整周未评 ⇒ `null`（断线）。
List<MoodDimensionPoint> moodWeeklyDimensionPoints({
  required Iterable<DayLogData> logs,
  required String startDate,
  required String endDate,
}) {
  final DateTime? start = parseIsoDate(startDate);
  final DateTime? end = parseIsoDate(endDate);
  if (start == null || end == null) {
    throw ArgumentError('startDate / endDate 必须是 YYYY-MM-DD');
  }
  if (end.isBefore(start)) {
    return const <MoodDimensionPoint>[];
  }
  final Map<String, DayLogData> byDate = <String, DayLogData>{
    for (final DayLogData log in logs) log.date: log,
  };
  final List<String> keys = moodDimensionKeysOf(MoodPeriod.week);
  final String firstWeek = moodWeekStartOf(startDate);
  final String lastWeek = moodWeekStartOf(endDate);

  final List<MoodDimensionPoint> points = <MoodDimensionPoint>[];
  String weekStart = firstWeek;
  while (true) {
    // 一周 7 天逐日取；只把「该维度已评」的日分数累进分子/分母。
    final List<Map<String, double?>> scoredDays = <Map<String, double?>>[
      for (var offset = 0; offset < 7; offset++)
        if (byDate[shiftIsoDate(weekStart, offset)] case final DayLogData log)
          _scoresByDimensionKey(log),
    ];
    final Map<String, double?> scores = <String, double?>{};
    for (final String key in keys) {
      double sum = 0;
      int count = 0;
      for (final Map<String, double?> day in scoredDays) {
        final double? value = day[key];
        if (value == null) {
          continue;
        }
        sum += value;
        count += 1;
      }
      scores[key] = count == 0 ? null : sum / count;
    }
    points.add(MoodDimensionPoint(bucket: weekStart, scores: scores));
    if (weekStart == lastWeek) {
      break;
    }
    weekStart = shiftIsoDate(weekStart, 7);
  }
  return List<MoodDimensionPoint>.unmodifiable(points);
}

/// `day_log` 一行 → 5 个维度的 `{key: score}`（未评为 `null`）。
Map<String, double?> _scoresByDimensionKey(DayLogData row) {
  return <String, double?>{
    for (final MoodDimensionScore score in scoreMoodDimensionsOfDayLog(row))
      score.definition.key: score.score,
  };
}

bool _matchesPeriod(MoodDimensionScore score, MoodPeriod? period) {
  if (!score.rated) {
    return false;
  }
  if (period != null && score.definition.period != period) {
    return false;
  }
  return true;
}