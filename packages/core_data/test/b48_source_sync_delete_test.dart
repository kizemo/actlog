// ignore_for_file: public_member_api_docs
// =============================================================================
// core_data · 删回填行要连带撤销来源记录（B48）
// =============================================================================
// 用户原话：网格里由打卡 / 学习回填进来的行，直接在表格里删掉，学习和习惯的
// 原始记录也应当同步去掉。
//
// 这些行为错了同样**不会抛异常**，只会静默错账（网格空了、习惯页还显示今天
// 已打卡），所以每条单独钉住：
//   1. `habit` 来源 ⇒ 同习惯同日期的 `habit_checkin` 活行被整条软删；
//      别的日期、别的习惯**不受影响**；
//   2. `learning:` 来源 ⇒ 对应分节当天的 `learning_session` 退回
//      `planned` 且 `completed_at` 清空，plan_item 同样落墓碑；
//   3. 同一份资料挂**多个**计划 ⇒ 每条计划的 done 日程都要退（`origin_ref`
//      不含 plan_id，按 material 命中全部计划）；
//   4. 负样本｜手工行 ⇒ 只软删 plan_item，打卡与学习日程一行都不动；
//   5. 负样本｜裸 `softDelete` ⇒ 语义不变，**不**连带撤来源（既有调用方靠它）；
//   6. 幂等 ⇒ 连删两次不抛错、不多写 oplog、不重复撤来源。
//
// 判别性：把网格三处调用（或本文件的被测方法）换回裸 `softDelete` ⇒
// ①②③ 全红而 ④⑤ 仍绿；把「已是墓碑就 return」去掉 ⇒ ⑥ 红。
// =============================================================================

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:drift/drift.dart' show QueryRow, Variable;
import 'package:test/test.dart';

const String _device = 'dev-b48-source-sync';

