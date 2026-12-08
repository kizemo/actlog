// ignore_for_file: public_member_api_docs
// =============================================================================
// core_data · 习惯打卡「同日多次计数」（B42 · Worker A）
// =============================================================================
// 复用 habit_checkin.value（REAL）承载「同一习惯同一天已打卡次数」，供 B2 的
// 打卡进度 M/N 与图谱使用。这些行为错了都不会抛异常，只会**静默偏一位**：
//   1. increment 首次 = 1，连续两次 = 2，且始终只有一行；
//   2. increment 保留既有 status / note，不把用户备注抹掉；
//   3. 撤销后 increment 走 upsert 复活墓碑：行 id 稳定、value 回 1；
//   4. decrement 无活行返回 0 且**不写库**（不造行、不复活墓碑）；
//   5. decrement 下限 0：到 0 保留行、已在下限再减不空转写库；
//   6. checkinCount 只看活行，墓碑 / 无行都是 0；
//   7. checkinCountInRange 闭区间求和、排除区间外与墓碑、from > to 返回 0。
// =============================================================================

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
// drift 只为 `&` 组合 where 条件；它的 isNull / isNotNull 与 test 的 matcher 同名。
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:test/test.dart';

const String _device = 'dev-b42-checkin-count';

/// 固定的日历日：2026-11-09 是周一，2026-11-15 是同一周的周日。
const String _monday = '2026-11-09';
const String _sunday = '2026-11-15';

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

  /// 某习惯某天的打卡行数（**含墓碑**）—— 用来钉住「只有一行」。
  Future<int> rawCheckinRowCount(String habitId, String date) async {
    final List<HabitCheckinData> rows = await (db.select(db.habitCheckin)
          ..where((t) => t.habitId.equals(habitId) & t.date.equals(date)))
        .get();
    return rows.length;
  }

  /// 某习惯某天的原始行（**含墓碑**）；不该有行时返回 null。
  Future<HabitCheckinData?> rawCheckin(String habitId, String date) {
    return (db.select(db.habitCheckin)
          ..where((t) => t.habitId.equals(habitId) & t.date.equals(date)))
        .getSingleOrNull();
  }

  /// habit_checkin 落账条数 —— 用来断言「没有空转写库」。
  Future<int> checkinOplogCount() async {
    final List<OplogData> all = await db.select(db.oplog).get();
    return all
        .where((OplogData o) => o.entityTable == 'habit_checkin')
        .length;
  }

  group('incrementCheckin · 同日累加', () {
    test('首次打卡建行，返回 1 且 status=done', () async {
      final String habitId = await repos.habit.createHabit(name: '喝水');

      final double first = await repos.habit.incrementCheckin(
        habitId: habitId,
        date: _monday,
      );

      expect(first, 1.0);
      final HabitCheckinData? row = await rawCheckin(habitId, _monday);
      expect(row, isNotNull);
      expect(row!.value, 1.0);
      expect(row.status, CheckinStatus.done.code);
      expect(row.deletedAt, isNull);
      expect(await rawCheckinRowCount(habitId, _monday), 1);
      expect(await repos.habit.checkinCount(habitId: habitId, date: _monday),
          1.0);
    });

    test('连续两次 = 2，且同一习惯同一天仍只有一行', () async {
      final String habitId = await repos.habit.createHabit(name: '喝水');

      final double a = await repos.habit.incrementCheckin(
        habitId: habitId,
        date: _monday,
      );
      final double b = await repos.habit.incrementCheckin(
        habitId: habitId,
        date: _monday,
      );

      expect(a, 1.0);
      expect(b, 2.0);
      expect(await rawCheckinRowCount(habitId, _monday), 1);
      expect(await repos.habit.checkinCount(habitId: habitId, date: _monday),
          2.0);
    });

    test('累加保留既有 status 与 note，只改 value', () async {
      final String habitId = await repos.habit.createHabit(name: '喝水');
      await repos.habit.upsertCheckin(
        habitId: habitId,
        date: _monday,
        status: CheckinStatus.skip,
        value: 1,
        note: '太忙只做了一半',
      );

      final double next = await repos.habit.incrementCheckin(
        habitId: habitId,
        date: _monday,
      );

      expect(next, 2.0);
      final HabitCheckinData? row = await rawCheckin(habitId, _monday);
      expect(row!.value, 2.0);
      expect(row.status, CheckinStatus.skip.code, reason: '不能把 skip 改成 done');
      expect(row.note, '太忙只做了一半', reason: '不能把用户备注抹掉');
    });

    test('在既有非 1 计数上继续累加（与 upsertCheckin 混用）', () async {
      final String habitId = await repos.habit.createHabit(name: '喝水');
      await repos.habit.upsertCheckin(
        habitId: habitId,
        date: _monday,
        value: 3,
      );

      final double next = await repos.habit.incrementCheckin(
        habitId: habitId,
        date: _monday,
      );

      expect(next, 4.0);
      expect(await repos.habit.checkinCount(habitId: habitId, date: _monday),
          4.0);
    });

    test('撤销（墓碑）后累加会复活同一行：id 稳定、value 回 1', () async {
      final String habitId = await repos.habit.createHabit(name: '喝水');
      final String checkinId = await repos.habit.upsertCheckin(
        habitId: habitId,
        date: _monday,
        value: 2,
        note: '旧备注',
      );
      await repos.habit.deleteCheckin(checkinId);

      // 撤销后计数归零（只看活行）。
      expect(await repos.habit.checkinCount(habitId: habitId, date: _monday),
          0.0);

      final double revived = await repos.habit.incrementCheckin(
        habitId: habitId,
        date: _monday,
      );

      expect(revived, 1.0);
      final HabitCheckinData? row = await rawCheckin(habitId, _monday);
      expect(row, isNotNull);
      expect(row!.id, checkinId, reason: '唯一约束占着槽位，必须复活同一行');
      expect(row.deletedAt, isNull);
      expect(row.value, 1.0);
      expect(await rawCheckinRowCount(habitId, _monday), 1);
    });

    test('日期非法当场抛 ArgumentError', () async {
      final String habitId = await repos.habit.createHabit(name: '喝水');

      expect(
        () => repos.habit.incrementCheckin(habitId: habitId, date: '2026-02-30'),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('decrementCheckin · 同日回退（下限 0）', () {
    test('没有活行时返回 0，且不写库、不造行', () async {
      final String habitId = await repos.habit.createHabit(name: '喝水');

      final double n = await repos.habit.decrementCheckin(
        habitId: habitId,
        date: _monday,
      );

      expect(n, 0.0);
      expect(await rawCheckin(habitId, _monday), isNull, reason: '不能凭空造行');
      expect(await checkinOplogCount(), 0, reason: '不能空转落账');
    });

    test('3 → 2 → 1 → 0 逐次回退', () async {
      final String habitId = await repos.habit.createHabit(name: '喝水');
      await repos.habit.upsertCheckin(
        habitId: habitId,
        date: _monday,
        value: 3,
      );

      expect(
          await repos.habit.decrementCheckin(habitId: habitId, date: _monday),
          2.0);
      expect(
          await repos.habit.decrementCheckin(habitId: habitId, date: _monday),
          1.0);
      expect(
          await repos.habit.decrementCheckin(habitId: habitId, date: _monday),
          0.0);
      expect(await repos.habit.checkinCount(habitId: habitId, date: _monday),
          0.0);
    });

    test('减到 0 保留行：行还在、status / note 不动', () async {
      final String habitId = await repos.habit.createHabit(name: '喝水');
      final String checkinId = await repos.habit.upsertCheckin(
        habitId: habitId,
        date: _monday,
        status: CheckinStatus.skip,
        value: 1,
        note: '留一句备注',
      );

      final double n = await repos.habit.decrementCheckin(
        habitId: habitId,
        date: _monday,
      );

      expect(n, 0.0);
      final HabitCheckinData? row = await rawCheckin(habitId, _monday);
      expect(row, isNotNull, reason: '计数归零 ≠ 撤销打卡，不能软删');
      expect(row!.id, checkinId);
      expect(row.deletedAt, isNull);
      expect(row.value, 0.0);
      expect(row.status, CheckinStatus.skip.code);
      expect(row.note, '留一句备注');
    });

    test('已在下限（0）再减返回 0，且不空转写库（rev 不变）', () async {
      final String habitId = await repos.habit.createHabit(name: '喝水');
      await repos.habit.upsertCheckin(
        habitId: habitId,
        date: _monday,
        value: 0,
      );
      final HabitCheckinData before = (await rawCheckin(habitId, _monday))!;
      final int oplogsBefore = await checkinOplogCount();

      final double n = await repos.habit.decrementCheckin(
        habitId: habitId,
        date: _monday,
      );

      expect(n, 0.0);
      final HabitCheckinData after = (await rawCheckin(habitId, _monday))!;
      expect(after.rev, before.rev, reason: '到下限不该写库');
      expect(await checkinOplogCount(), oplogsBefore);
    });

    test('墓碑状态下减一次返回 0，且不复活墓碑', () async {
      final String habitId = await repos.habit.createHabit(name: '喝水');
      final String checkinId = await repos.habit.upsertCheckin(
        habitId: habitId,
        date: _monday,
        value: 2,
      );
      await repos.habit.deleteCheckin(checkinId);
      final HabitCheckinData before = (await rawCheckin(habitId, _monday))!;

      final double n = await repos.habit.decrementCheckin(
        habitId: habitId,
        date: _monday,
      );

      expect(n, 0.0);
      final HabitCheckinData after = (await rawCheckin(habitId, _monday))!;
      expect(after.deletedAt, isNotNull, reason: 'decrement 只回退活行');
      expect(after.value, before.value, reason: '墓碑行的 value 不该被改');
      expect(after.rev, before.rev);
    });
  });

  group('checkinCount · 单日读取', () {
    test('没有行时返回 0', () async {
      final String habitId = await repos.habit.createHabit(name: '喝水');

      expect(await repos.habit.checkinCount(habitId: habitId, date: _monday),
          0.0);
    });

    test('墓碑行的计数算 0（与 findCheckin 同口径）', () async {
      final String habitId = await repos.habit.createHabit(name: '喝水');
      final String checkinId = await repos.habit.upsertCheckin(
        habitId: habitId,
        date: _monday,
        value: 5,
      );
      expect(await repos.habit.checkinCount(habitId: habitId, date: _monday),
          5.0);

      await repos.habit.deleteCheckin(checkinId);

      expect(await repos.habit.checkinCount(habitId: habitId, date: _monday),
          0.0);
    });

    test('非法日期抛 ArgumentError', () async {
      final String habitId = await repos.habit.createHabit(name: '喝水');

      expect(
        () => repos.habit.checkinCount(habitId: habitId, date: '2026-13-01'),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('checkinCountInRange · 区间求和', () {
    test('闭区间求和：含两端，排除区间外', () async {
      final String habitId = await repos.habit.createHabit(name: '喝水');
      await repos.habit.upsertCheckin(
          habitId: habitId, date: '2026-11-08', value: 9); // 周日（区间外）
      await repos.habit.upsertCheckin(
          habitId: habitId, date: _monday, value: 2); // 周一（左端）
      await repos.habit.upsertCheckin(
          habitId: habitId, date: '2026-11-12', value: 3); // 周四（区间内）
      await repos.habit.upsertCheckin(
          habitId: habitId, date: _sunday, value: 4); // 周日（右端）
      await repos.habit.upsertCheckin(
          habitId: habitId, date: '2026-11-16', value: 8); // 下周一（区间外）

      final double sum = await repos.habit.checkinCountInRange(
        habitId: habitId,
        from: _monday,
        to: _sunday,
      );

      expect(sum, 9.0, reason: '2 + 3 + 4，两端都要算，区间外不能算');
    });

    test('墓碑不计入区间求和', () async {
      final String habitId = await repos.habit.createHabit(name: '喝水');
      await repos.habit.upsertCheckin(
          habitId: habitId, date: _monday, value: 2);
      final String gone = await repos.habit.upsertCheckin(
          habitId: habitId, date: '2026-11-10', value: 7);
      await repos.habit.deleteCheckin(gone);

      final double sum = await repos.habit.checkinCountInRange(
        habitId: habitId,
        from: _monday,
        to: _sunday,
      );

      expect(sum, 2.0);
    });

    test('from 晚于 to 返回 0', () async {
      final String habitId = await repos.habit.createHabit(name: '喝水');
      await repos.habit.upsertCheckin(
          habitId: habitId, date: _monday, value: 2);

      final double sum = await repos.habit.checkinCountInRange(
        habitId: habitId,
        from: _sunday,
        to: _monday,
      );

      expect(sum, 0.0);
    });

    test('两个不同习惯的计数不串（按 habitId 隔离）', () async {
      final String a = await repos.habit.createHabit(name: '喝水');
      final String b = await repos.habit.createHabit(name: '读书');
      await repos.habit.incrementCheckin(habitId: a, date: _monday);
      await repos.habit.incrementCheckin(habitId: b, date: _monday);
      await repos.habit.incrementCheckin(habitId: b, date: _monday);

      expect(
        await repos.habit.checkinCountInRange(
            habitId: a, from: _monday, to: _sunday),
        1.0,
      );
      expect(
        await repos.habit.checkinCountInRange(
            habitId: b, from: _monday, to: _sunday),
        2.0,
      );
    });

    test('周口径：mondayOf 把周中任意一天归到本周一，一周求和正确', () async {
      final String habitId = await repos.habit.createHabit(name: '喝水');
      const String thursday = '2026-11-12';
      await repos.habit.incrementCheckin(habitId: habitId, date: _monday);
      await repos.habit.incrementCheckin(habitId: habitId, date: thursday);
      await repos.habit.incrementCheckin(habitId: habitId, date: thursday);

      final String monday = HabitRepository.mondayOf(thursday);
      expect(monday, _monday);
      final DateTime end = DateTime.parse(monday).add(const Duration(days: 6));
      final String sunday =
          '${end.year.toString().padLeft(4, '0')}-'
          '${end.month.toString().padLeft(2, '0')}-'
          '${end.day.toString().padLeft(2, '0')}';

      expect(
        await repos.habit
            .checkinCountInRange(habitId: habitId, from: monday, to: sunday),
        3.0,
      );
    });
  });
}