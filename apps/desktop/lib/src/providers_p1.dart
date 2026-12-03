import 'package:core_data/core_data.dart';
// `core_db` 与 `core_domain` 都导出叫 `Todo` 的名字（drift 表 vs 实体），
// 本文件只用实体，故把表的那个藏掉。
import 'package:core_db/core_db.dart' hide Todo;
import 'package:core_domain/core_domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// [循环导入，故意保留] `habitManager*Provider` 与 `habitProgressProvider` 的声明
// 仍在 `pages\habit_manager_page.dart`（B43 写集不允许把它们拆出去：`HabitProgress`
// / `HabitProgressQuery` 是页面级类型，搬家会牵动 5 个文件）。而「打卡后统一失效
// 清单」要求这些名字在**一处**被引用，所以本文件反向引用页面文件。
// Dart 的顶层 `final` 是惰性初始化，循环导入不会造成初始化顺序问题。
import 'pages/habit_manager_page.dart';
import 'providers.dart';

/// 昨天（本地时区的日历日）。
final yesterdayProvider = Provider<String>(
  (ref) => previousIsoDate(ref.watch(todayProvider)),
);

/// 昨天的计划条目快照 —— 站会「昨日亮点」「阻塞项」的数据源。
final yesterdayPlanItemsProvider = FutureProvider<List<PlanItemData>>((ref) {
  final date = ref.watch(yesterdayProvider);
  return ref.watch(repositoriesProvider).planItem.listByDate(date);
});

/// 站会三段视图（P1-2）。
///
/// 生成逻辑全在 `core_data` 的 `StandupBuilder` 里（已单测覆盖）；
/// 这里只负责把「今天/昨天的行 + 昨天日志的『做得好』」喂进去。
final standupBriefProvider = FutureProvider<StandupBrief>((ref) async {
  final todayDate = ref.watch(todayProvider);
  final yesterday = ref.watch(yesterdayProvider);
  final repos = ref.watch(repositoriesProvider);

  final todayItems = await ref.watch(planItemsProvider.future);
  final yesterdayItems = await ref.watch(yesterdayPlanItemsProvider.future);
  final yesterdayLog = await repos.dayLog.findByDate(yesterday);

  return StandupBuilder.build(
    input: StandupInput(
      date: todayDate,
      todayItems: todayItems.map(toStandupPlanRow).toList(),
      yesterdayItems: yesterdayItems.map(toStandupPlanRow).toList(),
      yesterdayGoodText: yesterdayLog?.good ?? '',
    ),
  );
});

/// `PlanItemData` → `StandupPlanRow`。
///
/// `carriedOverDays` 恒为 0：`plan_item.moveToDate` 只改 `date`、不保留原始计划日，
/// 所以「顺延 N 天」在 P1 无从计算。等 P3 的排期模型落地后再补真实值。
StandupPlanRow toStandupPlanRow(PlanItemData item) => StandupPlanRow(
  id: item.id,
  title: item.title,
  date: item.date,
  status: PlanStatus.fromCode(item.status) ?? PlanStatus.pending,
  quadrant: Quadrant.fromCode(item.quadrant ?? ''),
  priorityAbc: PriorityAbc.fromCode(item.priorityAbc ?? ''),
  resultNote: item.resultNote,
  carriedOverDays: 0,
);

/// 所选日排程内的习惯（P1-6 的习惯回填行）。
///
/// 数据源是 `selectedDateProvider` 而不是 `todayProvider`：卡带与回填行都跟随
/// 用户当前选中的日期（spec §13.3），「今天」只是所选日的初值。
final habitsForTodayProvider = FutureProvider<List<HabitData>>((ref) {
  final date = ref.watch(selectedDateProvider);
  return ref.watch(repositoriesProvider).habit.listScheduledFor(date);
});

/// 在册（未归档）习惯的完整清单（B43 / C1）。
///
/// 与 [habitsForTodayProvider] **口径不同**，两者不可互换：
/// - [habitsForTodayProvider] = 「所选日排程内」的习惯，随切日变化，
///   只服务时间轴卡带与回填行；
/// - 本 provider = 「全库活跃」习惯，不随切日变化，供右栏习惯清单与
///   习惯管理页的开关式打卡使用 —— 新建的习惯必须立刻出现在这里。
final activeHabitsProvider = FutureProvider<List<HabitData>>(
  (ref) => ref.watch(repositoriesProvider).habit.listActive(),
);

/// 所选日的习惯打卡记录。
///
/// 与 [habitsForTodayProvider] 同口径：切日即切数据，补录过去某天时
/// 勾选状态必须是那一天的，而不是今天的。
final habitCheckinsProvider = StreamProvider<List<HabitCheckinData>>((ref) {
  final date = ref.watch(selectedDateProvider);
  return ref.watch(repositoriesProvider).habit.watchCheckinsByDate(date);
});

