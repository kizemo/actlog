// ignore_for_file: public_member_api_docs
// =============================================================================
// core_data · 打卡回填时段（B44 意见 2）
// =============================================================================
// 口径（B44 裁决 C3；B46 意见 D-46-f 起「已有行」口径已变更）：
//   * 新建回填行 ⇒ `planned_end` = 打卡时刻（当日分钟数），
//     `planned_start` = 打卡时刻 − [kHabitBackfillSpanMinutes]（下限钳 0）；
//   * 已有行 ⇒ 时段**同样重锚**成 `[打卡分钟 − 15, 打卡分钟]`，
//     再刷新 `status / result_note / done_at`
//     （B46 推翻了 B44 的「不动用户排的时段」，理由见 `b46-plan.md` §2 D-46-f）；
//   * 调用方不传 `checkinMinute` ⇒ 用本机当前时刻折算（生产路径）。
//
// 判别性：把时段改回固定 540–570、或让已有行分支保留旧时段、
// 或忽略 clamp 下限，都会让至少一条变红。
// =============================================================================

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:drift/drift.dart' show QueryRow, Variable;
import 'package:test/test.dart';

const String _device = 'dev-b44-habit-backfill-time';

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

  Future<QueryRow> rowById(String id) {
    return db
        .customSelect(
          'SELECT id, planned_start, planned_end, status, result_note '
          'FROM plan_item WHERE id = ?',
          variables: <Variable<Object>>[Variable<String>(id)],
        )
        .getSingle();
  }

  Future<String> habitRowId(String habitId, String date) async {
    final QueryRow row = await db
        .customSelect(
          'SELECT id FROM plan_item '
          "WHERE date = ? AND source_type = 'habit' AND source_id = ?",
          variables: <Variable<Object>>[
            Variable<String>(date),
            Variable<String>(habitId),
          ],
        )
        .getSingle();
    return row.read<String>('id');
  }

  test('新建回填行：结束于打卡时刻，开始 = 打卡时刻 − 15 分钟', () async {
    final String habitId = await repos.habit.createHabit(name: '晨跑');

    await repos.habit.incrementCheckinAndBackfill(
      habitId: habitId,
      date: _monday,
      checkinMinute: 660, // 11:00
    );

    final QueryRow row = await rowById(await habitRowId(habitId, _monday));
    expect(row.read<int?>('planned_end'), 660);
    expect(row.read<int?>('planned_start'), 645);
    expect(
      row.read<int?>('planned_end')! - row.read<int?>('planned_start')!,
      kHabitBackfillSpanMinutes,
    );
    expect(kHabitBackfillSpanMinutes, 15);
  });

  test('凌晨打卡：开始时刻钳到 0，不会变成负数', () async {
    final String habitId = await repos.habit.createHabit(name: '早起');

    await repos.habit.incrementCheckinAndBackfill(
      habitId: habitId,
      date: _monday,
      checkinMinute: 7,
    );

    final QueryRow row = await rowById(await habitRowId(habitId, _monday));
    expect(row.read<int?>('planned_start'), 0);
    expect(row.read<int?>('planned_end'), 7);
  });

  // 契约变更（B46 意见 D-46-f）：用户原话「结束时间要和点击打卡的时间一致，
  // 默认使用 15 分钟时间长度」。故已有行（含用户手改过的时段）在打卡时
  // 一律重锚，B44 的「原样保留」断言已被本轮判定推翻。
  test('用户改过时段后再打卡：时段重锚到打卡时刻', () async {
    final String habitId = await repos.habit.createHabit(name: '晨跑');
    await repos.habit.incrementCheckinAndBackfill(
      habitId: habitId,
      date: _monday,
      checkinMinute: 660,
    );
    final String id = await habitRowId(habitId, _monday);

    // 模拟用户在时间轴上把这条回填行拖到 13:20–14:20。
    await db.customStatement(
      'UPDATE plan_item SET planned_start = 800, planned_end = 860 WHERE id = ?',
      <Object>[id],
    );

    await repos.habit.incrementCheckinAndBackfill(
      habitId: habitId,
      date: _monday,
      checkinMinute: 900,
    );

    final QueryRow row = await rowById(id);
    expect(row.read<int?>('planned_start'), 885, reason: '15:00 打卡 ⇒ 14:45 起');
    expect(row.read<int?>('planned_end'), 900, reason: '结束时刻 = 点击打卡的时刻');
    expect(
      row.read<int?>('planned_end')! - row.read<int?>('planned_start')!,
      kHabitBackfillSpanMinutes,
      reason: '默认 15 分钟长度',
    );
    expect(row.read<String>('status'), 'done');
    expect(row.read<String>('result_note'), contains('晨跑'));
  });

  test('不传 checkinMinute：用本机当前时刻折算当日分钟', () async {
    final String habitId = await repos.habit.createHabit(name: '晨跑');
    final DateTime now = DateTime.now();
    final String today = '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';

    await repos.habit.incrementCheckinAndBackfill(
      habitId: habitId,
      date: today,
    );
    final DateTime after = DateTime.now();

    final QueryRow row = await rowById(await habitRowId(habitId, today));
    final int end = row.read<int?>('planned_end')!;
    final int start = row.read<int?>('planned_start')!;
    expect((end - (now.hour * 60 + now.minute)).abs(), lessThanOrEqualTo(1));
    // 窗口感知期望：m < span 时实现把 start 钳到 0（m=0 再补 1 分钟避免零长度），
    // 故时长 f(m) = max(1, min(kHabitBackfillSpanMinutes, m))，只有 m >= span 才是满窗。
    final int mBefore = now.hour * 60 + now.minute;
    final int mAfter = after.hour * 60 + after.minute;
    int spanOf(int minute) {
      final int capped = minute < kHabitBackfillSpanMinutes
          ? minute
          : kHabitBackfillSpanMinutes;
      return capped < 1 ? 1 : capped;
    }

    if (mAfter < mBefore) {
      // 调用恰好跨过 00:00：实现取到的分钟数只可能是调用前或调用后那一侧。
      expect(<int>{spanOf(mBefore), spanOf(mAfter)}, contains(end - start));
    } else {
      // f 单调不减，且实现取到的分钟数必落在 [mBefore, mAfter] 内。
      expect(end - start, inInclusiveRange(spanOf(mBefore), spanOf(mAfter)));
    }
    expect(start, greaterThanOrEqualTo(0));
  });

  test('createScheduled · originRef 落库；不传则为 null', () async {
    final String withRef = await repos.planItem.createScheduled(
      date: _monday,
      title: '循环任务',
      plannedStart: 600,
      plannedEnd: 660,
      sourceId: 'task-1',
      originRef: 'recurring:task-1',
    );
    expect((await rowById(withRef)).read<int?>('planned_start'), 600);
    final QueryRow refRow = await db
        .customSelect(
          'SELECT origin_ref FROM plan_item WHERE id = ?',
          variables: <Variable<Object>>[Variable<String>(withRef)],
        )
        .getSingle();
    expect(refRow.read<String?>('origin_ref'), 'recurring:task-1');

    final String plain = await repos.planItem.createScheduled(
      date: _monday,
      title: '手工条目',
      plannedStart: 600,
      plannedEnd: 660,
    );
    final QueryRow plainRow = await db
        .customSelect(
          'SELECT origin_ref FROM plan_item WHERE id = ?',
          variables: <Variable<Object>>[Variable<String>(plain)],
        )
        .getSingle();
    expect(plainRow.read<String?>('origin_ref'), isNull);
  });
}