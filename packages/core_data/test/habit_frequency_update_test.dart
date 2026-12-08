// ignore_for_file: public_member_api_docs
// =============================================================================
// core_data · 习惯频率编辑与软删（B41 · Worker A）
// =============================================================================
// 这些行为一旦错了都是**静默错误**：频率写不进库、编辑把旧频率抹掉、软删把
// 历史打卡带走 —— 页面上都只是「少显示一条」，不会抛异常。所以只能靠断言钉住：
//   1. create / createHabit 都能把频率落库，不给频率时两列为 NULL；
//   2. 频率是成对字段，只给一半或超出单位上限必须当场拒；
//   3. updateHabit 只改传入字段，rev + 1、updatedAt 刷新、diff 进 oplog；
//   4. clearFrequency 能清空两列（「不改」与「清空」必须区分得开）；
//   5. softDeleteHabit 只写墓碑：行还在、历史打卡不动、列表里消失、已删再删抛 StateError。
// =============================================================================

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

const String _device = 'dev-habit-frequency';

/// 固定的日历日：2026-11-09 是周一。
const String _date = '2026-11-09';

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

  /// 按 id 读回习惯行，**含墓碑** —— 软删之后仍然要能取到。
  Future<HabitData?> rawHabit(String id) {
    return (db.select(db.habit)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  /// 按 id 读回习惯行，读不到就报错（正常路径用）。
  Future<HabitData> habitOf(String id) async {
    final HabitData? row = await rawHabit(id);
    expect(row, isNotNull, reason: 'habit $id 应当在库里');
    return row!;
  }

  Future<List<OplogData>> habitOplogs(String id) async {
    final List<OplogData> all = await db.select(db.oplog).get();
    return all
        .where((OplogData o) => o.entityTable == 'habit' && o.entityId == id)
        .toList(growable: false);
  }

  group('create / createHabit · 频率落库', () {
    test('create 把频率写进库，读回来一致', () async {
      final String id = await repos.habit.create(
        name: '喝水',
        frequencyUnit: HabitFrequencyUnit.day,
        frequencyTimes: 3,
        startDate: _date,
      );

      final HabitData row = await habitOf(id);
      expect(row.frequencyUnit, 'day');
      expect(row.frequencyTimes, 3);
      expect(
        (await repos.habit.listActive()).map((HabitData h) => h.id),
        contains(id),
      );
    });

    test('createHabit 是 create 的别名，同样能带频率', () async {
      final String id = await repos.habit.createHabit(
        name: '跑步',
        frequencyUnit: HabitFrequencyUnit.week,
        frequencyTimes: 2,
        startDate: _date,
      );

      final HabitData row = await habitOf(id);
      expect(row.frequencyUnit, 'week');
      expect(row.frequencyTimes, 2);
    });

    test('不给频率时两列都是 NULL（存量调用不受影响）', () async {
      final String id = await repos.habit.create(name: '读书', startDate: _date);

      final HabitData row = await habitOf(id);
      expect(row.frequencyUnit, isNull);
      expect(row.frequencyTimes, isNull);
    });

    test('只给 unit 不给 times ⇒ ArgumentError，且不落库', () async {
      await expectLater(
        repos.habit.create(
          name: '半对',
          frequencyUnit: HabitFrequencyUnit.day,
          startDate: _date,
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(await repos.habit.listActive(), isEmpty);
    });

    test('只给 times 不给 unit ⇒ ArgumentError', () async {
      await expectLater(
        repos.habit.create(
          name: '半对',
          frequencyTimes: 2,
          startDate: _date,
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(await repos.habit.listActive(), isEmpty);
    });

    test('次数超出单位上限 ⇒ ArgumentError（周最多 7）', () async {
      await expectLater(
        repos.habit.create(
          name: '超限',
          frequencyUnit: HabitFrequencyUnit.week,
          frequencyTimes: 8,
          startDate: _date,
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(await repos.habit.listActive(), isEmpty);
    });
  });

  group('updateHabit · 只改传入字段', () {
    test('改名字保留频率，rev + 1、updatedAt 刷新、diff 进 oplog', () async {
      final String id = await repos.habit.create(
        name: '旧名',
        description: '旧描述',
        frequencyUnit: HabitFrequencyUnit.day,
        frequencyTimes: 2,
        startDate: _date,
      );
      final HabitData before = await habitOf(id);

      await repos.habit.updateHabit(id: id, name: '新名');

      final HabitData after = await habitOf(id);
      expect(after.name, '新名');
      expect(after.description, '旧描述', reason: '没传 description 就不该动它');
      expect(after.frequencyUnit, 'day');
      expect(after.frequencyTimes, 2);
      expect(after.rev, before.rev + 1);
      expect(after.updatedAt, greaterThanOrEqualTo(before.updatedAt));

      final List<OplogData> logs = await habitOplogs(id);
      final OplogData last = logs.last;
      expect(last.op, 'upsert');
      expect(last.payload, contains('新名'));
    });

    test('改频率：天 3 次 → 月 31 次', () async {
      final String id = await repos.habit.create(
        name: '频率',
        frequencyUnit: HabitFrequencyUnit.day,
        frequencyTimes: 3,
        startDate: _date,
      );

      await repos.habit.updateHabit(
        id: id,
        frequencyUnit: HabitFrequencyUnit.month,
        frequencyTimes: 31,
      );

      final HabitData row = await habitOf(id);
      expect(row.frequencyUnit, 'month');
      expect(row.frequencyTimes, 31);

      final List<OplogData> logs = await habitOplogs(id);
      final OplogData last = logs.last;
      expect(last.payload, contains('frequency_unit'));
      expect(last.payload, contains('frequency_times'));
    });

    test('clearFrequency 能把频率清空（「不改」与「清空」互不干扰）', () async {
      final String id = await repos.habit.create(
        name: '要清空',
        frequencyUnit: HabitFrequencyUnit.week,
        frequencyTimes: 4,
        startDate: _date,
      );
      expect((await habitOf(id)).frequencyTimes, 4);

      await repos.habit.updateHabit(id: id, clearFrequency: true);

      final HabitData row = await habitOf(id);
      expect(row.frequencyUnit, isNull);
      expect(row.frequencyTimes, isNull);
      expect(row.name, '要清空', reason: '清频率不该动名字');
    });

    test('clearFrequency 与频率值同时给 ⇒ ArgumentError', () async {
      final String id = await repos.habit.create(name: '互斥', startDate: _date);

      await expectLater(
        repos.habit.updateHabit(
          id: id,
          clearFrequency: true,
          frequencyUnit: HabitFrequencyUnit.day,
          frequencyTimes: 1,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('频率上限按单位校验：天最多 24', () async {
      final String id = await repos.habit.create(name: '超限', startDate: _date);

      await expectLater(
        repos.habit.updateHabit(
          id: id,
          frequencyUnit: HabitFrequencyUnit.day,
          frequencyTimes: 25,
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect((await habitOf(id)).frequencyUnit, isNull);
    });

    test('空名字 ⇒ ArgumentError，且不改库', () async {
      final String id = await repos.habit.create(name: '原名', startDate: _date);

      await expectLater(
        repos.habit.updateHabit(id: id, name: '   '),
        throwsA(isA<ArgumentError>()),
      );
      expect((await habitOf(id)).name, '原名');
    });

    test('没有要改的字段 ⇒ 不写账本、不动 rev', () async {
      final String id = await repos.habit.create(name: '空转', startDate: _date);
      final HabitData before = await habitOf(id);
      final int logsBefore = (await habitOplogs(id)).length;

      await repos.habit.updateHabit(id: id);

      final HabitData after = await habitOf(id);
      expect(after.rev, before.rev);
      expect(after.updatedAt, before.updatedAt);
      expect((await habitOplogs(id)).length, logsBefore);
    });

    test('习惯不存在 ⇒ StateError', () async {
      await expectLater(
        repos.habit.updateHabit(id: 'habit-missing', name: '随便'),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('softDeleteHabit · 只写墓碑', () {
    test('软删后从活跃清单消失，行仍在、deleted_at 非空、rev + 1', () async {
      final String id = await repos.habit.create(name: '待删', startDate: _date);
      final HabitData before = await habitOf(id);

      await repos.habit.softDeleteHabit(id);

      expect(
        (await repos.habit.listActive()).map((HabitData h) => h.id),
        isNot(contains(id)),
      );
      expect(
        (await repos.habit.listScheduledFor(_date)).map((HabitData h) => h.id),
        isNot(contains(id)),
      );

      final HabitData? after = await rawHabit(id);
      expect(after, isNotNull, reason: 'R4：不物理删除');
      expect(after!.deletedAt, isNotNull);
      expect(after.rev, before.rev + 1);
      expect(after.name, '待删');

      final List<OplogData> logs = await habitOplogs(id);
      final OplogData last = logs.last;
      expect(last.op, 'delete');
      expect(last.payload, contains('deleted_at'));
    });

    test('不动历史打卡：checkin 行仍在、仍可读、仍进区间查询', () async {
      final String id = await repos.habit.create(name: '有打卡', startDate: _date);
      final String checkinId = await repos.habit.upsertCheckin(
        habitId: id,
        date: _date,
        note: '留痕',
      );

      await repos.habit.softDeleteHabit(id);

      expect(await repos.habit.findCheckin(id, _date), isNotNull);
      final List<HabitCheckinData> range =
          await repos.habit.listCheckinsRange(_date, _date);
      expect(range.map((HabitCheckinData c) => c.id), contains(checkinId));
      expect(range.single.deletedAt, isNull);
    });

    test('已软删再删 ⇒ StateError，不重复记账、不动 rev', () async {
      final String id = await repos.habit.create(name: '删两次', startDate: _date);
      await repos.habit.softDeleteHabit(id);
      final HabitData first = (await rawHabit(id))!;
      final int logsAfterFirst = (await habitOplogs(id)).length;

      await expectLater(
        repos.habit.softDeleteHabit(id),
        throwsA(isA<StateError>()),
      );

      final HabitData second = (await rawHabit(id))!;
      expect(second.rev, first.rev);
      expect(second.deletedAt, first.deletedAt);
      expect((await habitOplogs(id)).length, logsAfterFirst);
    });

    test('习惯不存在 ⇒ StateError', () async {
      await expectLater(
        repos.habit.softDeleteHabit('habit-missing'),
        throwsA(isA<StateError>()),
      );
    });

    test('软删不影响其它习惯', () async {
      final String keep = await repos.habit.create(name: '留下', startDate: _date);
      final String drop = await repos.habit.create(name: '删掉', startDate: _date);

      await repos.habit.softDeleteHabit(drop);

      final List<String> active = (await repos.habit.listActive())
          .map((HabitData h) => h.id)
          .toList(growable: false);
      expect(active, contains(keep));
      expect(active, isNot(contains(drop)));
    });
  });
}