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

import 'package:core_db/core_db.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

/// 移动壳底部导航的稳定 id（顺序 = 界面顺序）。
///
/// 用 ASCII id 而不是中文名，是因为这一串要进 `b58.mobile.ready` 日志行，
/// 设备门禁靠它判「三个屏都起来了」；中文在不同编码的日志管道里容易被转义。
/// 界面上的中文名映射见 `mobile_strings.dart` 的 `mobileNav*`。
const List<String> kMobileTabIds = <String>['today', 'records', 'capture'];

/// 今日计划条目（真实 DB，日期口径 = `todayProvider`，与桌面一致）。
final FutureProvider<List<PlanItemData>> mobileTodayEntriesProvider =
    FutureProvider<List<PlanItemData>>((ref) {
  final String date = ref.watch(todayProvider);
  return ref.watch(repositoriesProvider).planItem.listByDate(date);
});

/// 近 7 天条目流（「记录」tab 的数据源）。
final FutureProvider<List<PlanItemData>> mobileRecentEntriesProvider =
    FutureProvider<List<PlanItemData>>((ref) {
  final String date = ref.watch(todayProvider);
  final DateTime todayDate = DateTime.parse(date);
  final String start = mobileIsoDate(
    todayDate.subtract(const Duration(days: 6)),
  );
  return ref.watch(repositoriesProvider).planItem.listRange(start, date);
});

/// 今日排程习惯（真实 DB）。
final FutureProvider<List<HabitData>> mobileHabitsProvider =
    FutureProvider<List<HabitData>>((ref) {
  final String date = ref.watch(todayProvider);
  return ref.watch(repositoriesProvider).habit.listScheduledFor(date);
});

/// 今日打卡行（真实 DB，Stream：桌面端同一张表的写入也会推过来）。
final StreamProvider<List<HabitCheckinData>> mobileCheckinsProvider =
    StreamProvider<List<HabitCheckinData>>((ref) {
  final String date = ref.watch(todayProvider);
  return ref.watch(repositoriesProvider).habit.watchCheckinsByDate(date);
});

/// `YYYY-MM-DD`（不带时区、不带时间）。
String mobileIsoDate(DateTime date) {
  final String y = date.year.toString().padLeft(4, '0');
  final String m = date.month.toString().padLeft(2, '0');
  final String d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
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