/// 待办池：`status='open'` 且未删除的待办，按创建时间升序。
///
/// 池子与日期**无关** —— 它是全局收件箱，切日不该让列表重建。
/// 只有「捞到哪一天」跟随选中日，见 [todoPullTargetDateProvider]。
final todoPoolProvider = FutureProvider<List<Todo>>(
  (ref) => ref.watch(repositoriesProvider).todo.listOpen(),
);

/// 待办池页的列表数据源：`status IN ('open','done')` 且未删除。
///
/// 与 [todoPoolProvider] **并存**，不是替换：右栏时间轴（`todoRailPanel`）
/// 只该看见还没做完的待办，勾完即从右栏消失是它的既有正确行为；
/// 而池子页需要把已完成的行留在表里画出 `✅`。两个消费方口味不同，
/// 就各用各的查询，谁也别为对方改语义。
final todoPoolWithDoneProvider = FutureProvider<List<Todo>>(
  (ref) => ref.watch(repositoriesProvider).todo.listWithDone(),
);

/// 待办池「捞入」的目标日期（= 当前选中日）。
///
/// 单独拆一个 provider，是为了让 `todoPoolProvider` 不因切日而失效：
/// 切日只改落点，不改池子内容。
final todoPullTargetDateProvider = Provider<String>(
  (ref) => ref.watch(selectedDateProvider),
);

/// 当日心态（P1-8）。
///
/// 直接从 `DayLogData` 的 `mood_1..mood_8` 列还原；未打分的维度不出现在 map 里，
/// 与数据库 NULL 语义保持一致（`MoodRules.toColumns` 也不写空维度）。
final moodProvider = Provider.family<MoodSummary, DayLogData>((ref, log) {
  final columns = <String, int?>{
    for (final dimension in MoodDimension.all)
      dimension.column: _moodColumnValue(log, dimension),
  };
  return MoodSummary(
    scores: Map<MoodDimension, int>.unmodifiable(
      MoodRules.fromColumns(columns),
    ),
    failed: log.moodFailed != 0,
    note: log.moodNote,
  );
});

int? _moodColumnValue(DayLogData log, MoodDimension dimension) {
  return switch (dimension) {
    MoodDimension.diligent => log.mood1,
    MoodDimension.fast => log.mood2,
    MoodDimension.keepPromise => log.mood3,
    MoodDimension.finishTask => log.mood4,
    MoodDimension.optimistic => log.mood5,
    MoodDimension.confident => log.mood6,
    MoodDimension.loveAndDedication => log.mood7,
    MoodDimension.noExcuses => log.mood8,
  };
}

/// 近 N 天里某一天的心态点（B43 / C7 心态页曲线）。
class MoodDayPoint {
  /// 创建一天的心态点。
  const MoodDayPoint({required this.date, required this.average});

  /// `YYYY-MM-DD`。
  final String date;

  /// 当天已评维度的均分；`null` = 当天一个维度都没评。
  ///
  /// `null` 与 `0` 语义不同：曲线在 `null` 处**断开**，不做「补零」——
  /// 补零会把「那天没记录」画成「那天心态最低」。
  final double? average;
}

/// 近 [days] 天的心态均分曲线源（B43 / C7）。
///
/// **不造第二个心态数据源**：仍然读 `day_log` 的 `mood_1..mood_8`，
/// 均分口径直接复用 [moodProvider]（单一口径实现处）。
/// 区间用一次 `listRange` 取回，禁止按日 N+1 查询。
///
/// 刷新触发：`day_log` 仓储没有区间流（`watchRange` 不存在，且 `packages\**`
/// 不在本棒写集），所以这里 watch 一次当日 [dayLogProvider] —— 今日页
/// `MoodSection` 一写入，当日行就重放，本 provider 随之整体重算；
/// 否则本次会话里曲线会一直停在打开那一刻的快照。
final moodHistoryProvider =
    FutureProvider.family<List<MoodDayPoint>, int>((ref, days) async {
  if (days <= 0) {
    return const <MoodDayPoint>[];
  }
  final String today = ref.watch(todayProvider);
  ref.watch(dayLogProvider);
  final String start = shiftIsoDate(today, -(days - 1));
  final List<DayLogData> logs = await ref
      .watch(repositoriesProvider)
      .dayLog
      .listRange(start, today);
  final Map<String, DayLogData> byDate = <String, DayLogData>{
    for (final DayLogData log in logs) log.date: log,
  };

  final List<MoodDayPoint> points = <MoodDayPoint>[];
  for (var offset = 0; offset < days; offset++) {
    final String date = shiftIsoDate(start, offset);
    final DayLogData? log = byDate[date];
    if (log == null) {
      points.add(MoodDayPoint(date: date, average: null));
      continue;
    }
    // `moodProvider` 是纯 `Provider.family`（只从 `DayLogData` 列还原分数），
    // 这里用 read 取单一口径即可；响应式交由上面的 `dayLogProvider` 触发。
    final Map<MoodDimension, int> scores =
        ref.read(moodProvider(log)).scores;
    points.add(
      MoodDayPoint(
        date: date,
        average: scores.isEmpty
            ? null
            : scores.values.fold<int>(0, (int a, int b) => a + b) /
                  scores.length,
      ),
    );
  }
  return List<MoodDayPoint>.unmodifiable(points);
});

