// =============================================================================
// 移动时间轴 · 域规则薄封装（B63 W1）
// =============================================================================
// 这一层**只做转发与展示层换算**，绝不复制域策略：
//   · 回填判定 → `slot_state.isBackfill`（桌面 today_page / DayGrid 同一函数）；
//   · 四态派生 → `slot_state.gridEntriesOf` / `slotKindOf`；
//   · 回填窗口跨度 → `core_data.kHabitBackfillSpanMinutes`（B44 口径）。
//
// 为什么需要这一层：移动端要回答「这一次点按会写成什么」，而调用点若各自
// 散着写 `date.compareTo(today)`，就会和桌面慢慢漂成两套口径。把它收成纯
// 函数还有第二个好处 —— widget 测试可以直接喂好/坏样本，不依赖数据库。
// =============================================================================

import 'dart:math' as math;

import 'package:core_data/core_data.dart';

import '../widgets/timeline/slot_state.dart';

/// 移动端固定窗口：与桌面 `DayWindow` 默认值同口径（`06:00–24:00`，整点界）。
///
/// 桌面窗口可由设置页改成别的整点档；移动端 P1 先固定默认档（设置入口在
/// P5 再谈），但用的是同一个 [DayWindow] 类型与同一套几何函数，不是另造一套。
const DayWindow kMobileDayWindow =
    DayWindow(startHour: kGridStartHour, endHour: kGridEndHour);

/// B44 回填窗口跨度：`max(1, min(kHabitBackfillSpanMinutes, minute))`。
///
/// 与 `packages/core_data/test/b44_habit_backfill_time_test.dart` 的 `spanOf`
/// 逐字同式：[minute] 为 0 时保底 1 分钟，避免零长度窗口。
///
/// 注意 `kHabitBackfillSpanMinutes == kSlotMinutes == 15`：在可见区
/// `06:00–24:00` 里本函数恒返回 15，也就是「一个格」。这不是巧合，而是
/// 移动端可以直接用「一格」当默认时长、同时仍然受 B44 窗口约束的原因。
int mobileBackfillSpan(int minute) =>
    math.max(1, math.min(kHabitBackfillSpanMinutes, minute));

/// 该时段是否属于「回填」（已经过去）。
///
/// 直接转发 [isBackfill]，移动端不另写一份日期 / 分钟比较。
bool mobileIsBackfill({
  required String date,
  required int startMinute,
  required String todayIso,
  required int nowMinute,
}) =>
    isBackfill(
      date: date,
      plannedStart: startMinute,
      todayIso: todayIso,
      nowMinute: nowMinute,
    );

/// 一次「点空位」会写成什么。
enum MobileSlotIntent {
  /// 已过去的时段：保存即算已完成（回填，需求「回填默认打勾」）。
  backfill,

  /// 尚未到来的时段：保存为待办（预排），稍后再打勾。
  planned,
}

/// 点按某个空时段时的写入意图。
///
/// §H-1「未来日只可预排」不在这里另判：`date > todayIso` 时 [isBackfill]
/// 恒为 false，于是本函数恒返回 [MobileSlotIntent.planned]，一处口径。
MobileSlotIntent mobileSlotIntentOf({
  required String date,
  required int startMinute,
  required String todayIso,
  required int nowMinute,
}) =>
    mobileIsBackfill(
      date: date,
      startMinute: startMinute,
      todayIso: todayIso,
      nowMinute: nowMinute,
    )
        ? MobileSlotIntent.backfill
        : MobileSlotIntent.planned;

/// 新建条目的默认结束分钟。
///
/// 回填最多只认领 B44 的回填窗口（[mobileBackfillSpan]），预排用一格
/// （[kSlotMinutes]）。两者在可见区恒为 15，但**来源不同**：前者受 B44 窗口
/// 封顶，后者是网格粒度。将来若把网格改成 5 分钟一列，回填仍会被 B44 的
/// 15 分钟压住 —— 这正是「同口径」该有的行为。
int mobileDefaultEndMinute({
  required int startMinute,
  required MobileSlotIntent intent,
  DayWindow window = kMobileDayWindow,
}) {
  final int span = intent == MobileSlotIntent.backfill
      ? mobileBackfillSpan(startMinute)
      : kSlotMinutes;
  final int end = startMinute + span;
  return end > window.endMinute ? window.endMinute : end;
}