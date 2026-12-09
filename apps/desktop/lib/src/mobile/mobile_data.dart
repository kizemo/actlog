// =============================================================================
// 移动端数据访问（B58 W1）
// =============================================================================
// 纪律（`docs/b58-w12-brief.md` §2.4）：移动端代码**不 import**
// `window_manager` / `tray_manager` / `desktop_shell.dart`。这里只依赖
//  `core_data` 仓储 + `providers.dart` 的容器（`databaseProvider` /
//  `repositoriesProvider` / `todayProvider`），与桌面同一份数据口径。
//
// 所有页面数据都从**真实数据库**读：没有任何硬编码条目、没有假数据兜底。
// =============================================================================

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart' hide Todo;
import 'package:core_domain/core_domain.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../data/learning_store.dart';
import '../providers.dart';

/// 移动壳底部导航的稳定 id（顺序 = 界面顺序）。
///
/// 用 ASCII id 而不是中文名，是因为这一串要进 `b58.mobile.ready` 日志行，
/// 设备门禁靠它判「几个屏都起来了」；中文在不同编码的日志管道里容易被转义。
/// 界面上的中文名映射见 `mobile_strings.dart` 的 `mobileNav*`。
///
/// B63 W3 把第 2 / 3 位换成 `habits` / `learning`（`records` / `capture`
/// 退出底栏，文件保留、路由仍可达）；B69 W3-C2 在 `todo` 与 `more` 之间插入
/// `sync`（底栏第 6 键，`more` 仍留最右），故为 6 项、`screens=6`。
/// 列表顺序必须与 `mobile_home.dart` 的 `IndexedStack`
/// children、底栏 `_TabSpec` 顺序逐字一致，否则底栏点第 3 项会切到第 4 个屏。
const List<String> kMobileTabIds = <String>[
  'today',
  'habits',
  'learning',
  'todo',
  'sync',
  'more',
];

/// 今日计划条目（真实 DB，日期口径 = `todayProvider`，与桌面一致）。
final FutureProvider<List<PlanItemData>> mobileTodayEntriesProvider =
    FutureProvider<List<PlanItemData>>((ref) {
  final String date = ref.watch(todayProvider);
  return ref.watch(repositoriesProvider).planItem.listByDate(date);
});

/// 记录页区间：`null` = 默认近 30 天（B61 T2）。
///
/// 把「窗口」提到 provider 层，列表与副标题才是同一个真源：区间一变，
/// [mobileHistoryEntriesProvider] 自动重算（真的重新取数，不是本地过滤）。
final StateProvider<MobileDateRange?> mobileRecordsRangeProvider =
    StateProvider<MobileDateRange?>((ref) => null);

/// 记录页的日期区间（ISO `YYYY-MM-DD`，含两端）。
@immutable
class MobileDateRange {
  /// 构造。
  const MobileDateRange({required this.start, required this.end});

  /// 起始日（含）。
  final String start;

  /// 结束日（含）。
  final String end;

  @override
  bool operator ==(Object other) =>
      other is MobileDateRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'MobileDateRange($start..$end)';
}

/// 默认窗口：`today` 往前 29 天到 `today`（含两端 = 30 个日历日）。
///
/// 与 B59 的算法逐字等价：`listRange` 含两端，所以 `today - 29` 起正好 30 天。
MobileDateRange mobileDefaultRange(String today) {
  final DateTime todayDate = DateTime.parse(today);
  return MobileDateRange(
    start: mobileIsoDate(todayDate.subtract(const Duration(days: 29))),
    end: today,
  );
}

/// 是否是合法的日历日 `YYYY-MM-DD`。
///
/// `DateTime.tryParse` 会把 `2026-02-31` 归一化成 3 月 3 日，所以还要回写比对
/// 一次：只有「原样回写得回来」才算合法。
bool mobileIsCalendarDate(String value) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return false;
  final DateTime? parsed = DateTime.tryParse(value);
  if (parsed == null) return false;
  return mobileIsoDate(parsed) == value;
}