/// 心态页两组折线的数据（B44 / 用户意见 1）。
///
/// 与 [moodHistoryProvider] **并存**、不互相替代：
/// - [moodHistoryProvider] = 单条「每日均分」线（B43 口径，既有调用方不动）；
/// - 本类 = 按**维度**的 3 + 2 两组线，供心态页分组展示。
///
/// 聚合规则不在 UI 里写：日桶 / 周桶与「未评不进分母、整周未评断线」全部由
/// `packages\core_data\lib\src\mood_dimensions.dart` 的
/// [moodDailyDimensionPoints] / [moodWeeklyDimensionPoints] 决定。
final class MoodDimensionHistory {
  /// 创建两组走势。
  const MoodDimensionHistory({required this.daily, required this.weekly});

  /// 日组：`fulfillment` / `efficiency` / `positiveMind`，逐日一个桶。
  final List<MoodDimensionPoint> daily;

  /// 周组：`selfEfficacy` / `contribution`，逐 ISO 周一个桶。
  final List<MoodDimensionPoint> weekly;
}

/// 近 [days] 天的心态**维度**走势（B44 / 意见 1）。
///
/// 单次 `listRange` 取回区间内的 `day_log` 行，再分别按日、按周聚合成两组点：
/// 周组覆盖的是同一区间**跨到的那几个 ISO 周**（近 30 天 ⇒ 5–6 个周桶），
/// 不另开一个「周数」参数 —— 两张图横轴必须来自同一份数据快照，否则
/// 「今天刚打的周维度分」可能只出现在其中一张图上。
///
/// 刷新触发与 [moodHistoryProvider] 同一套：`day_log` 仓储没有区间流，
/// 这里 watch 一次当日 [dayLogProvider]，今日页一写入就整体重算。
final moodDimensionHistoryProvider =
    FutureProvider.family<MoodDimensionHistory, int>((ref, days) async {
  if (days <= 0) {
    return const MoodDimensionHistory(
      daily: <MoodDimensionPoint>[],
      weekly: <MoodDimensionPoint>[],
    );
  }
  final String today = ref.watch(todayProvider);
  ref.watch(dayLogProvider);
  final String start = shiftIsoDate(today, -(days - 1));
  final List<DayLogData> logs = await ref
      .watch(repositoriesProvider)
      .dayLog
      .listRange(start, today);
  return MoodDimensionHistory(
    daily: moodDailyDimensionPoints(
      logs: logs,
      startDate: start,
      endDate: today,
    ),
    weekly: moodWeeklyDimensionPoints(
      logs: logs,
      startDate: start,
      endDate: today,
    ),
  );
});

/// 习惯打卡写库后的**统一失效清单**（B43 / C1，E4）。
///
/// 三处打卡入口（主区打卡条、右栏单行、`Ctrl+D`）与习惯管理页**都**必须调用本
/// 函数，而不是各抄一份 `ref.invalidate` 列表：只要有一处漏掉某个 provider，
/// 三处显示的分子分母就会漂，而这类漏项在 code review 里几乎不可见。
///
/// 七个 provider 的分工：
/// - [habitProgressProvider]：`N/M` 文案的分子。计数写在 `habit_checkin.value`
///   上，同值更新时 drift 流不必然重推（减到 0 还保留行）⇒ 必须显式失效；
/// - [habitCheckinsProvider]：所选日的打卡行（主区标记 / 卡带勾选态）；
/// - [activeHabitsProvider]：在册习惯清单（右栏与本函数同源）；
/// - [planItemsProvider]：打卡**回填**出来的 `plan_item` 行要立刻出现在方格；
/// - [habitManagerListProvider] / [habitManagerTodayCheckinsProvider] /
///   [habitManagerRangeCheckinsProvider]：习惯管理页的列表、今日打卡行与折线图。
void invalidateHabitCheckinProviders(WidgetRef ref) {
  ref.invalidate(habitProgressProvider);
  ref.invalidate(habitCheckinsProvider);
  ref.invalidate(activeHabitsProvider);
  ref.invalidate(planItemsProvider);
  ref.invalidate(habitManagerListProvider);
  ref.invalidate(habitManagerTodayCheckinsProvider);
  ref.invalidate(habitManagerRangeCheckinsProvider);
}