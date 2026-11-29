// ignore_for_file: public_member_api_docs
// =============================================================================
// core_data · 学习仓储门禁（schema v5）
// =============================================================================
// 验的是五类「错了不会报错、只是悄悄算错」的行为：
//   1. 空库 / 有数据 / 重复插入 三态下 `ensureWeek` 的返回值与行数；
//   2. 取节贪心：累计到 `>= daily_minutes`、每天至少 1 节、剩余不足取全部；
//   3. `(plan_id, day, section_id)` 唯一 + `INSERT OR IGNORE` 的幂等性；
//   4. 分节被消费完 ⇒ 计划自动置 `done`；`skipped` 的节不再重排；
//   5. 进度派生量的分母来自分节表（不是已排日程数），打钩只动日程表。
//
// 坏样本一律成对出现：抛错的那一条旁边必定有一条同名但合法的调用成功，
// 否则「抛错」可能只是个语法错误。
// =============================================================================

import 'package:core_data/core_data.dart';
import 'package:core_db/core_db.dart';
import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

const String _device = 'dev-test';

/// 2026-11-09 是周一；本周为 11-09（一）… 11-15（日）。
const String _weekStart = '2026-11-09';
const String _monday = '2026-11-09';
const String _wednesday = '2026-11-11';

void main() {
  late ActLogDatabase db;
  late ActLogRepositories repos;

  setUp(() {
    db = openInMemoryActLogDatabase();
    repos = ActLogRepositories(db, deviceId: _device);
  });

  tearDown(() async {
    await db.close();
  });

  /// 建一份资料并把分节摊好，返回资料 id。
  Future<String> makeMaterial({
    String title = '100小词走天下',
    List<int> minutes = const <int>[15, 15, 15, 15],
  }) async {
    final String categoryId =
        await repos.learning.upsertCategory(name: '语言');
    final String materialId = await repos.learning.upsertMaterial(
      categoryId: categoryId,
      title: title,
    );
    await repos.learning.replaceSections(
      materialId,
      <LearningSectionDraft>[
        for (var i = 0; i < minutes.length; i++)
          LearningSectionDraft(title: '第${i + 1}节', minutes: minutes[i]),
      ],
    );
    return materialId;
  }

  test('聚合根挂载：repos.learning 就是 LearningRepository', () {
    expect(repos.learning, isA<LearningRepository>());
  });

  // ---------------------------------------------------------------------------
  // 分类
  // ---------------------------------------------------------------------------

  test('空库：分类列表为空（不是抛错，也不是塞了种子数据）', () async {
    expect(await repos.learning.watchCategories().first, isEmpty);
  });

  test('upsertCategory 新建：落库字段与默认值都正确', () async {
    final String id = await repos.learning.upsertCategory(
      name: '  诗词文学  ',
      sortOrder: 3,
    );

    final List<LearningCategoryData> rows =
        await repos.learning.watchCategories().first;
    expect(rows, hasLength(1));
    final LearningCategoryData row = rows.single;
    expect(row.id, id);
    expect(row.name, '诗词文学', reason: '名字要 trim');
    expect(row.sortOrder, 3);
    expect(row.archived, 0);
    expect(row.createdAt, greaterThan(0));
    expect(row.updatedAt, row.createdAt);
  });

  test('upsertCategory 重复名抛错；同一条自身更新不抛', () async {
    final String id = await repos.learning.upsertCategory(name: '语言');

    await expectLater(
      repos.learning.upsertCategory(name: '语言'),
      throwsA(isA<ArgumentError>()),
    );

    // 好样本对照：改自己的名字（同名）必须成功，否则无法编辑。
    final String same = await repos.learning.upsertCategory(
      id: id,
      name: '语言',
      sortOrder: 9,
    );
    expect(same, id);
    expect((await repos.learning.watchCategories().first).single.sortOrder, 9);
  });

  test('archiveCategory 只挪出默认列表，includeArchived 仍可见', () async {
    final String id = await repos.learning.upsertCategory(name: '管理营销');

    await repos.learning.archiveCategory(id);

    expect(await repos.learning.watchCategories().first, isEmpty);
    final List<LearningCategoryData> all = await repos.learning
        .watchCategories(includeArchived: true)
        .first;
    expect(all, hasLength(1));
    expect(all.single.id, id);
    expect(all.single.archived, 1);
  });

  // ---------------------------------------------------------------------------
  // 资料与分节
  // ---------------------------------------------------------------------------

  test('upsertMaterial 校验分类存在性（无硬外键 ⇒ 仓储必须挡）', () async {
    await expectLater(
      repos.learning.upsertMaterial(categoryId: 'lcat-不存在', title: 'X'),
      throwsA(isA<ArgumentError>()),
    );

    // 好样本对照：分类存在则成功，空串 source/summary 归一成 null。
    final String categoryId =
        await repos.learning.upsertCategory(name: '语言');
    final String id = await repos.learning.upsertMaterial(
      categoryId: categoryId,
      title: '  音标  ',
      source: '   ',
    );
    final LearningMaterialData? row = await repos.learning.findMaterial(id);
    expect(row, isNotNull);
    expect(row!.title, '音标');
    expect(row.source, isNull);
    expect(row.totalMinutes, 0);
  });

  test('watchMaterials(categoryId:) 在 SQL 侧过滤，不返回别的分类', () async {
    final String language = await repos.learning.upsertCategory(name: '语言');
    final String poetry =
        await repos.learning.upsertCategory(name: '诗词文学');
    await repos.learning
        .upsertMaterial(categoryId: language, title: '一百小词');
    await repos.learning.upsertMaterial(categoryId: poetry, title: '唐诗三百首');

    final List<LearningMaterialData> onlyLanguage = await repos.learning
        .watchMaterials(categoryId: language)
        .first;
    expect(onlyLanguage, hasLength(1));
    expect(onlyLanguage.single.title, '一百小词');
    expect(
      await repos.learning.watchMaterials().first,
      hasLength(2),
      reason: '不带过滤时两篇都在',
    );
  });

  test('replaceSections 新建：sort_order 按入参顺序，total_minutes 重算', () async {
    final String materialId =
        await makeMaterial(minutes: const <int>[10, 20, 30]);

    final List<LearningSectionData> sections =
        await repos.learning.watchSections(materialId).first;
    expect(sections.map((section) => section.sortOrder), <int>[0, 1, 2]);
    expect(sections.map((section) => section.minutes), <int>[10, 20, 30]);
    expect(sections.map((section) => section.title), <String>['第1节', '第2节', '第3节']);

    final LearningMaterialData? material =
        await repos.learning.findMaterial(materialId);
    expect(material!.totalMinutes, 60);
  });

  test('replaceSections 再调：旧 id 原地更新、缺失行删除、total 重算', () async {
    final String materialId = await makeMaterial(minutes: const <int>[10, 20, 30]);
    final List<LearningSectionData> before =
        await repos.learning.watchSections(materialId).first;
    final String keepId = before[1].id;

    await repos.learning.replaceSections(
      materialId,
      <LearningSectionDraft>[
        LearningSectionDraft(id: keepId, title: '第2节改名', minutes: 5),
        const LearningSectionDraft(title: '新增节', minutes: 7),
      ],
    );

    final List<LearningSectionData> after =
        await repos.learning.watchSections(materialId).first;
    expect(after, hasLength(2));
    expect(after[0].id, keepId, reason: '带 id 的行必须原地更新，否则历史日程会指空');
    expect(after[0].title, '第2节改名');
    expect(after[0].minutes, 5);
    expect(after[0].sortOrder, 0);
    expect(after[1].title, '新增节');
    expect(after[1].sortOrder, 1);
    expect(after.any((row) => row.id == before[0].id), isFalse);
    expect(after.any((row) => row.id == before[2].id), isFalse);

    final LearningMaterialData? material =
        await repos.learning.findMaterial(materialId);
    expect(material!.totalMinutes, 12);
  });

  test('replaceSections 坏样本：空列表 / 0 分钟 / 空节名都抛错且库不变', () async {
    final String materialId = await makeMaterial(minutes: const <int>[10, 20]);
    final int before = (await repos.learning.watchSections(materialId).first).length;

    await expectLater(
      repos.learning.replaceSections(materialId, const <LearningSectionDraft>[]),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      repos.learning.replaceSections(
        materialId,
        const <LearningSectionDraft>[
          LearningSectionDraft(title: '零分钟', minutes: 0),
        ],
      ),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      repos.learning.replaceSections(
        materialId,
        const <LearningSectionDraft>[
          LearningSectionDraft(title: '   ', minutes: 10),
        ],
      ),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      repos.learning.replaceSections(
        'lmat-不存在',
        const <LearningSectionDraft>[
          LearningSectionDraft(title: '孤儿节', minutes: 10),
        ],
      ),
      throwsA(isA<ArgumentError>()),
    );

    final List<LearningSectionData> after =
        await repos.learning.watchSections(materialId).first;
    expect(after, hasLength(before), reason: '校验在事务前抛出，一行都不该被改');
    expect(
      (await repos.learning.findMaterial(materialId))!.totalMinutes,
      30,
      reason: 'total_minutes 也不能被失败调用改写',
    );
  });

  test('createPlan 坏样本：掩码 0 / 非法起始日 / 资料不存在', () async {
    final String materialId = await makeMaterial(minutes: const <int>[15]);

    await expectLater(
      repos.learning.createPlan(
        materialId: materialId,
        weekdayMask: WeekdayMask.none,
        dailyMinutes: 15,
        startDay: _weekStart,
      ),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      repos.learning.createPlan(
        materialId: materialId,
        weekdayMask: WeekdayMask.monday,
        dailyMinutes: 15,
        startDay: '2026-02-30',
      ),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      repos.learning.createPlan(
        materialId: 'lmat-不存在',
        weekdayMask: WeekdayMask.monday,
        dailyMinutes: 15,
        startDay: _weekStart,
      ),
      throwsA(isA<ArgumentError>()),
    );
    expect(await repos.learning.watchActivePlans().first, isEmpty);
  });

  // ---------------------------------------------------------------------------
  // ensureWeek：空库 / 有数据 / 重复插入
  // ---------------------------------------------------------------------------

  test('空库：ensureWeek 返回 0，本周仍然没有日程', () async {
    expect(await repos.learning.ensureWeek(_weekStart), 0);
    expect(await repos.learning.watchWeek(_weekStart).first, isEmpty);
  });

  test('ensureWeek 非法周起始日抛错', () async {
    await expectLater(
      repos.learning.ensureWeek('2026-13-01'),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      repos.learning.ensureWeek('not-a-date'),
      throwsA(isA<ArgumentError>()),
    );
    // `watchWeek` 是同步抛错（不是 async 函数），因此必须用闭包断言：
    // 传 Future 给 expectLater 会漏掉调用瞬间抛出的异常。
    expect(
      () => repos.learning.watchWeek('not-a-date'),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('掩码命中：周一 + 周三各排，其余 5 天为空', () async {
    final String materialId =
        await makeMaterial(minutes: const <int>[10, 10, 10, 10, 10]);
    await repos.learning.createPlan(
      materialId: materialId,
      weekdayMask: WeekdayMask.monday | WeekdayMask.wednesday,
      dailyMinutes: 30,
      startDay: _weekStart,
    );

    final int inserted = await repos.learning.ensureWeek(_weekStart);
    expect(inserted, 5, reason: '5 节全在这一周内排完');

    final List<LearningSessionData> week =
        await repos.learning.watchWeek(_weekStart).first;
    expect(week.map((row) => row.day).toSet(), <String>{_monday, _wednesday});
    expect(week.where((row) => row.day == _monday), hasLength(3));
    expect(week.where((row) => row.day == _wednesday), hasLength(2));
    expect(
      (await repos.learning.watchDay('2026-11-10').first),
      isEmpty,
      reason: '周二不在掩码里',
    );
  });

  test('贪心累计到 >= daily_minutes 即停，每天至少 1 节', () async {
    // 每节 40 分钟 > daily 30 分钟 ⇒ 每天仍必须排 1 节（不是 0 节）。
    final String materialId =
        await makeMaterial(minutes: const <int>[40, 40, 40, 40]);
    await repos.learning.createPlan(
      materialId: materialId,
      weekdayMask: WeekdayMask.monday,
      dailyMinutes: 30,
      startDay: _weekStart,
    );

    expect(await repos.learning.ensureWeek(_weekStart), 1);
    final List<LearningSessionData> monday =
        await repos.learning.watchDay(_monday).first;
    expect(monday, hasLength(1));
    expect(monday.single.minutes, 40, reason: '快照取分节的 minutes');
    expect(monday.single.sortOrder, 0);
    expect(monday.single.status, LearningSessionStatus.planned.code);
    expect(monday.single.completedAt, isNull);
  });

  test('重复 ensureWeek 幂等：第二次返回 0，行数一条不多', () async {
    final String materialId =
        await makeMaterial(minutes: const <int>[15, 15, 15, 15]);
    await repos.learning.createPlan(
      materialId: materialId,
      weekdayMask: WeekdayMask.monday | WeekdayMask.wednesday,
      dailyMinutes: 30,
      startDay: _weekStart,
    );

    final int first = await repos.learning.ensureWeek(_weekStart);
    expect(first, 4);
    final int second = await repos.learning.ensureWeek(_weekStart);
    expect(second, 0, reason: '唯一约束 + INSERT OR IGNORE 必须让重入变成空操作');

    final List<LearningSessionData> week =
        await repos.learning.watchWeek(_weekStart).first;
    expect(week, hasLength(4));
    expect(
      week.map((row) => '${row.planId}/${row.day}/${row.sectionId}').toSet(),
      hasLength(4),
      reason: '槽位 (plan, day, section) 不得重复',
    );
  });

  test('start_day 之前的日子不排', () async {
    final String materialId =
        await makeMaterial(minutes: const <int>[15, 15, 15, 15, 15, 15, 15]);
    // 2026-11-14 是周六：周一至周五都早于 start_day。
    await repos.learning.createPlan(
      materialId: materialId,
      weekdayMask: WeekdayMask.all,
      dailyMinutes: 15,
      startDay: '2026-11-14',
    );

    final int inserted = await repos.learning.ensureWeek(_weekStart);
    expect(inserted, 2, reason: '只剩 11-14 / 11-15 两天');
    final List<LearningSessionData> week =
        await repos.learning.watchWeek(_weekStart).first;
    expect(week.map((row) => row.day).toSet(), <String>{'2026-11-14', '2026-11-15'});
  });

  test('非 active 计划不物化（paused 只停后续，不撤已有）', () async {
    final String materialId = await makeMaterial(minutes: const <int>[15, 15]);
    final String planId = await repos.learning.createPlan(
      materialId: materialId,
      weekdayMask: WeekdayMask.monday,
      dailyMinutes: 15,
      startDay: _weekStart,
    );

    expect(await repos.learning.ensureWeek(_weekStart), 1);
    await repos.learning.setPlanStatus(planId, LearningPlanStatus.paused);

    expect(
      await repos.learning.ensureWeek('2026-11-16'),
      0,
      reason: '暂停后不再往后排',
    );
    expect(
      await repos.learning.watchWeek(_weekStart).first,
      hasLength(1),
      reason: '已生成的日程不因暂停而消失',
    );
    expect(await repos.learning.listActivePlans(), isEmpty);
  });

  test('分节全部被消费 ⇒ 计划自动置 done（不靠用户手点）', () async {
    final String materialId = await makeMaterial(minutes: const <int>[15, 15]);
    final String planId = await repos.learning.createPlan(
      materialId: materialId,
      weekdayMask: WeekdayMask.monday,
      dailyMinutes: 30,
      startDay: _weekStart,
    );

    await repos.learning.ensureWeek(_weekStart);
    expect(
      await repos.learning.listActivePlans(),
      isEmpty,
      reason: '两节都在周一排完 ⇒ 已无可排 ⇒ 计划进入 done',
    );
    final List<LearningPlanData> all =
        await (db.select(db.learningPlan)).get();
    expect(all.single.id, planId);
    expect(all.single.status, LearningPlanStatus.done.code);
  });

  test('跳过的节只占位不重排：下周不会再冒出来', () async {
    // 4 节 15 分钟 / 每天 30 分钟 / 只排周一 ⇒ 本周排 2 节，剩 2 节。
    final String materialId =
        await makeMaterial(minutes: const <int>[15, 15, 15, 15]);
    await repos.learning.createPlan(
      materialId: materialId,
      weekdayMask: WeekdayMask.monday,
      dailyMinutes: 30,
      startDay: _weekStart,
    );
    await repos.learning.ensureWeek(_weekStart);

    final List<LearningSessionData> monday =
        await repos.learning.watchDay(_monday).first;
    expect(monday, hasLength(2));
    final String skippedId = monday.first.id;
    final String skippedSection = monday.first.sectionId;
    await repos.learning.setSessionStatus(
      skippedId,
      LearningSessionStatus.skipped,
    );

    expect(await repos.learning.ensureWeek(_weekStart), 0);
    expect(await repos.learning.ensureWeek('2026-11-16'), 2);

    final List<LearningSessionData> nextWeek =
        await repos.learning.watchWeek('2026-11-16').first;
    expect(nextWeek, hasLength(2));
    expect(
      nextWeek.map((row) => row.sectionId),
      isNot(contains(skippedSection)),
      reason: '被跳过的分节视作已消费，不得重排',
    );
  });

  test('两个计划共用一份资料：各自的槽位互不干扰', () async {
    final String materialId =
        await makeMaterial(minutes: const <int>[15, 15, 15, 15]);
    await repos.learning.createPlan(
      materialId: materialId,
      weekdayMask: WeekdayMask.monday,
      dailyMinutes: 30,
      startDay: _weekStart,
    );
    await repos.learning.createPlan(
      materialId: materialId,
      weekdayMask: WeekdayMask.wednesday,
      dailyMinutes: 30,
      startDay: _weekStart,
    );

    final int inserted = await repos.learning.ensureWeek(_weekStart);
    final List<LearningSessionData> week =
        await repos.learning.watchWeek(_weekStart).first;
    expect(
      week.where((row) => row.day == _monday),
      hasLength(2),
      reason: '计划 A 每天 30 分钟、一节 15 分钟 ⇒ 每周一 2 节',
    );
    expect(week.where((row) => row.day == _wednesday), hasLength(2));
    expect(inserted, week.length);
    expect(
      week.map((row) => row.planId).toSet(),
      hasLength(2),
      reason: '两份计划的槽位各自独立，互不抢占',
    );
  });

  // ---------------------------------------------------------------------------
  // 日程状态 / 改期 / 进度派生
  // ---------------------------------------------------------------------------

  test('setSessionStatus(done) 写 completed_at；退回 planned 清空它', () async {
    final String materialId = await makeMaterial(minutes: const <int>[15]);
    await repos.learning.createPlan(
      materialId: materialId,
      weekdayMask: WeekdayMask.monday,
      dailyMinutes: 15,
      startDay: _weekStart,
    );
    await repos.learning.ensureWeek(_weekStart);
    final LearningSessionData session =
        (await repos.learning.watchDay(_monday).first).single;

    await repos.learning.setSessionStatus(
      session.id,
      LearningSessionStatus.done,
    );
    final LearningSessionData done =
        (await repos.learning.watchDay(_monday).first).single;
    expect(done.status, LearningSessionStatus.done.code);
    expect(done.completedAt, isNotNull);
    expect(done.updatedAt, greaterThanOrEqualTo(session.updatedAt));

    await repos.learning.setSessionStatus(
      session.id,
      LearningSessionStatus.planned,
    );
    final LearningSessionData undone =
        (await repos.learning.watchDay(_monday).first).single;
    expect(undone.status, LearningSessionStatus.planned.code);
    expect(undone.completedAt, isNull, reason: '取消打钩必须清掉完成时刻');
  });

  test('rescheduleSession 只改 day，不动状态与完成时刻', () async {
    final String materialId = await makeMaterial(minutes: const <int>[15]);
    await repos.learning.createPlan(
      materialId: materialId,
      weekdayMask: WeekdayMask.monday,
      dailyMinutes: 15,
      startDay: _weekStart,
    );
    await repos.learning.ensureWeek(_weekStart);
    final LearningSessionData session =
        (await repos.learning.watchDay(_monday).first).single;
    await repos.learning.setSessionStatus(
      session.id,
      LearningSessionStatus.done,
    );

    await repos.learning.rescheduleSession(session.id, '2026-11-13');
    final LearningSessionData moved =
        (await repos.learning.watchDay('2026-11-13').first).single;
    expect(moved.id, session.id);
    expect(moved.status, LearningSessionStatus.done.code);
    expect(moved.completedAt, isNotNull);
    expect(await repos.learning.watchDay(_monday).first, isEmpty);

    await expectLater(
      repos.learning.rescheduleSession(session.id, '2026-11-32'),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('watchPlanProgress：分母是分节总数，分子只算 done', () async {
    final String materialId =
        await makeMaterial(minutes: const <int>[10, 20, 30]);
    final String planId = await repos.learning.createPlan(
      materialId: materialId,
      weekdayMask: WeekdayMask.monday,
      dailyMinutes: 30,
      startDay: _weekStart,
    );

    final LearningPlanProgress empty =
        await repos.learning.watchPlanProgress(planId).first;
    expect(empty.planId, planId);
    expect(empty.totalSections, 3, reason: '未排期也要有分母');
    expect(empty.totalMinutes, 60);
    expect(empty.doneSections, 0);
    expect(empty.doneMinutes, 0);
    expect(empty.isComplete, isFalse);
    expect(empty.ratio, 0);

    await repos.learning.ensureWeek(_weekStart);
    final LearningSessionData done =
        (await repos.learning.watchDay(_monday).first).first;
    await repos.learning.setSessionStatus(
      done.id,
      LearningSessionStatus.done,
    );

    final LearningPlanProgress progress =
        await repos.learning.watchPlanProgress(planId).first;
    expect(progress.doneSections, 1);
    expect(progress.doneMinutes, done.minutes);
    expect(progress.remainingSections, 2);
    expect(progress.totalSections, 3, reason: '分母不随已排日程数变化');
    expect(progress.ratio, closeTo(1 / 3, 1e-9));
  });

  test('watchPlanProgress 未知计划：0 分母且 isComplete 为 false', () async {
    final LearningPlanProgress progress =
        await repos.learning.watchPlanProgress('lplan-不存在').first;
    expect(progress.totalSections, 0);
    expect(progress.totalMinutes, 0);
    expect(progress.doneSections, 0);
    expect(progress.isComplete, isFalse, reason: '空资料不该显示 100%');
    expect(progress.remainingSections, 0);
  });

  test('planStatusFromCode 未知值回落到 archived（不排课方向兜底）', () {
    expect(
      LearningPlanStatus.fromCode('active'),
      LearningPlanStatus.active,
    );
    expect(
      LearningPlanStatus.fromCode('未来新状态'),
      LearningPlanStatus.archived,
    );
    expect(LearningSessionStatus.fromCode('done'), LearningSessionStatus.done);
    expect(
      LearningSessionStatus.fromCode('未来新状态'),
      LearningSessionStatus.planned,
    );
  });
}