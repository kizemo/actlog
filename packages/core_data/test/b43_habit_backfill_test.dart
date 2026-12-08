// ignore_for_file: public_member_api_docs
// =============================================================================
// core_data · 打卡与「当日计划回填」（B43 · Worker A）
// =============================================================================
// `incrementCheckinAndBackfill` 把两件事绑成一个事务：
//   1. habit_checkin 计数 +1（复用 B42 的 incrementCheckin）；
//   2. 当日 plan_item 回填：没有就新建一条 done 的 habit 来源行，有就更新它。
//
// 这些行为错了都不会抛异常，只会**静默错账**，所以每条都单独钉住：
//   * 首次打卡 ⇒ 计数 1 + 新建回填行（B44 起时段以打卡时刻为结束、
//     向前 15 分钟，is_habit_ref=1）；
//   * 同日再打卡 ⇒ 计数 2，回填行**仍是同一行**（幂等，不新建）；
//   * 当日已有习惯计划条目 ⇒ 只置 done 并把时段重锚到打卡时刻
//     （B46 意见 D-46-f），**不新建**；
//   * decrement 只减计数，**不回退**已回填的行；
//   * 习惯不存在 ⇒ 抛 StateError，且事务回滚后**没有孤儿打卡行**。
//
// 判别性：撤掉 `incrementCheckinAndBackfill` 的实现（让两个动作各写各的、
// 或永远新建回填行、或先写计数再查习惯）都会让上面至少一条变红。
// =============================================================================

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:drift/drift.dart' show QueryRow, Variable;
import 'package:test/test.dart';

const String _device = 'dev-b43-habit-backfill';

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

  /// 某习惯某天的 `plan_item` 行（`source_type = 'habit'`，**不含墓碑过滤**）。
  ///
  /// 用裸 SQL 读列而不是生成的数据类：断言要看的就是库里的真实列值。
  Future<List<QueryRow>> planRows(String habitId, String date) {
    return db
        .customSelect(
          'SELECT id, title, status, is_habit_ref, planned_start, planned_end, '
          'result_note, deleted_at FROM plan_item '
          "WHERE date = ? AND source_type = 'habit' AND source_id = ?",
          variables: <Variable<Object>>[
            Variable<String>(date),
            Variable<String>(habitId),
          ],
        )
        .get();
  }

  group('incrementCheckinAndBackfill · 计数 + 回填同事务', () {
    test('首次打卡：计数 1，并新建一条 done 的回填行（时段 = 打卡时刻前 15 分钟）', () async {
      final String habitId = await repos.habit.createHabit(name: '晨跑');

      // 11:00 打卡 ⇒ 回填行 10:45–11:00。
      final double count = await repos.habit.incrementCheckinAndBackfill(
        habitId: habitId,
        date: _monday,
        checkinMinute: 660,
      );

      expect(count, 1.0);
      expect(
        await repos.habit.checkinCount(habitId: habitId, date: _monday),
        1.0,
      );

      final List<QueryRow> rows = await planRows(habitId, _monday);
      expect(rows.length, 1, reason: '首次打卡应当回填出恰好一行');
      final QueryRow row = rows.single;
      expect(row.read<String>('title'), '晨跑');
      expect(row.read<String>('status'), 'done');
      expect(row.read<int>('is_habit_ref'), 1);
      expect(row.read<int?>('planned_start'), 645);
      expect(row.read<int?>('planned_end'), 660);
      expect(row.read<String>('result_note'), contains('晨跑'));
      expect(row.read<int?>('deleted_at'), isNull);
    });

    test('同日再打一次：计数 2，回填行仍是同一行（不新建）', () async {
      final String habitId = await repos.habit.createHabit(name: '晨跑');
      await repos.habit.incrementCheckinAndBackfill(
        habitId: habitId,
        date: _monday,
      );
      final String firstId = (await planRows(
        habitId,
        _monday,
      )).single.read<String>('id');

      final double second = await repos.habit.incrementCheckinAndBackfill(
        habitId: habitId,
        date: _monday,
      );

      expect(second, 2.0);
      final List<QueryRow> rows = await planRows(habitId, _monday);
      expect(rows.length, 1, reason: '回填必须幂等：一天只有一条习惯行');
      expect(rows.single.read<String>('id'), firstId);
      expect(
        await repos.habit.checkinCount(habitId: habitId, date: _monday),
        2.0,
      );
    });

    // 契约变更（B46 意见 D-46-f）：用户原话「结束时间要和点击打卡的时间一致」。
    // 已有条目同样重锚，B44 的「不改用户排的时段」断言已被本轮判定推翻。
    test('当日已有习惯计划条目：置 done 并把时段重锚到打卡时刻，不新建', () async {
      final String habitId = await repos.habit.createHabit(name: '晨跑');
      final String planId = await repos.planItem.createHabitRef(
        date: _monday,
        habitId: habitId,
        title: '晨跑',
        plannedStart: 720,
        plannedEnd: 780,
      );

      // 12:00 打卡 ⇒ 行时段必须变成 11:45–12:00，而不是用户排的 12:00–13:00。
      await repos.habit.incrementCheckinAndBackfill(
        habitId: habitId,
        date: _monday,
        checkinMinute: 720,
      );

      final List<QueryRow> rows = await planRows(habitId, _monday);
      expect(rows.length, 1, reason: '已有条目时不得再插一条');
      final QueryRow row = rows.single;
      expect(row.read<String>('id'), planId);
      expect(row.read<String>('status'), 'done');
      expect(row.read<int?>('planned_start'), 705);
      expect(row.read<int?>('planned_end'), 720);
      expect(row.read<String>('result_note'), contains('晨跑'));
    });
  });

  group('decrementCheckinAndBackfill · 只减计数', () {
    test('减一次后计数回 1，回填行仍在且仍是 done', () async {
      final String habitId = await repos.habit.createHabit(name: '晨跑');
      await repos.habit.incrementCheckinAndBackfill(
        habitId: habitId,
        date: _monday,
      );
      await repos.habit.incrementCheckinAndBackfill(
        habitId: habitId,
        date: _monday,
      );

      final double left = await repos.habit.decrementCheckinAndBackfill(
        habitId: habitId,
        date: _monday,
      );

      expect(left, 1.0);
      final List<QueryRow> rows = await planRows(habitId, _monday);
      expect(rows.length, 1, reason: '减计数不回退也不新建回填行');
      expect(rows.single.read<String>('status'), 'done');
      expect(rows.single.read<int?>('deleted_at'), isNull);
    });

    test('同日无活行时返回 0 且不写库（不造行、不建回填行）', () async {
      final String habitId = await repos.habit.createHabit(name: '晨跑');

      final double left = await repos.habit.decrementCheckinAndBackfill(
        habitId: habitId,
        date: _monday,
      );

      expect(left, 0.0);
      expect(await planRows(habitId, _monday), isEmpty);
      expect(
        await repos.habit.checkinCount(habitId: habitId, date: _monday),
        0.0,
      );
    });
  });

  group('事务边界', () {
    test('习惯不存在：抛 StateError，且不留下孤儿打卡行', () async {
      await expectLater(
        repos.habit.incrementCheckinAndBackfill(
          habitId: 'no-such-habit',
          date: _monday,
        ),
        throwsA(isA<StateError>()),
      );

      final QueryRow row = await db
          .customSelect('SELECT COUNT(*) AS c FROM habit_checkin')
          .getSingle();
      expect(row.read<int>('c'), 0, reason: '整批回滚：不能只写进计数');
    });
  });
}