/// 记录页条目流（默认近 30 天，可切自定义区间）。
///
/// 默认路径与 B59 完全一致：`today - 29` 到 `today`，逐字不变。
/// 窗口只影响记录页，`mobileTodayEntriesProvider`（今日概览）口径不动。
final FutureProvider<List<PlanItemData>> mobileHistoryEntriesProvider =
    FutureProvider<List<PlanItemData>>((ref) {
  final String date = ref.watch(todayProvider);
  final MobileDateRange range =
      ref.watch(mobileRecordsRangeProvider) ?? mobileDefaultRange(date);
  return ref
      .watch(repositoriesProvider)
      .planItem
      .listRange(range.start, range.end);
});

/// 今日排程习惯（真实 DB）。
final FutureProvider<List<HabitData>> mobileHabitsProvider =
    FutureProvider<List<HabitData>>((ref) {
  final String date = ref.watch(todayProvider);
  return ref.watch(repositoriesProvider).habit.listScheduledFor(date);
});

/// 未归档习惯（「管理习惯」弹层的列表口径，B61 T1）。
///
/// 口径是 `listActive()` 而不是 `listScheduledFor(today)`：管理界面要能改
/// 「今天不排程」的习惯（起算日在未来、或只排在某几个星期几），拿今日排程
/// 当列表会让这些习惯永远没法改。
final FutureProvider<List<HabitData>> mobileActiveHabitsProvider =
    FutureProvider<List<HabitData>>((ref) {
  return ref.watch(repositoriesProvider).habit.listActive();
});

/// 今日打卡行（真实 DB，Stream：桌面端同一张表的写入也会推过来）。
final StreamProvider<List<HabitCheckinData>> mobileCheckinsProvider =
    StreamProvider<List<HabitCheckinData>>((ref) {
  final String date = ref.watch(todayProvider);
  return ref.watch(repositoriesProvider).habit.watchCheckinsByDate(date);
});

/// 待办池是否显示已完成（默认 false = 只看未完成，与桌面池子默认口径一致）。
///
/// 这是一个**界面开关**，不是状态口径：查询条件仍由仓储的
/// `listOpen()` / `listWithDone()` 定义（`status IN ('open','done')` +
/// `deleted_at IS NULL`），这里只决定点哪一个方法。
final StateProvider<bool> mobileTodoShowDoneProvider =
    StateProvider<bool>((ref) => false);

/// 待办池列表（真实 DB）。
///
/// 默认 `listOpen()`（只 `status='open'`）；开关打开后走 `listWithDone()`
/// （`open` + `done`，`cancelled` / `archived` 不出现）。两者排序同为
/// `created_at, id` 升序，换数据源不会让行序跳动。
final FutureProvider<List<Todo>> mobileTodosProvider =
    FutureProvider<List<Todo>>((ref) {
  final bool showDone = ref.watch(mobileTodoShowDoneProvider);
  final repo = ref.watch(repositoriesProvider).todo;
  return showDone ? repo.listWithDone() : repo.listOpen();
});

/// 循环任务规则（真实 DB，Stream：新规则 / 启停会推到界面）。
///
/// 口径是 `watchAll()` 而不是 `watchActive()`：停用的规则也要留在列表里，
/// 否则用户点了「停用」这条规则就从界面上消失，再也点不回「启用」。
final StreamProvider<List<RecurringTaskData>> mobileRecurringRulesProvider =
    StreamProvider<List<RecurringTaskData>>((ref) {
  return ref.watch(repositoriesProvider).recurring.watchAll();
});

/// 学习页的本周日程（真实 DB，Stream）。
///
/// 口径 = `LearningRepository.watchWeek(本周一)`：一次取回整周，
/// 「本周已学分钟」「今日已完成条数」「某计划本周是否学过」都从这一份派生，
/// **不另开 `watchDay`** —— 两条流会互相追尾，且今日只是本周的子集。
final StreamProvider<List<LearningSessionData>> mobileLearningWeekSessionsProvider =
    StreamProvider<List<LearningSessionData>>((ref) {
  final String weekStart = ref.watch(learningWeekStartProvider);
  return ref.watch(learningRepositoryProvider).watchWeek(weekStart);
});