/// 固定日历日（2026-11-09 是周一，11-10 是周二）。
const String _monday = '2026-11-09';
const String _tuesday = '2026-11-10';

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

  /// 某习惯某天的 `plan_item` 行 id（`source_type = 'habit'`，不含墓碑过滤）。
  Future<List<QueryRow>> habitPlanRows(String habitId, String date) {
    return db
        .customSelect(
          'SELECT id, deleted_at FROM plan_item '
          "WHERE date = ? AND source_type = 'habit' AND source_id = ?",
          variables: <Variable<Object>>[
            Variable<String>(date),
            Variable<String>(habitId),
          ],
        )
        .get();
  }

  /// 某习惯某天的**活行**打卡条数（`deleted_at IS NULL`）。
  Future<int> liveCheckins(String habitId, String date) async {
    final QueryRow row = await db
        .customSelect(
          'SELECT COUNT(*) AS c FROM habit_checkin '
          'WHERE habit_id = ? AND date = ? AND deleted_at IS NULL',
          variables: <Variable<Object>>[
            Variable<String>(habitId),
            Variable<String>(date),
          ],
        )
        .getSingle();
    return row.read<int>('c');
  }

  /// 全库活行打卡条数（用来证明「没有蔓延到别的行」）。
  Future<int> liveCheckinTotal() async {
    final QueryRow row = await db
        .customSelect(
          'SELECT COUNT(*) AS c FROM habit_checkin WHERE deleted_at IS NULL',
        )
        .getSingle();
    return row.read<int>('c');
  }

  /// 某计划某天某分节的日程（裸 SQL 读真实列）。
  Future<List<QueryRow>> sessionRows(
    String planId,
    String sectionId,
    String day,
  ) {
    return db
        .customSelect(
          'SELECT status, completed_at FROM learning_session '
          'WHERE plan_id = ? AND section_id = ? AND day = ?',
          variables: <Variable<Object>>[
            Variable<String>(planId),
            Variable<String>(sectionId),
            Variable<String>(day),
          ],
        )
        .get();
  }

  /// 库内活行 `learning_session` 中 `done` 的条数（负样本用）。
  Future<int> doneSessions() async {
    final QueryRow row = await db
        .customSelect(
          "SELECT COUNT(*) AS c FROM learning_session WHERE status = 'done'",
        )
        .getSingle();
    return row.read<int>('c');
  }

  /// 某 plan_item 在 oplog 里落了几条（**不猜 op 取值**：只数总条数）。
  Future<int> oplogRowsOf(String planItemId) async {
    final QueryRow row = await db
        .customSelect(
          'SELECT COUNT(*) AS c FROM oplog '
          "WHERE entity_table = 'plan_item' AND entity_id = ?",
          variables: <Variable<Object>>[Variable<String>(planItemId)],
        )
        .getSingle();
    return row.read<int>('c');
  }

  /// 某 plan_item 的墓碑时间（没写过 ⇒ `null`）。
  Future<int?> deletedAtOf(String planItemId) async {
    final QueryRow row = await db
        .customSelect(
          'SELECT deleted_at FROM plan_item WHERE id = ?',
          variables: <Variable<Object>>[Variable<String>(planItemId)],
        )
        .getSingle();
    return row.read<int?>('deleted_at');
  }

  /// 建一份资料 + 摊好分节，返回 (资料 id, 分节 id 列表)。
  Future<(String, List<String>)> makeMaterial() async {
    final String categoryId = await repos.learning.upsertCategory(name: '语言');
    final String materialId = await repos.learning.upsertMaterial(
      categoryId: categoryId,
      title: '100小词走天下',
    );
    await repos.learning.replaceSections(materialId, <LearningSectionDraft>[
      const LearningSectionDraft(title: '第1节', minutes: 15),
      const LearningSectionDraft(title: '第2节', minutes: 15),
    ]);
    final List<LearningSectionData> sections =
        await repos.learning.watchSections(materialId).first;
    return (materialId, sections.map((s) => s.id).toList(growable: false));
  }

  /// 建一个「周一、每天 15 分钟」的计划。
  Future<String> makePlan(String materialId, {int dailyMinutes = 15}) {
    return repos.learning.createPlan(
      materialId: materialId,
      weekdayMask: WeekdayMask.monday,
      dailyMinutes: dailyMinutes,
      startDay: _monday,
    );
  }

  group('习惯来源：删回填行 ⇒ 连带撤销打卡', () {
    test('同日同习惯的打卡被软删；别的日期、别的习惯不受影响', () async {
      final String morning = await repos.habit.createHabit(name: '晨跑');
      final String evening = await repos.habit.createHabit(name: '冥想');
      await repos.habit.incrementCheckinAndBackfill(
        habitId: morning,
        date: _monday,
        checkinMinute: 660,
      );
      await repos.habit.incrementCheckinAndBackfill(
        habitId: morning,
        date: _tuesday,
      );
      await repos.habit.incrementCheckinAndBackfill(
        habitId: evening,
        date: _monday,
      );
      expect(await liveCheckinTotal(), 3, reason: '前置条件：三条活行打卡');

      final String rowId =
          (await habitPlanRows(morning, _monday)).single.read<String>('id');
      await repos.planItem.softDeleteWithSource(rowId);

      expect(
        await liveCheckins(morning, _monday),
        0,
        reason: '删掉回填行 = 撤销那次打卡',
      );
      expect(
        await liveCheckins(morning, _tuesday),
        1,
        reason: '别的日期是另一次打卡，不能被连带',
      );
      expect(
        await liveCheckins(evening, _monday),
        1,
        reason: '别的习惯同一天也不能被误伤',
      );
      expect(await deletedAtOf(rowId), isNotNull, reason: 'plan_item 自己也要落墓碑');
    });

    test('没有活行打卡时也不报错（手工建的习惯行）', () async {
      final String habitId = await repos.habit.createHabit(name: '晨跑');
      final String rowId = await repos.planItem.createHabitRef(
        date: _monday,
        habitId: habitId,
        title: '晨跑',
        plannedStart: 540,
        plannedEnd: 555,
      );
      expect(await liveCheckins(habitId, _monday), 0);

      await repos.planItem.softDeleteWithSource(rowId);

      expect(await deletedAtOf(rowId), isNotNull);
      expect(await liveCheckinTotal(), 0);
    });
  });

  group('学习来源：删回填行 ⇒ 连带把日程退回未学', () {
    test('对应分节当天的日程回到 planned 且 completed_at 清空', () async {
      final (String materialId, List<String> sections) = await makeMaterial();
      final String planId = await makePlan(materialId);
      await repos.learning.markSectionDone(
        planId: planId,
        sectionId: sections[0],
        day: _monday,
      );
      expect((await sessionRows(planId, sections[0], _monday)).single
          .read<String>('status'), 'done');

      final String? rowId = await repos.planItem.createLearningBackfill(
        date: _monday,
        materialId: materialId,
        sectionId: sections[0],
        title: '第1节',
        plannedStart: 660,
        plannedEnd: 675,
      );
      expect(rowId, isNotNull, reason: '前置条件：学习回填行必须真的落库');

      await repos.planItem.softDeleteWithSource(rowId!);

      final List<QueryRow> rows = await sessionRows(planId, sections[0], _monday);
      expect(rows, hasLength(1));
      expect(rows.single.read<String>('status'), 'planned');
      expect(
        rows.single.read<int?>('completed_at'),
        isNull,
        reason: '「学完了」这件事一并撤销',
      );
      expect(await deletedAtOf(rowId), isNotNull);
      expect(
        await sessionRows(planId, sections[1], _monday),
        isEmpty,
        reason: '别的分节不该被牵连',
      );
    });

    test('同一份资料挂着两个计划 ⇒ 两个计划的 done 日程都退回', () async {
      final (String materialId, List<String> sections) = await makeMaterial();
      final String planA = await makePlan(materialId);
      final String planB = await makePlan(materialId, dailyMinutes: 30);
      await repos.learning.markSectionDone(
        planId: planA,
        sectionId: sections[0],
        day: _monday,
      );
      await repos.learning.markSectionDone(
        planId: planB,
        sectionId: sections[0],
        day: _monday,
      );
      expect(await doneSessions(), 2, reason: '前置条件：两个计划的日程都已学');

      final String? rowId = await repos.planItem.createLearningBackfill(
        date: _monday,
        materialId: materialId,
        sectionId: sections[0],
        title: '第1节',
        plannedStart: 660,
        plannedEnd: 675,
      );
      await repos.planItem.softDeleteWithSource(rowId!);

      expect((await sessionRows(planA, sections[0], _monday)).single
          .read<String>('status'), 'planned');
      expect((await sessionRows(planB, sections[0], _monday)).single
          .read<String>('status'), 'planned');
      expect(await doneSessions(), 0);
    });
  });

  group('负样本：不该被连带的情况', () {
    test('手工行（无来源）⇒ 只软删 plan_item，打卡与日程一行不动', () async {
      final String habitId = await repos.habit.createHabit(name: '晨跑');
      await repos.habit.incrementCheckinAndBackfill(
        habitId: habitId,
        date: _monday,
      );
      final (String materialId, List<String> sections) = await makeMaterial();
      final String planId = await makePlan(materialId);
      await repos.learning.markSectionDone(
        planId: planId,
        sectionId: sections[0],
        day: _monday,
      );
      final String manualId = await repos.planItem.createScheduled(
        date: _monday,
        title: '写周报',
        plannedStart: 720,
        plannedEnd: 780,
      );

      await repos.planItem.softDeleteWithSource(manualId);

      expect(await deletedAtOf(manualId), isNotNull);
      expect(await liveCheckinTotal(), 1, reason: '手工行没有来源，不能动打卡');
      expect(await doneSessions(), 1, reason: '手工行没有来源，不能动学习日程');
    });

    test('裸 softDelete 语义不变：不连带撤来源（既有调用方依赖它）', () async {
      final String habitId = await repos.habit.createHabit(name: '晨跑');
      await repos.habit.incrementCheckinAndBackfill(
        habitId: habitId,
        date: _monday,
      );
      final String rowId =
          (await habitPlanRows(habitId, _monday)).single.read<String>('id');

      await repos.planItem.softDelete(rowId);

      expect(await deletedAtOf(rowId), isNotNull);
      expect(
        await liveCheckins(habitId, _monday),
        1,
        reason: 'softDelete 的老语义是只动 plan_item 一张表',
      );
    });
  });

  group('幂等', () {
    test('连删两次不抛错、不多写 oplog、不重复撤来源', () async {
      final String habitId = await repos.habit.createHabit(name: '晨跑');
      await repos.habit.incrementCheckinAndBackfill(
        habitId: habitId,
        date: _monday,
      );
      final String rowId =
          (await habitPlanRows(habitId, _monday)).single.read<String>('id');

      await repos.planItem.softDeleteWithSource(rowId);
      final int oplogAfterFirst = await oplogRowsOf(rowId);
      final int? tombstoneAfterFirst = await deletedAtOf(rowId);
      final QueryRow checkinRow = await db
          .customSelect(
            'SELECT COUNT(*) AS c FROM habit_checkin WHERE habit_id = ?',
            variables: <Variable<Object>>[Variable<String>(habitId)],
          )
          .getSingle();

      await repos.planItem.softDeleteWithSource(rowId);

      expect(await oplogRowsOf(rowId), oplogAfterFirst, reason: '不能落第二条 delete');
      expect(
        await deletedAtOf(rowId),
        tombstoneAfterFirst,
        reason: '墓碑时间不能被第二次删除覆盖',
      );
      final QueryRow afterSecond = await db
          .customSelect(
            'SELECT COUNT(*) AS c FROM habit_checkin WHERE habit_id = ?',
            variables: <Variable<Object>>[Variable<String>(habitId)],
          )
          .getSingle();
      expect(
        afterSecond.read<int>('c'),
        checkinRow.read<int>('c'),
        reason: '撤销动作幂等：不会多插一行、也不会物理删掉墓碑',
      );
    });

    test('对不存在的 id 调用不抛错、不写库', () async {
      await repos.planItem.softDeleteWithSource('no-such-plan-item');
      expect(await oplogRowsOf('no-such-plan-item'), 0);
    });
  });
}