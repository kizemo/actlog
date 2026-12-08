// ignore_for_file: public_member_api_docs
// =============================================================================
// core_data · 习惯打卡「时段重锚」（B46 意见 D-46-f）
// =============================================================================
// 用户原话：「结束时间要和点击打卡的时间一致，默认使用 15 分钟时间长度。
// 当前默认会打卡到 9:00」。
//
// 口径（B46 裁决 D-46-f，**推翻** B44 的「已有行不动时段」）：
//   * 打卡时该习惯当天**已有** `plan_item` 行 ⇒ 把时段重锚成
//     `[打卡分钟 − 15, 打卡分钟]`，与「新建回填行」同一口径；
//   * 用户手排/手改过的时段同样被覆盖 —— 这是用户当轮明确要的行为变更
//     （打卡记录是既成事实，结束时刻就是点击那一刻）；
//   * `checkinMinute = 0` ⇒ 0–1（零长度时段会被网格整条丢弃，顺延 1 分钟）；
//   * 撤销打卡（[decrementCheckinAndBackfill]）只减计数，**不回退时段**。
//
// 判别性：把已有行分支的时段写回原值（B44 行为）⇒ 重锚例与二次打卡例变红；
// 漏掉 `end <= start` 顺延 ⇒ 零点例变红；撤销里顺手回退时段 ⇒ 撤销例变红。
// =============================================================================

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:drift/drift.dart' show QueryRow, Variable;
import 'package:test/test.dart';

const String _device = 'dev-b46-habit-reanchor';

/// 固定日历日（2026-11-09 是周一）。
const String _monday = '2026-11-09';

void main() {
  late FluxLogDatabase db;
  late FluxLogRepositories repos;

  setUp(() {
    db = openInMemoryFluxLogDatabase();
    repos = FluxLogRepositories(db, deviceId: _device);
  });

  tearDown(() async {
    await db.close();
  });

  /// 某习惯某天的未删行（按 `id` 取，`source_type = 'habit'`）。
  Future<List<QueryRow>> habitRows(String habitId, String date) {
    return db
        .customSelect(
          'SELECT id, title, status, is_habit_ref, planned_start, planned_end, '
          'result_note FROM plan_item '
          "WHERE date = ? AND source_type = 'habit' AND source_id = ? "
          'AND deleted_at IS NULL',
          variables: <Variable<Object>>[
            Variable<String>(date),
            Variable<String>(habitId),
          ],
        )
        .get();
  }

  test('已有行再打卡：时段重锚到 [打卡分钟−15, 打卡分钟]，仍是同一行', () async {
    final String habitId = await repos.habit.createHabit(name: '晨跑');
    final String planId = await repos.planItem.createHabitRef(
      date: _monday,
      habitId: habitId,
      title: '晨跑',
      plannedStart: 720,
      plannedEnd: 780,
    );

    // 11:00 打卡 ⇒ 行时段必须变成 10:45–11:00，而不是原来的 12:00–13:00。
    await repos.habit.incrementCheckinAndBackfill(
      habitId: habitId,
      date: _monday,
      checkinMinute: 660,
    );

    final List<QueryRow> rows = await habitRows(habitId, _monday);
    expect(rows, hasLength(1), reason: '已有行不得再插第二条');
    final QueryRow row = rows.single;
    expect(row.read<String>('id'), planId, reason: '复用既有行，不新建');
    expect(row.read<int?>('planned_end'), 660, reason: '结束时刻 = 点击打卡的时刻');
    expect(row.read<int?>('planned_start'), 645);
    expect(
      row.read<int?>('planned_end')! - row.read<int?>('planned_start')!,
      kHabitBackfillSpanMinutes,
      reason: '默认 15 分钟长度',
    );
    expect(row.read<String>('status'), 'done');
    expect(row.read<String>('result_note'), contains('晨跑'));
  });

  test('重锚覆盖用户手改过的时段（本轮明确的行为变更）', () async {
    final String habitId = await repos.habit.createHabit(name: '晨跑');
    await repos.habit.incrementCheckinAndBackfill(
      habitId: habitId,
      date: _monday,
      checkinMinute: 660,
    );
    final String id = (await habitRows(habitId, _monday)).single.read<String>('id');

    // 模拟用户在时间轴上把这条行拖到 13:20–14:20。
    await db.customStatement(
      'UPDATE plan_item SET planned_start = 800, planned_end = 860 WHERE id = ?',
      <Object>[id],
    );

    await repos.habit.incrementCheckinAndBackfill(
      habitId: habitId,
      date: _monday,
      checkinMinute: 900,
    );

    final QueryRow row = (await habitRows(habitId, _monday)).single;
    expect(row.read<int?>('planned_start'), 885, reason: '15:00 打卡 ⇒ 14:45 起');
    expect(row.read<int?>('planned_end'), 900, reason: '结束 = 打卡时刻');
  });

  test('同日二次打卡：时段跟随最新一次打卡，仍只有一行', () async {
    final String habitId = await repos.habit.createHabit(name: '晨跑');
    await repos.habit.incrementCheckinAndBackfill(
      habitId: habitId,
      date: _monday,
      checkinMinute: 660,
    );
    await repos.habit.incrementCheckinAndBackfill(
      habitId: habitId,
      date: _monday,
      checkinMinute: 600,
    );

    final List<QueryRow> rows = await habitRows(habitId, _monday);
    expect(rows, hasLength(1), reason: '一天一条习惯回填行');
    expect(rows.single.read<int?>('planned_start'), 585);
    expect(rows.single.read<int?>('planned_end'), 600);
    expect(
      await repos.habit.checkinCount(habitId: habitId, date: _monday),
      2.0,
    );
  });

  test('没有既有行时：新建行口径不变（15 分钟，is_habit_ref = 1）', () async {
    final String habitId = await repos.habit.createHabit(name: '晨跑');

    await repos.habit.incrementCheckinAndBackfill(
      habitId: habitId,
      date: _monday,
      checkinMinute: 660,
    );

    final QueryRow row = (await habitRows(habitId, _monday)).single;
    expect(row.read<int?>('planned_start'), 645);
    expect(row.read<int?>('planned_end'), 660);
    expect(row.read<int>('is_habit_ref'), 1);
  });

  test('checkinMinute = 0：00:00–00:01，零长度时段不被网格丢弃', () async {
    final String habitId = await repos.habit.createHabit(name: '早起');

    await repos.habit.incrementCheckinAndBackfill(
      habitId: habitId,
      date: _monday,
      checkinMinute: 0,
    );

    final QueryRow row = (await habitRows(habitId, _monday)).single;
    expect(row.read<int?>('planned_start'), 0);
    expect(row.read<int?>('planned_end'), 1, reason: '零长度必须顺延 1 分钟');
  });

  test('撤销打卡：只减计数，不回退已重锚的时段', () async {
    final String habitId = await repos.habit.createHabit(name: '晨跑');
    await repos.habit.incrementCheckinAndBackfill(
      habitId: habitId,
      date: _monday,
      checkinMinute: 660,
    );

    final double left = await repos.habit.decrementCheckinAndBackfill(
      habitId: habitId,
      date: _monday,
    );

    expect(left, 0.0);
    final QueryRow row = (await habitRows(habitId, _monday)).single;
    expect(row.read<int?>('planned_start'), 645, reason: '已回填的行是既成事实');
    expect(row.read<int?>('planned_end'), 660);
    expect(row.read<String>('status'), 'done');
  });
}