/// 本周已学分钟 = 本周 `status == 'done'` 的日程 `minutes` 之和。
///
/// `minutes` 是**排程时的快照**，分节后续被改不影响历史统计（与仓储同口径）。
int mobileLearningDoneMinutes(List<LearningSessionData> sessions) {
  int total = 0;
  for (final LearningSessionData session in sessions) {
    if (session.status == 'done') total += session.minutes;
  }
  return total;
}

/// 指定日历日已完成的日程条数（今日统计用 `day: today`）。
int mobileLearningDoneCount(
  List<LearningSessionData> sessions, {
  required String day,
}) {
  int total = 0;
  for (final LearningSessionData session in sessions) {
    if (session.status == 'done' && session.day == day) total++;
  }
  return total;
}

/// 某计划本周是否有已完成日程（计划卡的「本周已学 / 未学」标记）。
bool mobileLearningPlanStudiedThisWeek(
  List<LearningSessionData> sessions,
  String planId,
) {
  for (final LearningSessionData session in sessions) {
    if (session.planId == planId && session.status == 'done') return true;
  }
  return false;
}

/// `YYYY-MM-DD`（不带时区、不带时间）。
String mobileIsoDate(DateTime date) {
  final String y = date.year.toString().padLeft(4, '0');
  final String m = date.month.toString().padLeft(2, '0');
  final String d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// 记录页状态筛选的「全部」哨兵值；其余取值直接用 `PlanStatus.code`。
const String kMobileRecordFilterAll = 'all';

/// 记录页的搜索 + 状态筛选（纯函数）。
///
/// 为什么把口径放在数据层：界面只负责把搜索框 / chip 的当前值传进来，
/// 「什么算被选中」由这里定义，就能脱离 widget 直接断言大小写、trim、
/// 空查询与「搜索 + 筛选」叠加的行为。
List<PlanItemData> filterMobileRecords(
  List<PlanItemData> rows, {
  required String query,
  required String statusFilter,
}) {
  final String needle = query.trim().toLowerCase();
  return rows.where((PlanItemData row) {
    if (statusFilter != kMobileRecordFilterAll && row.status != statusFilter) {
      return false;
    }
    if (needle.isEmpty) return true;
    return row.title.toLowerCase().contains(needle) ||
        row.detail.toLowerCase().contains(needle);
  }).toList(growable: false);
}

/// 组装 `b58.mobile.ready=` 契约行（纯函数，便于单测直接断言格式）。
String mobileReadyLine({
  required int screens,
  required List<String> tabs,
  required bool dbOk,
}) =>
    'b58.mobile.ready=OK screens=$screens tabs=${tabs.join(',')} '
    'db=${dbOk ? 'ok' : 'err'}';

/// 真跑一次 DB 读，再按结果给出契约行。
///
/// 为什么真读一次而不是信 `databaseProvider` 已初始化：`db=ok` 的语义是
/// 「应用已经能从库里取到数据」，只有 `listByDate` 成功返回才算数；建库本身
/// 在 `main.dart` 里已经做过一轮自证，但那证明不了仓储这条链路。
Future<String> probeMobileReadyLine({
  required int screens,
  required List<String> tabs,
  required Future<void> Function() dbCheck,
}) async {
  bool ok = false;
  try {
    await dbCheck();
    ok = true;
  } on Object {
    ok = false;
  }
  return mobileReadyLine(screens: screens, tabs: tabs, dbOk: ok);
}

// =============================================================================
// 移动端复盘数据层（B63 W5）
// =============================================================================
// 两段复盘的数据口径都在这里，移动端与桌面**同库同口径**：
//
//  * 晚复盘 → `mobileDayLogProvider`：当日 `day_log` 行（先幂等补建再读）。
//    日期口径是 `todayProvider`（**只写今天**）。桌面那份 `dayLogProvider`
//    （`providers.dart:46`）挂在 `selectedDateProvider`（可切日期）上，
//    移动端**不复用**它、也**不引入**任何可切日期的入口。
//
//  * 晨定计划 → `mobileStandupBriefProvider`：三段（昨日亮点 / 今日优先 / 阻塞项）
//    的取舍与排序**全部**由 `core_data` 的 `StandupBuilder` 决定 —— 与桌面
//    同一实现（`providers_p1.dart:31`），口径不会分叉。本文件只做
//    「把今天的行和昨天的行喂进去」的纯数据搬运，**不复刻任何业务判断**。
// =============================================================================

/// 昨天（移动端口径，`todayProvider` 的前一天）。
///
/// 桌面有同名 provider（`providers_p1.dart:17`），但那份属于桌面站会链路；
/// 移动端自己持有一份，避免移动壳 import 桌面 provider 文件。
final Provider<String> mobileYesterdayProvider = Provider<String>(
  (ref) => previousIsoDate(ref.watch(todayProvider)),
);

/// 移动端的当日日志（Stream）。
///
/// 与桌面的 `dayLogProvider`（`providers.dart:46`）**同机制、不同日期口径**：
/// 桌面那份挂在可切日期的 `selectedDateProvider` 上，移动端只写今天 ⇒ 挂
/// `todayProvider`。
///
/// 读取前先 `ensureByDate(today)` **幂等补建**当日行（既有则原样返回，
/// 不写库也不写 oplog）—— 复盘段因此永远有一行可写，不会因为「今天还没
/// 开过日志」而写不进去。
final StreamProvider<DayLogData?> mobileDayLogProvider =
    StreamProvider<DayLogData?>((ref) async* {
      final String date = ref.watch(todayProvider);
      final DayLogRepository repo = ref.watch(repositoriesProvider).dayLog;
      await repo.ensureByDate(date);
      yield* repo.watchByDate(date);
    });

/// 昨日的计划条目（站会「昨日亮点」「阻塞项」的数据源）。
final FutureProvider<List<PlanItemData>> mobileYesterdayEntriesProvider =
    FutureProvider<List<PlanItemData>>((ref) {
      final String date = ref.watch(mobileYesterdayProvider);
      return ref.watch(repositoriesProvider).planItem.listByDate(date);
    });

/// 移动端站会三段（晨定计划）。
///
/// 三段的取舍与排序全在 `core_data` 的 `StandupBuilder` 里（已被该包单测覆盖），
/// 这里只负责把「今天/昨天的行 + 昨天日志的『做得好』」喂进去 ——
/// 与桌面 `providers_p1.dart:31` 同机制。
final FutureProvider<StandupBrief> mobileStandupBriefProvider =
    FutureProvider<StandupBrief>((ref) async {
      final String todayDate = ref.watch(todayProvider);
      final String yesterday = ref.watch(mobileYesterdayProvider);
      final FluxLogRepositories repos = ref.watch(repositoriesProvider);

      final List<PlanItemData> todayItems =
          await ref.watch(mobileTodayEntriesProvider.future);
      final List<PlanItemData> yesterdayItems =
          await ref.watch(mobileYesterdayEntriesProvider.future);
      final DayLogData? yesterdayLog = await repos.dayLog.findByDate(yesterday);

      return StandupBuilder.build(
        input: StandupInput(
          date: todayDate,
          todayItems: todayItems.map(mobileToStandupPlanRow).toList(),
          yesterdayItems: yesterdayItems.map(mobileToStandupPlanRow).toList(),
          yesterdayGoodText: yesterdayLog?.good ?? '',
        ),
      );
    });

/// `PlanItemData` → `StandupPlanRow`（移动端口）。
///
/// 与桌面 `providers_p1.dart:54-63` **逐字同义**（含 `carriedOverDays: 0`：
/// `plan_item.moveToDate` 只改 `date`、不保留原始计划日，所以「顺延 N 天」
/// 在 P1 的排期模型里无从计算）。
///
/// 这是**纯数据搬运，不是业务口径**：哪条算亮点 / 优先 / 阻塞由
/// `core_data` 的 `StandupBuilder` 决定，两端共用同一实现，口径不会分叉。
StandupPlanRow mobileToStandupPlanRow(PlanItemData item) => StandupPlanRow(
  id: item.id,
  title: item.title,
  date: item.date,
  status: PlanStatus.fromCode(item.status) ?? PlanStatus.pending,
  quadrant: Quadrant.fromCode(item.quadrant ?? ''),
  priorityAbc: PriorityAbc.fromCode(item.priorityAbc ?? ''),
  resultNote: item.resultNote,
  carriedOverDays: 0,
);